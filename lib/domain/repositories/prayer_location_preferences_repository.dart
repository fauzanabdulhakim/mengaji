import 'dart:async';

abstract class PrayerLocationPreferencesRepository {
  Future<String?> loadSavedCityId();

  Future<void> saveSavedCityId(String cityId);

  Future<void> clearSavedCityId();
}
