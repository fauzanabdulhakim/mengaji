/// Token ukuran layout terpusat untuk mencegah *stretched UI* pada tablet 7"–11".
abstract final class LayoutTokens {
  /// Lebar maksimal formulir, kartu fokus, dan layar onboarding portrait.
  static const double maxFormWidth = 540;

  /// Lebar maksimal dialog standar Material Design 3.
  static const double maxDialogWidth = 560;

  /// Lebar maksimal modal bottom sheet sesuai spesifikasi Material Design 3 (`640dp`).
  static const double maxBottomSheetWidth = 640;

  /// Lebar maksimal area baca (Al-Qur'an, hasil pencarian ayat, riwayat backup).
  /// Menjaga panjang baris terjemahan tetap nyaman (60–80 karakter/baris).
  static const double maxReadingWidth = 720;

  /// Lebar maksimal container 2 kolom (*Bento* / *Supporting Pane*) pada tablet 10"–11".
  static const double maxContentWidth = 1080;

  /// Lebar maksimal onboarding pada tata letak 2 kolom landscape.
  static const double maxLandscapeOnboardingWidth = 880;

  /// Lebar panel daftar kiri pada *Canonical List-Detail* (Al-Qur'an & Peta Masjid).
  static const double listPaneWidth = 360;

  /// Lebar panel pendukung pada *Supporting Pane* (Jadwal Sholat, Kalender, Pengaturan).
  static const double supportingPaneWidth = 360;

  /// Lebar maksimal banner notifikasi mengambang (Adzan & pengingat atas).
  static const double maxBannerWidth = 480;

  /// Lebar `NavigationRail` mode diperluas (*extended*) pada layar Large (`>= 1200dp`).
  static const double extendedRailWidth = 220;
}
