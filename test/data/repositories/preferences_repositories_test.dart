import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/data/repositories/adhan_settings_repository_impl.dart';
import 'package:mengaji/data/repositories/prayer_location_preferences_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Preferences Repositories Tests', () {
    test('AdhanSettingsRepositoryImpl harus mengembalikan default true untuk semua sholat jika belum disimpan', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = AdhanSettingsRepositoryImpl();

      final settings = await repo.loadGlobalSettings();
      expect(settings['subuh'], isTrue);
      expect(settings['dzuhur'], isTrue);
      expect(settings['ashar'], isTrue);
      expect(settings['maghrib'], isTrue);
      expect(settings['isya'], isTrue);
      expect(settings['imsak'], isTrue);
    });

    test('AdhanSettingsRepositoryImpl harus menyimpan dan memuat pengaturan adzan yang dimodifikasi', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = AdhanSettingsRepositoryImpl();

      final customSettings = <String, bool>{
        'subuh': true,
        'dzuhur': false,
        'ashar': true,
        'maghrib': true,
        'isya': false,
      };

      await repo.saveGlobalSettings(customSettings);
      final loaded = await repo.loadGlobalSettings();

      expect(loaded['dzuhur'], isFalse);
      expect(loaded['isya'], isFalse);
      expect(loaded['subuh'], isTrue);
    });

    test('PrayerLocationPreferencesRepositoryImpl harus menyimpan, memuat, dan menghapus ID kota yang tersimpan', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = PrayerLocationPreferencesRepositoryImpl();

      expect(await repo.loadSavedCityId(), isNull);

      await repo.saveSavedCityId('1301');
      expect(await repo.loadSavedCityId(), equals('1301'));

      await repo.clearSavedCityId();
      expect(await repo.loadSavedCityId(), isNull);
    });
  });
}
