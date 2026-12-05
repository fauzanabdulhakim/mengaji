import 'package:mengaji/domain/entities/prayer.dart';

/// Kontrak repository untuk jadwal sholat.
abstract class PrayerRepository {
  /// Ambil seluruh daftar kota/kabupaten di Indonesia.
  Future<List<PrayerLocation>> getAllLocations();

  /// Ambil jadwal sholat harian untuk lokasi dan tanggal tertentu.
  Future<PrayerTimes> getPrayerTimes({
    required String cityId,
    required DateTime date,
  });

  /// Ambil jadwal sholat untuk rentang beberapa hari (misal 30 hari ke depan).
  Future<List<PrayerTimes>> getPrayerTimesForRange({
    required String cityId,
    required DateTime startDate,
    int days = 30,
  });
}
