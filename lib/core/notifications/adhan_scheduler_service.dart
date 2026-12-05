import 'dart:async';

import 'package:mengaji/core/audio/adhan_audio_service.dart';
import 'package:mengaji/core/notifications/adhan_notification_service.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/domain/entities/prayer.dart';

/// Service untuk mengelola penjadwalan adzan secara otomatis.
/// Mengintegrasikan notifikasi dan audio player.
class AdhanSchedulerService {
  AdhanSchedulerService._internal();

  static final AdhanSchedulerService instance =
      AdhanSchedulerService._internal();

  // Timer untuk cek waktu adzan setiap detik
  Timer? _checkTimer;

  // Data jadwal sholat saat ini
  PrayerTimes? _currentPrayerTimes;

  // Pengaturan notifikasi (id: enabled)
  Map<String, bool> _settings = <String, bool>{};

  // Set untuk melacak adzan yang sudah dipicu hari ini
  final Set<String> _triggeredAdhanToday = <String>{};

  // Tanggal terakhir yang diproses
  DateTime? _lastProcessedDate;

  // Cache data jadwal sholat rentang multi-hari (30 hari)
  List<PrayerTimes>? _cachedRangeTimes;

  bool _isRunning = false;

  /// Mulai scheduler
  void start() {
    if (_isRunning) {
      AppLogger.debug('AdhanSchedulerService: sudah berjalan, skip start');
      return;
    }

    AppLogger.info('AdhanSchedulerService: memulai scheduler');
    _isRunning = true;

    // Jalankan timer setiap detik untuk cek waktu adzan
    _checkTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _checkAdhanTime();
    });
  }

  /// Hentikan scheduler
  void stop() {
    AppLogger.info('AdhanSchedulerService: menghentikan scheduler');
    _checkTimer?.cancel();
    _checkTimer = null;
    _isRunning = false;
  }

  /// Update jadwal sholat yang akan digunakan
  void updatePrayerTimes(PrayerTimes times) {
    AppLogger.debug(
      'AdhanSchedulerService: update jadwal sholat untuk ${times.cityName} tanggal ${times.date}',
    );

    // Cek apakah tanggal berubah
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    if (_lastProcessedDate == null ||
        !_isSameDate(_lastProcessedDate!, todayDate)) {
      // Hari baru, reset triggered adhan
      _triggeredAdhanToday.clear();
      _lastProcessedDate = todayDate;
      AppLogger.info(
        'AdhanSchedulerService: reset triggered adhan untuk hari baru',
      );
    }

    _currentPrayerTimes = times;

    // Jadwalkan notifikasi untuk hari ini
    _scheduleNotifications();
  }

  /// Update jadwal sholat untuk rentang multi-hari (misal 30 hari ke depan)
  Future<void> updatePrayerTimesMultiDay(List<PrayerTimes> timesList) async {
    if (timesList.isEmpty) return;
    _cachedRangeTimes = timesList;

    // Pastikan _currentPrayerTimes terupdate untuk hari ini
    final today = DateTime.now();
    final todayTimes = timesList.firstWhere(
      (t) => _isSameDate(t.date, today),
      orElse: () => timesList.first,
    );
    _currentPrayerTimes = todayTimes;

    AppLogger.info(
      'AdhanSchedulerService: menjadwalkan notifikasi multi-hari untuk ${timesList.length} hari ke depan',
    );
    await AdhanNotificationService.instance.scheduleForDays(
      timesList,
      _settings,
    );
  }

  /// Update pengaturan notifikasi
  void updateSettings(Map<String, bool> settings) {
    AppLogger.debug('AdhanSchedulerService: update pengaturan notifikasi');
    _settings = Map<String, bool>.from(settings);

    // Re-schedule notifikasi dengan pengaturan baru
    _scheduleNotifications();
  }

  /// Jadwalkan notifikasi untuk jadwal sholat saat ini
  Future<void> _scheduleNotifications() async {
    final range = _cachedRangeTimes;
    if (range != null && range.isNotEmpty) {
      await AdhanNotificationService.instance.scheduleForDays(range, _settings);
      return;
    }

    final times = _currentPrayerTimes;
    if (times == null) {
      return;
    }

    AppLogger.debug(
      'AdhanSchedulerService: menjadwalkan notifikasi untuk ${times.cityName}',
    );

    await AdhanNotificationService.instance.scheduleForDay(times, _settings);
  }

  /// Cek apakah sudah waktunya adzan
  void _checkAdhanTime() {
    final times = _currentPrayerTimes;
    if (times == null) {
      return;
    }

    final now = DateTime.now();

    // Pastikan tanggal jadwal sama dengan hari ini
    if (!_isSameDate(times.date, now)) {
      return;
    }

    // Daftar waktu sholat yang perlu dicek
    final entries = <String, DateTime>{
      'imsak': times.imsak,
      'subuh': times.subuh,
      'terbit': times.terbit,
      'dhuha': times.dhuha,
      'dzuhur': times.dzuhur,
      'ashar': times.ashar,
      'maghrib': times.maghrib,
      'isya': times.isya,
    };

    for (final entry in entries.entries) {
      final id = entry.key;
      final time = entry.value;

      // Skip jika sudah dipicu hari ini
      final triggerKey =
          '${times.date.year}-${times.date.month}-${times.date.day}_$id';
      if (_triggeredAdhanToday.contains(triggerKey)) {
        continue;
      }

      // Cek apakah pengaturan mengizinkan
      final enabled = _settings[id] ?? true;
      if (!enabled) {
        continue;
      }

      // Cek apakah sudah waktunya (dalam rentang 2 detik)
      final diffSeconds = time.difference(now).inSeconds;
      if (diffSeconds >= -2 && diffSeconds <= 2) {
        _triggeredAdhanToday.add(triggerKey);
        _triggerAdhan(id, times);
        break; // Hanya trigger satu adzan per cek
      }
    }
  }

  /// Picu adzan (notifikasi + audio)
  Future<void> _triggerAdhan(String id, PrayerTimes times) async {
    AppLogger.info(
      'AdhanSchedulerService: memicu adzan untuk $id di ${times.cityName}',
    );

    // Tampilkan notifikasi langsung
    await AdhanNotificationService.instance.triggerImmediateAdhan(
      times: times,
      id: id,
    );

    // Putar audio adzan
    // Untuk waktu yang bukan waktu sholat wajib (imsak, terbit, dhuha),
    // jangan putar audio adzan penuh
    final shouldPlayFullAdhan = _shouldPlayFullAdhan(id);

    if (shouldPlayFullAdhan) {
      AppLogger.info('AdhanSchedulerService: memutar audio adzan untuk $id');
      await AdhanAudioService.instance.playAdhan(prayerId: id);
    } else {
      AppLogger.debug(
        'AdhanSchedulerService: $id bukan waktu sholat wajib, tidak memutar audio penuh',
      );
    }
  }

  /// Periksa apakah harus memutar audio adzan penuh
  /// Hanya untuk waktu sholat wajib: subuh, dzuhur, ashar, maghrib, isya
  bool _shouldPlayFullAdhan(String id) {
    const fullAdhanTimes = <String>{
      'subuh',
      'dzuhur',
      'ashar',
      'maghrib',
      'isya',
    };
    return fullAdhanTimes.contains(id.toLowerCase());
  }

  /// Hentikan audio adzan yang sedang diputar
  Future<void> stopAdhan() async {
    AppLogger.info('AdhanSchedulerService: menghentikan audio adzan');
    await AdhanAudioService.instance.stop();
  }

  /// Cek apakah audio adzan sedang diputar
  bool get isAdhanPlaying => AdhanAudioService.instance.isPlaying;

  /// Dispose resources
  void dispose() {
    stop();
  }
}

bool _isSameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
