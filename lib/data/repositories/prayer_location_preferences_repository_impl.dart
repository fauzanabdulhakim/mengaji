import 'package:mengaji/domain/repositories/prayer_location_preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrayerLocationPreferencesRepositoryImpl
    implements PrayerLocationPreferencesRepository {
  static const String _prefsKey = 'prayer_saved_city_id';

  @override
  Future<String?> loadSavedCityId() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_prefsKey);
    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }

  @override
  Future<void> saveSavedCityId(String cityId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, cityId);
  }

  @override
  Future<void> clearSavedCityId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
