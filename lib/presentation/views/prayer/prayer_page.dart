import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/core/utils/location_name_normalizer.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';
import 'package:mengaji/presentation/widgets/responsive_container.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../core/constants/feature_flags.dart';

class PrayerPage extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const PrayerPage({super.key, this.isEmbedded = false});

  @override
  ConsumerState<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends ConsumerState<PrayerPage> {
  Timer? _timer;
  late DateTime _lastCheckDate;
  final GlobalKey _prayerHeaderKey = GlobalKey();
  final GlobalKey _prayerNextCardKey = GlobalKey();
  final GlobalKey _prayerDateNavKey = GlobalKey();
  final GlobalKey _prayerListKey = GlobalKey();
  bool _hasStartedPrayerTour = false;

  @override
  void initState() {
    super.initState();
    _lastCheckDate = DateTime.now();
    // Cek pergantian hari (midnight) setiap 30 detik tanpa me-rebuild UI tiap detik
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;

      final previous = _lastCheckDate;
      final current = DateTime.now();
      _lastCheckDate = current;

      final prevDate = DateTime(previous.year, previous.month, previous.day);
      final currentDate = DateTime(current.year, current.month, current.day);

      // Jika berganti hari (misalnya lewat tengah malam), otomatis refresh
      // jadwal sholat & penjadwalan notifikasi untuk tanggal hari ini.
      if (!_isSameDate(prevDate, currentDate)) {
        final today = currentDate;
        final selected = ref.read(selectedPrayerDateProvider);

        // Hanya override jika sebelumnya user melihat hari sebelumnya
        // atau memang sudah pada hari ini, agar tidak mengganggu
        // ketika user sedang melihat tanggal lain secara manual.
        if (_isSameDate(selected, prevDate) || _isSameDate(selected, today)) {
          AppLogger.info(
            'Tanggal berubah secara otomatis (midnight), perbarui jadwal sholat & notifikasi untuk hari ini: $today',
          );
          ref.read(selectedPrayerDateProvider.notifier).state = today;
          ref.invalidate(prayerTimesProvider);
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startPrayerTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedPrayerTour) {
      return;
    }
    _hasStartedPrayerTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed = prefs.getBool('tour_prayer_page_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_prayer_page_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _prayerHeaderKey,
          _prayerNextCardKey,
          _prayerDateNavKey,
          _prayerListKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildPrayerTourContainer(
    BuildContext context, {
    required String title,
    required String description,
    required bool showBack,
    bool isLastStep = false,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (showBack)
                TextButton(
                  onPressed: () {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).previous();
                  },
                  child: const Text('Mundur'),
                ),
              if (showBack) const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  if (isLastStep) {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).dismiss();
                  } else {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).next();
                  }
                },
                child: Text(isLastStep ? 'Selesai' : 'Lanjut'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Jika tour guide dinonaktifkan
    if (!kEnableTourGuide) {
      final textTheme = Theme.of(context).textTheme;
      final cs = Theme.of(context).colorScheme;
      final AsyncValue<PrayerTimes> timesAsync = ref.watch(prayerTimesProvider);
      final DateTime selectedDate = ref.watch(selectedPrayerDateProvider);

      final metrics = context.responsive;
      return SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: metrics.useTwoPane
                  ? LayoutTokens.maxContentWidth
                  : LayoutTokens.maxReadingWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    metrics.pageMargin,
                    12,
                    metrics.pageMargin,
                    4,
                  ),
                  child: Row(
                    children: [
                      if (!widget.isEmbedded)
                        Expanded(
                          child: Text(
                            'Jadwal Sholat',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      const SizedBox(width: 8),
                      const _LocationSelector(),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: timesAsync.when(
                    loading: () => const _PrayerPageShimmer(),
                    error: (err, stack) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 40),
                            const SizedBox(height: 8),
                            Text(
                              'Gagal memuat jadwal sholat.\n$err',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(prayerTimesProvider),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (times) {
                      final items = _buildPrayerItems(times);
                      final next = _findNextPrayer(items, DateTime.now());

                      final summaryPane = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _NextPrayerCard(
                            items: items,
                            selectedDate: selectedDate,
                          ),
                          const SizedBox(height: 16),
                          _DateNavigator(selectedDate: selectedDate),
                        ],
                      );

                      final listPane = Container(
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(
                            alpha: 0.35,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: cs.outlineVariant.withValues(alpha: 0.5),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in items)
                              _PrayerRow(
                                id: item.id,
                                label: item.label,
                                timeText: _formatHm(item.time),
                                isHighlighted: item.id == next.id,
                              ),
                          ],
                        ),
                      );

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          metrics.pageMargin,
                          8,
                          metrics.pageMargin,
                          24,
                        ),
                        child: AdaptiveTwoPane(
                          breakpoint: 760,
                          primaryWidth: LayoutTokens.supportingPaneWidth,
                          primary: summaryPane,
                          secondary: listPane,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

    // ignore: deprecated_member_use
    return ShowCaseWidget(
      builder: (showcaseContext) {
        final textTheme = Theme.of(context).textTheme;
        final cs = Theme.of(context).colorScheme;
        final AsyncValue<PrayerTimes> timesAsync = ref.watch(
          prayerTimesProvider,
        );
        final DateTime selectedDate = ref.watch(selectedPrayerDateProvider);

        if (timesAsync.asData != null) {
          _startPrayerTourIfNeeded(showcaseContext);
        }

        return SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Showcase.withWidget(
                key: _prayerHeaderKey,
                container: _buildPrayerTourContainer(
                  showcaseContext,
                  title: 'Judul & Lokasi Jadwal Sholat',
                  description:
                      'Atur kota atau gunakan lokasi terkini agar jadwal sholat yang tampil sesuai lokasimu.',
                  showBack: false,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      if (!widget.isEmbedded)
                        Expanded(
                          child: Text(
                            'Jadwal Sholat',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      const SizedBox(width: 8),
                      const _LocationSelector(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: timesAsync.when(
                  loading: () => const _PrayerPageShimmer(),
                  error: (err, stack) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 40),
                          const SizedBox(height: 8),
                          Text(
                            'Gagal memuat jadwal sholat.\n$err',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () =>
                                ref.invalidate(prayerTimesProvider),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  data: (times) {
                    final items = _buildPrayerItems(times);
                    final next = _findNextPrayer(items, DateTime.now());
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      children: [
                        Showcase.withWidget(
                          key: _prayerNextCardKey,
                          container: _buildPrayerTourContainer(
                            showcaseContext,
                            title: 'Hitungan Mundur Sholat Berikutnya',
                            description:
                                'Kartu ini menampilkan waktu tersisa menuju sholat berikutnya berdasarkan tanggal dan lokasimu.',
                            showBack: true,
                          ),
                          child: _NextPrayerCard(
                            items: items,
                            selectedDate: selectedDate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Showcase.withWidget(
                          key: _prayerDateNavKey,
                          container: _buildPrayerTourContainer(
                            showcaseContext,
                            title: 'Navigator Tanggal',
                            description:
                                'Gunakan panah kiri dan kanan untuk melihat jadwal sholat hari sebelumnya atau sesudahnya.',
                            showBack: true,
                          ),
                          child: _DateNavigator(selectedDate: selectedDate),
                        ),
                        const SizedBox(height: 8),
                        Showcase.withWidget(
                          key: _prayerListKey,
                          container: _buildPrayerTourContainer(
                            showcaseContext,
                            title: 'Daftar Jadwal Harian',
                            description:
                                'Setiap baris menampilkan waktu sholat dan tombol untuk mengatur notifikasi adzan.',
                            showBack: true,
                            isLastStep: true,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(
                                alpha: 0.35,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.5),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: [
                                for (final item in items)
                                  _PrayerRow(
                                    id: item.id,
                                    label: item.label,
                                    timeText: _formatHm(item.time),
                                    isHighlighted: item.id == next.id,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
    );
  }
}

class _PrayerPageShimmer extends StatelessWidget {
  const _PrayerPageShimmer();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
    final highlight = cs.surface.withValues(alpha: 0.9);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          // Kartu next prayer
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 160,
                  height: 14,
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 140,
                  height: 26,
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 190,
                  height: 10,
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 120,
                  height: 10,
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Date navigator skeleton
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: base, shape: BoxShape.circle),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 100,
                    height: 14,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: base, shape: BoxShape.circle),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Card daftar jadwal sholat
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: List.generate(6, (index) {
                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 80,
                        height: 12,
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 12,
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: cs.surface,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationSelector extends ConsumerWidget {
  const _LocationSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final AsyncValue<PrayerTimes> timesAsync = ref.watch(prayerTimesProvider);
    final cityName = timesAsync.maybeWhen(
      data: (t) => t.cityName,
      orElse: () => 'Memuat...',
    );

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: const StadiumBorder(),
      ),
      onPressed: () => _showLocationBottomSheet(context, ref),
      icon: Icon(Icons.location_on_outlined, size: 18, color: cs.primary),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            cityName,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    );
  }

  Future<void> _showLocationBottomSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final rootContext = context;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(
        maxWidth: LayoutTokens.maxBottomSheetWidth,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return FractionallySizedBox(
          heightFactor: 0.85,
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SafeArea(
              top: false,
              child: Consumer(
                builder: (context, listRef, _) {
                  final AsyncValue<List<PrayerLocation>> locationsAsync =
                      listRef.watch(prayerLocationsProvider);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: locationsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, stack) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Gagal memuat daftar kota.\n$err'),
                    ),
                  ),
                  data: (locations) {
                    String searchQuery = '';
                    return StatefulBuilder(
                      builder: (context, setState) {
                        final filtered = searchQuery.isEmpty
                            ? locations
                            : locations
                                  .where(
                                    (loc) => loc.name.toLowerCase().contains(
                                      searchQuery.toLowerCase(),
                                    ),
                                  )
                                  .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Pilih Lokasi',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Tutup',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              decoration: InputDecoration(
                                hintText: 'Cari kota atau kabupaten',
                                prefixIcon: const Icon(Icons.search),
                                filled: true,
                                fillColor: cs.surfaceContainerHighest
                                    .withValues(alpha: 0.35),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: cs.outlineVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: cs.primary,
                                    width: 1.6,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                isDense: true,
                              ),
                              onChanged: (value) {
                                setState(() {
                                  searchQuery = value;
                                });
                              },
                            ),
                            const SizedBox(height: 8),
                            ListTile(
                              leading: const Icon(Icons.my_location),
                              title: const Text('Lokasi Terkini'),
                              subtitle: const Text(
                                'Gunakan lokasi realtime dari perangkat',
                              ),
                              onTap: () async {
                                final prefsRepo = ref.read(
                                  prayerLocationPreferencesRepositoryProvider,
                                );
                                final service = ref.read(
                                  deviceLocationServiceProvider,
                                );
                                final locationsFuture = ref.read(
                                  prayerLocationsProvider.future,
                                );

                                await prefsRepo.clearSavedCityId();

                                AppLogger.debug(
                                  'Mulai deteksi lokasi kota dari device (Lokasi Terkini)',
                                );
                                final cityNameRaw = await service
                                    .getCurrentCityName();
                                AppLogger.debug(
                                  'Nama kota dari device (raw) [Lokasi Terkini]: ${cityNameRaw ?? '-'}',
                                );
                                if (cityNameRaw == null ||
                                    cityNameRaw.isEmpty) {
                                  AppLogger.warning(
                                    'Gagal mendapatkan nama kota dari device untuk Lokasi Terkini',
                                  );
                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                  return;
                                }

                                final normalizedDeviceName =
                                    normalizeLocationName(cityNameRaw);
                                AppLogger.debug(
                                  'Nama kota device (normalized) [Lokasi Terkini]: $normalizedDeviceName',
                                );

                                final locations = await locationsFuture;
                                final lowerDevice = normalizedDeviceName
                                    .toLowerCase();

                                String? detectedId;
                                for (final loc in locations) {
                                  final lowerLoc = loc.name.toLowerCase();
                                  if (lowerLoc == lowerDevice) {
                                    AppLogger.info(
                                      'Kota device cocok (exact) [Lokasi Terkini]: ${loc.name} (id=${loc.id})',
                                    );
                                    detectedId = loc.id;
                                    break;
                                  }
                                }

                                if (detectedId == null) {
                                  for (final loc in locations) {
                                    final lowerLoc = loc.name.toLowerCase();
                                    if (lowerLoc.contains(lowerDevice) ||
                                        lowerDevice.contains(lowerLoc)) {
                                      AppLogger.info(
                                        'Kota device cocok (contains) [Lokasi Terkini]: ${loc.name} (id=${loc.id})',
                                      );
                                      detectedId = loc.id;
                                      break;
                                    }
                                  }
                                }

                                if (detectedId == null) {
                                  AppLogger.warning(
                                    'Tidak ada kota yang cocok dengan nama device [Lokasi Terkini]: $normalizedDeviceName',
                                  );
                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                  return;
                                }

                                ref
                                        .read(
                                          selectedPrayerCityIdProvider.notifier,
                                        )
                                        .state =
                                    detectedId;
                                ref.invalidate(prayerTimesProvider);
                                if (!context.mounted) return;
                                Navigator.of(context).pop();
                              },
                            ),
                            Expanded(
                              child: filtered.isEmpty
                                  ? Center(
                                      child: Text(
                                        'Lokasi tidak ditemukan',
                                        style: textTheme.bodyMedium,
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (context, index) =>
                                          Divider(
                                            height: 1,
                                            color: cs.outlineVariant.withValues(
                                              alpha: 0.4,
                                            ),
                                          ),
                                      itemBuilder: (context, index) {
                                        final loc = filtered[index];
                                        return ListTile(
                                          title: Text(loc.name),
                                          onTap: () async {
                                            final cityIdNotifier = ref.read(
                                              selectedPrayerCityIdProvider
                                                  .notifier,
                                            );
                                            final prefsRepo = ref.read(
                                              prayerLocationPreferencesRepositoryProvider,
                                            );

                                            // Perbarui kota aktif & jadwal
                                            cityIdNotifier.state = loc.id;
                                            ref.invalidate(prayerTimesProvider);

                                            // Tutup bottom sheet
                                            Navigator.of(context).pop();

                                            // Tanyakan apakah ingin menyimpan lokasi
                                            final bool?
                                            save = await showDialog<bool>(
                                              context: rootContext,
                                              builder: (dialogContext) {
                                                return AlertDialog(
                                                  title: const Text(
                                                    'Simpan lokasi?',
                                                  ),
                                                  content: const Text(
                                                    'Lokasi yang dipilih akan digunakan sebagai lokasi default. Apakah Anda ingin menyimpannya?',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () {
                                                        Navigator.of(
                                                          dialogContext,
                                                        ).pop(false);
                                                      },
                                                      child: const Text(
                                                        'Tidak',
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () {
                                                        Navigator.of(
                                                          dialogContext,
                                                        ).pop(true);
                                                      },
                                                      child: const Text(
                                                        'Simpan',
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              },
                                            );

                                            if (save == true) {
                                              await prefsRepo.saveSavedCityId(
                                                loc.id,
                                              );
                                            } else {
                                              await prefsRepo
                                                  .clearSavedCityId();
                                            }
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              );
            },
          ),
        ),
          ),
        );
      },
    );
  }
}

class _NextPrayerCard extends StatefulWidget {
  final List<_PrayerItem> items;
  final DateTime selectedDate;

  const _NextPrayerCard({
    required this.items,
    required this.selectedDate,
  });

  @override
  State<_NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends State<_NextPrayerCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Timer lokal hanya me-rebuild kartu countdown tanpa me-rebuild seluruh layar PrayerPage
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final next = _findNextPrayer(widget.items, now);
    final diff = next.time.difference(now);
    final countdown = _formatHms(diff);
    final isToday = _isSameDate(widget.selectedDate, now);
    final title = 'Menuju Waktu ${next.label}';
    final dateText = _formatFullDateId(widget.selectedDate);
    final secondaryText =
        isToday ? 'Hari ini' : _formatRelativeDate(widget.selectedDate);

    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.bodyMedium?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            countdown,
            style: textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            dateText,
            style: textTheme.bodySmall?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            secondaryText,
            style: textTheme.bodySmall?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateNavigator extends ConsumerWidget {
  final DateTime selectedDate;

  const _DateNavigator({required this.selectedDate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final isToday = _isSameDate(selectedDate, DateTime.now());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () {
              final DateTime prev = selectedDate.subtract(
                const Duration(days: 1),
              );
              ref.read(selectedPrayerDateProvider.notifier).state = prev;
              ref.invalidate(prayerTimesProvider);
            },
            icon: const Icon(Icons.chevron_left),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_today, size: 18, color: cs.onSurface),
              const SizedBox(width: 6),
              Text(
                isToday ? 'Hari Ini' : _formatShortDateId(selectedDate),
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () {
              final DateTime next = selectedDate.add(const Duration(days: 1));
              ref.read(selectedPrayerDateProvider.notifier).state = next;
              ref.invalidate(prayerTimesProvider);
            },
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _PrayerRow extends ConsumerWidget {
  final String id;
  final String label;
  final String timeText;
  final bool isHighlighted;

  const _PrayerRow({
    required this.id,
    required this.label,
    required this.timeText,
    required this.isHighlighted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final Map<String, bool> settings = ref.watch(
      adzanNotificationSettingsProvider,
    );
    final bool isEnabled = settings[id] ?? true;
    final bgColor = isHighlighted
        ? cs.primary.withValues(alpha: 0.16)
        : Colors.transparent;
    final border = isHighlighted
        ? Border.all(color: cs.primary, width: 1.4)
        : null;
    final labelStyle = isHighlighted
        ? textTheme.bodyMedium?.copyWith(
            color: cs.primary,
            fontWeight: FontWeight.w700,
          )
        : textTheme.bodyMedium;
    final timeStyle = isHighlighted
        ? textTheme.bodyMedium?.copyWith(
            color: cs.primary,
            fontWeight: FontWeight.w700,
          )
        : textTheme.bodyMedium;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: border,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: labelStyle),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(timeText, style: timeStyle),
              const SizedBox(width: 4),
              IconButton(
                onPressed: () async {
                  if (isEnabled) {
                    final bool? confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Nonaktifkan Adzan?'),
                        content: Text(
                          'Apakah Anda yakin ingin menonaktifkan notifikasi adzan untuk waktu $label?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Nonaktifkan'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      ref
                          .read(adzanNotificationSettingsProvider.notifier)
                          .toggle(id);
                    }
                  } else {
                    ref
                        .read(adzanNotificationSettingsProvider.notifier)
                        .toggle(id);
                  }
                },
                icon: Icon(
                  isEnabled
                      ? Icons.notifications_active
                      : Icons.notifications_off_outlined,
                  color: isHighlighted || isEnabled
                      ? cs.primary
                      : cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrayerItem {
  final String id;
  final String label;
  final DateTime time;

  const _PrayerItem({
    required this.id,
    required this.label,
    required this.time,
  });
}

List<_PrayerItem> _buildPrayerItems(PrayerTimes t) {
  return [
    _PrayerItem(id: 'imsak', label: 'Imsak', time: t.imsak),
    _PrayerItem(id: 'subuh', label: 'Subuh', time: t.subuh),
    _PrayerItem(id: 'terbit', label: 'Terbit', time: t.terbit),
    _PrayerItem(id: 'dhuha', label: 'Dhuha', time: t.dhuha),
    _PrayerItem(id: 'dzuhur', label: 'Dzuhur', time: t.dzuhur),
    _PrayerItem(id: 'ashar', label: 'Ashar', time: t.ashar),
    _PrayerItem(id: 'maghrib', label: 'Maghrib', time: t.maghrib),
    _PrayerItem(id: 'isya', label: 'Isya', time: t.isya),
  ];
}

_PrayerItem _findNextPrayer(List<_PrayerItem> items, DateTime now) {
  final future = items.where((e) => e.time.isAfter(now)).toList();
  if (future.isNotEmpty) {
    future.sort((a, b) => a.time.compareTo(b.time));
    return future.first;
  }
  // Jika tidak ada jadwal tersisa hari ini (sudah lewat Isya),
  // maka prayer berikutnya adalah Subuh besok hari.
  final subuh = items.firstWhere(
    (e) => e.id == 'subuh',
    orElse: () => items.first,
  );
  return _PrayerItem(
    id: subuh.id,
    label: subuh.label,
    time: subuh.time.add(const Duration(days: 1)),
  );
}

String _formatHms(Duration diff) {
  if (diff.isNegative) diff = Duration.zero;
  final hours = diff.inHours;
  final minutes = diff.inMinutes.remainder(60);
  final seconds = diff.inSeconds.remainder(60);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(hours)}:${two(minutes)}:${two(seconds)}';
}

String _formatHm(DateTime time) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

String _formatFullDateId(DateTime date) {
  const hari = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
  const bulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final h = hari[date.weekday % 7];
  final b = bulan[date.month - 1];
  return '$h, ${date.day} $b ${date.year}';
}

String _formatShortDateId(DateTime date) {
  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final b = bulan[date.month - 1];
  return '${date.day} $b ${date.year}';
}

String _formatRelativeDate(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diffDays = target.difference(today).inDays;
  if (diffDays == 0) return 'Hari ini';
  if (diffDays == 1) return 'Besok';
  if (diffDays == -1) return 'Kemarin';
  if (diffDays > 1) return '$diffDays hari lagi';
  return '${diffDays.abs()} hari yang lalu';
}

bool _isSameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
