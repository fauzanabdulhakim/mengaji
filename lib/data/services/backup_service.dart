// Service untuk mengelola backup dan restore data aplikasi
// Mengekspor data dari SQLite dan SharedPreferences ke format JSON

import 'dart:convert';

import 'package:logger/logger.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datasources/local/app_database.dart';
import 'google_drive_service.dart';

/// Hasil operasi backup/restore
class BackupResult {
  final bool success;
  final String message;
  final BackupMetadata? metadata;

  BackupResult({required this.success, required this.message, this.metadata});
}

/// Service untuk mengelola backup dan restore data aplikasi
class BackupService {
  static final BackupService _instance = BackupService._internal();
  factory BackupService() => _instance;
  BackupService._internal();

  final Logger _logger = Logger();
  final GoogleDriveService _driveService = GoogleDriveService();

  // Versi format backup (untuk kompatibilitas di masa depan)
  static const int _backupFormatVersion = 1;

  // Daftar tabel yang akan di-backup
  static const List<String> _tablesToBackup = [
    'bookmarks',
    'reading_progress',
    'reading_stats',
    'prayer_times_cache',
    'audio_downloads',
  ];

  // Prefix untuk SharedPreferences keys yang akan di-backup
  static const List<String> _prefKeysToBackup = [
    'prayer_calc_method',
    'prayer_madhab',
    'prayer_location_mode',
    'saved_prayer_latitude',
    'saved_prayer_longitude',
    'saved_prayer_city',
    'adhan_enabled_',
    'adhan_sound_',
    'adhan_vibrate_',
    'settings_', // Include all settings (theme, profile, etc.)
    'theme_mode',
    'font_size',
    'arabic_font_size',
    'translation_enabled',
    'tajweed_enabled',
    'last_read_surah',
    'last_read_ayah',
    'onboarding_completed',
    'tour_guide_completed_',
    'tasbih_count_',
    'tasbih_total_',
  ];

  /// Membuat backup lengkap dan upload ke Google Drive
  Future<BackupResult> createAndUploadBackup({String? description}) async {
    try {
      _logger.i('Memulai proses backup...');

      // 1. Ekspor data dari SQLite
      final sqliteData = await _exportSqliteData();
      _logger.i('Data SQLite berhasil diekspor');

      // 2. Ekspor data dari SharedPreferences
      final prefsData = await _exportSharedPreferences();
      _logger.i('Data SharedPreferences berhasil diekspor');

      // 3. Gabungkan semua data
      final packageInfo = await PackageInfo.fromPlatform();
      final backupData = {
        'version': _backupFormatVersion,
        'createdAt': DateTime.now().toIso8601String(),
        'appVersion': packageInfo.version,
        'sqlite': sqliteData,
        'preferences': prefsData,
      };

      // 4. Upload ke Google Drive
      final metadata = await _driveService.createBackup(
        backupData,
        description: description,
      );

      if (metadata == null) {
        return BackupResult(
          success: false,
          message: 'Gagal mengupload backup ke Google Drive',
        );
      }

      // 5. Bersihkan backup lama (maksimal 5)
      await _driveService.pruneOldBackups(maxBackups: 5);

      _logger.i('Backup berhasil: ${metadata.name}');

      return BackupResult(
        success: true,
        message: 'Backup berhasil dibuat',
        metadata: metadata,
      );
    } catch (e, stackTrace) {
      _logger.e('Error saat backup', error: e, stackTrace: stackTrace);
      return BackupResult(success: false, message: 'Error: ${e.toString()}');
    }
  }

  /// Restore data dari backup Google Drive
  Future<BackupResult> restoreFromBackup(String backupId) async {
    try {
      _logger.i('Memulai proses restore dari backup: $backupId');

      // 1. Download backup dari Google Drive
      final backupData = await _driveService.downloadBackup(backupId);

      if (backupData == null) {
        return BackupResult(
          success: false,
          message: 'Gagal mendownload backup',
        );
      }

      // 2. Validasi versi backup
      final version = backupData['version'] as int?;
      if (version == null || version > _backupFormatVersion) {
        return BackupResult(
          success: false,
          message: 'Format backup tidak kompatibel',
        );
      }

      // 3. Restore data SQLite
      final sqliteData = backupData['sqlite'] as Map<String, dynamic>?;
      if (sqliteData != null) {
        await _importSqliteData(sqliteData);
        _logger.i('Data SQLite berhasil direstore');
      }

      // 4. Restore data SharedPreferences
      final prefsData = backupData['preferences'] as Map<String, dynamic>?;
      if (prefsData != null) {
        await _importSharedPreferences(prefsData);
        _logger.i('Data SharedPreferences berhasil direstore');
      }

      _logger.i('Restore berhasil!');

      return BackupResult(success: true, message: 'Data berhasil direstore');
    } catch (e, stackTrace) {
      _logger.e('Error saat restore', error: e, stackTrace: stackTrace);
      return BackupResult(success: false, message: 'Error: ${e.toString()}');
    }
  }

  /// Mendapatkan daftar backup yang tersedia
  Future<List<BackupMetadata>> getBackupList() async {
    return await _driveService.getBackupList();
  }

  /// Menghapus backup
  Future<bool> deleteBackup(String backupId) async {
    return await _driveService.deleteBackup(backupId);
  }

  /// Ekspor data dari SQLite ke Map
  Future<Map<String, dynamic>> _exportSqliteData() async {
    final db = await AppDatabase.instance();
    final data = <String, dynamic>{};

    for (final table in _tablesToBackup) {
      try {
        final rows = await db.query(table);
        data[table] = rows;
        _logger.d('Exported $table: ${rows.length} rows');
      } catch (e) {
        _logger.w('Gagal ekspor tabel $table: $e');
        data[table] = <Map<String, dynamic>>[];
      }
    }

    return data;
  }

  /// Import data ke SQLite dari Map
  Future<void> _importSqliteData(Map<String, dynamic> data) async {
    final db = await AppDatabase.instance();

    for (final table in _tablesToBackup) {
      try {
        final rows = data[table] as List<dynamic>?;
        if (rows == null || rows.isEmpty) continue;

        // Hapus data lama
        await db.delete(table);

        // Insert data baru dalam batch
        final batch = db.batch();
        for (final row in rows) {
          final rowMap = row as Map<String, dynamic>;
          batch.insert(table, Map<String, dynamic>.from(rowMap));
        }
        await batch.commit(noResult: true);

        _logger.d('Imported $table: ${rows.length} rows');
      } catch (e) {
        _logger.w('Gagal import tabel $table: $e');
      }
    }
  }

  /// Ekspor data dari SharedPreferences ke Map
  Future<Map<String, dynamic>> _exportSharedPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};

    final keys = prefs.getKeys();

    for (final key in keys) {
      // Cek apakah key termasuk yang harus di-backup
      final shouldBackup = _prefKeysToBackup.any(
        (prefix) => key.startsWith(prefix) || key == prefix,
      );

      if (shouldBackup) {
        final value = prefs.get(key);
        if (value != null) {
          // Simpan dengan tipe data
          data[key] = {'type': _getValueType(value), 'value': value};
        }
      }
    }

    _logger.d('Exported SharedPreferences keys: ${data.keys.toList()}');
    return data;
  }

  /// Import data ke SharedPreferences dari Map
  Future<void> _importSharedPreferences(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();

    for (final entry in data.entries) {
      try {
        final key = entry.key;
        final valueData = entry.value as Map<String, dynamic>;
        final type = valueData['type'] as String;
        final value = valueData['value'];

        // Set value berdasarkan tipe
        switch (type) {
          case 'String':
            await prefs.setString(key, value as String);
            break;
          case 'int':
            await prefs.setInt(key, value as int);
            break;
          case 'double':
            await prefs.setDouble(key, value as double);
            break;
          case 'bool':
            await prefs.setBool(key, value as bool);
            break;
          case 'List<String>':
            await prefs.setStringList(key, (value as List).cast<String>());
            break;
        }
      } catch (e) {
        _logger.w('Gagal import pref ${entry.key}: $e');
      }
    }

    _logger.d('Imported SharedPreferences keys: ${data.keys.toList()}');
  }

  /// Mendapatkan tipe value untuk serialisasi
  String _getValueType(Object value) {
    if (value is String) return 'String';
    if (value is int) return 'int';
    if (value is double) return 'double';
    if (value is bool) return 'bool';
    if (value is List<String>) return 'List<String>';
    return 'unknown';
  }

  /// Membuat backup lokal (tanpa upload)
  Future<Map<String, dynamic>> createLocalBackup() async {
    final sqliteData = await _exportSqliteData();
    final prefsData = await _exportSharedPreferences();

    return {
      'version': _backupFormatVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'appVersion': '1.0.0',
      'sqlite': sqliteData,
      'preferences': prefsData,
    };
  }

  /// Restore dari backup lokal
  Future<BackupResult> restoreFromLocalBackup(
    Map<String, dynamic> backupData,
  ) async {
    try {
      // Validasi versi
      final version = backupData['version'] as int?;
      if (version == null || version > _backupFormatVersion) {
        return BackupResult(
          success: false,
          message: 'Format backup tidak kompatibel',
        );
      }

      // Restore SQLite
      final sqliteData = backupData['sqlite'] as Map<String, dynamic>?;
      if (sqliteData != null) {
        await _importSqliteData(sqliteData);
      }

      // Restore SharedPreferences
      final prefsData = backupData['preferences'] as Map<String, dynamic>?;
      if (prefsData != null) {
        await _importSharedPreferences(prefsData);
      }

      return BackupResult(success: true, message: 'Data berhasil direstore');
    } catch (e, stackTrace) {
      _logger.e('Error restore lokal', error: e, stackTrace: stackTrace);
      return BackupResult(success: false, message: 'Error: ${e.toString()}');
    }
  }

  /// Mendapatkan estimasi ukuran backup
  Future<int> getEstimatedBackupSize() async {
    final backup = await createLocalBackup();
    final json = jsonEncode(backup);
    return json.length; // Approximate size in bytes
  }
}
