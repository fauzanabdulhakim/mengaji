import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/data/datasources/local/quran_dao.dart';
import 'package:mengaji/data/datasources/remote/quran_remote_datasource.dart';
import 'package:mengaji/data/repositories/quran_repository_impl.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Fake remote data source untuk pengujian repository
class FakeQuranRemoteDataSource extends QuranRemoteDataSource {
  int fetchSurahsCount = 0;
  int fetchAyahsCount = 0;

  final List<Surah> sampleSurahs = [
    const Surah(
      number: 1,
      nameArabic: 'الفاتحة',
      nameTransliteration: 'Al-Fatihah',
      nameTranslation: 'Pembukaan',
      numberOfAyahs: 7,
      revelationType: 'meccan',
    ),
    const Surah(
      number: 2,
      nameArabic: 'البقرة',
      nameTransliteration: 'Al-Baqarah',
      nameTranslation: 'Sapi Betina',
      numberOfAyahs: 286,
      revelationType: 'medinan',
    ),
  ];

  @override
  Future<List<Surah>> fetchSurahs() async {
    fetchSurahsCount++;
    return sampleSurahs;
  }

  @override
  Future<Surah> fetchSurah(int number) async {
    return sampleSurahs.firstWhere((s) => s.number == number);
  }

  @override
  Future<List<Ayah>> fetchAyahsBySurah(int surahNumber) async {
    fetchAyahsCount++;
    return [
      const Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'بِسْمِ اللَّهِ',
        textUthmani: 'بِسْمِ ٱللَّهِ',
        juzNumber: 1,
        pageNumber: 1,
        translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
        tajweedData: TajweedData(
          marks: [
            TajweedMark(
              startIndex: 0,
              endIndex: 4,
              type: TajweedType.ghunnah,
              explanation: 'Ghunnah',
            ),
          ],
        ),
      ).copyWithSurah(surahNumber),
      const Ayah(
        number: 2,
        surahNumber: 1,
        textArabic: 'الْحَمْدُ لِلَّهِ',
        textUthmani: 'ٱلْحَمْدُ لِلَّهِ',
        juzNumber: 1,
        pageNumber: 1,
        translation: 'Segala puji bagi Allah, Tuhan seluruh alam.',
      ).copyWithSurah(surahNumber),
    ];
  }

  @override
  Future<Ayah> fetchAyah(int surahNumber, int ayahNumber) async {
    return Ayah(
      number: ayahNumber,
      surahNumber: surahNumber,
      textArabic: 'بِسْمِ اللَّهِ',
      textUthmani: 'بِسْمِ ٱللَّهِ',
      juzNumber: 1,
      pageNumber: 1,
    );
  }

  @override
  Future<List<AudioEdition>> fetchAudioEditions() async {
    return [
      const AudioEdition(id: 'ar.alafasy', name: 'Mishary Rashid Alafasy'),
    ];
  }

  @override
  Future<List<String>> fetchSurahAudioEditionIds() async {
    return ['ar.alafasy'];
  }
}

extension on Ayah {
  Ayah copyWithSurah(int newSurahNumber) {
    return Ayah(
      number: number,
      surahNumber: newSurahNumber,
      textArabic: textArabic,
      textUthmani: textUthmani,
      juzNumber: juzNumber,
      pageNumber: pageNumber,
      translation: translation,
      tajweedData: tajweedData,
    );
  }
}

void main() {
  group('QuranRepositoryImpl Unit Tests', () {
    late Database db;
    late QuranDao dao;
    late FakeQuranRemoteDataSource fakeRemote;
    late QuranRepositoryImpl repo;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE bookmarks (
          id TEXT PRIMARY KEY,
          surah_number INTEGER NOT NULL,
          ayah_number INTEGER NOT NULL,
          note TEXT,
          created_at INTEGER NOT NULL
        );
      ''');
      await db.execute('''
        CREATE TABLE translations (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          ayah_id INTEGER NOT NULL,
          language_code TEXT NOT NULL,
          text TEXT NOT NULL
        );
      ''');
      await db.execute('''
        CREATE TABLE surahs (
          number INTEGER PRIMARY KEY,
          name_arabic TEXT NOT NULL,
          name_transliteration TEXT NOT NULL,
          name_translation TEXT NOT NULL,
          number_of_ayahs INTEGER NOT NULL,
          revelation_type TEXT NOT NULL
        );
      ''');
      await db.execute('''
        CREATE TABLE ayahs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          number INTEGER NOT NULL,
          surah_number INTEGER NOT NULL,
          text_arabic TEXT NOT NULL,
          text_uthmani TEXT NOT NULL,
          juz_number INTEGER NOT NULL,
          page_number INTEGER NOT NULL
        );
      ''');
      await db.execute('''
        CREATE TABLE tajweed_marks (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          ayah_id INTEGER NOT NULL,
          start_index INTEGER NOT NULL,
          end_index INTEGER NOT NULL,
          type TEXT NOT NULL,
          explanation TEXT
        );
      ''');
      await db.execute('''
        CREATE TABLE reading_progress (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          surah_number INTEGER NOT NULL,
          ayah_number INTEGER NOT NULL,
          juz_number INTEGER NOT NULL,
          last_read_at INTEGER NOT NULL
        );
      ''');

      dao = QuranDao(db);
      fakeRemote = FakeQuranRemoteDataSource();
      repo = QuranRepositoryImpl(dao, fakeRemote);
    });

    tearDown(() async {
      await db.close();
    });

    test('getAllSurahs harus mengembalikan daftar surah dan memanfaatkan memory cache', () async {
      final surahs1 = await repo.getAllSurahs();
      expect(surahs1.length, equals(2));
      expect(fakeRemote.fetchSurahsCount, equals(1));

      // Panggilan kedua harus dari memory cache tanpa memanggil remote lagi
      final surahs2 = await repo.getAllSurahs();
      expect(surahs2.length, equals(2));
      expect(fakeRemote.fetchSurahsCount, equals(1));
    });

    test('getAllSurahs harus mengambil dari SQLite lokal jika data sudah tersedia tanpa memanggil remote', () async {
      await dao.insertSurahsBatch([
        {
          'number': 1,
          'name_arabic': 'الفاتحة',
          'name_transliteration': 'Al-Fatihah',
          'name_translation': 'Pembukaan',
          'number_of_ayahs': 7,
          'revelation_type': 'meccan',
        },
      ]);

      final freshRepo = QuranRepositoryImpl(dao, fakeRemote);
      final localSurahs = await freshRepo.getAllSurahs();
      expect(localSurahs.length, equals(1));
      expect(localSurahs.first.nameTransliteration, equals('Al-Fatihah'));
      expect(fakeRemote.fetchSurahsCount, equals(0)); // Remote tidak pernah dipanggil!
    });

    test('getSurahByNumber harus dapat mencari dari cache jika sudah dimuat', () async {
      await repo.getAllSurahs();
      final surah2 = await repo.getSurahByNumber(2);
      expect(surah2.nameTransliteration, equals('Al-Baqarah'));
      expect(fakeRemote.fetchSurahsCount, equals(1));
    });

    test('getAyahsBySurah harus memanfaatkan cache per surah', () async {
      final ayahs1 = await repo.getAyahsBySurah(1);
      expect(ayahs1.length, equals(2));
      expect(fakeRemote.fetchAyahsCount, equals(1));

      final ayahs2 = await repo.getAyahsBySurah(1);
      expect(ayahs2.length, equals(2));
      expect(fakeRemote.fetchAyahsCount, equals(1));
    });

    test('getAyahsBySurah harus menyimpan ayat, terjemahan, dan tajwid ke SQLite dan memulihkannya setelah restart aplikasi (BUG-01)', () async {
      final ayahs = await repo.getAyahsBySurah(1);
      expect(ayahs.length, equals(2));
      expect(ayahs.first.translation, isNotNull);
      expect(ayahs.first.tajweedData, isNotNull);

      // Verifikasi data masuk ke SQLite (ayahs, translations, tajweed_marks)
      final sqliteAyahs = await dao.queryAyahsBySurah(1);
      final sqliteTranslations = await dao.queryTranslationsForSurah(1, 'id');
      final sqliteTajweed = await dao.queryTajweedMarksForSurah(1);
      expect(sqliteAyahs.length, equals(2));
      expect(sqliteTranslations.length, equals(2));
      expect(sqliteTajweed.length, equals(1));

      // Simulasikan restart aplikasi dengan membuat instance QuranRepositoryImpl baru (RAM cache kosong)
      final restartedRepo = QuranRepositoryImpl(dao, fakeRemote);
      final countBefore = fakeRemote.fetchAyahsCount;
      final restoredAyahs = await restartedRepo.getAyahsBySurah(1);

      expect(fakeRemote.fetchAyahsCount, equals(countBefore)); // Tidak memanggil remote!
      expect(restoredAyahs.length, equals(2));
      expect(
        restoredAyahs.first.translation,
        equals('Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.'),
      );
      expect(restoredAyahs.first.tajweedData, isNotNull);
      expect(
        restoredAyahs.first.tajweedData!.marks.first.type,
        equals(TajweedType.ghunnah),
      );
    });

    test('getAyahByNumber harus memanfaatkan cache SQLite/RAM melalui getAyahsBySurah tanpa mengunduh ulang (PERF-01)', () async {
      await repo.getAyahsBySurah(1);
      final countAfterFirstLoad = fakeRemote.fetchAyahsCount;

      final restartedRepo = QuranRepositoryImpl(dao, fakeRemote);
      final ayah2 = await restartedRepo.getAyahByNumber(1, 2);

      expect(fakeRemote.fetchAyahsCount, equals(countAfterFirstLoad));
      expect(ayah2.number, equals(2));
      expect(ayah2.translation, contains('Segala puji bagi Allah'));
    });

    test('toggleBookmark harus menambah bookmark jika belum ada dan menghapus jika sudah ada', () async {
      // Toggle ON
      await repo.toggleBookmark(1, 1);
      var bookmarked = await repo.getBookmarkedAyahsBySurah(1);
      expect(bookmarked, contains(1));

      // Toggle OFF
      await repo.toggleBookmark(1, 1);
      bookmarked = await repo.getBookmarkedAyahsBySurah(1);
      expect(bookmarked, isEmpty);
    });

    test('toggleSurahBookmark harus menandai seluruh surah dan ayat-ayatnya, dan menghapusnya saat di-toggle ulang', () async {
      expect(await repo.isSurahBookmarked(1), isFalse);

      // Toggle Surah ON
      await repo.toggleSurahBookmark(1);
      expect(await repo.isSurahBookmarked(1), isTrue);

      final bookmarkedSurahs = await repo.getBookmarkedSurahNumbers();
      expect(bookmarkedSurahs, contains(1));

      final bookmarkedAyahs = await repo.getBookmarkedAyahsBySurah(1);
      expect(bookmarkedAyahs.length, equals(2)); // Mengikuti 2 ayat dari FakeRemote

      // Toggle Surah OFF
      await repo.toggleSurahBookmark(1);
      expect(await repo.isSurahBookmarked(1), isFalse);
      expect(await repo.getBookmarkedSurahNumbers(), isEmpty);
      expect(await repo.getBookmarkedAyahsBySurah(1), isEmpty);
    });

    test('getLastAyahBookmarks dan getBookmarkedSurahsWithTime menggunakan getAllSurahs offline-first tanpa memanggil remote berulang (BUG-02)', () async {
      await repo.getAllSurahs();
      expect(fakeRemote.fetchSurahsCount, equals(1));

      await repo.toggleBookmark(1, 1);
      // Simulasikan instance baru (offline) di mana surahs sudah ada di SQLite
      final offlineRepo = QuranRepositoryImpl(dao, fakeRemote);
      final lastBookmarks = await offlineRepo.getLastAyahBookmarks(limit: 10);
      expect(lastBookmarks.length, equals(1));
      expect(lastBookmarks.first.surah.nameTransliteration, equals('Al-Fatihah'));
      expect(lastBookmarks.first.ayahNumber, equals(1));
      expect(fakeRemote.fetchSurahsCount, equals(1)); // Tidak memanggil remote!

      await offlineRepo.toggleSurahBookmark(2);
      final surahBookmarks = await offlineRepo.getBookmarkedSurahsWithTime();
      expect(surahBookmarks.any((b) => b.surah.number == 2), isTrue);
      expect(fakeRemote.fetchSurahsCount, equals(1));
    });

    test('getAyahAudioEditions dan getSurahAudioEditions mengembalikan list qari', () async {
      final editions = await repo.getAyahAudioEditions();
      expect(editions.length, equals(1));
      expect(editions.first.id, equals('ar.alafasy'));

      final surahEditions = await repo.getSurahAudioEditions();
      expect(surahEditions.length, equals(1));
      expect(surahEditions.first.name, equals('Mishary Rashid Alafasy'));
    });
  });
}
