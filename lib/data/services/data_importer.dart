import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:logger/logger.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:sqflite/sqflite.dart';

class ImportProgress {
  final String stage;
  final int current;
  final int total;
  const ImportProgress({
    required this.stage,
    required this.current,
    required this.total,
  });
  double get fraction => total == 0 ? 0 : current / total;
}

typedef ProgressCallback = void Function(ImportProgress progress);

class DataImporter {
  final Database db;
  DataImporter(this.db);

  Future<void> importFromAssets({
    required String basePath,
    ProgressCallback? onProgress,
    Logger? logger,
  }) async {
    final log = logger ?? Logger();
    // Cari AssetManifest untuk menemukan daftar file di basePath
    final List<String> assetFiles = [];

    Future<void> tryAddAsset(String path) async {
      try {
        await rootBundle.loadString(path);
        assetFiles.add(path);
      } catch (_) {
        // Abaikan jika asset tidak ada
      }
    }

    // Minimal: surahs.json harus ada
    await tryAddAsset('$basePath/surahs.json');
    // Ayat per surah: ayahs_001.json .. ayahs_114.json (jika tersedia)
    for (var i = 1; i <= 114; i++) {
      final n = i.toString().padLeft(3, '0');
      await tryAddAsset('$basePath/ayahs_$n.json');
    }
    // Translations_xx.json (opsional, abaikan jika tidak ada)
    for (final lang in ['id', 'en', 'ms', 'tr', 'ur']) {
      await tryAddAsset('$basePath/translations_$lang.json');
    }
    // Tajweed_001.json .. tajweed_114.json (opsional)
    for (var i = 1; i <= 114; i++) {
      final n = i.toString().padLeft(3, '0');
      await tryAddAsset('$basePath/tajweed_$n.json');
    }

    if (!assetFiles.any((e) => e.endsWith('surahs.json'))) {
      log.w('Dataset tidak ditemukan pada path assets: $basePath');
      throw StateError(
        'Dataset tidak ditemukan pada path assets: $basePath. Pastikan file surahs.json dan berkas terkait sudah dibundel.',
      );
    }

    await db.transaction((txn) async {
      // Surahs
      onProgress?.call(
        const ImportProgress(stage: 'surahs', current: 0, total: 1),
      );
      final surahsJson = await rootBundle.loadString('$basePath/surahs.json');
      final List<dynamic> surahs = json.decode(surahsJson) as List<dynamic>;
      int i = 0;
      for (final s in surahs) {
        await txn.insert('surahs', {
          'number': s['number'] as int,
          'name_arabic': s['name_arabic'] as String,
          'name_transliteration': s['name_transliteration'] as String,
          'name_translation': s['name_translation'] as String,
          'number_of_ayahs': s['number_of_ayahs'] as int,
          'revelation_type': s['revelation_type'] as String,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        i++;
        if (i % 20 == 0) {
          onProgress?.call(
            ImportProgress(stage: 'surahs', current: i, total: surahs.length),
          );
        }
      }
      onProgress?.call(
        ImportProgress(
          stage: 'surahs',
          current: surahs.length,
          total: surahs.length,
        ),
      );

      // Ayahs (opsional: banyak file per surah)
      final ayahFiles = assetFiles
          .where((e) => e.contains('/ayahs_') && e.endsWith('.json'))
          .toList();
      int processed = 0;
      for (final f in ayahFiles) {
        final raw = await rootBundle.loadString(f);
        final List<dynamic> ayahs = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final a in ayahs) {
          final map = <String, Object?>{
            'number': a['number'] as int,
            'surah_number': a['surah_number'] as int,
            'text_arabic': a['text_arabic'] as String,
            'text_uthmani':
                a['text_uthmani'] as String? ?? a['text_arabic'] as String,
            'juz_number': a['juz_number'] as int,
            'page_number': a['page_number'] as int,
          };
          final id = a['id'];
          if (id is int) {
            map['id'] = id;
          }
          batch.insert(
            'ayahs',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'ayahs',
            current: processed,
            total: ayahFiles.length,
          ),
        );
      }

      // Translations per language
      final translationFiles = assetFiles
          .where((e) => e.contains('/translations_') && e.endsWith('.json'))
          .toList();
      processed = 0;
      for (final f in translationFiles) {
        final langCode = f
            .split('/')
            .last
            .replaceAll('translations_', '')
            .replaceAll('.json', '');
        final raw = await rootBundle.loadString(f);
        final List<dynamic> translations = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final t in translations) {
          batch.insert('translations', {
            'ayah_id': t['ayah_id'] as int,
            'language_code': langCode,
            'text': t['text'] as String,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'translations',
            current: processed,
            total: translationFiles.length,
          ),
        );
      }

      // Tajweed marks
      final tajweedFiles = assetFiles
          .where((e) => e.contains('/tajweed_') && e.endsWith('.json'))
          .toList();
      processed = 0;
      for (final f in tajweedFiles) {
        final raw = await rootBundle.loadString(f);
        final List<dynamic> marks = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final m in marks) {
          batch.insert('tajweed_marks', {
            'ayah_id': m['ayah_id'] as int,
            'start_index': m['start_index'] as int,
            'end_index': m['end_index'] as int,
            'type': m['type'] as String,
            'explanation': m['explanation'] as String? ?? '',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'tajweed',
            current: processed,
            total: tajweedFiles.length,
          ),
        );
      }
    });

    AppLogger.info('Import dataset selesai');
  }

  Future<void> importFromDirectory({
    required String dirPath,
    ProgressCallback? onProgress,
    Logger? logger,
  }) async {
    final log = logger ?? Logger();
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      log.w('Direktori tidak ditemukan: $dirPath');
      throw StateError('Direktori tidak ditemukan: $dirPath');
    }

    final entries = dir.listSync(recursive: false);
    final fileNames = entries.whereType<File>().map((e) => e.path).toList()
      ..sort();

    final hasSurahs = fileNames.any(
      (p) =>
          p.replaceAll('\\', '/').endsWith('/surahs.json') ||
          p.endsWith('surahs.json'),
    );
    if (!hasSurahs) {
      log.w('File surahs.json tidak ditemukan di $dirPath');
      throw StateError('File surahs.json tidak ditemukan di $dirPath');
    }

    await db.transaction((txn) async {
      // Surahs
      onProgress?.call(
        const ImportProgress(stage: 'surahs', current: 0, total: 1),
      );
      final surahsFile = File(_join(dirPath, 'surahs.json'));
      final surahsJson = await surahsFile.readAsString();
      final List<dynamic> surahs = json.decode(surahsJson) as List<dynamic>;
      int i = 0;
      for (final s in surahs) {
        await txn.insert('surahs', {
          'number': s['number'] as int,
          'name_arabic': s['name_arabic'] as String,
          'name_transliteration': s['name_transliteration'] as String,
          'name_translation': s['name_translation'] as String,
          'number_of_ayahs': s['number_of_ayahs'] as int,
          'revelation_type': s['revelation_type'] as String,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        i++;
        if (i % 20 == 0) {
          onProgress?.call(
            ImportProgress(stage: 'surahs', current: i, total: surahs.length),
          );
        }
      }
      onProgress?.call(
        ImportProgress(
          stage: 'surahs',
          current: surahs.length,
          total: surahs.length,
        ),
      );

      // Ayahs
      final ayahFiles = entries.whereType<File>().map((e) => e.path).where((p) {
        final n = p.replaceAll('\\', '/');
        return n.contains('/ayahs_') && n.endsWith('.json');
      }).toList()..sort();
      int processed = 0;
      for (final path in ayahFiles) {
        final raw = await File(path).readAsString();
        final List<dynamic> ayahs = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final a in ayahs) {
          final map = <String, Object?>{
            'number': a['number'] as int,
            'surah_number': a['surah_number'] as int,
            'text_arabic': a['text_arabic'] as String,
            'text_uthmani':
                a['text_uthmani'] as String? ?? a['text_arabic'] as String,
            'juz_number': a['juz_number'] as int,
            'page_number': a['page_number'] as int,
          };
          final id = a['id'];
          if (id is int) map['id'] = id;
          batch.insert(
            'ayahs',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'ayahs',
            current: processed,
            total: ayahFiles.length,
          ),
        );
      }

      // Translations
      final translationFiles =
          entries.whereType<File>().map((e) => e.path).where((p) {
            final n = p.replaceAll('\\', '/');
            return n.contains('/translations_') && n.endsWith('.json');
          }).toList()..sort();
      processed = 0;
      for (final path in translationFiles) {
        final name = path.replaceAll('\\', '/').split('/').last;
        final langCode = name
            .replaceAll('translations_', '')
            .replaceAll('.json', '');
        final raw = await File(path).readAsString();
        final List<dynamic> translations = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final t in translations) {
          batch.insert('translations', {
            'ayah_id': t['ayah_id'] as int,
            'language_code': langCode,
            'text': t['text'] as String,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'translations',
            current: processed,
            total: translationFiles.length,
          ),
        );
      }

      // Tajweed
      final tajweedFiles = entries.whereType<File>().map((e) => e.path).where((
        p,
      ) {
        final n = p.replaceAll('\\', '/');
        return n.contains('/tajweed_') && n.endsWith('.json');
      }).toList()..sort();
      processed = 0;
      for (final path in tajweedFiles) {
        final raw = await File(path).readAsString();
        final List<dynamic> marks = json.decode(raw) as List<dynamic>;
        final batch = txn.batch();
        for (final m in marks) {
          batch.insert('tajweed_marks', {
            'ayah_id': m['ayah_id'] as int,
            'start_index': m['start_index'] as int,
            'end_index': m['end_index'] as int,
            'type': m['type'] as String,
            'explanation': m['explanation'] as String? ?? '',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
        processed++;
        onProgress?.call(
          ImportProgress(
            stage: 'tajweed',
            current: processed,
            total: tajweedFiles.length,
          ),
        );
      }
    });

    AppLogger.info('Import dataset dari direktori selesai');
  }
}

String _join(String a, String b) {
  if (a.endsWith('/') || a.endsWith('\\')) return '$a$b';
  return '$a/${b.replaceAll('\\', '/')}';
}
