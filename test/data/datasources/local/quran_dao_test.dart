import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/data/datasources/local/quran_dao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('QuranDao Unit Tests', () {
    late Database db;
    late QuranDao dao;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);

      // Siapkan skema SQLite sesuai QuranDao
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
        CREATE TABLE translations (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          ayah_id INTEGER NOT NULL,
          language_code TEXT NOT NULL,
          text TEXT NOT NULL
        );
      ''');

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
    });

    tearDown(() async {
      await db.close();
    });

    test('querySurahs dan getSurah harus mengembalikan data surah yang sesuai', () async {
      await db.insert('surahs', {
        'number': 1,
        'name_arabic': 'الفاتحة',
        'name_transliteration': 'Al-Fatihah',
        'name_translation': 'Pembukaan',
        'number_of_ayahs': 7,
        'revelation_type': 'meccan',
      });
      await db.insert('surahs', {
        'number': 2,
        'name_arabic': 'البقرة',
        'name_transliteration': 'Al-Baqarah',
        'name_translation': 'Sapi Betina',
        'number_of_ayahs': 286,
        'revelation_type': 'medinan',
      });

      final allSurahs = await dao.querySurahs();
      expect(allSurahs.length, equals(2));
      expect(allSurahs.first['name_transliteration'], equals('Al-Fatihah'));

      final surah1 = await dao.getSurah(1);
      expect(surah1, isNotNull);
      expect(surah1!['name_transliteration'], equals('Al-Fatihah'));

      final surahUnknown = await dao.getSurah(999);
      expect(surahUnknown, isNull);
    });

    test('CRUD bookmark ayat dan query bookmark surah', () async {
      final now = DateTime.now().millisecondsSinceEpoch;

      // Bookmark ayat
      await dao.insertBookmark(1, 1, now);
      await dao.insertBookmark(1, 2, now + 100);

      expect(await dao.hasBookmark(1, 1), isTrue);
      expect(await dao.hasBookmark(1, 3), isFalse);

      final bookmarksSurah1 = await dao.queryBookmarksBySurah(1);
      expect(bookmarksSurah1.length, equals(2));
      expect(bookmarksSurah1.first['ayah_number'], equals(1));

      final countAyahs = await dao.countAyahBookmarks();
      expect(countAyahs, equals(2));

      final allTimestamps = await dao.queryAllBookmarkCreatedAt();
      expect(allTimestamps.length, equals(2));

      final lastBookmarks = await dao.queryLastAyahBookmarks(1);
      expect(lastBookmarks.length, equals(1));
      expect(lastBookmarks.first['ayah_number'], equals(2)); // Ditambahkan paling akhir

      // Hapus bookmark ayat tertentu
      await dao.deleteBookmark(1, 1);
      expect(await dao.hasBookmark(1, 1), isFalse);
      expect(await dao.countAyahBookmarks(), equals(1));

      // Hapus seluruh bookmark ayat untuk surah
      await dao.deleteAllAyahBookmarksForSurah(1);
      expect(await dao.countAyahBookmarks(), equals(0));
    });

    test('CRUD bookmark Surah level (ayah_number = 0)', () async {
      final now = DateTime.now().millisecondsSinceEpoch;

      await dao.insertSurahBookmark(1, now);
      await dao.insertSurahBookmark(2, now + 100);

      expect(await dao.hasSurahBookmark(1), isTrue);
      expect(await dao.hasSurahBookmark(3), isFalse);

      final bookmarkedSurahs = await dao.queryBookmarkedSurahs();
      expect(bookmarkedSurahs.length, equals(2));

      await dao.deleteSurahBookmark(1);
      expect(await dao.hasSurahBookmark(1), isFalse);
      expect(await dao.hasSurahBookmark(2), isTrue);
    });

    test('queryAyahsBySurah dan getAyah serta tajweed marks dan translations', () async {
      final ayahId = await db.insert('ayahs', {
        'number': 1,
        'surah_number': 1,
        'text_arabic': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        'text_uthmani': 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
        'juz_number': 1,
        'page_number': 1,
      });

      await db.insert('translations', {
        'ayah_id': ayahId,
        'language_code': 'id',
        'text': 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
      });

      await db.insert('tajweed_marks', {
        'ayah_id': ayahId,
        'start_index': 0,
        'end_index': 4,
        'type': 'idgham',
        'explanation': 'Hukum Idgham',
      });

      final ayahs = await dao.queryAyahsBySurah(1);
      expect(ayahs.length, equals(1));
      expect(ayahs.first['number'], equals(1));

      final ayah = await dao.getAyah(1, 1);
      expect(ayah, isNotNull);
      expect(ayah!['juz_number'], equals(1));

      final translations = await dao.queryTranslationsForSurah(1, 'id');
      expect(translations.length, equals(1));
      expect(translations.first['text'], contains('Dengan nama Allah'));

      final tajweedMarks = await dao.queryTajweedMarksForSurah(1);
      expect(tajweedMarks.length, equals(1));
      expect(tajweedMarks.first['type'], equals('idgham'));

      final languages = await dao.getAvailableLanguages();
      expect(languages, contains('id'));
    });

    test('saveSurahAyahsComplete, insertBookmarksBatch, dan saveReadingProgress bekerja secara atomik', () async {
      await dao.saveSurahAyahsComplete(
        surahNumber: 1,
        ayahs: [
          {
            'id': 1001,
            'number': 1,
            'surah_number': 1,
            'text_arabic': 'بِسْمِ اللَّهِ',
            'text_uthmani': 'بِسْمِ ٱللَّهِ',
            'juz_number': 1,
            'page_number': 1,
          },
        ],
        translations: [
          {
            'ayah_id': 1001,
            'language_code': 'id',
            'text': 'Dengan nama Allah',
          },
        ],
        tajweedMarks: [
          {
            'ayah_id': 1001,
            'start_index': 0,
            'end_index': 4,
            'type': 'ghunnah',
            'explanation': 'Ghunnah',
          },
        ],
      );

      final ayahs = await dao.queryAyahsBySurah(1);
      final translations = await dao.queryTranslationsForSurah(1, 'id');
      final tajweeds = await dao.queryTajweedMarksForSurah(1);

      expect(ayahs.length, equals(1));
      expect(translations.length, equals(1));
      expect(translations.first['text'], equals('Dengan nama Allah'));
      expect(tajweeds.length, equals(1));
      expect(tajweeds.first['type'], equals('ghunnah'));

      await dao.insertBookmarksBatch(1, [1, 2, 3], 123456);
      expect(await dao.countAyahBookmarks(), equals(3));

      await dao.saveReadingProgress(
        surahNumber: 2,
        ayahNumber: 255,
        lastReadAt: 999999,
      );
      final progress = await dao.getReadingProgress();
      expect(progress, isNotNull);
      expect(progress!['surah_number'], equals(2));
      expect(progress['ayah_number'], equals(255));
    });
  });
}
