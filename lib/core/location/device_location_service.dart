import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';

class DeviceLocationService {
  Future<bool> _ensurePermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }
    return true;
  }

  Future<Position?> getCurrentPosition() async {
    final allowed = await _ensurePermission();
    if (!allowed) {
      return null;
    }
    try {
      const locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      );
      return await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );
    } on Exception {
      return null;
    }
  }

  Future<String?> getCurrentCityName() async {
    final position = await getCurrentPosition();
    if (position == null) {
      return null;
    }
    try {
      final placemarks = await geocoding.Geocoding().placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) {
        return null;
      }
      final place = placemarks.first;

      // Beberapa provider lokasi di Indonesia mengisi:
      // - locality: "Kecamatan Gubeng"
      // - subAdministrativeArea: "Kota Surabaya"
      // - administrativeArea: "Jawa Timur"
      // Kita ingin mengambil nama di level kota/kabupaten ("Kota ..." / "Kab. ...").
      final candidates = <String?>[
        place.subAdministrativeArea,
        place.locality,
        place.administrativeArea,
      ];

      String? pickCityLikeName() {
        for (final name in candidates) {
          if (name == null || name.isEmpty) continue;
          final lower = name.toLowerCase();
          if (lower.startsWith('kota ')) return name;
          if (lower.startsWith('kab. ')) return name;
          if (lower.startsWith('kabupaten ')) return name;
        }
        return null;
      }

      final cityLike = pickCityLikeName();
      if (cityLike != null && cityLike.isNotEmpty) {
        return cityLike;
      }

      // Fallback: gunakan urutan umum jika pola kota/kabupaten tidak ditemukan.
      return place.subAdministrativeArea ??
          place.locality ??
          place.administrativeArea;
    } on Exception {
      return null;
    }
  }

  Stream<Position> getPositionStream() async* {
    final allowed = await _ensurePermission();
    if (!allowed) {
      yield* const Stream<Position>.empty();
      return;
    }

    try {
      const locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
      );
      yield* Geolocator.getPositionStream(locationSettings: locationSettings);
    } on Exception {
      yield* const Stream<Position>.empty();
    }
  }
}
