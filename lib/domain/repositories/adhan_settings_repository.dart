import 'dart:async';

/// Repository untuk menyimpan & membaca pengaturan notifikasi adzan
/// dari storage lokal (misalnya SharedPreferences).
abstract class AdhanSettingsRepository {
  Future<Map<String, bool>> loadGlobalSettings();

  Future<void> saveGlobalSettings(Map<String, bool> settings);
}
