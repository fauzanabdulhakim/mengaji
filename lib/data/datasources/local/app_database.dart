import 'dart:io';

import 'package:mengaji/core/utils/app_logger.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static const _dbName = 'mengaji.db';
  static const _dbVersion = 4;
  static Database? _instance;
  static Future<Database>? _opening;

  static Future<Database> instance() async {
    if (_instance != null) return _instance!;
    if (_opening != null) return _opening!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);
    _opening = () async {
      try {
        final db = await openDatabase(
          path,
          version: _dbVersion,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        );
        _instance = db;
        return db;
      } on DatabaseException catch (e, st) {
        AppLogger.error('AppDatabase: Gagal membuka database: $e', e, st);
        // Buat salinan cadangan darurat dari database yang bermasalah agar data pengguna tidak musnah
        try {
          final file = File(path);
          if (await file.exists()) {
            final backupPath = '$path.corrupt.${DateTime.now().millisecondsSinceEpoch}.bak';
            await file.copy(backupPath);
            AppLogger.warning('AppDatabase: Salinan cadangan darurat dibuat di $backupPath');
          }
        } catch (backupError) {
          AppLogger.error('AppDatabase: Gagal membuat cadangan darurat file database', backupError);
        }

        try {
          await deleteDatabase(path);
          final db = await openDatabase(
            path,
            version: _dbVersion,
            onCreate: _onCreate,
          );
          _instance = db;
          return db;
        } catch (fatalError, fatalSt) {
          AppLogger.error('AppDatabase: Gagal membuat ulang database baru', fatalError, fatalSt);
          rethrow;
        }
      } finally {
        _opening = null;
      }
    }();
    return _opening!;
  }

  static Future<void> _onCreate(Database db, int version) async {
    // Schema v1 sesuai design.md
    await db.execute('''
          CREATE TABLE IF NOT EXISTS surahs (
            number INTEGER PRIMARY KEY,
            name_arabic TEXT NOT NULL,
            name_transliteration TEXT NOT NULL,
            name_translation TEXT NOT NULL,
            number_of_ayahs INTEGER NOT NULL,
            revelation_type TEXT NOT NULL
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS ayahs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            number INTEGER NOT NULL,
            surah_number INTEGER NOT NULL,
            text_arabic TEXT NOT NULL,
            text_uthmani TEXT NOT NULL,
            juz_number INTEGER NOT NULL,
            page_number INTEGER NOT NULL,
            FOREIGN KEY (surah_number) REFERENCES surahs(number)
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS translations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ayah_id INTEGER NOT NULL,
            language_code TEXT NOT NULL,
            text TEXT NOT NULL,
            FOREIGN KEY (ayah_id) REFERENCES ayahs(id),
            UNIQUE(ayah_id, language_code)
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS tajweed_marks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ayah_id INTEGER NOT NULL,
            start_index INTEGER NOT NULL,
            end_index INTEGER NOT NULL,
            type TEXT NOT NULL,
            explanation TEXT,
            FOREIGN KEY (ayah_id) REFERENCES ayahs(id)
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS bookmarks (
            id TEXT PRIMARY KEY,
            surah_number INTEGER NOT NULL,
            ayah_number INTEGER NOT NULL,
            note TEXT,
            created_at INTEGER NOT NULL
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS reading_progress (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            surah_number INTEGER NOT NULL,
            ayah_number INTEGER NOT NULL,
            juz_number INTEGER NOT NULL,
            last_read_at INTEGER NOT NULL
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS reading_stats (
            date TEXT PRIMARY KEY,
            ayahs_read INTEGER NOT NULL,
            streak INTEGER NOT NULL
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS prayer_times_cache (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            fajr INTEGER NOT NULL,
            sunrise INTEGER NOT NULL,
            dhuhr INTEGER NOT NULL,
            asr INTEGER NOT NULL,
            maghrib INTEGER NOT NULL,
            isha INTEGER NOT NULL,
            UNIQUE(date, latitude, longitude)
          );
        ''');

    await db.execute('''
          CREATE TABLE IF NOT EXISTS audio_downloads (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            surah_number INTEGER NOT NULL,
            qari_id TEXT NOT NULL,
            local_path TEXT NOT NULL,
            downloaded_at INTEGER NOT NULL,
            UNIQUE(surah_number, qari_id)
          );
        ''');

    // Indexes untuk performa
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ayah_surah ON ayahs(surah_number)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ayah_juz ON ayahs(juz_number)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ayah_page ON ayahs(page_number)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_translation_ayah ON translations(ayah_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bookmarks_lookup ON bookmarks(surah_number, ayah_number)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tajweed_ayah ON tajweed_marks(ayah_id)',
    );
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 3) {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_ayah_juz ON ayahs(juz_number)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_ayah_page ON ayahs(page_number)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_bookmarks_lookup ON bookmarks(surah_number, ayah_number)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_tajweed_ayah ON tajweed_marks(ayah_id)',
      );
    }
    if (oldVersion < 4) {
      // Bersihkan cache ayahs yang sebelumnya tersimpan tanpa terjemahan dan tajwid (BUG-01)
      await db.execute('''
        DELETE FROM ayahs
        WHERE id NOT IN (SELECT DISTINCT ayah_id FROM translations)
      ''');
    }
  }
}
