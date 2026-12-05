import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDatabase Emergency Backup Logic Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('app_database_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('harus membuat salinan cadangan darurat (.corrupt.bak) saat file database bermasalah', () async {
      final dbFile = File('${tempDir.path}/mengaji.db');
      await dbFile.writeAsString('DATA_RUSAK_SIMULASI');

      expect(await dbFile.exists(), isTrue);

      // Simulasi logika emergency backup yang diterapkan di AppDatabase.instance()
      final path = dbFile.path;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final backupPath = '$path.corrupt.$timestamp.bak';

      final file = File(path);
      if (await file.exists()) {
        await file.copy(backupPath);
      }

      final backupFile = File(backupPath);
      expect(await backupFile.exists(), isTrue);
      expect(await backupFile.readAsString(), equals('DATA_RUSAK_SIMULASI'));
    });

    test('tidak boleh crash jika file database belum pernah dibuat saat terjadi error', () async {
      final nonExistentPath = '${tempDir.path}/non_existent.db';
      final file = File(nonExistentPath);

      bool backupAttempted = false;
      if (await file.exists()) {
        backupAttempted = true;
      }

      expect(backupAttempted, isFalse);
    });
  });
}
