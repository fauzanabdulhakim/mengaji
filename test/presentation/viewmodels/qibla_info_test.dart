// Test untuk QiblaInfo model

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/presentation/viewmodels/qibla_viewmodel.dart';

void main() {
  group('QiblaInfo', () {
    test('harus membuat instance dengan benar', () {
      const info = QiblaInfo(
        distanceKm: 7853.0,
        bearing: 295.0,
        cityName: 'Jakarta',
        locationAccuracyMeters: 10.0,
      );

      expect(info.distanceKm, 7853.0);
      expect(info.bearing, 295.0);
      expect(info.cityName, 'Jakarta');
      expect(info.locationAccuracyMeters, 10.0);
    });

    test('cityName dan accuracy bisa null', () {
      const info = QiblaInfo(
        distanceKm: 1000.0,
        bearing: 45.0,
        cityName: null,
        locationAccuracyMeters: null,
      );

      expect(info.cityName, isNull);
      expect(info.locationAccuracyMeters, isNull);
    });

    test('bearing harus dalam range 0-360', () {
      const infoNorth = QiblaInfo(
        distanceKm: 1000.0,
        bearing: 0.0,
        cityName: null,
        locationAccuracyMeters: null,
      );

      const infoSouth = QiblaInfo(
        distanceKm: 1000.0,
        bearing: 180.0,
        cityName: null,
        locationAccuracyMeters: null,
      );

      const infoWest = QiblaInfo(
        distanceKm: 1000.0,
        bearing: 270.0,
        cityName: null,
        locationAccuracyMeters: null,
      );

      expect(infoNorth.bearing, greaterThanOrEqualTo(0));
      expect(infoSouth.bearing, lessThan(360));
      expect(infoWest.bearing, 270.0);
    });

    test('distanceKm harus positif', () {
      const info = QiblaInfo(
        distanceKm: 123.45,
        bearing: 90.0,
        cityName: 'Test',
        locationAccuracyMeters: 5.0,
      );

      expect(info.distanceKm, greaterThan(0));
    });
  });
}
