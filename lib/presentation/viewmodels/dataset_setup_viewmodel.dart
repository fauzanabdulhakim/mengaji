import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as rv;
import 'package:http/http.dart' as http;
import 'package:mengaji/core/constants/api_constants.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/data/datasources/local/app_database.dart';
import 'package:mengaji/data/services/data_importer.dart';
import 'package:mengaji/data/services/dataset_downloader.dart';
import 'package:mengaji/data/services/dataset_installer.dart';
import 'package:mengaji/data/services/dataset_manifest.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kPrefsKeyInstalledDatasetSha = 'ota_dataset_installed_sha256';

/// Provider latar belakang untuk mengunduh & menginstal paket OTA Dataset Al-Qur'an 30 Juz
/// dari VPS (https://zhntopup.com/mengaji/datasets/manifest.json) ke SQLite lokal.
final otaDatasetSyncProvider = rv.FutureProvider<bool>((ref) async {
  if (kIsWeb) return false;

  try {
    final prefs = await SharedPreferences.getInstance();
    final installedSha = prefs.getString(_kPrefsKeyInstalledDatasetSha);

    final db = await AppDatabase.instance();
    final dao = await ref.read(quranDaoProvider.future);

    // Cek apakah database sudah berisi 114 surah dan 6236 ayat yang lengkap
    final existingSurahs = await dao.querySurahs();
    final totalAyahsRows = await db.rawQuery('SELECT COUNT(*) AS c FROM ayahs');
    final totalAyahs = (totalAyahsRows.firstOrNull?['c'] as num?)?.toInt() ?? 0;
    if (installedSha != null &&
        installedSha.isNotEmpty &&
        existingSurahs.length >= 114 &&
        totalAyahs >= 6236) {
      return true;
    }

    final client = http.Client();
    try {
      final manifestResp = await client
          .get(Uri.parse(kVpsDatasetManifestUrl))
          .timeout(const Duration(seconds: 10));

      if (manifestResp.statusCode != 200) {
        return false;
      }

      final manifest = DatasetManifest.fromJson(manifestResp.body);
      if (manifest.packages.isEmpty) {
        return false;
      }

      final targetPkg = manifest.packages.first;
      if (installedSha == targetPkg.sha256 &&
          existingSurahs.length >= 114 &&
          totalAyahs >= 6236) {
        return true;
      }

      AppLogger.info(
        'OTA Dataset: Mengunduh paket ${targetPkg.id} (${targetPkg.sizeBytes} bytes) dari VPS...',
      );

      final downloader = DatasetDownloader(client: client);
      final importer = DataImporter(db);
      final installer = DatasetInstaller(
        downloader: downloader,
        importer: importer,
      );

      await installer.installFromManifest(
        manifest: manifest,
        selectedPackageIds: [targetPkg.id],
      );

      await prefs.setString(_kPrefsKeyInstalledDatasetSha, targetPkg.sha256);
      AppLogger.info(
        'OTA Dataset: Instalasi 30 Juz Al-Qur\'an, Terjemahan & Tajwid ke SQLite selesai!',
      );

      // Refresh provider repository dan surah agar langsung membaca dari SQLite yang sudah lengkap
      ref.invalidate(quranRepositoryProvider);
      ref.invalidate(surahListProvider);
      ref.invalidate(ayahListBySurahProvider);
      ref.invalidate(ayahRecommendationProvider);
      return true;
    } finally {
      client.close();
    }
  } catch (e, st) {
    AppLogger.warning('OTA Dataset: Sinkronisasi latar belakang dilewati: $e');
    AppLogger.debug('OTA Dataset stacktrace: $st');
    return false;
  }
});

final dummyDatasetSetupProvider = rv.Provider<void>((ref) {
  ref.watch(otaDatasetSyncProvider);
});
