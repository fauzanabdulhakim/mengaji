import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:mengaji/data/services/backup_service.dart';
import 'package:mengaji/data/services/google_drive_service.dart';

void main() {
  group('BackupMetadata & BackupResult Tests', () {
    test('BackupMetadata.fromDriveFile harus berhasil mengonversi drive.File dengan waktu UTC ke lokal', () {
      final utcNow = DateTime.utc(2026, 10, 3, 14, 30, 0);
      final driveFile = drive.File(
        id: 'backup_file_123',
        name: 'mengaji_backup_20261003.json',
        createdTime: utcNow,
        size: '10240',
        description: 'Pencadangan rutin data pengguna',
      );

      final metadata = BackupMetadata.fromDriveFile(driveFile);

      expect(metadata.id, 'backup_file_123');
      expect(metadata.name, 'mengaji_backup_20261003.json');
      expect(metadata.sizeBytes, 10240);
      expect(metadata.description, 'Pencadangan rutin data pengguna');
      expect(metadata.createdAt.isUtc, isFalse);
      expect(metadata.createdAt, utcNow.toLocal());
    });

    test('BackupMetadata.fromDriveFile harus menangani field null dengan fallback aman', () {
      final driveFile = drive.File();

      final metadata = BackupMetadata.fromDriveFile(driveFile);

      expect(metadata.id, '');
      expect(metadata.name, 'Unknown');
      expect(metadata.sizeBytes, 0);
      expect(metadata.description, isNull);
    });

    test('BackupMetadata.toJson harus menghasilkan map JSON yang lengkap dan valid', () {
      final now = DateTime(2026, 10, 3, 21, 0, 0);
      final metadata = BackupMetadata(
        id: 'id_abc',
        name: 'backup.json',
        createdAt: now,
        sizeBytes: 2048,
        description: 'Deskripsi tes',
      );

      final jsonMap = metadata.toJson();

      expect(jsonMap['id'], 'id_abc');
      expect(jsonMap['name'], 'backup.json');
      expect(jsonMap['createdAt'], now.toIso8601String());
      expect(jsonMap['sizeBytes'], 2048);
      expect(jsonMap['description'], 'Deskripsi tes');
    });

    test('BackupResult harus menyimpan status success, message, dan metadata dengan benar', () {
      final metadata = BackupMetadata(
        id: 'id_1',
        name: 'backup.json',
        createdAt: DateTime.now(),
        sizeBytes: 100,
      );

      final resultSuccess = BackupResult(
        success: true,
        message: 'Cadangan berhasil disimpan',
        metadata: metadata,
      );

      expect(resultSuccess.success, isTrue);
      expect(resultSuccess.message, 'Cadangan berhasil disimpan');
      expect(resultSuccess.metadata, metadata);

      final resultFailed = BackupResult(
        success: false,
        message: 'Koneksi gagal',
      );

      expect(resultFailed.success, isFalse);
      expect(resultFailed.metadata, isNull);
    });
  });
}
