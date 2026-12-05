// Test untuk AdhanSettingsNotifier
// Menguji state management pengaturan adzan

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/repositories/adhan_settings_repository.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';

// Mock repository untuk testing
class MockAdhanSettingsRepository implements AdhanSettingsRepository {
  Map<String, bool> _settings = {};

  @override
  Future<Map<String, bool>> loadGlobalSettings() async {
    return _settings;
  }

  @override
  Future<void> saveGlobalSettings(Map<String, bool> settings) async {
    _settings = Map.from(settings);
  }
}

void main() {
  group('AdhanSettingsNotifier', () {
    late MockAdhanSettingsRepository mockRepo;
    late AdhanSettingsNotifier notifier;

    setUp(() {
      mockRepo = MockAdhanSettingsRepository();
      notifier = AdhanSettingsNotifier(mockRepo);
    });

    test('state awal harus memiliki semua waktu sholat diaktifkan', () {
      final state = notifier.state;

      expect(state['imsak'], isTrue);
      expect(state['subuh'], isTrue);
      expect(state['terbit'], isTrue);
      expect(state['dhuha'], isTrue);
      expect(state['dzuhur'], isTrue);
      expect(state['ashar'], isTrue);
      expect(state['maghrib'], isTrue);
      expect(state['isya'], isTrue);
    });

    test('toggle harus mengubah nilai dari true ke false', () async {
      expect(notifier.state['subuh'], isTrue);

      await notifier.toggle('subuh');

      expect(notifier.state['subuh'], isFalse);
    });

    test('toggle harus mengubah nilai dari false ke true', () async {
      // Toggle ke false dulu
      await notifier.toggle('subuh');
      expect(notifier.state['subuh'], isFalse);

      // Toggle lagi ke true
      await notifier.toggle('subuh');
      expect(notifier.state['subuh'], isTrue);
    });

    test('toggle harus menyimpan perubahan ke repository', () async {
      await notifier.toggle('dzuhur');

      final savedSettings = await mockRepo.loadGlobalSettings();
      expect(savedSettings['dzuhur'], isFalse);
    });

    test('toggle satu waktu tidak mempengaruhi waktu lain', () async {
      final beforeSubuh = notifier.state['subuh'];
      final beforeDzuhur = notifier.state['dzuhur'];

      await notifier.toggle('maghrib');

      expect(notifier.state['subuh'], beforeSubuh);
      expect(notifier.state['dzuhur'], beforeDzuhur);
    });

    test('state harus memiliki 8 entri waktu sholat', () {
      expect(notifier.state.length, 8);
    });

    test('toggle untuk ID yang tidak ada harus membuat entri baru', () async {
      await notifier.toggle('unknown');

      // Nilai baru dengan toggle dari null/true harus jadi false
      expect(notifier.state['unknown'], isFalse);
    });
  });
}
