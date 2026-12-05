import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:mengaji/domain/entities/prayer.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/views/quran/surah_detail_page.dart';
import 'package:mengaji/presentation/widgets/responsive_container.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../core/constants/feature_flags.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _timer;
  late String _recSlotKey;
  final GlobalKey _homeHeaderKey = GlobalKey();
  final GlobalKey _continueReadingKey = GlobalKey();
  final GlobalKey _nextPrayerHomeKey = GlobalKey();
  final GlobalKey _progressSummaryKey = GlobalKey();
  bool _hasStartedHomeTour = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _recSlotKey = _buildRecommendationKey(now);
    // Cek pergantian waktu rekomendasi secara efisien setiap 1 menit tanpa me-rebuild HomeScreen tiap detik
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final current = DateTime.now();
      final key = _buildRecommendationKey(current);
      if (key != _recSlotKey) {
        _recSlotKey = key;
        ref.invalidate(ayahRecommendationProvider);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _buildRecommendationKey(DateTime dt) {
    final bucket = _timeBucket(dt);
    return '${dt.year}-${dt.month}-${dt.day}-$bucket';
  }

  String _timeBucket(DateTime dt) {
    final hour = dt.hour;
    if (hour >= 4 && hour < 6) {
      return 'subuh';
    } else if (hour >= 6 && hour < 11) {
      return 'pagi';
    } else if (hour >= 11 && hour < 15) {
      return 'siang';
    } else if (hour >= 15 && hour < 18) {
      return 'sore';
    } else {
      return 'malam';
    }
  }

  void _startHomeTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedHomeTour) {
      return;
    }
    _hasStartedHomeTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed = prefs.getBool('tour_home_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_home_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _homeHeaderKey,
          _continueReadingKey,
          _nextPrayerHomeKey,
          _progressSummaryKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildHomeTourContainer(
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
    // Jika tour guide dinonaktifkan, langsung return layout tanpa ShowCaseWidget
    if (!kEnableTourGuide) {
      return _buildHomeContent(context);
    }

    // ignore: deprecated_member_use
    return ShowCaseWidget(
      builder: (showcaseContext) {
        _startHomeTourIfNeeded(showcaseContext);
        return _buildHomeContentWithShowcase(context, showcaseContext);
      },
    );
  }

  Widget _buildHomeContent(BuildContext context) {
    final metrics = context.responsive;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: metrics.useTwoPane
                  ? LayoutTokens.maxContentWidth
                  : LayoutTokens.maxReadingWidth,
            ),
            child: Scrollbar(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  metrics.pageMargin,
                  16,
                  metrics.pageMargin,
                  24,
                ),
                child: const AdaptiveTwoPane(
                  breakpoint: 760,
                  primaryFlex: 11,
                  secondaryFlex: 10,
                  primary: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HomeHeader(),
                      SizedBox(height: 16),
                      _ContinueReadingCard(),
                    ],
                  ),
                  secondary: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NextPrayerHomeCard(),
                      SizedBox(height: 16),
                      _ProgressSummaryCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHomeContentWithShowcase(
    BuildContext context,
    BuildContext showcaseContext,
  ) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Showcase.withWidget(
                  key: _homeHeaderKey,
                  container: _buildHomeTourContainer(
                    showcaseContext,
                    title: 'Sapaan & Rekomendasi',
                    description:
                        'Sapaan dan rekomendasi ayat sesuai waktu. Gunakan tombol "Buka ayat" untuk langsung membuka bacaan.',
                    showBack: false,
                  ),
                  child: const _HomeHeader(),
                ),
                const SizedBox(height: 12),
                Showcase.withWidget(
                  key: _continueReadingKey,
                  container: _buildHomeTourContainer(
                    showcaseContext,
                    title: 'Terakhir Dibaca',
                    description:
                        'Menampilkan bacaan terakhir yang kamu simpan. Tekan "Lanjutkan" untuk kembali membaca dari posisi terakhir.',
                    showBack: true,
                  ),
                  child: const _ContinueReadingCard(),
                ),
                const SizedBox(height: 16),
                Showcase.withWidget(
                  key: _nextPrayerHomeKey,
                  container: _buildHomeTourContainer(
                    showcaseContext,
                    title: 'Sholat Berikutnya',
                    description:
                        'Hitungan mundur menuju waktu sholat berikutnya di lokasimu.',
                    showBack: true,
                  ),
                  child: const _NextPrayerHomeCard(),
                ),
                const SizedBox(height: 16),
                Showcase.withWidget(
                  key: _progressSummaryKey,
                  container: _buildHomeTourContainer(
                    showcaseContext,
                    title: 'Ringkasan Progres',
                    description:
                        'Ringkasan progres mengaji: jumlah surah, ayat, dan streak harian.',
                    showBack: true,
                    isLastStep: true,
                  ),
                  child: const _ProgressSummaryCard(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeHeader extends ConsumerStatefulWidget {
  const _HomeHeader();

  @override
  ConsumerState<_HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends ConsumerState<_HomeHeader> {
  String _userName = 'Pengguna';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadName();
  }

  Future<void> _loadName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('settings_user_name');
      if (!mounted) return;
      setState(() {
        _userName = stored != null && stored.isNotEmpty ? stored : 'Pengguna';
      });
    } catch (_) {
      // Abaikan error baca nama, gunakan default.
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rawName = _userName.trim();
    final String displayName;
    if (rawName.isEmpty) {
      displayName = 'Pengguna';
    } else {
      final parts = rawName.split(RegExp(r'\s+'));
      displayName = parts.isNotEmpty ? parts.first : rawName;
    }
    final asyncRec = ref.watch(ayahRecommendationProvider);
    final isFriday = DateTime.now().weekday == DateTime.friday;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isFriday) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.tertiary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.volunteer_activism,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jumat Berkah',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Sunnah membaca Surah Al-Kahfi.',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () async {
                    // Navigate to Surah Al-Kahfi (Surah 18)
                    final repo = await ref.read(quranRepositoryProvider.future);
                    // We assume surahs are cached or can be fetched quickly.
                    // Ideally we should have a provider to get specific surah,
                    // but finding from list is fine for now.
                    final surahs = await repo.getAllSurahs();
                    final kahfi = surahs.firstWhere((s) => s.number == 18);

                    if (context.mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SurahDetailPage(surah: kahfi),
                        ),
                      );
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 0,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Buka'),
                ),
              ],
            ),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                "Assalamu'alaikum, $displayName",
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        asyncRec.when(
          loading: () => _HomeHeaderRecommendationShimmer(textTheme: textTheme),
          error: (err, stack) => Text(
            'Gagal memuat rekomendasi ayat',
            style: textTheme.bodySmall?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          data: (rec) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rekomendasi ayat ${rec.slotLabel}',
                style: textTheme.bodySmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'QS. ${rec.surah.nameTransliteration} ${rec.surah.number}:${rec.ayah.number}',
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  rec.ayah.textUthmani,
                  textAlign: TextAlign.right,
                  style: textTheme.titleMedium?.copyWith(
                    fontFamily: 'Scheherazade',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (rec.ayah.translation != null &&
                  rec.ayah.translation!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text.rich(
                  _buildTranslationSpan(
                    rec.ayah.translation!,
                    textTheme.bodySmall,
                    Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SurahDetailPage(
                        surah: rec.surah,
                        initialAyahNumber: rec.ayah.number,
                      ),
                    ),
                  );
                },
                child: const Text('Buka ayat'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContinueReadingCard extends ConsumerWidget {
  const _ContinueReadingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final asyncBookmarks = ref.watch(lastAyahBookmarksProvider);

    Widget buildEmpty() {
      return Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TERAKHIR DIBACA',
              style: textTheme.labelSmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Belum ada bacaan terakhir',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tambahkan bookmark ayat atau surah untuk menyimpan posisi bacaanmu.',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildShimmer() {
      final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
      final highlight = cs.surface.withValues(alpha: 0.9);
      return Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 90,
                height: 10,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 180,
                height: 16,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 10,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 96,
                    height: 32,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return asyncBookmarks.when(
      loading: () => buildShimmer(),
      error: (err, stack) => buildEmpty(),
      data: (items) {
        if (items.isEmpty) {
          HomeProgressWidgetService.updateLastReading(
            title: null,
            subtitle: null,
          );
          return buildEmpty();
        }
        final b = items.first;
        final surahText =
            'QS. ${b.surah.nameTransliteration} ${b.surah.number}';
        final title = b.ayahNumber > 0
            ? '$surahText:${b.ayahNumber}'
            : surahText;
        final subtitle = b.surah.nameTranslation;

        HomeProgressWidgetService.updateLastReading(
          title: title,
          subtitle: subtitle,
        );

        return Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TERAKHIR DIBACA',
                style: textTheme.labelSmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.7),
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: cs.primary,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Lanjutkan membaca dari posisi terakhir.',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: () async {
                      try {
                        if (!context.mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SurahDetailPage(
                              surah: b.surah,
                              initialAyahNumber:
                                  b.ayahNumber > 0 ? b.ayahNumber : null,
                            ),
                          ),
                        );
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Gagal membuka bacaan terakhir.'),
                          ),
                        );
                      }
                    },
                    child: const Text('Lanjutkan'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NextPrayerHomeCard extends ConsumerStatefulWidget {
  const _NextPrayerHomeCard();

  @override
  ConsumerState<_NextPrayerHomeCard> createState() =>
      _NextPrayerHomeCardState();
}

class _NextPrayerHomeCardState extends ConsumerState<_NextPrayerHomeCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Timer lokal hanya me-rebuild badge countdown pada kartu ini tanpa me-rebuild seluruh HomeScreen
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
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final timesAsync = ref.watch(prayerTimesProvider);

    Widget buildBase({
      required String title,
      required String location,
      required String countdown,
    }) {
      return Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    location,
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      countdown,
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.mosque, size: 42, color: cs.secondary),
          ],
        ),
      );
    }

    Widget buildShimmer() {
      final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
      final highlight = cs.surface.withValues(alpha: 0.9);
      return Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 140,
                      height: 14,
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 120,
                      height: 10,
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 96,
                      height: 28,
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return timesAsync.when(
      loading: () => buildShimmer(),
      error: (err, stack) => buildBase(
        title: 'Gagal memuat jadwal sholat',
        location: '-',
        countdown: '--:--:--',
      ),
      data: (PrayerTimes times) {
        final items = _buildPrayerItems(times);
        final next = _findNextPrayer(items, now);
        final diff = next.time.difference(now);
        final countdown = _formatHms(diff);

        return buildBase(
          title: 'Menuju ${next.label}',
          location: times.cityName,
          countdown: countdown,
        );
      },
    );
  }
}

class _ProgressSummaryCard extends ConsumerWidget {
  const _ProgressSummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final asyncStats = ref.watch(readingProgressStatsProvider);

    Widget buildCard(ReadingProgressStats? stats) {
      const int totalSurahs = 114;
      final int surahDone = stats?.surahBookmarks ?? 0;
      final int ayahDone = stats?.ayahBookmarks ?? 0;
      final int streak = stats?.dailyStreak ?? 0;
      final int clampedSurah = surahDone.clamp(0, totalSurahs);
      final double progress = totalSurahs == 0 ? 0 : clampedSurah / totalSurahs;
      final String percentText = '${(progress * 100).round()}%';

      return Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Ringkasan Progres', style: textTheme.titleMedium),
                Text(
                  percentText,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: cs.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Surah selesai $surahDone dari $totalSurahs',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Ayat selesai $ayahDone',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Streak $streak hari',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildShimmerCard() {
      final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
      final highlight = cs.surface.withValues(alpha: 0.9);
      return Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 140,
                    height: 16,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 16,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                height: 8,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: 200,
                height: 10,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 160,
                height: 10,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      );
    }

    return asyncStats.when(
      loading: () => buildShimmerCard(),
      error: (err, stack) => buildCard(null),
      data: (stats) {
        HomeProgressWidgetService.updateStats(
          ayahDone: stats.ayahBookmarks,
          surahDone: stats.surahBookmarks,
          dailyStreak: stats.dailyStreak,
        );
        return buildCard(stats);
      },
    );
  }
}

class _HomeHeaderRecommendationShimmer extends StatelessWidget {
  final TextTheme textTheme;

  const _HomeHeaderRecommendationShimmer({required this.textTheme});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
    final highlight = cs.surface.withValues(alpha: 0.9);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 150,
            height: 10,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 210,
            height: 14,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            height: 18,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            height: 24,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerItemHome {
  final String id;
  final String label;
  final DateTime time;

  const _PrayerItemHome({
    required this.id,
    required this.label,
    required this.time,
  });
}

List<_PrayerItemHome> _buildPrayerItems(PrayerTimes t) {
  return [
    _PrayerItemHome(id: 'imsak', label: 'Imsak', time: t.imsak),
    _PrayerItemHome(id: 'subuh', label: 'Subuh', time: t.subuh),
    _PrayerItemHome(id: 'terbit', label: 'Terbit', time: t.terbit),
    _PrayerItemHome(id: 'dhuha', label: 'Dhuha', time: t.dhuha),
    _PrayerItemHome(id: 'dzuhur', label: 'Dzuhur', time: t.dzuhur),
    _PrayerItemHome(id: 'ashar', label: 'Ashar', time: t.ashar),
    _PrayerItemHome(id: 'maghrib', label: 'Maghrib', time: t.maghrib),
    _PrayerItemHome(id: 'isya', label: 'Isya', time: t.isya),
  ];
}

_PrayerItemHome _findNextPrayer(List<_PrayerItemHome> items, DateTime now) {
  final future = items.where((e) => e.time.isAfter(now)).toList();
  if (future.isNotEmpty) {
    future.sort((a, b) => a.time.compareTo(b.time));
    return future.first;
  }
  // If no future prayer today, assume next is tomorrow's Subuh.
  // We add 1 day to today's Subuh time.
  final subuh = items.firstWhere(
    (e) => e.id == 'subuh',
    orElse: () => items.first,
  );
  return _PrayerItemHome(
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

InlineSpan _buildTranslationSpan(String text, TextStyle? base, Color color) {
  final baseStyle = (base ?? const TextStyle()).copyWith(color: color);
  final italicStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
  final spans = <TextSpan>[];
  final buffer = StringBuffer();
  var inParen = false;

  void flush() {
    if (buffer.isEmpty) return;
    spans.add(
      TextSpan(
        text: buffer.toString(),
        style: inParen ? baseStyle : italicStyle,
      ),
    );
    buffer.clear();
  }

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == '(') {
      flush();
      inParen = true;
      buffer.write(ch);
    } else if (ch == ')') {
      buffer.write(ch);
      flush();
      inParen = false;
    } else {
      buffer.write(ch);
    }
  }

  flush();

  return TextSpan(children: spans, style: baseStyle);
}
