import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mengaji/data/datasources/remote/prayer_remote_datasource.dart';

void main() {
  group('PrayerRemoteDataSource Tests', () {
    test('fetchLocations harus mengembalikan daftar kota terurut berdasarkan nama', () async {
      final mockResponse = json.encode({
        'status': true,
        'data': [
          {'id': '1301', 'lokasi': 'KOTA SURABAYA'},
          {'id': '1201', 'lokasi': 'KOTA BANDUNG'},
          {'id': '1101', 'lokasi': 'KOTA JAKARTA'},
        ],
      });

      final mockClient = MockClient((request) async {
        if (request.url.path.contains('/kota/semua')) {
          return http.Response(mockResponse, 200);
        }
        return http.Response('Not Found', 404);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      final locations = await dataSource.fetchLocations();

      expect(locations.length, 3);
      // Harus terurut berdasarkan nama secara alfabetis dan prefiks KOTA dihilangkan
      expect(locations[0].name, equals('BANDUNG'));
      expect(locations[1].name, equals('JAKARTA'));
      expect(locations[2].name, equals('SURABAYA'));
    });

    test('fetchLocations harus melempar Exception jika respons server bukan 200', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      expect(
        () => dataSource.fetchLocations(),
        throwsA(isA<Exception>()),
      );
    });

    test('fetchPrayerTimes harus berhasil mengurai data jadwal sholat secara akurat', () async {
      final date = DateTime(2026, 10, 5);
      final mockResponse = json.encode({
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
      });

      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/jadwal/1101/2026/10/5'));
        return http.Response(mockResponse, 200);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      final result = await dataSource.fetchPrayerTimes(cityId: '1101', date: date);

      expect(result.cityId, '1101');
      expect(result.cityName, equals('JAKARTA'));
      expect(result.date, DateTime(2026, 10, 5));
      expect(result.imsak.hour, 4);
      expect(result.imsak.minute, 15);
      expect(result.subuh.hour, 4);
      expect(result.subuh.minute, 25);
      expect(result.dzuhur.hour, 11);
      expect(result.dzuhur.minute, 48);
      expect(result.ashar.hour, 14);
      expect(result.ashar.minute, 55);
      expect(result.maghrib.hour, 17);
      expect(result.maghrib.minute, 52);
      expect(result.isya.hour, 19);
      expect(result.isya.minute, 1);
    });

    test('fetchPrayerTimes harus melempar Exception jika endpoint mengembalikan status 404/500', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Data tidak ditemukan', 404);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      expect(
        () => dataSource.fetchPrayerTimes(
          cityId: '9999',
          date: DateTime(2026, 10, 5),
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('fetchPrayerTimes harus menangani format waktu kosong atau null dengan aman', () async {
      final date = DateTime(2026, 10, 5);
      final mockResponse = json.encode({
        'status': true,
        'data': {
          'id': '1101',
          'lokasi': 'KOTA JAKARTA',
          'jadwal': {
            'tanggal': 'Senin, 05/10/2026',
            'imsak': '',
            'subuh': null,
            'terbit': '05:38',
            'dhuha': '',
            'dzuhur': '11:48',
            'ashar': '14:55',
            'maghrib': '17:52',
            'isya': '19:01',
          },
        },
      });

      final mockClient = MockClient((request) async {
        return http.Response(mockResponse, 200);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      final result = await dataSource.fetchPrayerTimes(cityId: '1101', date: date);

      // Waktu kosong fallback ke 00:00 pada tanggal yang sama
      expect(result.imsak.hour, 0);
      expect(result.imsak.minute, 0);
      expect(result.subuh.hour, 0);
      expect(result.subuh.minute, 0);
      expect(result.dzuhur.hour, 11);
      expect(result.dzuhur.minute, 48);
    });

    test('fetchMonthlyPrayerTimes harus berhasil mengurai seluruh jadwal sholat 1 bulan', () async {
      final mockResponse = json.encode({
        'status': true,
        'data': {
          'id': '1301',
          'lokasi': 'KOTA JAKARTA',
          'jadwal': [
            {
              'tanggal': 'Minggu, 01/11/2026',
              'imsak': '03:59',
              'subuh': '04:09',
              'terbit': '05:23',
              'dhuha': '05:51',
              'dzuhur': '11:40',
              'ashar': '14:55',
              'maghrib': '17:49',
              'isya': '19:00',
              'date': '2026-11-01',
            },
            {
              'tanggal': 'Senin, 02/11/2026',
              'imsak': '03:58',
              'subuh': '04:08',
              'terbit': '05:23',
              'dhuha': '05:51',
              'dzuhur': '11:40',
              'ashar': '14:55',
              'maghrib': '17:49',
              'isya': '19:01',
              'date': '2026-11-02',
            },
          ],
        },
      });

      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/jadwal/1301/2026/11'));
        return http.Response(mockResponse, 200);
      });

      final dataSource = PrayerRemoteDataSource(client: mockClient);
      final list = await dataSource.fetchMonthlyPrayerTimes(
        cityId: '1301',
        year: 2026,
        month: 11,
      );

      expect(list.length, equals(2));
      expect(list[0].cityId, equals('1301'));
      expect(list[0].cityName, equals('JAKARTA'));
      expect(list[0].date, equals(DateTime(2026, 11, 1)));
      expect(list[0].subuh.hour, equals(4));
      expect(list[0].subuh.minute, equals(9));
      expect(list[1].date, equals(DateTime(2026, 11, 2)));
    });
  });
}
