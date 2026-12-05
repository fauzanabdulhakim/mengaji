import 'dart:convert';

import 'package:home_widget/home_widget.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeProgressWidgetService {
  HomeProgressWidgetService._();

  static const String _prefsUserNameKey = 'settings_user_name';
  static const String _prefsAvatarPathKey = 'settings_avatar_path';

  static const String _widgetSummaryKey = 'home_progress_summary';
  static const String _widgetProviderName = 'MengajiHomeWidgetProvider';
  static const String _prayerWidgetProvider = 'PrayerWidgetProvider';
  static const String _ayahWidgetProvider = 'AyahWidgetProvider';

  static const String _prayerWidgetDataKey = 'widget_prayer_data';
  static const String _ayahWidgetDataKey = 'widget_ayah_data';

  static Future<Map<String, dynamic>> _loadCurrentPayload() async {
    final stored = await HomeWidget.getWidgetData<String>(
      _widgetSummaryKey,
      defaultValue: '',
    );
    if (stored == null || stored.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(stored);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<void> _savePayload(Map<String, dynamic> payload) async {
    final jsonString = jsonEncode(payload);
    await HomeWidget.saveWidgetData<String>(_widgetSummaryKey, jsonString);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: 'com.zantech.mengaji.$_widgetProviderName',
    );
  }

  /// Update informasi profil + statistik (ayat, surah, streak).
  static Future<void> updateStats({
    required int ayahDone,
    required int surahDone,
    required int dailyStreak,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawName = prefs.getString(_prefsUserNameKey) ?? 'Pengguna';
      final avatarPath = prefs.getString(_prefsAvatarPathKey);
      final userName = rawName.trim().isEmpty ? 'Pengguna' : rawName.trim();
      final themeIndex = prefs.getInt('settings_theme_mode');

      final payload = await _loadCurrentPayload();
      payload['userName'] = userName;
      payload['avatarPath'] = avatarPath;
      payload['ayahDone'] = ayahDone;
      payload['surahDone'] = surahDone;
      payload['dailyStreak'] = dailyStreak;
      if (themeIndex != null) {
        payload['themePreference'] = themeIndex;
      }

      await _savePayload(payload);

      AppLogger.info(
        'HomeProgressWidgetService: berhasil memperbarui statistik widget home',
      );
    } catch (e, st) {
      AppLogger.error(
        'HomeProgressWidgetService: gagal memperbarui statistik widget home',
        e,
        st,
      );
    }
  }

  /// Update informasi bacaan terakhir (judul & deskripsi singkat).
  static Future<void> updateLastReading({
    String? title,
    String? subtitle,
  }) async {
    try {
      final payload = await _loadCurrentPayload();
      payload['lastTitle'] = title ?? '';
      payload['lastSubtitle'] = subtitle ?? '';

      await _savePayload(payload);

      AppLogger.info(
        'HomeProgressWidgetService: berhasil memperbarui bacaan terakhir widget',
      );
    } catch (e, st) {
      AppLogger.error(
        'HomeProgressWidgetService: gagal memperbarui bacaan terakhir widget',
        e,
        st,
      );
    }
  }

  /// Update preferensi tema widget home berdasarkan pengaturan aplikasi.
  static Future<void> updateTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeIndex = prefs.getInt('settings_theme_mode');
      if (themeIndex == null) {
        return;
      }

      final payload = await _loadCurrentPayload();
      payload['themePreference'] = themeIndex;

      await _savePayload(payload);

      AppLogger.info(
        'HomeProgressWidgetService: berhasil memperbarui tema widget home',
      );
    } catch (e, st) {
      AppLogger.error(
        'HomeProgressWidgetService: gagal memperbarui tema widget home',
        e,
        st,
      );
    }
  }

  /// Update widget jadwal sholat
  static Future<void> updatePrayerWidget({
    required String name,
    required String time,
    required String location,
  }) async {
    try {
      final data = {
        'nextPrayerName': name,
        'nextPrayerTime': time,
        'location': location,
      };

      await HomeWidget.saveWidgetData<String>(
        _prayerWidgetDataKey,
        jsonEncode(data),
      );

      await HomeWidget.updateWidget(
        qualifiedAndroidName: 'com.zantech.mengaji.$_prayerWidgetProvider',
      );

      AppLogger.info('HomeWidgetService: updated Prayer Widget');
    } catch (e) {
      AppLogger.error('HomeWidgetService: failed to update Prayer Widget', e);
    }
  }

  /// Update widget ayat hari ini
  static Future<void> updateAyahWidget({
    required String arabic,
    required String translation,
    required String surah,
  }) async {
    try {
      final data = {
        'arabic': arabic,
        'translation': translation,
        'surah': surah,
      };

      await HomeWidget.saveWidgetData<String>(
        _ayahWidgetDataKey,
        jsonEncode(data),
      );

      await HomeWidget.updateWidget(
        qualifiedAndroidName: 'com.zantech.mengaji.$_ayahWidgetProvider',
      );

      AppLogger.info('HomeWidgetService: updated Ayah Widget');
    } catch (e) {
      AppLogger.error('HomeWidgetService: failed to update Ayah Widget', e);
    }
  }
}
