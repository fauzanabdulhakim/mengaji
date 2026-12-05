import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mengaji/data/datasources/remote/prayer_remote_datasource.dart';
import 'package:mengaji/data/repositories/prayer_repository_impl.dart';

void main() {
  group('PrayerRepositoryImpl Tests', () {
    test('getAllLocations harus meng-cache hasil dan tidak memanggil remote datasource dua kali', () async {
      int requestCount = 0;
      final mockClient = MockClient((request) async {
        requestCount++;
        return http.Response(
          json.encode({
            'status': true,
            'data': [
              {'id': '1101', 'lokasi': 'KOTA JAKARTA'},
            ],
          }),
          200,
        );
      });

      final remote = PrayerRemoteDataSource(client: mockClient);
      final repository = PrayerRepositoryImpl(remote);

      final locs1 = await repository.getAllLocations();
      expect(locs1.length, equals(1));
      expect(requestCount, equals(1));

      // Panggilan kedua harus mengambil dari cache
      final locs2 = await repository.getAllLocations();
      expect(locs2.length, equals(1));
      expect(requestCount, equals(1));
    });

    test('getPrayerTimes harus meng-cache hasil berdasarkan kota dan tanggal', () async {
      int requestCount = 0;
      final mockClient = MockClient((request) async {
        requestCount++;
        return http.Response(
          json.encode({
            'status': true,
            'data': {
              'id': '1101',
              'lokasi': 'KOTA JAKARTA',
              'jadwal': {
                'tanggal': 'Senin, 05/10/2026',
                'imsak': '04:15',
                'subuh': '04:25',
                'terbit': '05:38',
                'dhuha': '06:05',
                'dzuhur': '11:48',
                'ashar': '14:55',
                'maghrib': '17:52',
                'isya': '19:01',
              },
            },
          }),
          200,
        );
      });

      final remote = PrayerRemoteDataSource(client: mockClient);
      final repository = PrayerRepositoryImpl(remote);
      final date = DateTime(2026, 10, 5, 14, 30); // Memiliki jam dan menit yang berbeda

      final times1 = await repository.getPrayerTimes(cityId: '1101', date: date);
      expect(times1.cityId, equals('1101'));
      expect(requestCount, equals(1));

      // Panggilan kedua pada hari yang sama (meski jam berbeda) harus mengambil dari cache
      final sameDayDifferentHour = DateTime(2026, 10, 5, 20, 0);
      final times2 = await repository.getPrayerTimes(cityId: '1101', date: sameDayDifferentHour);
      expect(times2.cityName, equals('JAKARTA'));
      expect(requestCount, equals(1));

      // Panggilan untuk hari berbeda harus memanggil remote
      final differentDay = DateTime(2026, 10, 6);
      await repository.getPrayerTimes(cityId: '1101', date: differentDay);
      expect(requestCount, equals(2));
    });

    test('getPrayerTimes harus fallback ke perhitungan adhan offline saat remote datasource gagal', () async {
      final failingClient = MockClient((request) async {
        return http.Response('Service Unavailable', 503);
      });

      final remote = PrayerRemoteDataSource(client: failingClient);
      final repository = PrayerRepositoryImpl(remote);
      final date = DateTime(2026, 11, 22);

      final times = await repository.getPrayerTimes(cityId: '1301', date: date);

      expect(times.cityId, equals('1301'));
      expect(times.cityName, equals('KOTA JAKARTA'));
      expect(times.subuh, isNotNull);
      expect(times.dzuhur, isNotNull);
      expect(times.ashar, isNotNull);
      expect(times.maghrib, isNotNull);
      expect(times.isya, isNotNull);
    });

    test('getPrayerTimesForRange harus mengembalikan jadwal sholat untuk rentang 30 hari', () async {
      final failingClient = MockClient((request) async {
        return http.Response('Service Unavailable', 503);
      });

      final remote = PrayerRemoteDataSource(client: failingClient);
      final repository = PrayerRepositoryImpl(remote);
      final startDate = DateTime(2026, 11, 22);

      final list = await repository.getPrayerTimesForRange(
        cityId: '1301',
        startDate: startDate,
        days: 30,
      );

      expect(list.length, equals(30));
      expect(list.first.date, equals(DateTime(2026, 11, 22)));
      expect(list.last.date, equals(DateTime(2026, 11, 22).add(const Duration(days: 29))));
      for (final pt in list) {
        expect(pt.cityId, equals('1301'));
        expect(pt.subuh, isNotNull);
        expect(pt.dzuhur, isNotNull);
        expect(pt.ashar, isNotNull);
        expect(pt.maghrib, isNotNull);
        expect(pt.isya, isNotNull);
      }
    });
  });
}
