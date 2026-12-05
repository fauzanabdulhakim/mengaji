// Service untuk operasi backup & restore ke Google Drive
// Menggunakan appDataFolder untuk menyimpan data secara privat

import 'dart:convert';
import 'dart:io';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:logger/logger.dart';
import 'package:path_provider/path_provider.dart';

import 'google_auth_service.dart';

/// Metadata untuk file backup
class BackupMetadata {
  final String id;
  final String name;
  final DateTime createdAt;
  final int sizeBytes;
  final String? description;

  BackupMetadata({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.sizeBytes,
    this.description,
  });

  factory BackupMetadata.fromDriveFile(drive.File file) {
    // createdTime dari Google Drive API dalam format UTC,
    // perlu dikonversi ke waktu lokal agar sesuai dengan waktu device
    final utcTime = file.createdTime ?? DateTime.now();
    return BackupMetadata(
      id: file.id ?? '',
      name: file.name ?? 'Unknown',
      createdAt: utcTime.toLocal(),
      sizeBytes: int.tryParse(file.size ?? '0') ?? 0,
      description: file.description,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'sizeBytes': sizeBytes,
    'description': description,
  };
}

/// Service untuk mengelola backup ke Google Drive
class GoogleDriveService {
  static final GoogleDriveService _instance = GoogleDriveService._internal();
  factory GoogleDriveService() => _instance;
  GoogleDriveService._internal();

  final Logger _logger = Logger();
  final GoogleAuthService _authService = GoogleAuthService();

  // Nama file backup di Google Drive
  static const String _backupFilePrefix = 'mengaji_backup_';
  static const String _backupFileExtension = '.json';

  // MIME type untuk file backup
  static const String _mimeType = 'application/json';

  /// Mengecek apakah user sudah terautentikasi
  bool get isAuthenticated => _authService.isSignedIn;

  /// Mendapatkan Drive API
  drive.DriveApi? get _driveApi => _authService.driveApi;

  /// Membuat backup baru dan mengupload ke Google Drive
  /// [backupData] adalah Map yang berisi data backup
  /// [description] adalah deskripsi opsional untuk backup
  /// Mengembalikan BackupMetadata jika berhasil, null jika gagal
  Future<BackupMetadata?> createBackup(
    Map<String, dynamic> backupData, {
    String? description,
  }) async {
    try {
      final driveApi = _driveApi;
      if (driveApi == null) {
        _logger.e('User belum terautentikasi');
        return null;
      }

      _logger.i('Membuat backup baru...');

      // Generate nama file dengan timestamp
      final timestamp = DateTime.now();
      final fileName =
          '$_backupFilePrefix${timestamp.millisecondsSinceEpoch}$_backupFileExtension';

      // Konversi data ke JSON
      final jsonData = jsonEncode(backupData);
      final bytes = utf8.encode(jsonData);

      // Buat metadata file
      final driveFile = drive.File()
        ..name = fileName
        ..description =
            description ?? 'Backup Mengaji App - ${timestamp.toIso8601String()}'
        ..mimeType = _mimeType
        ..parents = ['appDataFolder']; // Simpan di appDataFolder

      // Upload file
      final media = drive.Media(Stream.value(bytes), bytes.length);

      final result = await driveApi.files.create(driveFile, uploadMedia: media);

      _logger.i('Backup berhasil dibuat: ${result.name}');

      return BackupMetadata(
        id: result.id ?? '',
        name: result.name ?? fileName,
        createdAt: timestamp,
        sizeBytes: bytes.length,
        description: description,
      );
    } catch (e, stackTrace) {
      _logger.e('Error membuat backup', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  /// Mendapatkan daftar backup yang tersedia
  /// [maxResults] adalah jumlah maksimal hasil yang dikembalikan
  Future<List<BackupMetadata>> getBackupList({int maxResults = 20}) async {
    try {
      final driveApi = _driveApi;
      if (driveApi == null) {
        _logger.e('User belum terautentikasi');
        return [];
      }

      _logger.i('Mengambil daftar backup...');

      // Query file di appDataFolder
      final result = await driveApi.files.list(
        spaces: 'appDataFolder',
        q: "name contains '$_backupFilePrefix'",
        orderBy: 'createdTime desc',
        pageSize: maxResults,
        $fields: 'files(id,name,createdTime,size,description)',
      );

      final files = result.files ?? [];
      _logger.i('Ditemukan ${files.length} backup');

      return files.map((f) => BackupMetadata.fromDriveFile(f)).toList();
    } catch (e, stackTrace) {
      _logger.e(
        'Error mengambil daftar backup',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  /// Mendownload dan mem-parse backup
  /// [backupId] adalah ID file backup di Google Drive
  /// Mengembalikan Map data backup jika berhasil, null jika gagal
  Future<Map<String, dynamic>?> downloadBackup(String backupId) async {
    try {
      final driveApi = _driveApi;
      if (driveApi == null) {
        _logger.e('User belum terautentikasi');
        return null;
      }

      _logger.i('Mendownload backup: $backupId');

      // Download file
      final media =
          await driveApi.files.get(
                backupId,
                downloadOptions: drive.DownloadOptions.fullMedia,
              )
              as drive.Media;

      // Baca stream ke bytes
      final List<int> bytes = [];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }

      // Parse JSON
      final jsonString = utf8.decode(bytes);
      final data = jsonDecode(jsonString) as Map<String, dynamic>;

      _logger.i('Backup berhasil didownload dan diparsing');
      return data;
    } catch (e, stackTrace) {
      _logger.e('Error download backup', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  /// Menghapus backup dari Google Drive
  /// [backupId] adalah ID file backup
  /// Mengembalikan true jika berhasil
  Future<bool> deleteBackup(String backupId) async {
    try {
      final driveApi = _driveApi;
      if (driveApi == null) {
        _logger.e('User belum terautentikasi');
        return false;
      }

      _logger.i('Menghapus backup: $backupId');

      await driveApi.files.delete(backupId);

      _logger.i('Backup berhasil dihapus');
      return true;
    } catch (e, stackTrace) {
      _logger.e('Error menghapus backup', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Mendapatkan informasi kuota penyimpanan
  /// Mengembalikan Map dengan info limit, usage, dll
  Future<Map<String, int>?> getStorageQuota() async {
    try {
      final driveApi = _driveApi;
      if (driveApi == null) {
        _logger.e('User belum terautentikasi');
        return null;
      }

      final about = await driveApi.about.get($fields: 'storageQuota');
      final quota = about.storageQuota;

      if (quota == null) return null;

      return {
        'limit': int.tryParse(quota.limit ?? '0') ?? 0,
        'usage': int.tryParse(quota.usage ?? '0') ?? 0,
        'usageInDrive': int.tryParse(quota.usageInDrive ?? '0') ?? 0,
        'usageInDriveTrash': int.tryParse(quota.usageInDriveTrash ?? '0') ?? 0,
      };
    } catch (e, stackTrace) {
      _logger.e(
        'Error mendapatkan storage quota',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// Membatasi jumlah backup yang disimpan
  /// Menghapus backup lama jika melebihi [maxBackups]
  Future<void> pruneOldBackups({int maxBackups = 5}) async {
    try {
      final backups = await getBackupList(maxResults: 100);

      if (backups.length <= maxBackups) {
        _logger.i(
          'Jumlah backup (${backups.length}) tidak melebihi limit ($maxBackups)',
        );
        return;
      }

      // Hapus backup lama (yang melebihi limit)
      final toDelete = backups.sublist(maxBackups);
      _logger.i('Menghapus ${toDelete.length} backup lama...');

      for (final backup in toDelete) {
        await deleteBackup(backup.id);
      }

      _logger.i('Selesai membersihkan backup lama');
    } catch (e, stackTrace) {
      _logger.e(
        'Error membersihkan backup lama',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Menyimpan backup ke file lokal (untuk keperluan sementara)
  Future<File?> saveToLocalFile(
    Map<String, dynamic> data,
    String fileName,
  ) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$fileName');

      final jsonData = jsonEncode(data);
      await file.writeAsString(jsonData);

      _logger.i('Data disimpan ke: ${file.path}');
      return file;
    } catch (e, stackTrace) {
      _logger.e(
        'Error menyimpan ke file lokal',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// Membaca backup dari file lokal
  Future<Map<String, dynamic>?> readFromLocalFile(String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/$fileName');

      if (!await file.exists()) {
        _logger.w('File tidak ditemukan: ${file.path}');
        return null;
      }

      final jsonData = await file.readAsString();
      return jsonDecode(jsonData) as Map<String, dynamic>;
    } catch (e, stackTrace) {
      _logger.e('Error membaca file lokal', error: e, stackTrace: stackTrace);
      return null;
    }
  }
}
