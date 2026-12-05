import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/views/quran/surah_detail_page.dart';
import 'package:mengaji/presentation/views/smart_search/smart_search_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../core/constants/feature_flags.dart';

class QuranPage extends ConsumerStatefulWidget {
  const QuranPage({super.key});

  @override
  ConsumerState<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends ConsumerState<QuranPage> {
  String _searchQuery = '';
  Surah? _selectedSurah;
  final GlobalKey _quranTopBarKey = GlobalKey();
  final GlobalKey _quranSearchKey = GlobalKey();
  final GlobalKey _quranFirstItemKey = GlobalKey();
  bool _hasStartedQuranTour = false;

  void _startQuranTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedQuranTour) {
      return;
    }
    _hasStartedQuranTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed = prefs.getBool('tour_quran_page_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_quran_page_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _quranTopBarKey,
          _quranSearchKey,
          _quranFirstItemKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildQuranTourContainer(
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
    final asyncSurahs = ref.watch(surahListProvider);
    final bookmarkedSurahsAsync = ref.watch(bookmarkedSurahNumbersProvider);
    return asyncSurahs.when(
      loading: () => const _QuranListShimmer(),
      error: (err, stack) => _ErrorState(
        message: 'Gagal memuat daftar surah\n$err',
        onRetry: () => ref.refresh(surahListProvider),
      ),
      data: (surahs) {
        if (surahs.isEmpty) {
          return _EmptyState(onRetry: () => ref.refresh(surahListProvider));
        }

        final filtered = _applySearch(surahs);
        final bookmarkedSet =
            (bookmarkedSurahsAsync.asData?.value ?? const <int>[]).toSet();

        // Jika tour guide dinonaktifkan
        if (!kEnableTourGuide) {
          return SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final useListDetail = constraints.maxWidth >= 840;
                final Surah activeSurah = _selectedSurah ?? surahs.first;

                Widget buildSurahListPane({required bool isTwoPane}) {
                  return Column(
                    children: [
                      _SurahSearchBar(
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value;
                          });
                        },
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: () async {
                            ref.invalidate(quranRepositoryProvider);
                            ref.invalidate(surahListProvider);
                            await ref.read(surahListProvider.future);
                          },
                          child: Scrollbar(
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: filtered.length,
                              separatorBuilder: (context, index) => Divider(
                                height: 0,
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: 0.3),
                              ),
                              itemBuilder: (context, index) {
                                final s = filtered[index];
                                final isSelected =
                                    isTwoPane && activeSurah.number == s.number;
                                return _SurahListItem(
                                  surah: s,
                                  isBookmarked: bookmarkedSet.contains(
                                    s.number,
                                  ),
                                  isSelected: isSelected,
                                  onToggleBookmark: () async {
                                    await _toggleSurahBookmark(s.number);
                                  },
                                  onTap: () {
                                    if (isTwoPane) {
                                      setState(() {
                                        _selectedSurah = s;
                                      });
                                    } else {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              SurahDetailPage(surah: s),
                                        ),
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }

                // Canonical List-Detail Layout pada Tablet 7"–11" Landscape (>= 840dp)
                if (useListDetail) {
                  return Row(
                    children: [
                      SizedBox(
                        width: LayoutTokens.listPaneWidth,
                        child: buildSurahListPane(isTwoPane: true),
                      ),
                      const VerticalDivider(thickness: 1, width: 1),
                      Expanded(
                        child: SurahDetailPage(
                          key: ValueKey('surah_detail_${activeSurah.number}'),
                          surah: activeSurah,
                          isEmbedded: true,
                        ),
                      ),
                    ],
                  );
                }

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LayoutTokens.maxReadingWidth,
                    ),
                    child: buildSurahListPane(isTwoPane: false),
                  ),
                );
              },
            ),
          );
        }

        // ignore: deprecated_member_use
        return ShowCaseWidget(
          builder: (showcaseContext) {
            _startQuranTourIfNeeded(showcaseContext);
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Column(
                    children: [
                      Showcase.withWidget(
                        key: _quranSearchKey,
                        container: _buildQuranTourContainer(
                          showcaseContext,
                          title: 'Pencarian Surah',
                          description:
                              'Gunakan kolom ini untuk mencari surah berdasarkan nama latin, terjemahan, atau nama Arab.',
                          showBack: true,
                        ),
                        child: _SurahSearchBar(
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: () async {
                            ref.invalidate(quranRepositoryProvider);
                            ref.invalidate(surahListProvider);
                            await ref.read(surahListProvider.future);
                          },
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: filtered.length,
                            separatorBuilder: (context, index) => Divider(
                              height: 0,
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant.withValues(alpha: 0.3),
                            ),
                            itemBuilder: (context, index) {
                              final s = filtered[index];
                              Widget row = _SurahListItem(
                                surah: s,
                                isBookmarked: bookmarkedSet.contains(s.number),
                                onToggleBookmark: () async {
                                  await _toggleSurahBookmark(s.number);
                                },
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => SurahDetailPage(surah: s),
                                    ),
                                  );
                                },
                              );

                              if (index == 0) {
                                row = Showcase.withWidget(
                                  key: _quranFirstItemKey,
                                  container: _buildQuranTourContainer(
                                    showcaseContext,
                                    title: 'Daftar Surah',
                                    description:
                                        'Sentuh salah satu surah untuk membuka detailnya. Gunakan ikon bookmark di kanan untuk menandai surah favorit atau progres bacaan.',
                                    showBack: true,
                                    isLastStep: true,
                                  ),
                                  child: row,
                                );
                              }

                              return row;
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Surah> _applySearch(List<Surah> surahs) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return surahs;
    return surahs.where((s) {
      final latin = s.nameTransliteration.toLowerCase();
      final translation = s.nameTranslation.toLowerCase();
      final arabic = s.nameArabic;
      return latin.contains(q) ||
          translation.contains(q) ||
          arabic.contains(_searchQuery);
    }).toList();
  }

  Future<void> _toggleSurahBookmark(int surahNumber) async {
    final repo = await ref.read(quranRepositoryProvider.future);
    await repo.toggleSurahBookmark(surahNumber);
    if (mounted) {
      ref.invalidate(bookmarkedSurahNumbersProvider);
      ref.invalidate(surahBookmarkedProvider(surahNumber));
      ref.invalidate(lastAyahBookmarksProvider);
      ref.invalidate(readingProgressStatsProvider);
      ref.invalidate(bookmarkedAyahsBySurahProvider(surahNumber));
    }
  }
}

class _QuranListShimmer extends StatelessWidget {
  const _QuranListShimmer();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
    final highlight = cs.surface.withValues(alpha: 0.9);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutTokens.maxReadingWidth,
          ),
          child: Column(
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Shimmer.fromColors(
              baseColor: base,
              highlightColor: highlight,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          Expanded(
            child: Shimmer.fromColors(
              baseColor: base,
              highlightColor: highlight,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: 6,
                separatorBuilder: (context, index) => Divider(
                  height: 0,
                  color: cs.outlineVariant.withValues(alpha: 0.3),
                ),
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Badge angka surah
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: base,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Nama surah & terjemahan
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
                                width: 180,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: base,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Nama Arab & jenis wahyu
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 60,
                              height: 18,
                              decoration: BoxDecoration(
                                color: base,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: 50,
                              height: 10,
                              decoration: BoxDecoration(
                                color: base,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 4),
                        // Tombol bookmark
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: base,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

class _SurahSearchBar extends StatelessWidget {
  final ValueChanged<String> onChanged;
  const _SurahSearchBar({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: 52,
        child: Row(
          children: [
            Icon(
              Icons.search,
              color: colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                onChanged: onChanged,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Cari nama surah...',
                  hintStyle: TextStyle(
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  isCollapsed: true,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Temukan Jawaban Tematik Al-Quran',
              icon: Icon(
                Icons.auto_awesome,
                color: colorScheme.primary,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SmartSearchPage(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SurahListItem extends ConsumerWidget {
  final Surah surah;
  final bool isBookmarked;
  final bool isSelected;
  final VoidCallback onToggleBookmark;
  final VoidCallback onTap;

  const _SurahListItem({
    required this.surah,
    required this.isBookmarked,
    this.isSelected = false,
    required this.onToggleBookmark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarkedAyahsAsync = ref.watch(
      bookmarkedAyahsBySurahProvider(surah.number),
    );
    final int bookmarkedAyahCount =
        bookmarkedAyahsAsync.asData?.value.length ?? 0;
    final revelation =
        surah.revelationType.toLowerCase().startsWith('mecc')
            ? 'Makkiyah'
            : 'Madaniyah';
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: isSelected
          ? cs.primaryContainer.withValues(alpha: 0.35)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _SurahNumberBadge(
              number: surah.number,
              bookmarkedAyahCount: bookmarkedAyahCount,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.nameTransliteration,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${surah.nameTranslation} • ${surah.numberOfAyahs} Ayat',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  surah.nameArabic,
                  textAlign: TextAlign.right,
                  style: textTheme.titleLarge?.copyWith(
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  revelation,
                  style: textTheme.labelSmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: Icon(
                isBookmarked
                    ? Icons.bookmark_add_rounded
                    : Icons.bookmark_add_outlined,
                color: isBookmarked
                    ? cs.primary
                    : cs.onSurface.withValues(alpha: 0.5),
              ),
              onPressed: onToggleBookmark,
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _SurahNumberBadge extends StatelessWidget {
  final int number;
  final int bookmarkedAyahCount;

  const _SurahNumberBadge({
    required this.number,
    required this.bookmarkedAyahCount,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary.withValues(alpha: 0.12),
          ),
        ),
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colorScheme.primary, width: 2),
          ),
          alignment: Alignment.center,
          child: Text('$number', style: textTheme.labelLarge),
        ),
        if (bookmarkedAyahCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$bookmarkedAyahCount',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onPrimary,
                  fontSize: 9,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu_book_outlined, size: 48),
            const SizedBox(height: 8),
            const Text(
              'Belum ada data surah yang terbaca dari database.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Silakan muat ulang daftar surah. Jika masalah berlanjut, tutup dan buka kembali aplikasi.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Muat Ulang')),
          ],
        ),
      ),
    );
  }
}
