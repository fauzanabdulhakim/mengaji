import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/services/google_drive_service.dart';
import '../../viewmodels/backup_viewmodel.dart';
import '../../viewmodels/user_profile_viewmodel.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const _prefsOnboardingCompletedKey = 'settings_onboarding_completed';

  late final PageController _pageController;
  int _currentPage = 0;
  bool _checkingStatus = true;
  bool _isRestoring = false;
  String? _selectedBackupId;
  AppThemePreference? _selectedTheme;

  static const _googleLogoSvg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/><path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/><path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/><path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>';

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    final prefs = await SharedPreferences.getInstance();
    final completed = prefs.getBool(_prefsOnboardingCompletedKey) ?? false;

    if (!mounted) return;

    if (completed) {
      if (mounted) {
        context.go('/quran');
      }
      return;
    }

    setState(() {
      _checkingStatus = false;
    });

    // Delay sedikit agar UI siap
    Future.microtask(() {
      if (mounted) {
        ref.read(backupViewModelProvider).initialize();
      }
    });
  }

  void _listenToBackupState() {
    ref.listen(backupViewModelProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(next.errorMessage!)));
          ref.read(backupViewModelProvider).clearMessages();
        }
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    setState(() {
      _currentPage = index;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _nextPage() {
    if (_currentPage >= 2) return;
    _goToPage(_currentPage + 1);
  }

  void _previousPage() {
    if (_currentPage <= 0) return;
    _goToPage(_currentPage - 1);
  }

  void _handlePageChanged(int index) {
    setState(() {
      _currentPage = index;
    });
  }

  Future<void> _handleLocationPermission() async {
    try {
      // 1. Cek & Request Permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Izin lokasi diperlukan untuk fitur kiblat & jadwal sholat',
              ),
            ),
          );
        }
        return;
      }

      // 2. Cek Service Lokasi (GPS)
      // Jika service mati, getCurrentPosition() di Android akan memicu
      // dialog resolusi (Play Services) untuk mengaktifkan lokasi
      // tanpa harus membuka pengaturan manual.
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        try {
          // Time limit singkat karena kita hanya butuh trigger dialog/status
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              timeLimit: Duration(seconds: 5),
            ),
          );
        } catch (e) {
          // Abaikan error timeout/cancel, cek status terakhir
        }
      }

      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled && mounted) {
        _nextPage();
      } else if (mounted) {
        // Jika masih mati setelah dialog, tawarkan buka settings manual
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi belum aktif.'),
            action: SnackBarAction(
              label: 'Pengaturan',
              onPressed: Geolocator.openLocationSettings,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error handling location permission: $e');
    }
  }

  void _onPrimaryButtonPressed() {
    if (_currentPage == 2) {
      _completeOnboarding();
    } else if (_currentPage == 0) {
      // Di halaman pertama (Lokasi), tombol utama (Next) mungkin diubah fungsinya?
      // Tapi UI menunjukkan tombol "Izinkan Akses Lokasi" dan "Lewati".
      // Tombol "Selanjutnya" di atas kanan (appbar-like) mungkin perlu logika juga?
      // Cek UI:
      // Row (Children): [Visibility(Back), Spacer, FilledButton(Next/Mulai)]
      // Tombol di bawah (body): FilledButton(Izinkan), TextButton(Lewati)
      //
      // Jika user klik "Selanjutnya" di atas tanpa klik "Izinkan" dulu,
      // mungkin sebaiknya trigger permission check juga?
      // Atau biarkan saja lewat (skip)?
      // Implementasi _onPrimaryButtonPressed asli hanya _nextPage().
      // Mari biarkan tombol atas sebagai "Next" biasa (skip implisit),
      // Tapi tombol tengah "Izinkan" pakai handler baru.
      _nextPage();
    } else {
      _nextPage();
    }
  }

  Future<void> _handleGoogleLogin() async {
    final success = await ref.read(backupViewModelProvider).signIn();
    if (success && mounted) {
      final userMap = ref.read(backupViewModelProvider).userProfile;
      if (userMap != null) {
        await ref
            .read(userProfileProvider.notifier)
            .updateFromGoogle(
              userMap['displayName'] ?? 'Pengguna',
              userMap['photoUrl'],
            );
      }
      _checkBackups();
    }
  }

  Future<void> _checkBackups() async {
    await ref.read(backupViewModelProvider).loadBackupList();
    if (!mounted) return;

    final backups = ref.read(backupViewModelProvider).backupList;
    if (backups.isEmpty) {
      _nextPage();
    } else {
      setState(() {
        _selectedBackupId = backups.first.id;
      });
    }
  }

  Future<void> _handleRestore(String backupId) async {
    setState(() => _isRestoring = true);
    final success = await ref
        .read(backupViewModelProvider)
        .restoreBackup(backupId);
    if (!mounted) return;
    setState(() => _isRestoring = false);

    if (success) {
      // Refresh semua state yang mungkin berubah karena restore
      if (mounted) {
        await ref.read(appSettingsProvider.notifier).reload();
        await ref.read(userProfileProvider.notifier).reload();
      }
      _completeOnboarding();
    }
  }

  Future<void> _setTheme(AppThemePreference theme) async {
    _selectedTheme = theme;
    await ref
        .read<AppSettingsNotifier>(appSettingsProvider.notifier)
        .setTheme(theme);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsOnboardingCompletedKey, true);
    if (!mounted) return;
    context.go('/quran');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Aktifkan listener
    _listenToBackupState();

    if (_checkingStatus) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator(color: cs.primary)),
      );
    }

    final effectiveTheme =
        _selectedTheme ?? ref.watch(appSettingsProvider).theme;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LayoutTokens.maxLandscapeOnboardingWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      Visibility(
                        visible: _currentPage != 0,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: TextButton(
                          onPressed: _previousPage,
                          child: const Text('Sebelumnya'),
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _onPrimaryButtonPressed,
                        child: Text(
                          _currentPage == 2 ? 'Mulai Mengaji' : 'Selanjutnya',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const PageScrollPhysics(),
                onPageChanged: _handlePageChanged,
                children: [
                  _buildLocationStep(context, cs, textTheme),
                  _buildProfileStep(context, cs, textTheme),
                  _buildThemeStep(context, cs, textTheme, effectiveTheme),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                final isActive = index == _currentPage;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isActive ? 10 : 6,
                  height: isActive ? 10 : 6,
                  decoration: BoxDecoration(
                    color: isActive
                        ? cs.primary
                        : cs.primary.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationStep(
    BuildContext context,
    ColorScheme cs,
    TextTheme textTheme,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useLandscapeSplit =
            constraints.maxWidth >= 760 && constraints.maxHeight < 760;

        final illustrationCard = Container(
          height: useLandscapeSplit ? 240 : 220,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                cs.primary.withValues(alpha: 0.08),
                cs.primaryContainer.withValues(alpha: 0.4),
              ],
            ),
          ),
          child: Center(
            child: Icon(
              Icons.mosque,
              size: useLandscapeSplit ? 84 : 72,
              color: cs.onPrimaryContainer,
            ),
          ),
        );

        final textAndActions = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: useLandscapeSplit
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.stretch,
          children: [
            Text(
              'Akurasi Waktu Sholat & Arah Kiblat',
              textAlign: useLandscapeSplit ? TextAlign.start : TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Untuk menampilkan jadwal sholat dan arah kiblat yang akurat, aplikasi memerlukan akses ke lokasi perangkat Anda.',
              textAlign: useLandscapeSplit ? TextAlign.start : TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: useLandscapeSplit ? 260 : double.infinity,
              child: FilledButton(
                onPressed: _handleLocationPermission,
                child: const Text('Izinkan Akses Lokasi'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: useLandscapeSplit ? 260 : double.infinity,
              child: TextButton(
                onPressed: _nextPage,
                child: const Text('Lewati untuk Sekarang'),
              ),
            ),
          ],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 40 > 0
                    ? constraints.maxHeight - 40
                    : 0,
                maxWidth: useLandscapeSplit
                    ? LayoutTokens.maxLandscapeOnboardingWidth
                    : LayoutTokens.maxFormWidth,
              ),
              child: useLandscapeSplit
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 5, child: illustrationCard),
                        const SizedBox(width: 32),
                        Expanded(flex: 6, child: textAndActions),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        illustrationCard,
                        const SizedBox(height: 24),
                        textAndActions,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileStep(
    BuildContext context,
    ColorScheme cs,
    TextTheme textTheme,
  ) {
    final backupState = ref.watch(backupViewModelProvider);
    final isAuthenticated = backupState.isAuthenticated;
    final backupList = backupState.backupList;
    final isLoading = backupState.isLoading;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (_isRestoring) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: cs.primary),
                const SizedBox(height: 24),
                Text(
                  'Sedang memulihkan data...',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (backupState.progress != 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${(backupState.progress * 100).toInt()}%',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 48 > 0
                    ? constraints.maxHeight - 48
                    : 0,
                maxWidth: LayoutTokens.maxFormWidth,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text(
                  'Sinkronisasi Akun',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isAuthenticated
                      ? 'Ditemukan ${backupList.length} data backup dari akun Google Anda.'
                      : 'Login dengan Google untuk menyimpan dan memulihkan progress mengaji Anda.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 48),
                // Tampilkan loading jika sedang loading, terlepas dari status auth
                if (isLoading)
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          'Menghubungkan ke Google...',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  )
                else if (!isAuthenticated) ...[
                  _buildGoogleLoginButton(cs, textTheme, isLoading: false),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: _nextPage,
                    child: Text(
                      'Lewati untuk Sekarang',
                      style: TextStyle(color: cs.secondary),
                    ),
                  ),
                ] else if (backupList.isNotEmpty) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Pilih Data Backup:',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.onSurface.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: cs.outlineVariant.withValues(alpha: 0.5),
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: backupList.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          thickness: 1,
                          color: cs.outlineVariant.withValues(alpha: 0.2),
                        ),
                        itemBuilder: (context, index) {
                          final backup = backupList[index];
                          final isSelected = _selectedBackupId == backup.id;
                          return _buildBackupItem(
                            cs,
                            textTheme,
                            backup,
                            isSelected,
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Restore Data Terpilih'),
                    onPressed: _selectedBackupId != null
                        ? () => _handleRestore(_selectedBackupId!)
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _nextPage,
                    child: const Text('Lanjut Tanpa Restore'),
                  ),
                ] else ...[
                  const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'Tidak ada data backup ditemukan.',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _nextPage,
                    child: const Text('Lanjut'),
                  ),
                ],
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGoogleLoginButton(
    ColorScheme cs,
    TextTheme textTheme, {
    bool isLoading = false,
  }) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : _handleGoogleLogin,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.string(_googleLogoSvg, width: 24, height: 24),
                const SizedBox(width: 16),
                Flexible(
                  child: Text(
                    'Login dengan Google',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackupItem(
    ColorScheme cs,
    TextTheme textTheme,
    BackupMetadata backup,
    bool isSelected,
  ) {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedBackupId = backup.id;
        });
      },
      child: Container(
        color: isSelected
            ? cs.primaryContainer.withValues(alpha: 0.3)
            : Colors.transparent,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? cs.primary : cs.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isSelected ? Icons.check : Icons.cloud_download_outlined,
                color: isSelected ? cs.onPrimary : cs.onSurfaceVariant,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Backup Data',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isSelected ? cs.primary : cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat(
                      'dd MMMM yyyy, HH:mm',
                      'id_ID',
                    ).format(backup.createdAt),
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeStep(
    BuildContext context,
    ColorScheme cs,
    TextTheme textTheme,
    AppThemePreference effectiveTheme,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 48 > 0
                    ? constraints.maxHeight - 48
                    : 0,
                maxWidth: LayoutTokens.maxFormWidth,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Text(
                  'Sesuaikan Tampilan Anda',
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pilih tema aplikasi yang paling nyaman untuk mata saat membaca.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _setTheme(AppThemePreference.light),
                        child: _buildThemePreview(
                          context,
                          cs,
                          textTheme,
                          isSelected:
                              effectiveTheme == AppThemePreference.light,
                          isDark: false,
                          label: 'Terang',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _setTheme(AppThemePreference.dark),
                        child: _buildThemePreview(
                          context,
                          cs,
                          textTheme,
                          isSelected: effectiveTheme == AppThemePreference.dark,
                          isDark: true,
                          label: 'Gelap',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemePreview(
    BuildContext context,
    ColorScheme cs,
    TextTheme textTheme, {
    required bool isSelected,
    required bool isDark,
    required String label,
  }) {
    final cardColor = isDark ? const Color(0xFF1A202C) : cs.surface;
    final borderColor = isSelected ? cs.primary : cs.outlineVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          height: 160,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 8,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 96,
                height: 6,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: textTheme.bodyMedium?.copyWith(
            color: isSelected
                ? cs.primary
                : cs.onSurface.withValues(alpha: 0.8),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
