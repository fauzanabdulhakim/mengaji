// Test untuk QiblaViewModel helper functions
// Menguji kalkulasi bearing, distance, dll

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

// Konstanta
const double kaabaLatitude = 21.4225;
const double kaabaLongitude = 39.8262;
const double earthRadiusKm = 6371.0;

// Re-implementasi fungsi untuk testing
double degToRad(double degrees) {
  return degrees * math.pi / 180;
}

double radToDeg(double radians) {
  return radians * 180 / math.pi;
}

double normalizeBearing(double degrees) {
  final double normalized = (degrees + 360) % 360;
  return normalized;
}

double computeDistanceKm(double latitude, double longitude) {
  final double lat1 = degToRad(latitude);
  final double lon1 = degToRad(longitude);
  final double lat2 = degToRad(kaabaLatitude);
  final double lon2 = degToRad(kaabaLongitude);

  final double dLat = lat2 - lat1;
  final double dLon = lon2 - lon1;

  final double a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

  return earthRadiusKm * c;
}

double computeBearing(double latitude, double longitude) {
  final double lat1 = degToRad(latitude);
  final double lon1 = degToRad(longitude);
  final double lat2 = degToRad(kaabaLatitude);
  final double lon2 = degToRad(kaabaLongitude);

  final double dLon = lon2 - lon1;

  final double y = math.sin(dLon) * math.cos(lat2);
  final double x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

  final double bearingRad = math.atan2(y, x);
  final double bearingDeg = radToDeg(bearingRad);

  return normalizeBearing(bearingDeg);
}

void main() {
  group('degToRad', () {
    test('harus mengkonversi 0 derajat ke 0 radian', () {
      expect(degToRad(0), 0);
    });

    test('harus mengkonversi 180 derajat ke pi radian', () {
      expect(degToRad(180), closeTo(math.pi, 0.0001));
    });

    test('harus mengkonversi 90 derajat ke pi/2 radian', () {
      expect(degToRad(90), closeTo(math.pi / 2, 0.0001));
    });

    test('harus mengkonversi 360 derajat ke 2*pi radian', () {
      expect(degToRad(360), closeTo(2 * math.pi, 0.0001));
    });
  });

  group('radToDeg', () {
    test('harus mengkonversi 0 radian ke 0 derajat', () {
      expect(radToDeg(0), 0);
    });

    test('harus mengkonversi pi radian ke 180 derajat', () {
      expect(radToDeg(math.pi), closeTo(180, 0.0001));
    });

    test('harus mengkonversi pi/2 radian ke 90 derajat', () {
      expect(radToDeg(math.pi / 2), closeTo(90, 0.0001));
    });
  });

  group('normalizeBearing', () {
    test('bearing 0-360 harus tetap sama', () {
      expect(normalizeBearing(0), 0);
      expect(normalizeBearing(90), 90);
      expect(normalizeBearing(180), 180);
      expect(normalizeBearing(270), 270);
    });

    test('bearing negatif harus dinormalisasi', () {
      expect(normalizeBearing(-90), 270);
      expect(normalizeBearing(-180), 180);
      expect(normalizeBearing(-270), 90);
    });

    test('bearing > 360 harus dinormalisasi', () {
      expect(normalizeBearing(360), 0);
      expect(normalizeBearing(450), 90);
      expect(normalizeBearing(720), 0);
    });
  });

  group('computeDistanceKm', () {
    test('jarak dari Ka\'bah ke Ka\'bah harus 0', () {
      final distance = computeDistanceKm(kaabaLatitude, kaabaLongitude);
      expect(distance, closeTo(0, 0.001));
    });

    test('jarak dari Jakarta ke Ka\'bah harus dalam range yang wajar', () {
      // Koordinat Jakarta: -6.2088, 106.8456
      final distance = computeDistanceKm(-6.2088, 106.8456);
      // Jarak Jakarta ke Mekah sekitar 7600-8000 km (dengan toleransi)
      expect(distance, greaterThan(7500));
      expect(distance, lessThan(8500));
    });

    test('jarak dari lokasi yang lebih dekat harus lebih kecil', () {
      // Bandingkan Riyadh (lebih dekat) dengan Jakarta
      final distanceRiyadh = computeDistanceKm(24.7136, 46.6753);
      final distanceJakarta = computeDistanceKm(-6.2088, 106.8456);

      expect(distanceRiyadh, lessThan(distanceJakarta));
    });
  });

  group('computeBearing', () {
    test('bearing harus antara 0 dan 360', () {
      // Beberapa lokasi berbeda
      final bearingJakarta = computeBearing(-6.2088, 106.8456);
      final bearingTokyo = computeBearing(35.6762, 139.6503);
      final bearingNewYork = computeBearing(40.7128, -74.0060);

      expect(bearingJakarta, greaterThanOrEqualTo(0));
      expect(bearingJakarta, lessThan(360));

      expect(bearingTokyo, greaterThanOrEqualTo(0));
      expect(bearingTokyo, lessThan(360));

      expect(bearingNewYork, greaterThanOrEqualTo(0));
      expect(bearingNewYork, lessThan(360));
    });

    test('bearing dari Jakarta ke Ka\'bah harus arah barat laut', () {
      // Dari Indonesia, arah kiblat ke barat laut
      final bearing = computeBearing(-6.2088, 106.8456);
      // Bearing dari Jakarta ke Mekah sekitar 290-300 derajat
      expect(bearing, greaterThan(280));
      expect(bearing, lessThan(310));
    });

    test('bearing dari Tokyo harus berbeda dengan Jakarta', () {
      final bearingJakarta = computeBearing(-6.2088, 106.8456);
      final bearingTokyo = computeBearing(35.6762, 139.6503);

      // Bearing dari lokasi yang berbeda seharusnya berbeda
      // Tokyo arah kiblatnya ke barat (sekitar 293)
      // Jakarta arah kiblatnya ke barat laut (sekitar 295)
      // Keduanya berbeda, meskipun tidak terlalu jauh
      expect(bearingTokyo != bearingJakarta, isTrue);
    });
  });
}
