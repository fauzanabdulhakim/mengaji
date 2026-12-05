import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/domain/repositories/prayer_repository.dart';

/// UseCase untuk mengambil jadwal sholat berdasarkan ID lokasi/kota dan tanggal.
class GetPrayerTimesUseCase {
  final PrayerRepository _repository;

  const GetPrayerTimesUseCase(this._repository);

  /// Eksekusi pengambilan jadwal sholat harian.
  Future<PrayerTimes> call({
    required String cityId,
    required DateTime date,
  }) async {
    return _repository.getPrayerTimes(cityId: cityId, date: date);
  }
}
