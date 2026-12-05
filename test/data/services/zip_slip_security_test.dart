import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Zip Extraction Path Traversal (Zip-Slip) Security Tests', () {
    late Directory tempTargetDir;

    setUp(() async {
      tempTargetDir = await Directory.systemTemp.createTemp('zip_slip_test_');
    });

    tearDown(() async {
      if (await tempTargetDir.exists()) {
        await tempTargetDir.delete(recursive: true);
      }
    });

    test('harus menolak berkas arsip yang mencoba melakukan path traversal ke luar direktori target', () {
      final canonicalTarget = p.canonicalize(tempTargetDir.path);

      // Daftar nama file manipulatif yang sering digunakan dalam serangan Zip-Slip
      final maliciousFileNames = [
        '../evil.sh',
        '../../evil.exe',
        'sub/../../outside.txt',
        '../../../system_file',
      ];

      for (final maliciousName in maliciousFileNames) {
        final filename = p.normalize(p.join(tempTargetDir.path, maliciousName));
        final isSafe = p.canonicalize(filename).startsWith(canonicalTarget);

        expect(
          isSafe,
          isFalse,
          reason: 'Berkas $maliciousName harus terdeteksi sebagai path traversal berbahaya',
        );
      }
    });

    test('harus mengizinkan berkas arsip dengan struktur folder yang aman di dalam direktori target', () {
      final canonicalTarget = p.canonicalize(tempTargetDir.path);

      final safeFileNames = [
        'quran.json',
        'surah/1.json',
        'audio/editions/misyari.mp3',
        'dataset/subfolder/file.txt',
      ];

      for (final safeName in safeFileNames) {
        final filename = p.normalize(p.join(tempTargetDir.path, safeName));
        final isSafe = p.canonicalize(filename).startsWith(canonicalTarget);

        expect(
          isSafe,
          isTrue,
          reason: 'Berkas $safeName harus diizinkan karena berada di dalam target folder',
        );
      }
    });
  });
}
