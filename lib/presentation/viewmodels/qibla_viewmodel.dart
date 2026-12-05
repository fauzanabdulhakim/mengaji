import 'dart:math' as math;

import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mengaji/core/location/device_location_service.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';

const double _kaabaLatitude = 21.4225;
const double _kaabaLongitude = 39.8262;
const double _earthRadiusKm = 6371.0;

class QiblaInfo {
  const QiblaInfo({
    required this.distanceKm,
    required this.bearing,
    required this.cityName,
    required this.locationAccuracyMeters,
  });

  final double distanceKm;
  final double bearing;
  final String? cityName;
  final double? locationAccuracyMeters;
}

final qiblaInfoProvider = StreamProvider<QiblaInfo>((ref) async* {
  final DeviceLocationService deviceLocation = ref.read(
    deviceLocationServiceProvider,
  );

  String? cachedCityName;

  Future<QiblaInfo> buildQiblaInfo(Position position) async {
    cachedCityName ??= await deviceLocation.getCurrentCityName();
    final double distanceKm = _computeDistanceKm(
      position.latitude,
      position.longitude,
    );
    final double bearing = _computeBearing(
      position.latitude,
      position.longitude,
    );
    final double? accuracyMeters = _extractAccuracy(position);

    return QiblaInfo(
      distanceKm: distanceKm,
      bearing: bearing,
      cityName: cachedCityName,
      locationAccuracyMeters: accuracyMeters,
    );
  }

  final Position? initialPosition = await deviceLocation.getCurrentPosition();
  if (initialPosition == null) {
    throw Exception('Tidak dapat mengakses lokasi perangkat');
  }

  yield await buildQiblaInfo(initialPosition);

  await for (final Position position in deviceLocation.getPositionStream()) {
    yield await buildQiblaInfo(position);
  }
});

final qiblaHeadingProvider = StreamProvider<double?>((ref) {
  final Stream<CompassEvent>? stream = FlutterCompass.events;
  return stream?.map((CompassEvent event) => event.heading) ??
      const Stream<double?>.empty();
});

double _computeDistanceKm(double latitude, double longitude) {
  final double lat1 = _degToRad(latitude);
  final double lon1 = _degToRad(longitude);
  final double lat2 = _degToRad(_kaabaLatitude);
  final double lon2 = _degToRad(_kaabaLongitude);

  final double dLat = lat2 - lat1;
  final double dLon = lon2 - lon1;

  final double a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

  return _earthRadiusKm * c;
}

double _computeBearing(double latitude, double longitude) {
  final double lat1 = _degToRad(latitude);
  final double lon1 = _degToRad(longitude);
  final double lat2 = _degToRad(_kaabaLatitude);
  final double lon2 = _degToRad(_kaabaLongitude);

  final double dLon = lon2 - lon1;

  final double y = math.sin(dLon) * math.cos(lat2);
  final double x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

  final double bearingRad = math.atan2(y, x);
  final double bearingDeg = _radToDeg(bearingRad);

  return _normalizeBearing(bearingDeg);
}

double? _extractAccuracy(Position position) {
  final double accuracy = position.accuracy;
  if (accuracy <= 0) {
    return null;
  }
  return accuracy;
}

double _degToRad(double degrees) {
  return degrees * math.pi / 180;
}

double _radToDeg(double radians) {
  return radians * 180 / math.pi;
}

double _normalizeBearing(double degrees) {
  final double normalized = (degrees + 360) % 360;
  return normalized;
}
