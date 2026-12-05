import 'package:flutter_riverpod/legacy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreference { system, light, dark }

class AppSettings {
  final AppThemePreference theme;
  final bool showTajweed;
  final double arabicFontSize;

  const AppSettings({
    required this.theme,
    required this.showTajweed,
    this.arabicFontSize = 26.0,
  });

  AppSettings copyWith({
    AppThemePreference? theme,
    bool? showTajweed,
    double? arabicFontSize,
  }) {
    return AppSettings(
      theme: theme ?? this.theme,
      showTajweed: showTajweed ?? this.showTajweed,
      arabicFontSize: arabicFontSize ?? this.arabicFontSize,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier()
    : super(
        const AppSettings(
          theme: AppThemePreference.system,
          showTajweed: true,
          arabicFontSize: 26.0,
        ),
      ) {
    reload();
  }

  static const _prefsThemeKey = 'settings_theme_mode';
  static const _prefsShowTajweedKey = 'settings_show_tajweed';
  static const _prefsArabicFontSizeKey = 'arabic_font_size';

  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt(_prefsThemeKey);
    final showTajweed = prefs.getBool(_prefsShowTajweedKey);
    final arabicFontSize = prefs.getDouble(_prefsArabicFontSizeKey);

    AppThemePreference theme = state.theme;
    if (themeIndex != null &&
        themeIndex >= 0 &&
        themeIndex < AppThemePreference.values.length) {
      theme = AppThemePreference.values[themeIndex];
    }

    state = state.copyWith(
      theme: theme,
      showTajweed: showTajweed ?? state.showTajweed,
      arabicFontSize: arabicFontSize != null
          ? arabicFontSize.clamp(20.0, 44.0)
          : state.arabicFontSize,
    );
  }

  Future<void> setTheme(AppThemePreference theme) async {
    state = state.copyWith(theme: theme);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsThemeKey, theme.index);
    HomeProgressWidgetService.updateTheme();
  }

  Future<void> setShowTajweed(bool value) async {
    state = state.copyWith(showTajweed: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsShowTajweedKey, value);
  }

  Future<void> setArabicFontSize(double size) async {
    final clamped = size.clamp(20.0, 44.0);
    state = state.copyWith(arabicFontSize: clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsArabicFontSizeKey, clamped);
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
      return AppSettingsNotifier();
    });

extension AppThemePreferenceX on AppThemePreference {
  ThemeMode toThemeMode() {
    switch (this) {
      case AppThemePreference.system:
        return ThemeMode.system;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
    }
  }
}
