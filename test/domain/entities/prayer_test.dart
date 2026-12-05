// Test untuk domain entities Prayer
// Menguji PrayerLocation dan PrayerTimes

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/entities/prayer.dart';

void main() {
  group('PrayerLocation Entity', () {
    test('harus membuat instance PrayerLocation dengan benar', () {
      const location = PrayerLocation(id: '1301', name: 'JAKARTA');

      expect(location.id, '1301');
      expect(location.name, 'JAKARTA');
    });

    test('dua PrayerLocation dengan nilai sama harus equal', () {
      const location1 = PrayerLocation(id: '1301', name: 'JAKARTA');
      const location2 = PrayerLocation(id: '1301', name: 'JAKARTA');

      expect(location1, equals(location2));
    });

    test('dua PrayerLocation dengan nilai berbeda harus tidak equal', () {
      const location1 = PrayerLocation(id: '1301', name: 'JAKARTA');
      const location2 = PrayerLocation(id: '3201', name: 'BANDUNG');

      expect(location1, isNot(equals(location2)));
    });
  });

  group('PrayerTimes Entity', () {
    late PrayerTimes prayerTimes;
    late DateTime testDate;

    setUp(() {
      testDate = DateTime(2025, 12, 14);
      prayerTimes = PrayerTimes(
        cityId: '1301',
        cityName: 'JAKARTA',
        date: testDate,
        imsak: DateTime(2025, 12, 14, 4, 0),
        subuh: DateTime(2025, 12, 14, 4, 10),
        terbit: DateTime(2025, 12, 14, 5, 30),
        dhuha: DateTime(2025, 12, 14, 6, 0),
        dzuhur: DateTime(2025, 12, 14, 11, 51),
        ashar: DateTime(2025, 12, 14, 15, 17),
        maghrib: DateTime(2025, 12, 14, 18, 5),
        isya: DateTime(2025, 12, 14, 19, 20),
      );
    });

    test('harus membuat instance PrayerTimes dengan benar', () {
      expect(prayerTimes.cityId, '1301');
      expect(prayerTimes.cityName, 'JAKARTA');
      expect(prayerTimes.date, testDate);
      expect(prayerTimes.imsak.hour, 4);
      expect(prayerTimes.imsak.minute, 0);
      expect(prayerTimes.subuh.hour, 4);
      expect(prayerTimes.subuh.minute, 10);
      expect(prayerTimes.terbit.hour, 5);
      expect(prayerTimes.dzuhur.hour, 11);
      expect(prayerTimes.ashar.hour, 15);
      expect(prayerTimes.maghrib.hour, 18);
      expect(prayerTimes.isya.hour, 19);
    });

    test('urutan waktu sholat harus benar', () {
      expect(prayerTimes.imsak.isBefore(prayerTimes.subuh), isTrue);
      expect(prayerTimes.subuh.isBefore(prayerTimes.terbit), isTrue);
      expect(prayerTimes.terbit.isBefore(prayerTimes.dhuha), isTrue);
      expect(prayerTimes.dhuha.isBefore(prayerTimes.dzuhur), isTrue);
      expect(prayerTimes.dzuhur.isBefore(prayerTimes.ashar), isTrue);
      expect(prayerTimes.ashar.isBefore(prayerTimes.maghrib), isTrue);
      expect(prayerTimes.maghrib.isBefore(prayerTimes.isya), isTrue);
    });

    test('dua PrayerTimes dengan nilai sama harus equal', () {
      final prayerTimes2 = PrayerTimes(
        cityId: '1301',
        cityName: 'JAKARTA',
        date: testDate,
        imsak: DateTime(2025, 12, 14, 4, 0),
        subuh: DateTime(2025, 12, 14, 4, 10),
        terbit: DateTime(2025, 12, 14, 5, 30),
        dhuha: DateTime(2025, 12, 14, 6, 0),
        dzuhur: DateTime(2025, 12, 14, 11, 51),
        ashar: DateTime(2025, 12, 14, 15, 17),
        maghrib: DateTime(2025, 12, 14, 18, 5),
        isya: DateTime(2025, 12, 14, 19, 20),
      );

      expect(prayerTimes, equals(prayerTimes2));
    });

    test('PrayerTimes dengan tanggal berbeda harus tidak equal', () {
      final prayerTimes2 = PrayerTimes(
        cityId: '1301',
        cityName: 'JAKARTA',
        date: DateTime(2025, 12, 15), // Tanggal berbeda
        imsak: DateTime(2025, 12, 15, 4, 0),
        subuh: DateTime(2025, 12, 15, 4, 10),
        terbit: DateTime(2025, 12, 15, 5, 30),
        dhuha: DateTime(2025, 12, 15, 6, 0),
        dzuhur: DateTime(2025, 12, 15, 11, 51),
        ashar: DateTime(2025, 12, 15, 15, 17),
        maghrib: DateTime(2025, 12, 15, 18, 5),
        isya: DateTime(2025, 12, 15, 19, 20),
      );

      expect(prayerTimes, isNot(equals(prayerTimes2)));
    });

    test('PrayerTimes dengan kota berbeda harus tidak equal', () {
      final prayerTimes2 = PrayerTimes(
        cityId: '3201',
        cityName: 'BANDUNG', // Kota berbeda
        date: testDate,
        imsak: DateTime(2025, 12, 14, 4, 0),
        subuh: DateTime(2025, 12, 14, 4, 10),
        terbit: DateTime(2025, 12, 14, 5, 30),
        dhuha: DateTime(2025, 12, 14, 6, 0),
        dzuhur: DateTime(2025, 12, 14, 11, 51),
        ashar: DateTime(2025, 12, 14, 15, 17),
        maghrib: DateTime(2025, 12, 14, 18, 5),
        isya: DateTime(2025, 12, 14, 19, 20),
      );

      expect(prayerTimes, isNot(equals(prayerTimes2)));
    });
  });
}
