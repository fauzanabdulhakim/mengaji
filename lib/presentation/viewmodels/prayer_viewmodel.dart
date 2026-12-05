import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:mengaji/core/location/device_location_service.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/core/utils/location_name_normalizer.dart';
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:mengaji/data/datasources/remote/prayer_remote_datasource.dart';
import 'package:mengaji/data/repositories/adhan_settings_repository_impl.dart';
import 'package:mengaji/data/repositories/prayer_location_preferences_repository_impl.dart';
import 'package:mengaji/data/repositories/prayer_repository_impl.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/domain/repositories/adhan_settings_repository.dart';
import 'package:mengaji/domain/repositories/prayer_location_preferences_repository.dart';
import 'package:mengaji/domain/repositories/prayer_repository.dart';
import 'package:mengaji/domain/usecases/get_prayer_times_usecase.dart';

final prayerRemoteDataSourceProvider = Provider<PrayerRemoteDataSource>((ref) {
  return PrayerRemoteDataSource();
});

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) {
  final remote = ref.watch(prayerRemoteDataSourceProvider);
  return PrayerRepositoryImpl(remote);
});

final getPrayerTimesUseCaseProvider = Provider<GetPrayerTimesUseCase>((ref) {
  final repo = ref.watch(prayerRepositoryProvider);
  return GetPrayerTimesUseCase(repo);
});

final prayerLocationPreferencesRepositoryProvider =
    Provider<PrayerLocationPreferencesRepository>((ref) {
      return PrayerLocationPreferencesRepositoryImpl();
    });

final deviceLocationServiceProvider = Provider<DeviceLocationService>((ref) {
  return DeviceLocationService();
});

final prayerLocationsProvider = FutureProvider<List<PrayerLocation>>((
  ref,
) async {
  final repo = ref.watch(prayerRepositoryProvider);
  return repo.getAllLocations();
});

/// Inisialisasi lokasi jadwal sholat ketika aplikasi pertama kali berjalan.
///
/// Prioritas:
/// 1. Jika ada lokasi tersimpan di storage, gunakan itu.
/// 2. Jika tidak ada, deteksi kota dari lokasi device dan cocokan dengan daftar kota.
final prayerLocationInitializerProvider = FutureProvider<void>((ref) async {
  final prefsRepo = ref.read(prayerLocationPreferencesRepositoryProvider);
  final cityIdNotifier = ref.read(selectedPrayerCityIdProvider.notifier);

  // 1. Coba gunakan lokasi tersimpan
  try {
    final savedCityId = await prefsRepo.loadSavedCityId();
    if (savedCityId != null && savedCityId.isNotEmpty) {
      AppLogger.info(
        'Inisialisasi lokasi sholat dari storage: cityId=$savedCityId',
      );
      if (cityIdNotifier.state != savedCityId) {
        cityIdNotifier.state = savedCityId;
        ref.invalidate(prayerTimesProvider);
      }
      return;
    }
  } catch (_) {}

  // 2. Deteksi kota dari lokasi device
  final locationService = ref.read(deviceLocationServiceProvider);
  AppLogger.debug(
    'Mulai deteksi lokasi kota dari device (initializer jadwal sholat)',
  );
  final cityNameRaw = await locationService.getCurrentCityName();
  AppLogger.debug(
    'Nama kota dari device (raw) [initializer]: ${cityNameRaw ?? '-'}',
  );
  if (cityNameRaw == null || cityNameRaw.isEmpty) {
    AppLogger.warning('Gagal mendapatkan nama kota dari device [initializer]');
    return;
  }

  final normalizedDeviceName = normalizeLocationName(cityNameRaw);
  AppLogger.debug(
    'Nama kota device (normalized) [initializer]: $normalizedDeviceName',
  );
  final locations = await ref.read(prayerLocationsProvider.future);
  final lowerDevice = normalizedDeviceName.toLowerCase();

  for (final loc in locations) {
    final lowerLoc = loc.name.toLowerCase();
    if (lowerLoc == lowerDevice) {
      AppLogger.info(
        'Kota device cocok (exact) [initializer]: ${loc.name} (id=${loc.id})',
      );
      if (cityIdNotifier.state != loc.id) {
        cityIdNotifier.state = loc.id;
        ref.invalidate(prayerTimesProvider);
      }
      return;
    }
  }

  for (final loc in locations) {
    final lowerLoc = loc.name.toLowerCase();
    if (lowerLoc.contains(lowerDevice) || lowerDevice.contains(lowerLoc)) {
      AppLogger.info(
        'Kota device cocok (contains) [initializer]: ${loc.name} (id=${loc.id})',
      );
      if (cityIdNotifier.state != loc.id) {
        cityIdNotifier.state = loc.id;
        ref.invalidate(prayerTimesProvider);
      }
      return;
    }
  }

  AppLogger.warning(
    'Tidak ada kota yang cocok dengan nama device [initializer]: '
    '$normalizedDeviceName',
  );
});

/// ID kota yang dipilih, default Jakarta (1301) sesuai data API MyQuran.
final selectedPrayerCityIdProvider = StateProvider<String>((ref) {
  return '1301';
});

/// Tanggal jadwal sholat yang ditampilkan, default hari ini.
final selectedPrayerDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final prayerTimesProvider = FutureProvider<PrayerTimes>((ref) async {
  final useCase = ref.watch(getPrayerTimesUseCaseProvider);
  final String cityId = ref.watch(selectedPrayerCityIdProvider);
  final DateTime date = ref.watch(selectedPrayerDateProvider);
  final times = await useCase(cityId: cityId, date: date);

  // Update Widget Jadwal Sholat (hanya jika tanggal hari ini)
  final now = DateTime.now();
  if (date.year == now.year && date.month == now.month && date.day == now.day) {
    try {
      final schedule = {
        'Subuh': times.subuh,
        'Dzuhur': times.dzuhur,
        'Ashar': times.ashar,
        'Maghrib': times.maghrib,
        'Isya': times.isya,
      };

      String nextName = 'Subuh';
      DateTime nextDt = times.subuh; // Default fallback (untuk besok)

      final sorted = schedule.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));

      for (final s in sorted) {
        if (s.value.isAfter(now)) {
          nextName = s.key;
          nextDt = s.value;
          break;
        }
      }

      // Jika tidak ditemukan (sudah lewat Isya), widget akan menampilkan Subuh (default)
      // Idealnya bisa menampilkan "Subuh (Besok)", tapi pakai jam hari ini cukup sebagai estimasi

      final timeStr = DateFormat('HH:mm').format(nextDt);

      HomeProgressWidgetService.updatePrayerWidget(
        name: nextName,
        time: timeStr,
        location: times.cityName,
      );
    } catch (e) {
      AppLogger.error('Gagal update widget sholat dari provider', e);
    }
  }

  return times;
});

final adhanSettingsRepositoryProvider = Provider<AdhanSettingsRepository>((
  ref,
) {
  return AdhanSettingsRepositoryImpl();
});

class AdhanSettingsNotifier extends StateNotifier<Map<String, bool>> {
  AdhanSettingsNotifier(this._repo)
    : super(const <String, bool>{
        'imsak': true,
        'subuh': true,
        'terbit': true,
        'dhuha': true,
        'dzuhur': true,
        'ashar': true,
        'maghrib': true,
        'isya': true,
      }) {
    _load();
  }

  final AdhanSettingsRepository _repo;

  Future<void> _load() async {
    try {
      final loaded = await _repo.loadGlobalSettings();
      state = <String, bool>{...state, ...loaded};
    } catch (_) {
      // Abaikan error baca storage, gunakan default.
    }
  }

  Future<void> toggle(String id) async {
    final current = state;
    final updated = Map<String, bool>.from(current);
    final bool currentValue = current[id] ?? true;
    updated[id] = !currentValue;
    state = updated;
    await _repo.saveGlobalSettings(updated);
  }
}

final adzanNotificationSettingsProvider =
    StateNotifierProvider<AdhanSettingsNotifier, Map<String, bool>>((ref) {
      final repo = ref.watch(adhanSettingsRepositoryProvider);
      return AdhanSettingsNotifier(repo);
    });
