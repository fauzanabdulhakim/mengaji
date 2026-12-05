
import 'dart:convert';

import 'package:mengaji/domain/repositories/adhan_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdhanSettingsRepositoryImpl implements AdhanSettingsRepository {
  static const _prefsKey = 'adzan_notification_settings';

  @override
  Future<Map<String, bool>> loadGlobalSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      // Default: semua jadwal aktif.
      return <String, bool>{
        'imsak': true,
        'subuh': true,
        'terbit': true,
        'dhuha': true,
        'dzuhur': true,
        'ashar': true,
        'maghrib': true,
        'isya': true,
      };
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (key, value) => MapEntry(key, value == true),
    );
  }

  @override
  Future<void> saveGlobalSettings(Map<String, bool> settings) async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(settings);
    await prefs.setString(_prefsKey, json);
  }
}
