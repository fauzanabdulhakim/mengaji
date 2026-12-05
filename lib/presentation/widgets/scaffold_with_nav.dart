import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/notifications/adhan_scheduler_service.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/presentation/viewmodels/dataset_setup_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';
import 'package:mengaji/presentation/views/home/home_screen.dart';
import 'package:mengaji/presentation/views/quran/quran_page.dart';
import 'package:mengaji/presentation/views/schedule/schedule_page.dart';
import 'package:mengaji/presentation/views/settings/settings_page.dart';
import 'package:mengaji/presentation/views/tools/tools_page.dart';

class ScaffoldWithNav extends ConsumerStatefulWidget {
  const ScaffoldWithNav({super.key});

  @override
  ConsumerState<ScaffoldWithNav> createState() => _ScaffoldWithNavState();
}

class _ScaffoldWithNavState extends ConsumerState<ScaffoldWithNav> {
  int _selectedIndex = 0;

  static const _pages = <Widget>[
    HomeScreen(),
    QuranPage(),
    ToolsPage(),
    SchedulePage(),
    SettingsPage(),
  ];

  @override
  void initState() {
    super.initState();

    // Inisialisasi lokasi jadwal sholat sekali saat aplikasi dibuka.
    ref.read(prayerLocationInitializerProvider.future);

    // Sinkronisasi paket OTA Dataset Al-Qur'an 30 Juz dari VPS di latar belakang.
    ref.read(otaDatasetSyncProvider.future);

    // Mulai scheduler adzan
    AdhanSchedulerService.instance.start();
    AppLogger.info('ScaffoldWithNav: scheduler adzan dimulai');

    // Listen perubahan jadwal sholat untuk update scheduler
    ref.listenManual(prayerTimesProvider, (previous, next) {
      next.whenData((times) {
        AppLogger.debug(
          'ScaffoldWithNav: jadwal sholat berubah, update scheduler untuk ${times.cityName}',
        );
        AdhanSchedulerService.instance.updatePrayerTimes(times);
        _schedule30DaysAdhan(times.cityId);
      });
    });

    // Listen perubahan pengaturan notifikasi adzan
    ref.listenManual(adzanNotificationSettingsProvider, (previous, next) {
      AppLogger.debug(
        'ScaffoldWithNav: pengaturan notifikasi adzan berubah, update scheduler',
      );
      AdhanSchedulerService.instance.updateSettings(next);

      // Re-trigger jadwal ulang dengan jadwal sholat saat ini
      final timesAsync = ref.read(prayerTimesProvider);
      timesAsync.whenData((times) {
        AdhanSchedulerService.instance.updatePrayerTimes(times);
        _schedule30DaysAdhan(times.cityId);
      });
    });

    // Load pengaturan awal
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(adzanNotificationSettingsProvider);
      AdhanSchedulerService.instance.updateSettings(settings);
      final timesAsync = ref.read(prayerTimesProvider);
      timesAsync.whenData((times) {
        _schedule30DaysAdhan(times.cityId);
      });
    });
  }

  Future<void> _schedule30DaysAdhan(String cityId) async {
    try {
      final repository = ref.read(prayerRepositoryProvider);
      AppLogger.info(
        'ScaffoldWithNav: Memulai pre-scheduling jadwal adzan 30 hari ke depan untuk kota $cityId',
      );
      final range = await repository.getPrayerTimesForRange(
        cityId: cityId,
        startDate: DateTime.now(),
        days: 30,
      );
      await AdhanSchedulerService.instance.updatePrayerTimesMultiDay(range);
      AppLogger.info(
        'ScaffoldWithNav: Selesai pre-scheduling jadwal adzan 30 hari (${range.length} hari terjadwal)',
      );
    } catch (e, st) {
      AppLogger.error(
        'ScaffoldWithNav: Gagal menjadwalkan adzan 30 hari untuk kota $cityId',
        e,
        st,
      );
    }
  }

  @override
  void dispose() {
    // Hentikan scheduler saat widget di-dispose
    AdhanSchedulerService.instance.stop();
    AppLogger.info('ScaffoldWithNav: scheduler adzan dihentikan');

    super.dispose();
  }

  Future<bool> _handlePopScope(BuildContext context) async {
    // Jika ada adzan yang sedang diputar, tanya apakah ingin menghentikannya
    if (AdhanSchedulerService.instance.isAdhanPlaying) {
      final bool? shouldStop = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Adzan Sedang Diputar'),
            content: const Text(
              'Audio adzan sedang diputar. Apakah Anda ingin menghentikannya dan keluar?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  await AdhanSchedulerService.instance.stopAdhan();
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                },
                child: const Text('Hentikan & Keluar'),
              ),
            ],
          );
        },
      );

      if (shouldStop != true) {
        return false;
      }
    }

    if (!context.mounted) return false;
    final bool? shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar aplikasi'),
          content: const Text('Apakah Anda yakin ingin menutup aplikasi?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );
    return shouldExit ?? false;
  }

  void _onDestinationSelected(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  Widget _buildRailLeading(BuildContext context, bool extended) {
    final cs = Theme.of(context).colorScheme;
    final double logoSize = extended ? 80 : 52;
    final BorderRadius cornerRadius = BorderRadius.circular(extended ? 12 : 8);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        extended ? 16 : 0,
        extended ? 16 : 12,
        extended ? 16 : 0,
        extended ? 24 : 16,
      ),
      child: Container(
        width: logoSize,
        height: logoSize,
        decoration: BoxDecoration(
          shape: BoxShape.rectangle,
          borderRadius: cornerRadius,
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.45),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: cornerRadius,
          child: Image.asset(
            'assets/image/logo.jpg',
            fit: BoxFit.cover,
            semanticLabel: 'Logo Aplikasi Mengaji',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Satu instance IndexedStack dibagikan lintas breakpoint agar state setiap tab
    // tetap terjaga saat rotasi layar atau perubahan ukuran split-screen.
    final Widget pagesBody = IndexedStack(
      index: _selectedIndex,
      children: _pages,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await _handlePopScope(context);
        if (shouldExit && context.mounted) {
          await SystemNavigator.pop();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final metrics = ResponsiveMetrics.fromSize(
            Size(constraints.maxWidth, constraints.maxHeight),
          );
          final useRail = metrics.useNavigationRail;
          final extendedRail = metrics.useExtendedRail;

          return Scaffold(
            body: Row(
              children: [
                if (useRail) ...[
                  SafeArea(
                    right: false,
                    child: NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _onDestinationSelected,
                      extended: extendedRail,
                      minExtendedWidth: LayoutTokens.extendedRailWidth,
                      labelType: extendedRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      leading: _buildRailLeading(context, extendedRail),
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home),
                          label: Text('Beranda'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.menu_book_outlined),
                          selectedIcon: Icon(Icons.menu_book),
                          label: Text('Al-Quran'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.mosque_outlined),
                          selectedIcon: Icon(Icons.mosque),
                          label: Text('Ibadah'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.date_range_outlined),
                          selectedIcon: Icon(Icons.date_range),
                          label: Text('Jadwal'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings),
                          label: Text('Pengaturan'),
                        ),
                      ],
                    ),
                  ),
                  const VerticalDivider(thickness: 1, width: 1),
                ],
                Expanded(child: pagesBody),
              ],
            ),
            bottomNavigationBar: useRail
                ? null
                : NavigationBar(
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _onDestinationSelected,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home),
                        label: 'Beranda',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.menu_book_outlined),
                        selectedIcon: Icon(Icons.menu_book),
                        label: 'Al-Quran',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.mosque_outlined),
                        selectedIcon: Icon(Icons.mosque),
                        label: 'Ibadah',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.date_range_outlined),
                        selectedIcon: Icon(Icons.date_range),
                        label: 'Jadwal',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings),
                        label: 'Pengaturan',
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
