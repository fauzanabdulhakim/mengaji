import 'dart:io';

import 'package:archive/archive.dart' as arch;
import 'package:mengaji/data/services/data_importer.dart';
import 'package:mengaji/data/services/dataset_downloader.dart';
import 'package:mengaji/data/services/dataset_manifest.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef InstallProgress = void Function({
  required String stage,
  required String message,
  required int current,
  required int total,
});

class DatasetInstaller {
  final DatasetDownloader downloader;
  final DataImporter importer;
  DatasetInstaller({required this.downloader, required this.importer});

  Future<String> _extractZipToDir(File zipFile, Directory targetDir) async {
    final bytes = await zipFile.readAsBytes();
    final archive = arch.ZipDecoder().decodeBytes(bytes);
    final canonicalTarget = p.canonicalize(targetDir.path);
    for (final f in archive) {
      final filename = p.normalize(p.join(targetDir.path, f.name));
      // Validasi keamanan: cegah kerentanan Zip-Slip / Path Traversal
      if (!p.canonicalize(filename).startsWith(canonicalTarget)) {
        throw StateError('Keamanan terancam: Path traversal terdeteksi pada berkas ${f.name}');
      }
      if (f.isFile) {
        final outFile = File(filename);
        outFile.createSync(recursive: true);
        await outFile.writeAsBytes(f.content as List<int>);
      } else {
        Directory(filename).createSync(recursive: true);
      }
    }
    return targetDir.path;
  }

  Future<void> installFromManifest({
    required DatasetManifest manifest,
    required List<String> selectedPackageIds,
    InstallProgress? onProgress,
  }) async {
    final tmp = await getTemporaryDirectory();
    final root = Directory(p.join(tmp.path, 'mengaji_dataset_install'));
    if (root.existsSync()) {
      try { root.deleteSync(recursive: true); } catch (_) {}
    }
    root.createSync(recursive: true);

    final staging = Directory(p.join(root.path, 'staging'))..createSync(recursive: true);

    final pkgs = manifest.packages.where((e) => selectedPackageIds.contains(e.id)).toList();
    int i = 0;
    for (final pck in pkgs) {
      i++;
      onProgress?.call(stage: 'download', message: pck.label, current: i, total: pkgs.length);
      final outZip = File(p.join(root.path, p.basename(pck.url)));
      await downloader.downloadToFile(url: Uri.parse(pck.url), outFile: outZip);

      final sha = await downloader.computeSha256(outZip);
      if (pck.sha256.isNotEmpty && sha.toLowerCase() != pck.sha256.toLowerCase()) {
        throw StateError('Checksum mismatch for ${pck.id}');
      }

      onProgress?.call(stage: 'extract', message: pck.label, current: i, total: pkgs.length);
      await _extractZipToDir(outZip, staging);
    }

    onProgress?.call(stage: 'import', message: 'Mengimpor ke database', current: pkgs.length, total: pkgs.length);
    await importer.importFromDirectory(dirPath: staging.path, onProgress: (p) {
      onProgress?.call(stage: p.stage, message: 'DB', current: p.current, total: p.total);
    });
  }
}
