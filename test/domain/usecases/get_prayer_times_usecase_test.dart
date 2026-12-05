import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/domain/repositories/prayer_repository.dart';
import 'package:mengaji/domain/usecases/get_prayer_times_usecase.dart';

class FakePrayerRepository implements PrayerRepository {
  PrayerTimes? prayerTimesToReturn;
  String? capturedCityId;
  DateTime? capturedDate;

  @override
  Future<PrayerTimes> getPrayerTimes({
    required String cityId,
    required DateTime date,
  }) async {
    capturedCityId = cityId;
    capturedDate = date;
    if (prayerTimesToReturn != null) {
      return prayerTimesToReturn!;
    }
    throw Exception('Prayer times not found');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GetPrayerTimesUseCase Unit Test', () {
    late FakePrayerRepository fakeRepo;
    late GetPrayerTimesUseCase useCase;

    setUp(() {
      fakeRepo = FakePrayerRepository();
      useCase = GetPrayerTimesUseCase(fakeRepo);
    });

    test('harus memanggil repository.getPrayerTimes dengan argumen cityId dan date yang tepat', () async {
      final testDate = DateTime(2026, 11, 22);
      final dummyTimes = PrayerTimes(
        cityId: '1301',
        cityName: 'JAKARTA',
        date: testDate,
        imsak: DateTime(2026, 11, 22, 4, 0),
        subuh: DateTime(2026, 11, 22, 4, 10),
        terbit: DateTime(2026, 11, 22, 5, 30),
        dhuha: DateTime(2026, 11, 22, 6, 0),
        dzuhur: DateTime(2026, 11, 22, 11, 51),
        ashar: DateTime(2026, 11, 22, 15, 17),
        maghrib: DateTime(2026, 11, 22, 18, 5),
        isya: DateTime(2026, 11, 22, 19, 20),
      );

      fakeRepo.prayerTimesToReturn = dummyTimes;

      final result = await useCase(cityId: '1301', date: testDate);

      expect(fakeRepo.capturedCityId, '1301');
      expect(fakeRepo.capturedDate, testDate);
      expect(result.cityName, 'JAKARTA');
      expect(result.subuh, DateTime(2026, 11, 22, 4, 10));
    });

    test('harus melempar error saat repository mengalami kegagalan', () async {
      fakeRepo.prayerTimesToReturn = null;

      expect(
        () => useCase(cityId: '9999', date: DateTime.now()),
        throwsException,
      );
    });
  });
}
