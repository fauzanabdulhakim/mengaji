import 'package:flutter/widgets.dart';

/// Kelas ukuran lebar jendela mengikuti standar resmi Material Design 3.
enum WindowWidthClass {
  /// `< 600 dp` — Ponsel portrait atau jendela split-screen sempit.
  compact,

  /// `600 – 839 dp` — Tablet 7" portrait, foldable terbuka, tablet 10"–11" portrait.
  medium,

  /// `840 – 1199 dp` — Tablet 7" landscape, tablet 10" landscape.
  expanded,

  /// `>= 1200 dp` — Tablet 11" landscape (mis. Pixel Tablet 1280x800) & desktop.
  large,
}

/// Kelas ukuran tinggi jendela mengikuti standar resmi Material Design 3.
enum WindowHeightClass {
  /// `< 480 dp` — Ponsel landscape / jendela sangat pendek.
  compact,

  /// `480 – 899 dp` — Tablet 7" landscape (600dp) & 11" landscape (800dp).
  medium,

  /// `>= 900 dp` — Tablet portrait & monitor besar.
  expanded,
}

/// Metrik responsif terpusat (Single Source of Truth) untuk seluruh aplikasi.
class ResponsiveMetrics {
  final double width;
  final double height;
  final WindowWidthClass widthClass;
  final WindowHeightClass heightClass;

  const ResponsiveMetrics({
    required this.width,
    required this.height,
    required this.widthClass,
    required this.heightClass,
  });

  /// Membuat [ResponsiveMetrics] dari ukuran jendela atau constraints tersedia.
  factory ResponsiveMetrics.fromSize(Size size) {
    final w = size.width;
    final h = size.height;
    return ResponsiveMetrics(
      width: w,
      height: h,
      widthClass: w >= 1200
          ? WindowWidthClass.large
          : w >= 840
          ? WindowWidthClass.expanded
          : w >= 600
          ? WindowWidthClass.medium
          : WindowWidthClass.compact,
      heightClass: h >= 900
          ? WindowHeightClass.expanded
          : h >= 480
          ? WindowHeightClass.medium
          : WindowHeightClass.compact,
    );
  }

  /// Membaca metrik jendela secara efisien via [MediaQuery.sizeOf].
  factory ResponsiveMetrics.of(BuildContext context) {
    return ResponsiveMetrics.fromSize(MediaQuery.sizeOf(context));
  }

  /// True jika jendela termasuk kategori ponsel / split-screen sempit (`< 600dp`).
  bool get isCompact => widthClass == WindowWidthClass.compact;

  /// True jika jendela tablet/layar lebar (`>= 600dp`).
  bool get isTabletOrLarger => widthClass != WindowWidthClass.compact;

  /// Gunakan NavigationRail mulai M3 Medium (`>= 600dp`).
  bool get useNavigationRail => widthClass != WindowWidthClass.compact;

  /// Gunakan Extended NavigationRail pada M3 Large (`>= 1200dp`).
  bool get useExtendedRail => widthClass == WindowWidthClass.large;

  /// Aktifkan tata letak 2 panel / 2 kolom mulai M3 Expanded (`>= 840dp`).
  bool get useTwoPane => width >= 840;

  /// True saat ruang vertikal terbatas (mis. tablet 7" landscape `600dp`).
  bool get isShortHeight => height < 680;

  /// True saat cocok untuk split horizontal pada layar fokus (Kiblat, Tasbih, Onboarding).
  bool get useLandscapeSplit => width >= 720 && height < 820;

  /// Margin tepi horizontal standar M3: `16dp` (Compact) vs `24dp` (Medium+).
  double get pageMargin => widthClass == WindowWidthClass.compact ? 16 : 24;

  /// Jarak standar M3 antar panel / kolom.
  double get paneGap => 24;

  /// Padding horizontal halaman siap pakai.
  EdgeInsets get pageHorizontalPadding =>
      EdgeInsets.symmetric(horizontal: pageMargin);
}

/// Extension praktis agar setiap widget bisa mengakses `context.responsive`.
extension ResponsiveContextExtension on BuildContext {
  ResponsiveMetrics get responsive => ResponsiveMetrics.of(this);
}
