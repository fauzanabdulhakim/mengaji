import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:mengaji/data/repositories/mosque_repository.dart';

void main() {
  group('MosqueRepository Tests', () {
    test('getNearbyMosques harus berhasil mem-parse data masjid dari node dan way', () async {
      final mockJson = json.encode({
        'elements': [
          {
            'type': 'node',
            'id': 101,
            'lat': -6.2000,
            'lon': 106.8166,
            'tags': {
              'name': 'Masjid Agung',
              'religion': 'muslim',
              'amenity': 'place_of_worship',
            },
          },
          {
            'type': 'way',
            'id': 202,
            'center': {'lat': -6.2050, 'lon': 106.8200},
            'tags': {
              'name': 'Musholla Al-Ikhlas',
              'religion': 'muslim',
              'amenity': 'place_of_worship',
            },
          },
        ],
      });

      final mockClient = MockClient((request) async {
        return http.Response(mockJson, 200);
      });

      final repo = MosqueRepository(client: mockClient);
      final mosques = await repo.getNearbyMosques(lat: -6.2, lng: 106.8);

      expect(mosques.length, 2);
      expect(mosques[0].name, 'Masjid Agung');
      expect(mosques[0].lat, -6.2000);
      expect(mosques[0].lng, 106.8166);
      expect(mosques[1].name, 'Musholla Al-Ikhlas');
      expect(mosques[1].lat, -6.2050);
      expect(mosques[1].lng, 106.8200);
    });

    test('getNearbyMosques harus mengembalikan list kosong jika elemen kosong atau null', () async {
      final mockJson = json.encode({'elements': <Map<String, dynamic>>[]});
      final mockClient = MockClient((request) async {
        return http.Response(mockJson, 200);
      });

      final repo = MosqueRepository(client: mockClient);
      final mosques = await repo.getNearbyMosques(lat: -6.2, lng: 106.8);

      expect(mosques, isEmpty);
    });

    test('getNearbyMosques harus fallback ke server mirror saat server pertama 504 / busy', () async {
      int requestCount = 0;
      final mockJson = json.encode({
        'elements': [
          {
            'type': 'node',
            'id': 303,
            'lat': -6.3,
            'lon': 106.9,
            'tags': {'name': 'Masjid An-Nur'},
          },
        ],
      });

      final mockClient = MockClient((request) async {
        requestCount++;
        if (requestCount == 1) {
          // Server primary 504 Gateway Timeout
          return http.Response('Gateway Timeout', 504);
        }
        // Server backup 200 OK
        return http.Response(mockJson, 200);
      });

      final repo = MosqueRepository(client: mockClient);
      final mosques = await repo.getNearbyMosques(lat: -6.3, lng: 106.9);

      expect(requestCount, greaterThan(1));
      expect(mosques.length, 1);
      expect(mosques[0].name, 'Masjid An-Nur');
    });

    test('getNearbyMosques harus melempar exception jika semua mirror server gagal 504', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Gateway Timeout', 504);
      });

      final repo = MosqueRepository(client: mockClient);

      expect(
        () async => await repo.getNearbyMosques(lat: -6.3, lng: 106.9),
        throwsA(isA<Exception>()),
      );
    });

    test('getRoute harus berhasil mem-parse koordinat rute OSRM', () async {
      final mockJson = json.encode({
        'routes': [
          {
            'geometry': {
              'coordinates': [
                [106.8166, -6.2000],
                [106.8180, -6.2020],
                [106.8200, -6.2050],
              ],
            },
          },
        ],
      });

      final mockClient = MockClient((request) async {
        return http.Response(mockJson, 200);
      });

      final repo = MosqueRepository(client: mockClient);
      final route = await repo.getRoute(
        const LatLng(-6.2000, 106.8166),
        const LatLng(-6.2050, 106.8200),
      );

      expect(route.length, 3);
      expect(route[0].latitude, -6.2000);
      expect(route[0].longitude, 106.8166);
      expect(route[2].latitude, -6.2050);
      expect(route[2].longitude, 106.8200);
    });

    test('getRoute harus mengembalikan list kosong jika rute kosong dari OSRM', () async {
      final mockJson = json.encode({'routes': <Map<String, dynamic>>[]});
      final mockClient = MockClient((request) async {
        return http.Response(mockJson, 200);
      });

      final repo = MosqueRepository(client: mockClient);
      final route = await repo.getRoute(
        const LatLng(-6.2000, 106.8166),
        const LatLng(-6.2050, 106.8200),
      );

      expect(route, isEmpty);
    });
  });
}
