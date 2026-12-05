import 'package:sqflite/sqflite.dart';

class QuranDao {
  final Database db;
  QuranDao(this.db);

  Future<List<Map<String, Object?>>> querySurahs() async {
    return db.query('surahs', orderBy: 'number ASC');
  }

  Future<Map<String, Object?>?> getSurah(int number) async {
    final rows = await db.query(
      'surahs',
      where: 'number = ?',
      whereArgs: [number],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<List<Map<String, Object?>>> queryBookmarksBySurah(
    int surahNumber,
  ) async {
    return db.query(
      'bookmarks',
      columns: ['ayah_number'],
      where: 'surah_number = ? AND ayah_number > 0',
      whereArgs: [surahNumber],
      orderBy: 'ayah_number ASC',
    );
  }

  Future<List<Map<String, Object?>>> queryBookmarkedSurahs() async {
    return db.query(
      'bookmarks',
      columns: ['surah_number', 'created_at'],
      where: 'ayah_number = 0',
      orderBy: 'created_at DESC', // Urutkan berdasarkan waktu bookmark terbaru
    );
  }

  Future<int> countAyahBookmarks() async {
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM bookmarks WHERE ayah_number > 0',
    );
    if (rows.isEmpty) return 0;
    final value = rows.first['c'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  Future<List<int>> queryAllBookmarkCreatedAt() async {
    final rows = await db.query(
      'bookmarks',
      columns: ['created_at'],
      orderBy: 'created_at DESC',
    );
    return rows
        .map((e) => e['created_at'])
        .whereType<int>()
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> queryLastAyahBookmarks(int limit) async {
    return db.rawQuery(
      '''
      SELECT surah_number, ayah_number, created_at
      FROM bookmarks
      ORDER BY created_at DESC
      LIMIT ?
      ''',
      [limit],
    );
  }

  Future<bool> hasBookmark(int surahNumber, int ayahNumber) async {
    final rows = await db.query(
      'bookmarks',
      where: 'surah_number = ? AND ayah_number = ?',
      whereArgs: [surahNumber, ayahNumber],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<bool> hasSurahBookmark(int surahNumber) async {
    final rows = await db.query(
      'bookmarks',
      where: 'surah_number = ? AND ayah_number = 0',
      whereArgs: [surahNumber],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> insertBookmark(
    int surahNumber,
    int ayahNumber,
    int createdAt,
  ) async {
    await db.insert('bookmarks', {
      'id': '${surahNumber}_$ayahNumber',
      'surah_number': surahNumber,
      'ayah_number': ayahNumber,
      'note': null,
      'created_at': createdAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertSurahBookmark(int surahNumber, int createdAt) async {
    await db.insert('bookmarks', {
      'id':
          'surah_'
          '$surahNumber',
      'surah_number': surahNumber,
      'ayah_number': 0,
      'note': null,
      'created_at': createdAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteBookmark(int surahNumber, int ayahNumber) async {
    await db.delete(
      'bookmarks',
      where: 'surah_number = ? AND ayah_number = ?',
      whereArgs: [surahNumber, ayahNumber],
    );
  }

  Future<void> deleteSurahBookmark(int surahNumber) async {
    await db.delete(
      'bookmarks',
      where: 'surah_number = ? AND ayah_number = 0',
      whereArgs: [surahNumber],
    );
  }

  Future<void> deleteAllAyahBookmarksForSurah(int surahNumber) async {
    await db.delete(
      'bookmarks',
      where: 'surah_number = ? AND ayah_number > 0',
      whereArgs: [surahNumber],
    );
  }

  Future<List<Map<String, Object?>>> queryTajweedMarksForSurah(
    int surahNumber,
  ) async {
    return db.rawQuery(
      '''
      SELECT a.number AS ayah_number, tm.start_index, tm.end_index, tm.type, tm.explanation
      FROM tajweed_marks tm
      JOIN ayahs a ON tm.ayah_id = a.id
      WHERE a.surah_number = ?
      ORDER BY a.number ASC, tm.start_index ASC
    ''',
      [surahNumber],
    );
  }

  Future<List<Map<String, Object?>>> queryTranslationsForSurah(
    int surahNumber,
    String languageCode,
  ) async {
    return db.rawQuery(
      '''
      SELECT t.ayah_id, t.text
      FROM translations t
      JOIN ayahs a ON t.ayah_id = a.id
      WHERE a.surah_number = ? AND t.language_code = ?
      ORDER BY a.number ASC
    ''',
      [surahNumber, languageCode],
    );
  }

  Future<List<Map<String, Object?>>> queryAyahsBySurah(int surahNumber) async {
    return db.query(
      'ayahs',
      where: 'surah_number = ?',
      whereArgs: [surahNumber],
      orderBy: 'number ASC',
    );
  }

  Future<Map<String, Object?>?> getAyah(int surahNumber, int ayahNumber) async {
    final rows = await db.query(
      'ayahs',
      where: 'surah_number = ? AND number = ?',
      whereArgs: [surahNumber, ayahNumber],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<List<String>> getAvailableLanguages() async {
    final rows = await db.rawQuery(
      'SELECT DISTINCT language_code FROM translations ORDER BY language_code',
    );
    return rows.map((e) => e['language_code'] as String).toList();
  }

  Future<void> insertSurahsBatch(List<Map<String, Object?>> surahs) async {
    final batch = db.batch();
    for (final s in surahs) {
      batch.insert('surahs', s, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertAyahsBatch(List<Map<String, Object?>> ayahs) async {
    final batch = db.batch();
    for (final a in ayahs) {
      batch.insert('ayahs', a, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Menyimpan batch bookmark untuk seluruh ayat dalam satu surah secara atomik.
  Future<void> insertBookmarksBatch(
    int surahNumber,
    List<int> ayahNumbers,
    int createdAt,
  ) async {
    final batch = db.batch();
    for (final ayahNumber in ayahNumbers) {
      batch.insert('bookmarks', {
        'id': '${surahNumber}_$ayahNumber',
        'surah_number': surahNumber,
        'ayah_number': ayahNumber,
        'note': null,
        'created_at': createdAt,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Menyimpan daftar ayat beserta terjemahan dan penanda tajwidnya dalam satu transaksi SQLite.
  Future<void> saveSurahAyahsComplete({
    required int surahNumber,
    required List<Map<String, Object?>> ayahs,
    required List<Map<String, Object?>> translations,
    required List<Map<String, Object?>> tajweedMarks,
  }) async {
    await db.transaction((txn) async {
      // Bersihkan data lama untuk surah ini agar tidak terjadi duplikasi
      await txn.rawDelete(
        'DELETE FROM translations WHERE ayah_id IN (SELECT id FROM ayahs WHERE surah_number = ?)',
        [surahNumber],
      );
      await txn.rawDelete(
        'DELETE FROM tajweed_marks WHERE ayah_id IN (SELECT id FROM ayahs WHERE surah_number = ?)',
        [surahNumber],
      );
      await txn.delete(
        'ayahs',
        where: 'surah_number = ?',
        whereArgs: [surahNumber],
      );

      final batch = txn.batch();
      for (final a in ayahs) {
        batch.insert('ayahs', a, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final t in translations) {
        batch.insert(
          'translations',
          t,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final tm in tajweedMarks) {
        batch.insert(
          'tajweed_marks',
          tm,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Menyimpan posisi bacaan terakhir ke tabel `reading_progress` (id = 1).
  Future<void> saveReadingProgress({
    required int surahNumber,
    required int ayahNumber,
    int juzNumber = 1,
    required int lastReadAt,
  }) async {
    await db.insert('reading_progress', {
      'id': 1,
      'surah_number': surahNumber,
      'ayah_number': ayahNumber,
      'juz_number': juzNumber,
      'last_read_at': lastReadAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Mengambil posisi bacaan terakhir dari tabel `reading_progress`.
  Future<Map<String, Object?>?> getReadingProgress() async {
    try {
      final rows = await db.query(
        'reading_progress',
        where: 'id = 1',
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return rows.first;
    } catch (_) {
      return null;
    }
  }
}
