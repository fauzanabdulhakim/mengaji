import 'package:mengaji/data/datasources/local/quran_dao.dart';
import 'package:mengaji/data/datasources/remote/quran_remote_datasource.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/domain/repositories/quran_repository.dart';

class QuranRepositoryImpl implements QuranRepository {
  final QuranDao dao;
  final QuranRemoteDataSource remote;
  QuranRepositoryImpl(this.dao, this.remote);

  List<Surah>? _cachedSurahs;
  final Map<int, List<Ayah>> _cachedAyahsBySurah = <int, List<Ayah>>{};
  List<AudioEdition>? _cachedAyahEditions;
  List<AudioEdition>? _cachedSurahEditions;
  List<String>? _cachedAvailableLanguages;

  @override
  Future<List<Surah>> getAllSurahs() async {
    final existing = _cachedSurahs;
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }

    // 1. Cek database SQLite lokal terlebih dahulu (True Offline-First)
    try {
      final localRows = await dao.querySurahs();
      if (localRows.isNotEmpty) {
        final localSurahs = localRows.map(_mapSurahRow).toList();
        _cachedSurahs = localSurahs;
        return localSurahs;
      }
    } catch (_) {
      // Jika SQLite gagal atau kosong, fallback ke remote API
    }

    final surahs = await remote.fetchSurahs();
    _cachedSurahs = surahs;

    // Simpan ke SQLite untuk penggunaan offline berikutnya
    try {
      await dao.insertSurahsBatch(surahs.map((s) => {
        'number': s.number,
        'name_arabic': s.nameArabic,
        'name_transliteration': s.nameTransliteration,
        'name_translation': s.nameTranslation,
        'number_of_ayahs': s.numberOfAyahs,
        'revelation_type': s.revelationType,
      }).toList());
    } catch (_) {}

    return surahs;
  }

  @override
  Future<Surah> getSurahByNumber(int number) async {
    final list = _cachedSurahs;
    if (list != null && list.isNotEmpty) {
      final found = list.firstWhere(
        (s) => s.number == number,
        orElse: () => list.first,
      );
      if (found.number == number) return found;
    }

    try {
      final row = await dao.getSurah(number);
      if (row != null) {
        return _mapSurahRow(row);
      }
    } catch (_) {}

    final surah = await remote.fetchSurah(number);
    if (_cachedSurahs != null) {
      final without = _cachedSurahs!.where((s) => s.number != number).toList();
      without.add(surah);
      _cachedSurahs = without;
    }
    return surah;
  }

  @override
  Future<List<Ayah>> getAyahsBySurah(int surahNumber) async {
    final cached = _cachedAyahsBySurah[surahNumber];
    int? expectedAyahCount;
    try {
      final surahRow = await dao.getSurah(surahNumber);
      if (surahRow != null) {
        expectedAyahCount = surahRow['number_of_ayahs'] as int?;
      }
    } catch (_) {}

    if (cached != null &&
        cached.isNotEmpty &&
        (expectedAyahCount == null || cached.length >= expectedAyahCount)) {
      return cached;
    }

    try {
      final localRows = await dao.queryAyahsBySurah(surahNumber);
      if (localRows.isNotEmpty &&
          (expectedAyahCount == null ||
              localRows.length >= expectedAyahCount)) {
        final translations =
            await dao.queryTranslationsForSurah(surahNumber, 'id');
        // Pastikan terjemahan juga lengkap sebelum mengembalikan dari SQLite
        if (translations.length >= localRows.length) {
          final translationMap = {
            for (final t in translations)
              (t['ayah_id'] as int): (t['text'] as String),
          };

          final tajweedMarks = await dao.queryTajweedMarksForSurah(surahNumber);
          final tajweedByAyah = <int, List<TajweedMark>>{};
          for (final tm in tajweedMarks) {
            final ayahNum = tm['ayah_number'] as int;
            tajweedByAyah.putIfAbsent(ayahNum, () => []).add(
              TajweedMark(
                startIndex: tm['start_index'] as int,
                endIndex: tm['end_index'] as int,
                type: TajweedType.values.firstWhere(
                  (t) => t.name == tm['type'],
                  orElse: () => TajweedType.ghunnah,
                ),
                explanation: (tm['explanation'] as String?) ?? '',
              ),
            );
          }

          final ayahs = localRows.map((a) {
            final id = a['id'] as int;
            final num = a['number'] as int;
            final marks = tajweedByAyah[num];
            return Ayah(
              number: num,
              surahNumber: a['surah_number'] as int,
              textArabic: a['text_arabic'] as String,
              textUthmani: a['text_uthmani'] as String,
              juzNumber: a['juz_number'] as int,
              pageNumber: a['page_number'] as int,
              translation: translationMap[id],
              tajweedData: marks != null ? TajweedData(marks: marks) : null,
            );
          }).toList();

          _cachedAyahsBySurah[surahNumber] = ayahs;
          return ayahs;
        }
      }
    } catch (_) {}

    final ayahs = await remote.fetchAyahsBySurah(surahNumber);
    _cachedAyahsBySurah[surahNumber] = ayahs;

    // Cache ayat, terjemahan, dan tajwid ke SQLite secara atomik untuk pemanggilan berikutnya
    try {
      final ayahRows = <Map<String, Object?>>[];
      final translationRows = <Map<String, Object?>>[];
      final tajweedRows = <Map<String, Object?>>[];

      for (final a in ayahs) {
        final ayahId = a.surahNumber * 1000 + a.number;
        ayahRows.add({
          'id': ayahId,
          'number': a.number,
          'surah_number': a.surahNumber,
          'text_arabic': a.textArabic,
          'text_uthmani': a.textUthmani,
          'juz_number': a.juzNumber,
          'page_number': a.pageNumber,
        });

        final tr = a.translation;
        if (tr != null && tr.isNotEmpty) {
          translationRows.add({
            'ayah_id': ayahId,
            'language_code': 'id',
            'text': tr,
          });
        }

        final marks = a.tajweedData?.marks;
        if (marks != null && marks.isNotEmpty) {
          for (final m in marks) {
            tajweedRows.add({
              'ayah_id': ayahId,
              'start_index': m.startIndex,
              'end_index': m.endIndex,
              'type': m.type.name,
              'explanation': m.explanation,
            });
          }
        }
      }

      await dao.saveSurahAyahsComplete(
        surahNumber: surahNumber,
        ayahs: ayahRows,
        translations: translationRows,
        tajweedMarks: tajweedRows,
      );
    } catch (_) {}

    return ayahs;
  }

  @override
  Future<Ayah> getAyahByNumber(int surahNumber, int ayahNumber) async {
    // Gunakan getAyahsBySurah agar memanfaatkan memory cache dan SQLite lokal terlebih dahulu
    try {
      final ayahs = await getAyahsBySurah(surahNumber);
      for (final a in ayahs) {
        if (a.number == ayahNumber) {
          return a;
        }
      }
    } catch (_) {}

    final ayah = await remote.fetchAyah(surahNumber, ayahNumber);
    final list = _cachedAyahsBySurah[surahNumber];
    if (list != null) {
      final without = list.where((a) => a.number != ayahNumber).toList();
      without.add(ayah);
      _cachedAyahsBySurah[surahNumber] = without;
    }
    return ayah;
  }

  @override
  Future<List<int>> getBookmarkedAyahsBySurah(int surahNumber) async {
    final rows = await dao.queryBookmarksBySurah(surahNumber);
    return rows.map((e) => e['ayah_number'] as int).toList(growable: false);
  }

  @override
  Future<void> toggleBookmark(int surahNumber, int ayahNumber) async {
    final exists = await dao.hasBookmark(surahNumber, ayahNumber);
    if (exists) {
      await dao.deleteBookmark(surahNumber, ayahNumber);
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      await dao.insertBookmark(surahNumber, ayahNumber, now);
      await dao.saveReadingProgress(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        lastReadAt: now,
      );
    }
  }

  @override
  Future<List<AyahBookmark>> getLastAyahBookmarks({int limit = 50}) async {
    final rows = await dao.queryLastAyahBookmarks(limit);
    final progressRow = await dao.getReadingProgress();

    if (rows.isEmpty && progressRow == null) {
      return const <AyahBookmark>[];
    }

    // Gunakan getAllSurahs() agar tetap berfungsi penuh saat perangkat sedang offline
    final surahs = await getAllSurahs();
    final byNumber = <int, Surah>{for (final s in surahs) s.number: s};

    final bookmarks = rows
        .map((e) {
          final surahNumber = e['surah_number'] as int;
          final ayahNumber = e['ayah_number'] as int;
          final createdAt = e['created_at'] as int? ?? 0;
          final surah = byNumber[surahNumber];
          if (surah == null) {
            return null;
          }
          return AyahBookmark(
            surah: surah,
            ayahNumber: ayahNumber,
            createdAt: createdAt,
          );
        })
        .whereType<AyahBookmark>()
        .toList();

    // Jika tabel reading_progress memiliki posisi bacaan yang lebih baru (atau belum ada bookmark),
    // sertakan di urutan teratas untuk kartu "Terakhir Dibaca".
    if (progressRow != null && limit == 1) {
      final progSurahNum = progressRow['surah_number'] as int?;
      final progAyahNum = progressRow['ayah_number'] as int? ?? 1;
      final progTime = progressRow['last_read_at'] as int? ?? 0;
      final progSurah = progSurahNum != null ? byNumber[progSurahNum] : null;
      if (progSurah != null) {
        final latestBookmarkTime =
            bookmarks.isNotEmpty ? bookmarks.first.createdAt : -1;
        if (progTime >= latestBookmarkTime) {
          return [
            AyahBookmark(
              surah: progSurah,
              ayahNumber: progAyahNum,
              createdAt: progTime,
            ),
          ];
        }
      }
    }

    return bookmarks;
  }

  @override
  Future<List<int>> getBookmarkedSurahNumbers() async {
    final rows = await dao.queryBookmarkedSurahs();
    return rows.map((e) => e['surah_number'] as int).toList(growable: false);
  }

  @override
  Future<List<SurahBookmark>> getBookmarkedSurahsWithTime() async {
    final rows = await dao.queryBookmarkedSurahs();
    if (rows.isEmpty) return [];

    // Gunakan getAllSurahs() agar tetap bekerja saat offline
    final surahs = await getAllSurahs();
    final byNumber = <int, Surah>{for (final s in surahs) s.number: s};

    final result = <SurahBookmark>[];
    for (final row in rows) {
      final surahNumber = row['surah_number'] as int;
      final createdAt = row['created_at'] as int? ?? 0;
      final surah = byNumber[surahNumber];
      if (surah != null) {
        result.add(SurahBookmark(surah: surah, createdAt: createdAt));
      }
    }
    return result;
  }

  @override
  Future<List<AudioEdition>> getAyahAudioEditions() async {
    final cached = _cachedAyahEditions;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final editions = await remote.fetchAudioEditions();
    _cachedAyahEditions = editions;
    return editions;
  }

  @override
  Future<List<AudioEdition>> getSurahAudioEditions() async {
    final cached = _cachedSurahEditions;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final ids = await remote.fetchSurahAudioEditionIds();
    final ayahEditions =
        _cachedAyahEditions ?? await remote.fetchAudioEditions();
    final Map<String, AudioEdition> byId = <String, AudioEdition>{
      for (final e in ayahEditions) e.id: e,
    };
    final List<AudioEdition> result = <AudioEdition>[];
    for (final id in ids) {
      final fromAyah = byId[id];
      if (fromAyah != null) {
        result.add(fromAyah);
      } else {
        result.add(AudioEdition(id: id, name: id));
      }
    }
    _cachedSurahEditions = result;
    return result;
  }

  @override
  Future<bool> isSurahBookmarked(int surahNumber) async {
    return dao.hasSurahBookmark(surahNumber);
  }

  @override
  Future<void> toggleSurahBookmark(int surahNumber) async {
    final exists = await dao.hasSurahBookmark(surahNumber);
    if (exists) {
      await dao.deleteSurahBookmark(surahNumber);
      await dao.deleteAllAyahBookmarksForSurah(surahNumber);
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      await dao.insertSurahBookmark(surahNumber, now);

      final ayahs = await getAyahsBySurah(surahNumber);
      await dao.insertBookmarksBatch(
        surahNumber,
        ayahs.map((a) => a.number).toList(growable: false),
        now,
      );
    }
  }

  @override
  Future<void> downloadTranslation(String languageCode) async {
    // Implementasi di tahap importer/offline bundling.
    // Di sini cukup sebagai placeholder agar interface terpenuhi.
  }

  @override
  Future<List<String>> getAvailableLanguages() async {
    final cached = _cachedAvailableLanguages;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    final langs = await dao.getAvailableLanguages();
    _cachedAvailableLanguages = langs;
    return langs;
  }

  Surah _mapSurahRow(Map<String, Object?> row) {
    return Surah(
      number: row['number'] as int,
      nameArabic: row['name_arabic'] as String,
      nameTransliteration: row['name_transliteration'] as String,
      nameTranslation: _stripHtml(row['name_translation'] as String),
      numberOfAyahs: row['number_of_ayahs'] as int,
      revelationType: row['revelation_type'] as String,
    );
  }

  // ignore: unused_element
  Ayah _mapAyah(
    Map<String, Object?> row, {
    String? translation,
    TajweedData? tajweedData,
  }) {
    return Ayah(
      number: row['number'] as int,
      surahNumber: row['surah_number'] as int,
      textArabic: row['text_arabic'] as String,
      textUthmani: row['text_uthmani'] as String,
      juzNumber: row['juz_number'] as int,
      pageNumber: row['page_number'] as int,
      tajweedData: tajweedData,
      translation: translation,
    );
  }

  String _stripHtml(String text) {
    if (text.isEmpty) return text;
    if (!text.contains('<')) return text;
    final regex = RegExp(r'<[^>]*>', multiLine: true, caseSensitive: false);
    return text.replaceAll(regex, '');
  }
}
