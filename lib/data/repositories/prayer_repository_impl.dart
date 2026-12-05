import 'package:adhan/adhan.dart' as adhan_lib;
import 'package:mengaji/data/datasources/remote/prayer_remote_datasource.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/domain/repositories/prayer_repository.dart';

class PrayerRepositoryImpl implements PrayerRepository {
  final PrayerRemoteDataSource remote;

  PrayerRepositoryImpl(this.remote);

  List<PrayerLocation>? _cachedLocations;
  final Map<String, Map<DateTime, PrayerTimes>> _timesCache =
      <String, Map<DateTime, PrayerTimes>>{};

  @override
  Future<List<PrayerLocation>> getAllLocations() async {
    final existing = _cachedLocations;
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    try {
      final locations = await remote.fetchLocations();
      _cachedLocations = locations;
      return locations;
    } catch (_) {
      // Fallback daftar kota utama jika sedang offline
      return const [
        PrayerLocation(id: '1301', name: 'KOTA JAKARTA'),
        PrayerLocation(id: '1204', name: 'KOTA BANDUNG'),
        PrayerLocation(id: '1638', name: 'KOTA SURABAYA'),
        PrayerLocation(id: '1410', name: 'KOTA SEMARANG'),
        PrayerLocation(id: '1107', name: 'KOTA MEDAN'),
        PrayerLocation(id: '2105', name: 'KOTA MAKASSAR'),
      ];
    }
  }

  @override
  Future<PrayerTimes> getPrayerTimes({
    required String cityId,
    required DateTime date,
  }) async {
    final day = DateTime(date.year, date.month, date.day);
    final byCity = _timesCache[cityId];
    final cached = byCity != null ? byCity[day] : null;
    if (cached != null) {
      return cached;
    }

    try {
      final times = await remote.fetchPrayerTimes(cityId: cityId, date: date);
      final map = _timesCache[cityId] ?? <DateTime, PrayerTimes>{};
      map[day] = times;
      _timesCache[cityId] = map;
      return times;
    } catch (_) {
      // Jika remote gagal atau perangkat offline, gunakan kalkulasi astronomis lokal (adhan)
      final offlineTimes = _calculateOfflinePrayerTimes(
        cityId: cityId,
        date: date,
      );
      final map = _timesCache[cityId] ?? <DateTime, PrayerTimes>{};
      map[day] = offlineTimes;
      _timesCache[cityId] = map;
      return offlineTimes;
    }
  }

  @override
  Future<List<PrayerTimes>> getPrayerTimesForRange({
    required String cityId,
    required DateTime startDate,
    int days = 30,
  }) async {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final results = <PrayerTimes>[];

    // Cek bulan-bulan unik yang tercakup dalam rentang hari
    final monthsNeeded = <DateTime>{};
    for (var i = 0; i < days; i++) {
      final target = start.add(Duration(days: i));
      monthsNeeded.add(DateTime(target.year, target.month, 1));
    }

    // Ambil data bulanan untuk mengisi cache
    for (final monthDate in monthsNeeded) {
      try {
        final monthTimes = await remote.fetchMonthlyPrayerTimes(
          cityId: cityId,
          year: monthDate.year,
          month: monthDate.month,
        );
        for (final pt in monthTimes) {
          final ptDate = DateTime(pt.date.year, pt.date.month, pt.date.day);
          final map = _timesCache[cityId] ?? <DateTime, PrayerTimes>{};
          map[ptDate] = pt;
          _timesCache[cityId] = map;
        }
      } catch (_) {
        // Fallback: jika fetch bulanan gagal, kalkulasi offline akan mengisi per hari
      }
    }

    // Kumpulkan hasil untuk tiap hari dalam rentang
    for (var i = 0; i < days; i++) {
      final targetDate = start.add(Duration(days: i));
      final times = await getPrayerTimes(cityId: cityId, date: targetDate);
      results.add(times);
    }

    return results;
  }

  static const _CityCoordinate _defaultCoordinate = _CityCoordinate(
    -6.2088,
    106.8456,
    'KOTA JAKARTA',
  );

  static const Map<String, _CityCoordinate> _knownCityCoordinates = {
    // WIB (Waktu Indonesia Barat)
    '1301': _CityCoordinate(-6.2088, 106.8456, 'KOTA JAKARTA'),
    '1204': _CityCoordinate(-6.9175, 107.6191, 'KOTA BANDUNG'),
    '1638': _CityCoordinate(-7.2575, 112.7521, 'KOTA SURABAYA'),
    '1410': _CityCoordinate(-6.9667, 110.4167, 'KOTA SEMARANG'),
    '1107': _CityCoordinate(3.5952, 98.6722, 'KOTA MEDAN'),
    '1501': _CityCoordinate(-7.7956, 110.3695, 'KOTA YOGYAKARTA'),
    '0102': _CityCoordinate(5.5483, 95.3238, 'KOTA BANDA ACEH'),
    '0801': _CityCoordinate(-2.9909, 104.7565, 'KOTA PALEMBANG'),
    // WITA (Waktu Indonesia Tengah)
    '2105': _CityCoordinate(-5.1477, 119.4327, 'KOTA MAKASSAR'),
    '1701': _CityCoordinate(-8.6705, 115.2126, 'KOTA DENPASAR'),
    '2401': _CityCoordinate(-1.2654, 116.8312, 'KOTA BALIKPAPAN'),
    '2201': _CityCoordinate(1.4748, 124.8428, 'KOTA MANADO'),
    '1901': _CityCoordinate(-3.3194, 114.5908, 'KOTA BANJARMASIN'),
    // WIT (Waktu Indonesia Timur)
    '2601': _CityCoordinate(-3.6547, 128.1906, 'KOTA AMBON'),
    '2701': _CityCoordinate(-2.5337, 140.7181, 'KOTA JAYAPURA'),
    '2501': _CityCoordinate(0.7893, 127.3871, 'KOTA TERNATE'),
  };

  PrayerTimes _calculateOfflinePrayerTimes({
    required String cityId,
    required DateTime date,
  }) {
    final cityCoord = _knownCityCoordinates[cityId] ?? _defaultCoordinate;

    final coordinates = adhan_lib.Coordinates(cityCoord.lat, cityCoord.lng);
    final params = adhan_lib.CalculationMethod.singapore.getParameters();
    params.madhab = adhan_lib.Madhab.shafi;
    final dateComponents = adhan_lib.DateComponents.from(date);
    final pt = adhan_lib.PrayerTimes(coordinates, dateComponents, params);

    return PrayerTimes(
      cityId: cityId,
      cityName: cityCoord.name,
      date: DateTime(date.year, date.month, date.day),
      imsak: pt.fajr.subtract(const Duration(minutes: 10)),
      subuh: pt.fajr,
      terbit: pt.sunrise,
      dhuha: pt.sunrise.add(const Duration(minutes: 25)),
      dzuhur: pt.dhuhr,
      ashar: pt.asr,
      maghrib: pt.maghrib,
      isya: pt.isha,
    );
  }
}

class _CityCoordinate {
  final double lat;
  final double lng;
  final String name;

  const _CityCoordinate(this.lat, this.lng, this.name);
}
