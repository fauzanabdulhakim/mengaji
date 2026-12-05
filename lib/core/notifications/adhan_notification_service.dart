import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:mengaji/core/audio/adhan_audio_service.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Service untuk mengelola notifikasi jadwal adzan (penjadwalan & pembatalan).
class AdhanNotificationService {
  AdhanNotificationService._internal();

  static final AdhanNotificationService instance =
      AdhanNotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  Future<bool>? _notificationPermissionRequest;

  Future<void> init() async {
    if (_initialized) {
      AppLogger.debug(
        'AdhanNotificationService.init dipanggil, sudah terinisialisasi sebelumnya, lewati',
      );
      return;
    }

    AppLogger.debug(
      'AdhanNotificationService.init: mulai inisialisasi database zona waktu dan plugin notifikasi lokal',
    );

    // Inisialisasi database zona waktu
    tz.initializeTimeZones();
    await _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    _initialized = true;
    AppLogger.info(
      'AdhanNotificationService.init: selesai inisialisasi plugin notifikasi lokal',
    );
  }

  /// Jadwalkan notifikasi adzan untuk semua waktu sholat di satu hari.
  /// Hanya akan menjadwalkan untuk tanggal yang sama dengan hari ini,
  /// dan hanya untuk waktu yang masih di masa depan.
  Future<void> scheduleForDay(
    PrayerTimes times,
    Map<String, bool> settings,
  ) async {
    await init();

    final allowed = await _ensureNotificationPermission();
    if (!allowed) {
      AppLogger.warning(
        'Penjadwalan notifikasi adzan dibatalkan karena izin notifikasi tidak diberikan',
      );
      return;
    }

    // Cek exact alarm permission untuk Android 12+
    final exactAlarmAllowed = await _ensureExactAlarmPermission();
    if (!exactAlarmAllowed) {
      AppLogger.warning(
        'Penjadwalan notifikasi adzan mungkin tidak tepat karena izin exact alarm tidak diberikan',
      );
      // Lanjutkan tetapi dengan peringatan
    }

    // Cek status battery optimization exemption tanpa memunculkan popup paksa secara otomatis
    final batteryExempted = await isBatteryOptimizationExempted();
    if (!batteryExempted) {
      AppLogger.debug(
        'App menggunakan manajemen baterai standar OS (battery optimization aktif).',
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(times.date.year, times.date.month, times.date.day);
    AppLogger.debug(
      'Mulai penjadwalan notifikasi adzan untuk ${times.cityName} tanggal=${times.date.toIso8601String()} sekarang=$now',
    );
    if (targetDate.isBefore(today)) {
      AppLogger.debug(
        'Lewati penjadwalan notifikasi adzan karena tanggal jadwal (${times.date.toIso8601String()}) sudah lewat dari hari ini ($now)',
      );
      return;
    }

    // Batalkan notifikasi yang pernah dijadwalkan untuk tanggal ini,
    // agar tidak terjadi duplikasi ketika jadwal atau pengaturan berubah.
    await _cancelForDate(times.date);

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

      // Cek apakah pengguna mengaktifkan notifikasi untuk jenis ini.
      final enabled = settings[id] ?? true;
      if (!enabled) {
        AppLogger.debug(
          'Notifikasi adzan $id dinonaktifkan di pengaturan, tidak dijadwalkan',
        );
        continue;
      }

      // Lewati waktu yang sudah lewat.
      if (time.isBefore(now)) {
        AppLogger.debug(
          'Notifikasi adzan $id di-skip karena waktu sudah lewat: $time, sekarang=$now',
        );
        continue;
      }

      final notificationId = _buildNotificationId(times.date, id);
      final label = _labelForId(id);

      final bool isSubuh = id == 'subuh';
      final String channelId = isSubuh
          ? 'adhan_subuh_channel'
          : 'adhan_biasa_channel';
      final String channelName = isSubuh ? 'Adzan Subuh' : 'Adzan';
      final String channelDescription = isSubuh
          ? 'Notifikasi adzan Subuh'
          : 'Notifikasi jadwal adzan harian';
      final String soundName = isSubuh ? 'adzan_subuh' : 'adzan_biasa';

      AppLogger.debug(
        'Detail konfigurasi notifikasi adzan $id: time=$time, notificationId=$notificationId, channelId=$channelId, soundResource=$soundName',
      );

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(soundName),
        ongoing: false, // Notifikasi dapat ditutup / swipe
        autoCancel: true, // Tutup otomatis saat diklik
        category: AndroidNotificationCategory.alarm,
        actions: <AndroidNotificationAction>[
          const AndroidNotificationAction(
            'STOP_ADHAN',
            'Stop Adzan',
            icon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
            showsUserInterface: false, // Tidak perlu membuka UI
            cancelNotification: true, // Android OS langsung menutup notifikasi seketika
          ),
        ],
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      );

      AppLogger.info(
        'Jadwalkan notifikasi adzan $id ($label) pada $time, notificationId=$notificationId, channel=$channelId',
      );

      try {
        final scheduled = tz.TZDateTime(
          tz.local,
          time.year,
          time.month,
          time.day,
          time.hour,
          time.minute,
        );
        AppLogger.debug(
          'Panggil zonedSchedule untuk notifikasi adzan $id pada waktu terkonversi (TZ, hh:mm tanpa detik): $scheduled',
        );
        await _plugin.zonedSchedule(
          id: notificationId,
          title: 'Waktu Adzan $label',
          body: 'Sudah masuk waktu $label di ${times.cityName}',
          scheduledDate: scheduled,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: 'adhan_$id',
        );
        AppLogger.info(
          'Berhasil menjadwalkan notifikasi adzan $id ($label) dengan notificationId=$notificationId untuk waktu TZ=$scheduled',
        );
      } catch (e, st) {
        final message = e.toString();
        if (message.contains('exact_alarms_not_permitted')) {
          AppLogger.warning(
            'Exact alarms tidak diizinkan oleh OS (exact_alarms_not_permitted) untuk notifikasi adzan $id ($label), fallback ke inexactAllowWhileIdle',
          );
          try {
            final fallbackScheduled = tz.TZDateTime(
              tz.local,
              time.year,
              time.month,
              time.day,
              time.hour,
              time.minute,
            );
            await _plugin.zonedSchedule(
              id: notificationId,
              title: 'Waktu Adzan $label',
              body: 'Sudah masuk waktu $label di ${times.cityName}',
              scheduledDate: fallbackScheduled,
              notificationDetails: notificationDetails,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
            AppLogger.info(
              'Berhasil menjadwalkan (fallback inexactAllowWhileIdle) notifikasi adzan $id ($label) dengan notificationId=$notificationId untuk waktu TZ=$fallbackScheduled',
            );
          } catch (e2, st2) {
            AppLogger.error(
              'Fallback inexactAllowWhileIdle juga gagal menjadwalkan notifikasi adzan $id pada $time',
              e2,
              st2,
            );
          }
        } else {
          AppLogger.error(
            'Gagal menjadwalkan notifikasi adzan $id pada $time',
            e,
            st,
          );
        }
      }
    }
  }

  /// Jadwalkan notifikasi adzan untuk beberapa hari ke depan (misal rentang 30 hari).
  Future<void> scheduleForDays(
    List<PrayerTimes> timesList,
    Map<String, bool> settings,
  ) async {
    await init();
    AppLogger.info(
      'Mulai penjadwalan multi-hari adzan untuk ${timesList.length} hari ke depan',
    );

    for (final times in timesList) {
      await scheduleForDay(times, settings);
    }
    AppLogger.info(
      'Selesai penjadwalan multi-hari adzan untuk ${timesList.length} hari ke depan',
    );
  }

  Future<void> scheduleDebugTestAdhan({
    Duration offset = const Duration(minutes: 1),
    bool isSubuh = false,
  }) async {
    await init();

    final allowed = await _ensureNotificationPermission();
    if (!allowed) {
      AppLogger.warning(
        'scheduleDebugTestAdhan dibatalkan karena izin notifikasi tidak diberikan',
      );
      return;
    }

    final now = DateTime.now();
    // Bulatkan ke menit (detik & milidetik di-nol-kan), lalu tambah offset.
    final base = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    final scheduledTime = base.add(offset);

    final String label = isSubuh
        ? 'Tes Adzan Subuh (Debug)'
        : 'Tes Adzan (Debug)';
    const int notificationId = 999999;

    final String channelId = isSubuh
        ? 'adhan_subuh_channel'
        : 'adhan_biasa_channel';
    final String channelName = isSubuh ? 'Adzan Subuh' : 'Adzan';
    final String channelDescription = isSubuh
        ? 'Notifikasi adzan Subuh (debug)'
        : 'Notifikasi adzan (debug)';
    final String soundName = isSubuh ? 'adzan_subuh' : 'adzan_biasa';

    AppLogger.info(
      'DEBUG: Jadwalkan notifikasi tes adzan "$label" pada $scheduledTime dengan notificationId=$notificationId, channel=$channelId, sound=$soundName',
    );

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundName),
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'STOP_ADHAN',
          'Stop',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );
    final delay = scheduledTime.difference(DateTime.now());
    if (delay.isNegative) {
      AppLogger.warning(
        'DEBUG: Jadwal tes adzan "$label" sudah lewat (scheduledTime=$scheduledTime), batalkan',
      );
      return;
    }

    AppLogger.debug(
      'DEBUG: Gunakan in-app delay $delay sebelum menampilkan notifikasi tes adzan "$label" dengan show()',
    );

    Future.delayed(delay, () async {
      try {
        await _plugin.show(
          id: notificationId,
          title: 'Tes Notifikasi Adzan',
          body: 'Ini adalah notifikasi tes adzan (debug)',
          notificationDetails: notificationDetails,
        );
        AppLogger.info(
          'DEBUG: Berhasil menampilkan notifikasi tes adzan "$label" (in-app delay + show) dengan notificationId=$notificationId pada waktu sekarang=${DateTime.now()}',
        );
      } catch (e, st) {
        AppLogger.error(
          'DEBUG: Gagal menampilkan notifikasi tes adzan "$label" dengan in-app delay pada scheduledTime=$scheduledTime',
          e,
          st,
        );
      }
    });
  }

  Future<void> triggerImmediateAdhan({
    required PrayerTimes times,
    required String id,
  }) async {
    await init();

    final allowed = await _ensureNotificationPermission();
    if (!allowed) {
      AppLogger.warning(
        'triggerImmediateAdhan dibatalkan karena izin notifikasi tidak diberikan',
      );
      return;
    }

    final label = _labelForId(id);
    final bool isSubuh = id == 'subuh';
    final String channelId = isSubuh
        ? 'adhan_subuh_channel'
        : 'adhan_biasa_channel';
    final String channelName = isSubuh ? 'Adzan Subuh' : 'Adzan';
    final String channelDescription = isSubuh
        ? 'Notifikasi adzan Subuh (langsung, in-app timer)'
        : 'Notifikasi adzan (langsung, in-app timer)';
    final String soundName = isSubuh ? 'adzan_subuh' : 'adzan_biasa';
    final int notificationId = _buildNotificationId(times.date, id);

    AppLogger.info(
      'Tampilkan notifikasi adzan langsung (in-app timer) untuk $id ($label) dengan notificationId=$notificationId, channel=$channelId, sound=$soundName',
    );

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundName),
      ongoing: false,
      autoCancel: true,
      category: AndroidNotificationCategory.alarm,
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'STOP_ADHAN',
          'Stop Adzan',
          icon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.show(
        id: notificationId,
        title: 'Waktu Adzan $label',
        body: 'Sudah masuk waktu $label di ${times.cityName}',
        notificationDetails: notificationDetails,
        payload: 'adhan_$id',
      );
      AppLogger.info(
        'Berhasil menampilkan notifikasi adzan langsung (in-app timer) untuk $id ($label) dengan notificationId=$notificationId',
      );
    } catch (e, st) {
      AppLogger.error(
        'Gagal menampilkan notifikasi adzan langsung (in-app timer) untuk $id pada ${times.date.toIso8601String()}',
        e,
        st,
      );
    }
  }

  Future<void> showDebugImmediateAdhan({bool isSubuh = false}) async {
    await init();

    final allowed = await _ensureNotificationPermission();
    if (!allowed) {
      AppLogger.warning(
        'showDebugImmediateAdhan dibatalkan karena izin notifikasi tidak diberikan',
      );
      return;
    }

    final String label = isSubuh
        ? 'Tes Adzan Subuh (Langsung)'
        : 'Tes Adzan (Langsung)';
    const int notificationId = 999998;

    final String channelId = isSubuh
        ? 'adhan_subuh_channel'
        : 'adhan_biasa_channel';
    final String channelName = isSubuh ? 'Adzan Subuh' : 'Adzan';
    final String channelDescription = isSubuh
        ? 'Notifikasi adzan Subuh (langsung)'
        : 'Notifikasi adzan (langsung)';
    final String soundName = isSubuh ? 'adzan_subuh' : 'adzan_biasa';

    AppLogger.info(
      'DEBUG: Tampilkan notifikasi tes adzan langsung "$label" dengan notificationId=$notificationId, channel=$channelId, sound=$soundName',
    );

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundName),
      ongoing: false,
      autoCancel: true,
      category: AndroidNotificationCategory.alarm,
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'STOP_ADHAN',
          'Stop Adzan',
          icon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.show(
        id: notificationId,
        title: 'Tes Notifikasi Adzan (Langsung)',
        body: 'Ini adalah notifikasi tes adzan (langsung)',
        notificationDetails: notificationDetails,
        payload: 'adhan_debug',
      );
      AppLogger.info(
        'DEBUG: Berhasil menampilkan notifikasi tes adzan langsung "$label" dengan notificationId=$notificationId',
      );
    } catch (e, st) {
      AppLogger.error(
        'DEBUG: Gagal menampilkan notifikasi tes adzan langsung "$label"',
        e,
        st,
      );
    }
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      final String timezoneName = timezoneInfo.identifier;
      AppLogger.debug(
        'Konfigurasi timezone lokal untuk notifikasi adzan: $timezoneName',
      );
      final location = tz.getLocation(timezoneName);
      tz.setLocalLocation(location);
    } catch (e, st) {
      AppLogger.error(
        'Gagal mengkonfigurasi timezone lokal untuk notifikasi adzan, menggunakan default (UTC)',
        e,
        st,
      );
    }
  }

  Future<bool> _ensureNotificationPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return true;
    }
    // Jika sudah ada request yang sedang berjalan, tunggu hasilnya saja.
    final ongoing = _notificationPermissionRequest;
    if (ongoing != null) {
      return ongoing;
    }

    final future = () async {
      final status = await Permission.notification.status;
      AppLogger.debug('Status izin notifikasi awal: $status');
      if (status.isGranted) {
        AppLogger.info('Izin notifikasi sudah diberikan sebelumnya');
        return true;
      }

      // Jika status permanently denied, tidak bisa request lagi
      if (status.isPermanentlyDenied) {
        AppLogger.warning(
          'Izin notifikasi ditolak secara permanen. User perlu mengaktifkannya dari Settings.',
        );
        return false;
      }

      // Request izin baru
      AppLogger.info('Meminta izin notifikasi dari pengguna...');
      final result = await Permission.notification.request();
      AppLogger.debug('Hasil permintaan izin notifikasi: $result');
      return result.isGranted;
    }();

    _notificationPermissionRequest = future;
    try {
      return await future;
    } finally {
      _notificationPermissionRequest = null;
    }
  }

  /// Memastikan izin exact alarm diberikan (Android 12+).
  /// Mengembalikan true jika izin diberikan, atau jika bukan Android,
  /// atau jika API < 31.
  Future<bool> _ensureExactAlarmPermission() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      // Cek apakah izin scheduleExactAlarm sudah diberikan
      final status = await Permission.scheduleExactAlarm.status;
      AppLogger.debug('Status izin exact alarm: $status');

      if (status.isGranted) {
        AppLogger.info('Izin exact alarm sudah diberikan');
        return true;
      }

      // Untuk Android 12+, izin ini diperlukan untuk notifikasi tepat waktu
      // Jika tidak granted, coba request
      if (status.isDenied) {
        AppLogger.info('Meminta izin exact alarm dari pengguna...');
        final result = await Permission.scheduleExactAlarm.request();
        AppLogger.debug('Hasil permintaan izin exact alarm: $result');
        return result.isGranted;
      }

      // Jika permanently denied, user perlu mengaktifkannya manual
      if (status.isPermanentlyDenied) {
        AppLogger.warning(
          'Izin exact alarm ditolak secara permanen. Notifikasi terjadwal mungkin tidak tepat waktu.',
        );
        return false;
      }

      return true;
    } catch (e) {
      // Jika error (misalnya API < 31), anggap izin diberikan
      AppLogger.debug(
        'Error saat mengecek exact alarm permission (mungkin API < 31): $e',
      );
      return true;
    }
  }

  Future<bool> requestNotificationPermission() {
    return _ensureNotificationPermission();
  }

  Future<void> openSystemNotificationSettings() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return;
    }
    AppLogger.info(
      'Buka halaman pengaturan aplikasi di OS untuk mengatur notifikasi adzan',
    );
    await openAppSettings();
  }

  /// Minta exemption dari battery optimization agar notifikasi terjadwal survive app kill.
  /// Mengembalikan true jika sudah diexempt atau berhasil meminta exemption.
  Future<bool> requestBatteryOptimizationExemption() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      AppLogger.debug('Status battery optimization exemption: $status');

      if (status.isGranted) {
        AppLogger.info('App sudah diexempt dari battery optimization');
        return true;
      }

      // Request exemption
      AppLogger.info('Meminta exemption dari battery optimization...');
      final result = await Permission.ignoreBatteryOptimizations.request();
      AppLogger.debug('Hasil request battery optimization exemption: $result');
      return result.isGranted;
    } catch (e) {
      AppLogger.error('Error saat meminta battery optimization exemption: $e');
      return false;
    }
  }

  /// Cek apakah app sudah diexempt dari battery optimization
  Future<bool> isBatteryOptimizationExempted() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      return status.isGranted;
    } catch (e) {
      return false;
    }
  }

  Future<void> _cancelForDate(DateTime date) async {
    final ids = <String>[
      'imsak',
      'subuh',
      'terbit',
      'dhuha',
      'dzuhur',
      'ashar',
      'maghrib',
      'isya',
    ];
    for (final id in ids) {
      final notificationId = _buildNotificationId(date, id);
      AppLogger.debug(
        'Batalkan notifikasi adzan $id dengan notificationId=$notificationId untuk tanggal ${date.toIso8601String()}',
      );
      await _plugin.cancel(id: notificationId);
    }
  }

  /// Membatalkan notifikasi adzan untuk prayerId tertentu pada hari ini.
  Future<void> cancelNotificationForToday(String prayerId) async {
    final now = DateTime.now();
    final notificationId = _buildNotificationId(now, prayerId);
    AppLogger.info(
      'Membatalkan notifikasi adzan $prayerId (id=$notificationId) permintaan manual/stop',
    );
    await _plugin.cancel(id: notificationId);

    // Juga batalkan notifikasi ID 999999/999998 (debug) jika ada, untuk kebersihan
    await _plugin.cancel(id: 999999);
    await _plugin.cancel(id: 999998);
  }

  void _onNotificationResponse(NotificationResponse response) {
    AppLogger.info(
      'Callback notifikasi adzan (foreground) diterima: id=${response.id}, actionId=${response.actionId}, payload=${response.payload}, notificationResponseType=${response.notificationResponseType}, input=${response.input}',
    );

    final rawId = response.id;

    // Hentikan audio dan batalkan notifikasi baik ketika:
    // 1. Tombol STOP_ADHAN diklik (actionId == 'STOP_ADHAN')
    // 2. Notifikasi utama diklik (actionId == null, tapi notifikasi adzan di-tap)
    if (response.actionId == 'STOP_ADHAN') {
      AppLogger.info(
        'Tombol STOP_ADHAN ditekan (foreground), batalkan notifikasi dengan id=$rawId dan menghentikan audio',
      );
    } else {
      // Notifikasi utama diklik (bukan action button)
      AppLogger.info(
        'Notifikasi adzan utama diklik (foreground), batalkan notifikasi dengan id=$rawId dan menghentikan audio',
      );
    }

    // Hentikan audio adzan yang sedang diputar
    AdhanAudioService.instance.stop();

    // Batalkan notifikasi
    if (rawId != null) {
      _plugin.cancel(id: rawId);
    }
  }

  int _buildNotificationId(DateTime date, String prayerId) {
    final base = date.year * 10000 + date.month * 100 + date.day;
    final offset = switch (prayerId) {
      'imsak' => 1,
      'subuh' => 2,
      'terbit' => 3,
      'dhuha' => 4,
      'dzuhur' => 5,
      'ashar' => 6,
      'maghrib' => 7,
      'isya' => 8,
      _ => 99,
    };
    return base * 100 + offset;
  }

  String _labelForId(String id) {
    switch (id) {
      case 'imsak':
        return 'Imsak';
      case 'subuh':
        return 'Subuh';
      case 'terbit':
        return 'Terbit';
      case 'dhuha':
        return 'Dhuha';
      case 'dzuhur':
        return 'Dzuhur';
      case 'ashar':
        return 'Ashar';
      case 'maghrib':
        return 'Maghrib';
      case 'isya':
        return 'Isya';
      default:
        return id;
    }
  }
}

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  AppLogger.info(
    'Callback notifikasi adzan (background) diterima: id=${response.id}, actionId=${response.actionId}, payload=${response.payload}, notificationResponseType=${response.notificationResponseType}, input=${response.input}',
  );

  final rawId = response.id;

  // Hentikan audio dan batalkan notifikasi baik ketika:
  // 1. Tombol STOP_ADHAN diklik (actionId == 'STOP_ADHAN')
  // 2. Notifikasi utama diklik (actionId == null, tapi notifikasi adzan di-tap)
  if (response.actionId == 'STOP_ADHAN') {
    AppLogger.info(
      'Tombol STOP_ADHAN ditekan (background), batalkan notifikasi dengan id=$rawId dan menghentikan audio',
    );
  } else {
    // Notifikasi utama diklik (bukan action button)
    AppLogger.info(
      'Notifikasi adzan utama diklik (background), batalkan notifikasi dengan id=$rawId dan menghentikan audio',
    );
  }

  // Hentikan audio adzan yang sedang diputar (jika ada service aktif)
  try {
    await AdhanAudioService.instance.stop();
  } catch (e) {
    AppLogger.debug('AdhanAudioService.stop di background callback: $e');
  }

  // Batalkan notifikasi dari sistem
  if (rawId != null) {
    try {
      await AdhanNotificationService.instance._plugin.cancel(id: rawId);
    } catch (e) {
      AppLogger.debug('Plugin cancel di background callback: $e');
    }
  }
}
