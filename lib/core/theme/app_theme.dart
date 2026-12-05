import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';

class AppTheme {
  static const Color seed = Color(0xFF13EC49);
  static const Color lightBackground = Color(0xFFF6F8F6);
  static const Color darkBackground = Color(0xFF102215);

  static const Color lightPrimary = Color(0xFF0D8A38); // Kontras tinggi pada tema terang (WCAG AA)
  static const Color darkPrimary = Color(0xFF26E759);  // Terang dan jelas pada tema gelap

  static ThemeData _buildTheme(ColorScheme baseScheme) {
    final isDark = baseScheme.brightness == Brightness.dark;
    final primaryColor = isDark ? darkPrimary : lightPrimary;
    final scheme = baseScheme.copyWith(
      primary: primaryColor,
      secondary: primaryColor,
      onPrimary: isDark ? const Color(0xFF003914) : Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(fontWeight: FontWeight.w500, color: scheme.onSurface),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: scheme.primary,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        constraints: BoxConstraints(maxWidth: LayoutTokens.maxBottomSheetWidth),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: const DialogThemeData(
        constraints: BoxConstraints(maxWidth: LayoutTokens.maxDialogWidth),
      ),
    );
  }

  static ThemeData light(ColorScheme? dynamicScheme) {
    final base =
        (dynamicScheme ??
                ColorScheme.fromSeed(
                  seedColor: seed,
                  brightness: Brightness.light,
                ))
            .copyWith(surface: lightBackground);
    return _buildTheme(base);
  }

  static ThemeData dark(ColorScheme? dynamicScheme) {
    final base =
        (dynamicScheme ??
                ColorScheme.fromSeed(
                  seedColor: seed,
                  brightness: Brightness.dark,
                ))
            .copyWith(surface: darkBackground);
    return _buildTheme(base);
  }
}
