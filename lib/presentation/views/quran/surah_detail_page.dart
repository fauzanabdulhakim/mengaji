import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/utils/app_logger.dart';
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../core/constants/feature_flags.dart';

const List<AudioEdition> _kFallbackAudioEditions = <AudioEdition>[
  AudioEdition(id: 'ar.alafasy', name: 'Mishary Alafasy'),
  AudioEdition(id: 'ar.abdullahbasfar', name: 'Abdullah Basfar'),
  AudioEdition(id: 'ar.abdurrahmaansudais', name: 'Abdurrahman As-Sudais'),
  AudioEdition(id: 'ar.mahermuaiqly', name: 'Maher Al Muaiqly'),
];

enum SurahViewMode { ayat, mushaf }

enum PlaybackSource { none, ayah, surah }

class SurahDetailPage extends ConsumerStatefulWidget {
  final Surah surah;
  final int? initialAyahNumber;
  final bool isEmbedded;

  const SurahDetailPage({
    super.key,
    required this.surah,
    this.initialAyahNumber,
    this.isEmbedded = false,
  });

  @override
  ConsumerState<SurahDetailPage> createState() => _SurahDetailPageState();
}

class _SurahDetailPageState extends ConsumerState<SurahDetailPage> {
  static const String _kPrefsKeyAudioEdition = 'quran_audio_edition_id';
  SurahViewMode _viewMode = SurahViewMode.ayat;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  int? _playingAyahNumber;
  bool _isPlaying = false;
  String _audioEdition = '';
  OverlayEntry? _notificationOverlay;
  Timer? _notificationTimer;
  static const String _audioSurahBase =
      'https://cdn.islamic.network/quran/audio-surah';
  static const List<int> _surahBitrates = <int>[128, 64, 32];
  late final AudioPlayer _audioPlayer;
  String? _currentSourceUrl;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  Timer? _miniPlayerHideTimer;
  Duration _position = Duration.zero;
  Duration? _duration;
  PlaybackSource _playbackSource = PlaybackSource.none;
  int _playbackSession = 0;
  int _playRequestId = 0;
  final GlobalKey _surahAppBarKey = GlobalKey();
  final GlobalKey _viewModeToggleKey = GlobalKey();
  final GlobalKey _searchAyahKey = GlobalKey();
  bool _hasStartedSurahTour = false;

  final ScrollController _ayahScrollController = ScrollController();
  final Map<String, TapGestureRecognizer> _tajweedRecognizers = {};
  final Map<String, String> _ayahAudioUrlCache = {};

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    // Scroll to initial ayah if provided
    if (widget.initialAyahNumber != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 250), () {
          if (mounted) {
            _scrollToAyah(widget.initialAyahNumber!);
          }
        });
      });
    }

    // Catat progres bacaan terakhir saat halaman surah dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recordReadingProgress(widget.initialAyahNumber ?? 1);
    });

    _loadSavedAudioEdition();
    _playerStateSub = _audioPlayer.playerStateStream.listen((state) {
      final effectivePlaying =
          state.playing &&
          state.processingState != ProcessingState.completed &&
          state.processingState != ProcessingState.idle;
      if (effectivePlaying) {
        _miniPlayerHideTimer?.cancel();
      } else if (state.processingState == ProcessingState.completed) {
        final hideSession = _playbackSession;
        _miniPlayerHideTimer?.cancel();
        _miniPlayerHideTimer = Timer(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          final sameSession = _playbackSession == hideSession;
          if (sameSession) {
            debugPrint(
              '[Audio] Mini player auto-hide: '
              'source=$_currentSourceUrl, ayah=$_playingAyahNumber',
            );
            setState(() {
              _playbackSource = PlaybackSource.none;
              _playingAyahNumber = null;
              _position = Duration.zero;
              _duration = null;
              _currentSourceUrl = null;
            });
          }
        });
      }
      if (!mounted) return;
      setState(() {
        _isPlaying = effectivePlaying;
      });
      debugPrint(
        '[Audio] playerState: playing=[32m${state.playing}[39m, '
        'processing=[32m${state.processingState}[39m, '
        'effectivePlaying=[32m$effectivePlaying[39m, '
        'source=[32m$_currentSourceUrl[39m, ayah=[32m$_playingAyahNumber[39m',
      );
    });
    _positionSub = _audioPlayer.positionStream.listen((pos) {
      _position = pos;
    });
    _durationSub = _audioPlayer.durationStream.listen((dur) {
      if (!mounted) return;
      setState(() {
        _duration = dur;
      });
    });
  }

  void _scrollToAyah(int ayahNumber) {
    final index = ayahNumber - 1;
    if (index >= 0 && _ayahScrollController.hasClients) {
      try {
        final maxScroll = _ayahScrollController.position.maxScrollExtent;
        final width = MediaQuery.sizeOf(context).width;
        // Estimasi tinggi kartu ayat lebih pendek pada layar lebar karena baris lebih sedikit
        final estimatedItemExtent = width >= 600 ? 128.0 : 165.0;
        final headerOffset = index == 0 ? 0.0 : 140.0;
        final target = (headerOffset + index * estimatedItemExtent).clamp(
          0.0,
          maxScroll,
        );
        _ayahScrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      } catch (e) {
        debugPrint('Failed to scroll to ayah $ayahNumber: $e');
      }
    }
  }

  Future<void> _loadSavedAudioEdition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kPrefsKeyAudioEdition);
      if (!mounted) return;
      if (saved != null && saved.isNotEmpty) {
        setState(() {
          _audioEdition = saved;
        });
      }
    } catch (_) {
      // Abaikan error pemuatan preferensi, gunakan default bawaan.
    }
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _miniPlayerHideTimer?.cancel();
    _audioPlayer.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _ayahScrollController.dispose();
    for (final r in _tajweedRecognizers.values) {
      r.dispose();
    }
    _tajweedRecognizers.clear();
    super.dispose();
  }

  void _startSurahTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedSurahTour) {
      return;
    }
    _hasStartedSurahTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed = prefs.getBool('tour_surah_detail_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_surah_detail_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _surahAppBarKey,
          _viewModeToggleKey,
          _searchAyahKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildSurahTourContainer(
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
    final surah = widget.surah;
    final ayahsAsync = ref.watch(ayahListBySurahProvider(surah.number));
    final bookmarksAsync = ref.watch(
      bookmarkedAyahsBySurahProvider(surah.number),
    );
    final surahBookmarkAsync = ref.watch(surahBookmarkedProvider(surah.number));
    final isSurahBookmarked = surahBookmarkAsync.asData?.value ?? false;

    return ayahsAsync.when(
      loading: () => Scaffold(
        appBar: _buildAppBar(context, surah, null, isSurahBookmarked),
        body: const _SurahDetailShimmer(),
      ),
      error: (err, stack) => Scaffold(
        appBar: _buildAppBar(context, surah, null, isSurahBookmarked),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40),
                const SizedBox(height: 8),
                Text(
                  'Gagal memuat ayat untuk surah ${surah.number}\n$err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      ref.refresh(ayahListBySurahProvider(surah.number)),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (ayahs) {
        if (ayahs.isEmpty) {
          return Scaffold(
            appBar: _buildAppBar(context, surah, null, isSurahBookmarked),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_outlined, size: 48),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada data ayat untuk surah ${surah.number}.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final juzSet = ayahs.map((a) => a.juzNumber).toSet().toList()..sort();
        String? subtitle;
        if (juzSet.isNotEmpty) {
          final firstJ = juzSet.first + 1;
          final lastJ = juzSet.last + 1;
          if (firstJ == lastJ) {
            subtitle = 'Juz $firstJ • ${surah.numberOfAyahs} Ayat';
          } else {
            subtitle = 'Juz $firstJ–$lastJ • ${surah.numberOfAyahs} Ayat';
          }
        }
        final filteredAyahs = _applySearch(ayahs);
        final bookmarkedAyahs = (bookmarksAsync.asData?.value ?? const <int>[])
            .toSet();

        // Jika tour guide dinonaktifkan
        if (!kEnableTourGuide) {
          final headerWidget = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildViewModeToggle(context),
              _buildBismillah(context),
              _buildSearchBar(context),
            ],
          );

          return Scaffold(
            appBar: _buildAppBar(
              context,
              surah,
              subtitle,
              isSurahBookmarked,
              enableTour: false,
            ),
            body: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LayoutTokens.maxReadingWidth,
                    ),
                    child: _viewMode == SurahViewMode.ayat
                        ? _buildAyahList(
                            context,
                            ayahs,
                            filteredAyahs,
                            bookmarkedAyahs,
                            headerWidget: headerWidget,
                          )
                        : _buildMushafView(
                            context,
                            filteredAyahs,
                            headerWidget: headerWidget,
                          ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) {
                    final slideAnimation =
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        );
                    return SlideTransition(
                      position: slideAnimation,
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child: _playbackSource != PlaybackSource.none
                      ? Align(
                          key: const ValueKey('miniPlayer'),
                          alignment: Alignment.bottomCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: LayoutTokens.maxReadingWidth,
                            ),
                            child: _buildMiniPlayer(context, ayahs),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('miniPlayerEmpty')),
                ),
              ],
            ),
          );
        }

        // ignore: deprecated_member_use
        return ShowCaseWidget(
          builder: (showcaseContext) {
            _startSurahTourIfNeeded(showcaseContext);
            return Scaffold(
              appBar: _buildAppBar(
                showcaseContext,
                surah,
                subtitle,
                isSurahBookmarked,
                enableTour: true,
              ),
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                          children: [
                            Showcase.withWidget(
                              key: _viewModeToggleKey,
                              container: _buildSurahTourContainer(
                                showcaseContext,
                                title: 'Mode Tampilan Surah',
                                description:
                                    'Pilih "Mode Ayat" untuk fokus ke setiap ayat, atau "Mode Mushaf" untuk tampilan seperti mushaf.',
                                showBack: true,
                              ),
                              child: _buildViewModeToggle(context),
                            ),
                            _buildBismillah(context),
                            Showcase.withWidget(
                              key: _searchAyahKey,
                              container: _buildSurahTourContainer(
                                showcaseContext,
                                title: 'Pencarian Ayat',
                                description:
                                    'Gunakan kolom ini untuk mencari ayat atau terjemahan di dalam surah.',
                                showBack: true,
                              ),
                              child: _buildSearchBar(context),
                            ),
                            Expanded(
                              child: _viewMode == SurahViewMode.ayat
                                  ? _buildAyahList(
                                      context,
                                      ayahs,
                                      filteredAyahs,
                                      bookmarkedAyahs,
                                    )
                                  : _buildMushafView(context, filteredAyahs),
                            ),
                          ],
                        ),
                      ),
                    ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, animation) {
                      final slideAnimation =
                          Tween<Offset>(
                            begin: const Offset(0, 1),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutCubic,
                            ),
                          );
                      return SlideTransition(
                        position: slideAnimation,
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    },
                    child: _playbackSource != PlaybackSource.none
                        ? Align(
                            key: const ValueKey('miniPlayer'),
                            alignment: Alignment.bottomCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 860),
                              child: _buildMiniPlayer(context, ayahs),
                            ),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('miniPlayerEmpty'),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    Surah surah,
    String? subtitle,
    bool isBookmarked, {
    bool enableTour = false,
  }) {
    final sub = subtitle ?? surah.nameTranslation;
    final ayahEditionsAsync = ref.watch(ayahAudioEditionsProvider);
    final surahEditionsAsync = ref.watch(surahAudioEditionsProvider);
    final List<AudioEdition> baseEditions;
    if (_viewMode == SurahViewMode.ayat) {
      baseEditions = ayahEditionsAsync.asData?.value ?? _kFallbackAudioEditions;
    } else {
      baseEditions =
          surahEditionsAsync.asData?.value ?? _kFallbackAudioEditions;
    }
    final editions = [...baseEditions]
      ..sort((a, b) {
        final aSel = a.id == _audioEdition;
        final bSel = b.id == _audioEdition;
        if (aSel == bSel) {
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        }
        return aSel ? -1 : 1;
      });
    final Widget titleWidget;
    if (enableTour) {
      titleWidget = Showcase.withWidget(
        key: _surahAppBarKey,
        container: _buildSurahTourContainer(
          context,
          title: 'Judul Surah & Qari',
          description:
              'Bagian ini menampilkan nama surah, ringkasan Juz dan jumlah ayat. Gunakan ikon bookmark untuk menandai surah, dan menu musik untuk memilih qari.',
          showBack: false,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              surah.nameTransliteration,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      );
    } else {
      titleWidget = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            surah.nameTransliteration,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      );
    }
    final appBar = AppBar(
      automaticallyImplyLeading: !widget.isEmbedded,
      centerTitle: true,
      title: titleWidget,
      actions: [
        IconButton(
          onPressed: () async {
            await _toggleSurahBookmark(surah.number);
          },
          icon: Icon(
            isBookmarked
                ? Icons.bookmark_add_rounded
                : Icons.bookmark_add_outlined,
            color: isBookmarked ? Theme.of(context).colorScheme.primary : null,
          ),
        ),
        IconButton(
          tooltip: 'Pilih qari',
          icon: const Icon(Icons.library_music),
          onPressed: () {
            _showQariSelectionDialog(context, editions);
          },
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          height: 1.0,
        ),
      ),
    );
    return appBar;
  }

  void _showQariSelectionDialog(
    BuildContext context,
    List<AudioEdition> editions,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        // Perkiraan tinggi item ~72px (ListTile + subtitle). 5 item ~360px.
        const double itemHeight = 72;
        const double maxListHeight = itemHeight * 5;

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Stack(
              clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Pilih Qari',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        _viewMode == SurahViewMode.ayat
                            ? 'Mode Ayat'
                            : 'Mode Mushaf',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: maxListHeight,
                        ),
                        child: Scrollbar(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: editions.length,
                            separatorBuilder: (context, index) => Divider(
                              height: 1,
                              color: cs.outlineVariant.withValues(alpha: 0.5),
                            ),
                            itemBuilder: (context, index) {
                              final edition = editions[index];
                              final selected = edition.id == _audioEdition;
                              final showIdAsSubtitle =
                                  edition.id != edition.name;

                              return InkWell(
                                onTap: () async {
                                  Navigator.pop(context); // Tutup dialog
                                  if (selected) return;

                                  await _audioPlayer.stop();
                                  try {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setString(
                                      _kPrefsKeyAudioEdition,
                                      edition.id,
                                    );
                                  } catch (_) {}

                                  if (!mounted) return;
                                  final qariName = edition.name;
                                  setState(() {
                                    _audioEdition = edition.id;
                                    _playbackSource = PlaybackSource.none;
                                    _playingAyahNumber = null;
                                    _position = Duration.zero;
                                    _duration = null;
                                    _currentSourceUrl = null;
                                  });

                                  if (!mounted) return;
                                  _showTopNotification(
                                    'Qari diubah ke $qariName',
                                    isError: false,
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selected
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        color: selected
                                            ? cs.primary
                                            : cs.onSurface.withValues(
                                                alpha: 0.4,
                                              ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              edition.name,
                                              style: textTheme.bodyLarge
                                                  ?.copyWith(
                                                    fontWeight: selected
                                                        ? FontWeight.bold
                                                        : FontWeight.normal,
                                                    color: selected
                                                        ? cs.primary
                                                        : cs.onSurface,
                                                  ),
                                            ),
                                            if (showIdAsSubtitle) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                edition.id,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                      color: cs.onSurface
                                                          .withValues(
                                                            alpha: 0.6,
                                                          ),
                                                    ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  customBorder: const CircleBorder(),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, size: 20),
                  ),
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  Widget _buildViewModeToggle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            _buildModeChip(context, 'Mode Ayat', SurahViewMode.ayat),
            _buildModeChip(context, 'Mode Mushaf', SurahViewMode.mushaf),
          ],
        ),
      ),
    );
  }

  Widget _buildModeChip(
    BuildContext context,
    String label,
    SurahViewMode mode,
  ) {
    final cs = Theme.of(context).colorScheme;
    final selected = _viewMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _viewMode = mode;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: selected ? cs.primary : Colors.transparent,
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: selected
                  ? cs.onPrimary
                  : cs.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBismillah(BuildContext context) {
    if (widget.surah.number == 9) return const SizedBox.shrink();
    final arabicFontSize = ref.watch(
      appSettingsProvider.select((s) => s.arabicFontSize),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(
        'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontFamily: 'Scheherazade',
          fontSize: arabicFontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  TextStyle _arabicTextStyle(BuildContext context) {
    final arabicFontSize = ref.watch(
      appSettingsProvider.select((s) => s.arabicFontSize),
    );
    return Theme.of(context).textTheme.titleLarge?.copyWith(
          fontFamily: 'Scheherazade',
          fontSize: arabicFontSize,
          fontWeight: FontWeight.bold,
        ) ??
        TextStyle(
          fontFamily: 'Scheherazade',
          fontSize: arabicFontSize,
          fontWeight: FontWeight.bold,
        );
  }

  Widget _buildSearchBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.search, color: cs.onSurface.withValues(alpha: 0.6)),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Cari ayat atau terjemahan...',
                  hintStyle: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                  isCollapsed: true,
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                color: cs.onSurface.withValues(alpha: 0.6),
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  List<Ayah> _applySearch(List<Ayah> ayahs) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return ayahs;
    return ayahs.where((a) {
      final t = a.translation?.toLowerCase() ?? '';
      return a.textUthmani.contains(_searchQuery) || t.contains(q);
    }).toList();
  }

  Widget _buildAyahList(
    BuildContext context,
    List<Ayah> all,
    List<Ayah> visible,
    Set<int> bookmarkedAyahs, {
    Widget? headerWidget,
  }) {
    final paddingBottom = _playingAyahNumber != null ? 120.0 : 16.0;
    final hasHeader = headerWidget != null;
    return Scrollbar(
      controller: _ayahScrollController,
      child: ListView.separated(
        controller: _ayahScrollController,
        padding: EdgeInsets.fromLTRB(
          16,
          hasHeader ? 0 : 8,
          16,
          paddingBottom,
        ),
        itemCount: visible.length + (hasHeader ? 1 : 0),
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (hasHeader && index == 0) {
            return headerWidget;
          }
          final ayah = visible[hasHeader ? index - 1 : index];
          final isBookmarked = bookmarkedAyahs.contains(ayah.number);
          return _buildAyahItem(context, ayah, isBookmarked);
        },
      ),
    );
  }

  Widget _buildAyahItem(BuildContext context, Ayah ayah, bool isBookmarked) {
    final cs = Theme.of(context).colorScheme;
    final showTajweed = ref.watch<AppSettings>(appSettingsProvider).showTajweed;
    final isPlaying =
        _playbackSource == PlaybackSource.ayah &&
        _playingAyahNumber == ayah.number &&
        _isPlaying;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${ayah.number}',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.share),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (ctx) => _AyahSharePreviewPage(
                            surah: widget.surah,
                            ayah: ayah,
                            translation: ayah.translation,
                          ),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      isPlaying ? Icons.pause_circle : Icons.play_circle,
                      color: cs.primary,
                    ),
                    onPressed: () async {
                      if (!_checkQariSelected()) return;
                      final wasAyah = _playingAyahNumber == ayah.number;
                      debugPrint(
                        '[Audio] Ayah button tapped: ayah=${ayah.number}, '
                        'wasAyah=$wasAyah, _isPlaying=$_isPlaying, '
                        'source=$_currentSourceUrl',
                      );
                      if (wasAyah && _isPlaying) {
                        await _audioPlayer.pause();
                      } else {
                        await _playAyahAudio(ayah);
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      isBookmarked
                          ? Icons.bookmark_add_rounded
                          : Icons.bookmark_add_outlined,
                      color: isBookmarked
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    onPressed: () async {
                      await _toggleBookmark(ayah);
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text.rich(
              _buildTajweedSpan(
                context,
                ayah,
                _arabicTextStyle(context),
                showTajweed,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          if (ayah.translation != null) ...[
            const SizedBox(height: 6),
            Text.rich(
              _buildTranslationSpan(
                ayah.translation!,
                Theme.of(context).textTheme.bodyMedium,
                cs.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<InlineSpan> _buildHighlightedSpans(String text, TextStyle style) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return [TextSpan(text: text, style: style)];
    }

    final children = <InlineSpan>[];
    final textLower = text.toLowerCase();
    int start = 0;
    int indexOfMatch = textLower.indexOf(query, start);

    final highlightStyle = style.copyWith(
      backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
      color: Theme.of(context).colorScheme.onTertiaryContainer,
      fontWeight: FontWeight.bold,
    );

    while (indexOfMatch != -1) {
      if (indexOfMatch > start) {
        children.add(
          TextSpan(text: text.substring(start, indexOfMatch), style: style),
        );
      }

      children.add(
        TextSpan(
          text: text.substring(indexOfMatch, indexOfMatch + query.length),
          style: highlightStyle,
        ),
      );

      start = indexOfMatch + query.length;
      indexOfMatch = textLower.indexOf(query, start);
    }

    if (start < text.length) {
      children.add(TextSpan(text: text.substring(start), style: style));
    }

    return children;
  }

  InlineSpan _buildTranslationSpan(String text, TextStyle? base, Color color) {
    final baseStyle = (base ?? const TextStyle()).copyWith(color: color);
    final italicStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
    final spans = <InlineSpan>[];
    final buffer = StringBuffer();
    var inParen = false;

    void flush() {
      if (buffer.isEmpty) return;
      final content = buffer.toString();
      // Logic asli: inParen ? baseStyle : italicStyle
      // (asumsi: logic asli sudah benar meski terlihat terbalik, kita pertahankan)
      final style = inParen ? baseStyle : italicStyle;

      spans.addAll(_buildHighlightedSpans(content, style));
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

  InlineSpan _buildTajweedSpan(
    BuildContext context,
    Ayah ayah,
    TextStyle baseStyle,
    bool showTajweed,
  ) {
    final text = ayah.textUthmani;
    if (!showTajweed) {
      return TextSpan(text: text, style: baseStyle);
    }
    final marks = ayah.tajweedData?.marks ?? const <TajweedMark>[];
    if (marks.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }
    final children = <InlineSpan>[];
    int index = 0;
    for (final m in marks) {
      final start = m.startIndex.clamp(0, text.length);
      final end = m.endIndex.clamp(start, text.length);
      if (start > index) {
        children.add(
          TextSpan(text: text.substring(index, start), style: baseStyle),
        );
      }
      final key =
          '${ayah.surahNumber}_${ayah.number}_${m.startIndex}_${m.endIndex}_${m.type}';
      final recognizer = _tajweedRecognizers.putIfAbsent(key, () {
        return TapGestureRecognizer()
          ..onTap = () {
            _showTajweedInfoDialog(context, m.type);
          };
      });
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: baseStyle.copyWith(color: _tajweedColor(m.type)),
          recognizer: recognizer,
        ),
      );
      if (end > index) {
        index = end;
      }
    }
    if (index < text.length) {
      children.add(TextSpan(text: text.substring(index), style: baseStyle));
    }
    return TextSpan(children: children, style: baseStyle);
  }

  Future<void> _showTajweedInfoDialog(
    BuildContext context,
    TajweedType type,
  ) async {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final info = _tajweedInfo(type);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _tajweedColor(type),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        info.title,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  info.description,
                  style: textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 8),
                Divider(color: cs.outlineVariant.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Text(
                  'Cara baca',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  info.howToRead,
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Tutup'),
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

  Color _tajweedColor(TajweedType type) {
    switch (type) {
      case TajweedType.ikhfa:
        return Colors.grey.shade500;
      case TajweedType.idgham:
        return Colors.green.shade500;
      case TajweedType.iqlab:
        return Colors.deepPurple.shade400;
      case TajweedType.ghunnah:
        return Colors.pink.shade400;
      case TajweedType.qalqalah:
        return Colors.blue.shade400;
      case TajweedType.mad:
        return Colors.red.shade400;
      case TajweedType.madWajib:
        return Colors.orange.shade500;
      case TajweedType.madJaiz:
        return Colors.teal.shade400;
      case TajweedType.madLazim:
        return Colors.brown.shade500;
    }
  }

  _TajweedInfo _tajweedInfo(TajweedType type) {
    switch (type) {
      case TajweedType.ikhfa:
        return const _TajweedInfo(
          title: 'Ikhfa',
          description:
              'Nun mati atau tanwin dibaca samar antara izhar dan idgham ketika bertemu huruf-huruf ikhfa.',
          howToRead:
              'Tahan suara di makhraj huruf berikutnya dengan dengung ringan, tanpa menampakkan nun/tanwin secara jelas.',
        );
      case TajweedType.idgham:
        return const _TajweedInfo(
          title: 'Idgham',
          description:
              'Nun mati atau tanwin dilebur ke huruf setelahnya sehingga terdengar seperti satu huruf.',
          howToRead:
              'Satukan bunyi nun/tanwin dengan huruf setelahnya; sebagian dibaca dengan ghunnah (dengung), sebagian tanpa ghunnah.',
        );
      case TajweedType.iqlab:
        return const _TajweedInfo(
          title: 'Iqlab',
          description:
              'Perubahan bunyi nun mati/tanwin menjadi mim saat bertemu huruf ba\'.',
          howToRead:
              'Ucapkan mim samar dengan ghunnah, sambil menyiapkan bibir untuk huruf ba\' berikutnya.',
        );
      case TajweedType.ghunnah:
        return const _TajweedInfo(
          title: 'Ghunnah',
          description:
              'Dengung pada huruf-huruf tertentu (terutama nun dan mim) selama dua harakat.',
          howToRead:
              'Keluarkan suara melalui rongga hidung (khaysyum) dengan dengung yang jelas namun tidak berlebihan.',
        );
      case TajweedType.qalqalah:
        return const _TajweedInfo(
          title: 'Qalqalah',
          description:
              'Pantulan bunyi pada huruf qalqalah (ق، ط, ب، ج، د) ketika sukun.',
          howToRead:
              'Berikan pantulan pendek seperti “bek”, “dak”, tanpa menambah harakat dan tanpa memanjangkan huruf.',
        );
      case TajweedType.mad:
        return const _TajweedInfo(
          title: 'Mad',
          description:
              'Pemanjangan suara huruf mad (ا، و، ي) antara dua harakat atau lebih tergantung jenisnya.',
          howToRead:
              'Panangkan suara secara stabil selama minimal dua harakat, jaga aliran napas agar tidak terputus mendadak.',
        );
      case TajweedType.madWajib:
        return const _TajweedInfo(
          title: 'Mad Wajib Muttashil',
          description:
              'Mad yang terjadi ketika huruf mad bertemu hamzah dalam satu kata.',
          howToRead:
              'Panangkan bacaan sekitar 4–5 harakat dengan suara yang tenang dan tidak naik turun.',
        );
      case TajweedType.madJaiz:
        return const _TajweedInfo(
          title: 'Mad Jaiz Munfashil',
          description:
              'Mad yang terjadi ketika huruf mad berada di akhir kata dan hamzah di awal kata berikutnya.',
          howToRead:
              'Boleh dipanjangkan 2, 4, atau 6 harakat sesuai riwayat; pilih satu ukuran dan jaga konsistensi.',
        );
      case TajweedType.madLazim:
        return const _TajweedInfo(
          title: 'Mad Lazim',
          description:
              'Mad yang selalu dipanjangkan 6 harakat karena setelah huruf mad terdapat sukun asli.',
          howToRead:
              'Panangkan suara dengan jelas selama 6 harakat penuh, stabil dan tidak berubah-ubah.',
        );
    }
  }

  Widget _buildMushafView(
    BuildContext context,
    List<Ayah> ayahs, {
    Widget? headerWidget,
  }) {
    final paddingBottom = _playbackSource != PlaybackSource.none ? 120.0 : 16.0;
    final Map<int, List<Ayah>> pages = <int, List<Ayah>>{};
    for (final a in ayahs) {
      (pages[a.pageNumber] ??= <Ayah>[]).add(a);
    }
    final pageNumbers = pages.keys.toList()..sort();
    final bool isSurahPlaying =
        _playbackSource == PlaybackSource.surah && _isPlaying;
    final hasHeader = headerWidget != null;
    final headerOffset = hasHeader ? 1 : 0;

    return Scrollbar(
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          16,
          hasHeader ? 0 : 8,
          16,
          paddingBottom,
        ),
        itemCount: pageNumbers.length + 1 + headerOffset,
        itemBuilder: (context, index) {
          if (hasHeader && index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: headerWidget,
            );
          }
          final contentIndex = index - headerOffset;
          if (contentIndex == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildMushafSurahPlayerHeader(context, isSurahPlaying),
            );
          }
          final pageNumber = pageNumbers[contentIndex - 1];
          final pageAyahs = pages[pageNumber] ?? const <Ayah>[];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildMushafPageCard(context, pageNumber, pageAyahs),
          );
        },
      ),
    );
  }

  Widget _buildMushafSurahPlayerHeader(
    BuildContext context,
    bool isSurahPlaying,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Murottal Surah',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.surah.nameTransliteration,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            iconSize: 32,
            icon: Icon(
              isSurahPlaying
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_filled,
              color: cs.primary,
            ),
            onPressed: () async {
              if (!_checkQariSelected()) return;
              final currentlySurah = _playbackSource == PlaybackSource.surah;
              debugPrint(
                '[Audio] Mushaf header tapped: currentlySurah=$currentlySurah, '
                '_isPlaying=$_isPlaying, source=$_currentSourceUrl',
              );
              if (currentlySurah && _isPlaying) {
                await _audioPlayer.pause();
              } else {
                await _playSurahAudio();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMushafPageCard(
    BuildContext context,
    int pageNumber,
    List<Ayah> ayahs,
  ) {
    if (ayahs.isEmpty) {
      return const SizedBox.shrink();
    }
    final cs = Theme.of(context).colorScheme;
    final showTajweed = ref.watch<AppSettings>(appSettingsProvider).showTajweed;
    final firstAyah = ayahs.first;
    final lastAyah = ayahs.last;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Spacer(),
              Text(
                'Ayat ${firstAyah.number} - ${lastAyah.number}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final ayah in ayahs) ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: Text.rich(
                    _buildTajweedSpan(
                      context,
                      ayah,
                      _arabicTextStyle(context),
                      showTajweed,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
                const SizedBox(height: 4),
                Divider(
                  height: 2,
                  thickness: 1,
                  color: cs.onSurface.withValues(alpha: 0.12),
                ),
                const SizedBox(height: 4),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '0:00';
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _buildMiniPlayer(BuildContext context, List<Ayah> ayahs) {
    final cs = Theme.of(context).colorScheme;
    final isSurahPlayback = _playbackSource == PlaybackSource.surah;
    final current = ayahs.firstWhere(
      (a) => a.number == _playingAyahNumber,
      orElse: () => ayahs.first,
    );
    final total = _duration ?? Duration.zero;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(16),
        color: cs.primary,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSurahPlayback ? 'Murottal Surah' : 'Murottal',
                          style: TextStyle(
                            color: cs.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          isSurahPlayback
                              ? widget.surah.nameTransliteration
                              : '${widget.surah.nameTransliteration}: Ayat ${current.number}/${widget.surah.numberOfAyahs}',
                          style: TextStyle(
                            color: cs.onPrimary.withValues(alpha: 0.78),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isSurahPlayback ? Icons.fast_rewind : Icons.skip_previous,
                      color: cs.onPrimary,
                    ),
                    onPressed: () async {
                      debugPrint(
                        '[Audio] Mini player prev tapped: '
                        'source=$_currentSourceUrl, ayah=$_playingAyahNumber',
                      );
                      if (isSurahPlayback) {
                        final newPos = _position - const Duration(seconds: 10);
                        final target = newPos < Duration.zero
                            ? Duration.zero
                            : newPos;
                        await _audioPlayer.seek(target);
                      } else {
                        await _playPreviousAyah(ayahs);
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      _isPlaying ? Icons.pause : Icons.play_arrow,
                      color: cs.onPrimary,
                    ),
                    onPressed: () async {
                      if (!_checkQariSelected()) return;
                      debugPrint(
                        '[Audio] Mini player play/pause tapped: '
                        '_isPlaying=$_isPlaying, source=$_currentSourceUrl, '
                        'ayah=$_playingAyahNumber',
                      );
                      if (_isPlaying) {
                        await _audioPlayer.pause();
                      } else {
                        if (_currentSourceUrl == null) {
                          await _playSurahAudio();
                        } else {
                          await _audioPlayer.play();
                        }
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      isSurahPlayback ? Icons.fast_forward : Icons.skip_next,
                      color: cs.onPrimary,
                    ),
                    onPressed: () async {
                      debugPrint(
                        '[Audio] Mini player next tapped: '
                        'source=$_currentSourceUrl, ayah=$_playingAyahNumber',
                      );
                      if (isSurahPlayback) {
                        final dur = _duration;
                        final newPos = _position + const Duration(seconds: 10);
                        Duration target;
                        if (dur != null && dur > Duration.zero) {
                          target = newPos > dur ? dur : newPos;
                        } else {
                          target = newPos;
                        }
                        if (target < Duration.zero) {
                          target = Duration.zero;
                        }
                        await _audioPlayer.seek(target);
                      } else {
                        await _playNextAyah(ayahs);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              StreamBuilder<Duration>(
                stream: _audioPlayer.positionStream,
                builder: (context, snapshot) {
                  final pos = snapshot.data ?? _position;
                  double progress = 0.0;
                  if (total.inMilliseconds > 0) {
                    progress = pos.inMilliseconds / total.inMilliseconds;
                    if (progress < 0) {
                      progress = 0;
                    } else if (progress > 1) {
                      progress = 1;
                    }
                  }
                  return Row(
                    children: [
                      Text(
                        _formatDuration(pos),
                        style: TextStyle(
                          color: cs.onPrimary.withValues(alpha: 0.78),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            backgroundColor: cs.onPrimary.withValues(alpha: 0.2),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              cs.onPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatDuration(total),
                        style: TextStyle(
                          color: cs.onPrimary.withValues(alpha: 0.78),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _playNextAyah(List<Ayah> ayahs) async {
    if (ayahs.isEmpty) return;
    var currentIndex = ayahs.indexWhere((a) => a.number == _playingAyahNumber);
    if (currentIndex < 0) {
      currentIndex = 0;
    } else if (currentIndex >= ayahs.length - 1) {
      return;
    } else {
      currentIndex += 1;
    }
    await _playAyahAudio(ayahs[currentIndex]);
  }

  Future<void> _playPreviousAyah(List<Ayah> ayahs) async {
    if (ayahs.isEmpty) return;
    var currentIndex = ayahs.indexWhere((a) => a.number == _playingAyahNumber);
    if (currentIndex <= 0) {
      return;
    }
    currentIndex -= 1;
    await _playAyahAudio(ayahs[currentIndex]);
  }

  Future<void> _setAndPlayUrl(String url) async {
    await _setAndPlayUrlWithFallback(<String>[url]);
  }

  Future<void> _setAndPlayUrlWithFallback(List<String> urls) async {
    final requestId = _playRequestId;
    for (var i = 0; i < urls.length; i++) {
      final url = urls[i];
      final isLast = i == urls.length - 1;
      try {
        debugPrint(
          '[Audio] _setAndPlayUrl attempt: url=$url, prevSource=$_currentSourceUrl, '
          'request=$requestId, activeRequest=$_playRequestId, session=$_playbackSession',
        );
        await _audioPlayer.stop();
        if (requestId != _playRequestId) {
          debugPrint(
            '[Audio] _setAndPlayUrl abort after stop: '
            'staleRequest=$requestId, activeRequest=$_playRequestId',
          );
          return;
        }
        _playbackSession++;
        _currentSourceUrl = url;
        await _audioPlayer.setUrl(url);
        if (requestId != _playRequestId) {
          debugPrint(
            '[Audio] _setAndPlayUrl abort after setUrl: '
            'staleRequest=$requestId, activeRequest=$_playRequestId',
          );
          return;
        }
        await _audioPlayer.play();
        debugPrint('[Audio] _setAndPlayUrl play() called for url=$url');
        return;
      } catch (e) {
        debugPrint('[Audio] _setAndPlayUrl error for url=$url: $e');
        if (!mounted) return;
        if (requestId != _playRequestId) {
          return;
        }
        final isNotFound =
            e.toString().contains('404') ||
            e.toString().contains('Source error');
        if (isNotFound) {
          _showTopNotification(
            'Audio tidak tersedia untuk qari ini.',
            isError: true,
          );
          if (mounted) {
            setState(() {
              _isPlaying = false;
            });
          }
          return; // Stop retrying other bitrates for missing resource
        }
        if (!isLast) {
          debugPrint('[Audio] _setAndPlayUrl fallback to next candidate');
          continue;
        }
        _showTopNotification(
          'Gagal memutar audio. Periksa koneksi internet.',
          isError: true,
        );
        if (mounted) {
          setState(() {
            _isPlaying = false;
          });
        }
        return;
      }
    }
  }

  Future<void> _playAyahAudio(Ayah ayah) async {
    _miniPlayerHideTimer?.cancel();
    final requestId = ++_playRequestId;
    if (mounted) {
      setState(() {
        _playbackSource = PlaybackSource.ayah;
        _playingAyahNumber = ayah.number;
      });
    }
    debugPrint(
      '[Audio] _playAyahAudio: surah=${ayah.surahNumber}, ayah=${ayah.number}, '
      'request=$requestId',
    );
    final url = await _getAyahAudioUrl(ayah.surahNumber, ayah.number);
    if (requestId != _playRequestId) {
      debugPrint(
        '[Audio] _playAyahAudio aborted (stale) for '
        '${ayah.surahNumber}:${ayah.number}, request=$requestId, '
        'activeRequest=$_playRequestId',
      );
      return;
    }
    if (url == null) {
      debugPrint(
        '[Audio] _playAyahAudio: audio tidak tersedia untuk '
        '${ayah.surahNumber}:${ayah.number}',
      );
      if (!mounted) return;
      _showTopNotification('Audio ayat tidak tersedia.', isError: false);
      if (mounted && requestId == _playRequestId) {
        setState(() {
          _playingAyahNumber = null;
          _isPlaying = false;
        });
      }
      return;
    }
    await _setAndPlayUrl(url);
  }

  Future<void> _playSurahAudio() async {
    _miniPlayerHideTimer?.cancel();
    final requestId = ++_playRequestId;
    final urls = _surahBitrates
        .map((b) => _surahAudioUrl(widget.surah.number, b))
        .toList(growable: false);
    if (mounted) {
      setState(() {
        _playbackSource = PlaybackSource.surah;
        _playingAyahNumber = null;
      });
    }
    debugPrint(
      '[Audio] _playSurahAudio: surah=${widget.surah.number}, urls=$urls, '
      'request=$requestId',
    );
    await _setAndPlayUrlWithFallback(urls);
  }

  Future<void> _syncLastReadingWidget() async {
    try {
      final repo = await ref.read(quranRepositoryProvider.future);
      final bookmarks = await repo.getLastAyahBookmarks(limit: 1);
      if (bookmarks.isEmpty) {
        await HomeProgressWidgetService.updateLastReading(
          title: null,
          subtitle: null,
        );
        return;
      }

      final b = bookmarks.first;
      final surahText = 'QS. ${b.surah.nameTransliteration} ${b.surah.number}';
      final title = b.ayahNumber > 0 ? '$surahText:${b.ayahNumber}' : surahText;
      final subtitle = b.surah.nameTranslation;

      await HomeProgressWidgetService.updateLastReading(
        title: title,
        subtitle: subtitle,
      );
    } catch (e, st) {
      AppLogger.error(
        'SurahDetailPage: gagal sinkronkan widget bacaan terakhir',
        e,
        st,
      );
    }
  }

  Future<void> _toggleSurahBookmark(int surahNumber) async {
    final repo = await ref.read(quranRepositoryProvider.future);
    await repo.toggleSurahBookmark(surahNumber);
    if (mounted) {
      ref.invalidate(surahBookmarkedProvider(surahNumber));
      ref.invalidate(bookmarkedSurahNumbersProvider);
      ref.invalidate(bookmarkedAyahsBySurahProvider(surahNumber));
      ref.invalidate(lastAyahBookmarksProvider);
      ref.invalidate(readingProgressStatsProvider);
      await _syncLastReadingWidget();
    }
  }

  Future<void> _toggleBookmark(Ayah ayah) async {
    final useCase = await ref.read(toggleBookmarkUseCaseProvider.future);
    await useCase(surahNumber: ayah.surahNumber, ayahNumber: ayah.number);
    if (mounted) {
      ref.invalidate(bookmarkedAyahsBySurahProvider(ayah.surahNumber));
      ref.invalidate(lastAyahBookmarksProvider);
      ref.invalidate(readingProgressStatsProvider);
      await _syncLastReadingWidget();
    }
  }

  Future<void> _recordReadingProgress(int ayahNumber) async {
    try {
      final dao = await ref.read(quranDaoProvider.future);
      await dao.saveReadingProgress(
        surahNumber: widget.surah.number,
        ayahNumber: ayahNumber,
        lastReadAt: DateTime.now().millisecondsSinceEpoch,
      );
      if (mounted) {
        ref.invalidate(lastAyahBookmarksProvider);
        await _syncLastReadingWidget();
      }
    } catch (_) {}
  }

  String _surahAudioUrl(int surahNumber, int bitrate) {
    return '$_audioSurahBase/$bitrate/$_audioEdition/$surahNumber.mp3';
  }

  Future<String?> _getAyahAudioUrl(int surahNumber, int ayahNumber) async {
    final cacheKey = '${_audioEdition}_${surahNumber}_$ayahNumber';
    final cached = _ayahAudioUrlCache[cacheKey];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final uri = Uri.parse(
      'https://api.alquran.cloud/v1/ayah/$surahNumber:$ayahNumber/$_audioEdition',
    );
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        final audio = data['audio'];
        if (audio is String && audio.isNotEmpty) {
          _ayahAudioUrlCache[cacheKey] = audio;
          return audio;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _checkQariSelected() {
    if (_audioEdition.isEmpty) {
      _showTopNotification(
        'Silakan pilih qari terlebih dahulu melalui menu di pojok kanan atas.',
        isError: false,
      );
      return false;
    }

    final editionsAsync = _viewMode == SurahViewMode.ayat
        ? ref.read(ayahAudioEditionsProvider)
        : ref.read(surahAudioEditionsProvider);

    final editions = editionsAsync.asData?.value ?? _kFallbackAudioEditions;

    if (!editions.any((e) => e.id == _audioEdition)) {
      _showTopNotification(
        'Qari yang dipilih sebelumnya tidak tersedia dalam mode ${_viewMode == SurahViewMode.ayat ? "Ayat" : "Mushaf"}. Silakan pilih qari kembali.',
        isError: false,
      );
      return false;
    }

    return true;
  }

  void _showTopNotification(String message, {bool isError = true}) {
    if (!mounted) return;
    _notificationTimer?.cancel();
    _notificationOverlay?.remove();
    _notificationOverlay = null;

    final overlay = Overlay.of(context);
    _notificationOverlay = OverlayEntry(
      builder: (context) {
        return _TopNotification(
          message: message,
          isError: isError,
          onDismiss: () {
            if (_notificationOverlay != null) {
              _notificationOverlay?.remove();
              _notificationOverlay = null;
            }
          },
        );
      },
    );

    overlay.insert(_notificationOverlay!);
    _notificationTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _notificationOverlay != null) {
        _notificationOverlay?.remove();
        _notificationOverlay = null;
      }
    });
  }
}

class _AyahSharePreviewPage extends StatefulWidget {
  final Surah surah;
  final Ayah ayah;
  final String? translation;

  const _AyahSharePreviewPage({
    required this.surah,
    required this.ayah,
    this.translation,
  });

  @override
  State<_AyahSharePreviewPage> createState() => _AyahSharePreviewPageState();
}

class _AyahSharePreviewPageState extends State<_AyahSharePreviewPage> {
  final GlobalKey _previewKey = GlobalKey();

  Future<void> _shareAyahAsImage() async {
    try {
      final boundary =
          _previewKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyiapkan tampilan untuk dibagikan.'),
          ),
        );
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final Uint8List bytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/mengaji_ayah_${widget.surah.number}_${widget.ayah.number}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      final label =
          'QS. ${widget.surah.nameTransliteration} (${widget.surah.number}): ${widget.ayah.number}';
      final shareUrl =
          'https://mengaji.zhntopup.com/qs/${widget.surah.number}/${widget.ayah.number}';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text:
              '📖 $label\n\nBaca selengkapnya, lihat tajwid berwarna & dengarkan murottal di Aplikasi Mengaji:\n$shareUrl',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Terjadi kesalahan saat membuat gambar untuk dibagikan.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final sharedAtLabel = DateFormat('d MMMM yyyy', 'id_ID').format(now);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Preview',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              RepaintBoundary(
                key: _previewKey,
                child: _buildShareCard(cs, textTheme, sharedAtLabel),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: _shareAyahAsImage,
                icon: const Icon(Icons.share),
                label: const Text('Bagikan gambar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShareCard(
    ColorScheme cs,
    TextTheme textTheme,
    String sharedAtLabel,
  ) {
    final surah = widget.surah;
    final ayah = widget.ayah;
    final translation = widget.translation ?? '';

    return Container(
      width: 380,
      decoration: const BoxDecoration(
        color: Color(0xFF064E3B),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF042F2E),
            Color(0xFF064E3B),
            Color(0xFF022C22),
          ],
        ),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Badge Surah
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF065F46),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.menu_book_rounded,
                    size: 16,
                    color: Color(0xFFFDE68A),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'QS. ${surah.nameTransliteration} (${surah.number}) : Ayat ${ayah.number}',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Ornamen pembatas
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                  thickness: 1,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  '۞',
                  style: TextStyle(
                    color: Color(0xFFF59E0B),
                    fontSize: 16,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                  thickness: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Teks Arab Uthmani
          Text(
            ayah.textUthmani,
            textAlign: TextAlign.right,
            textDirection: ui.TextDirection.rtl,
            style: const TextStyle(
              fontFamily: 'Scheherazade',
              fontWeight: FontWeight.w600,
              fontSize: 24,
              height: 2.2,
              color: Colors.white,
            ),
          ),
          // Teks Terjemahan
          if (translation.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF022C22).withValues(alpha: 0.75),
              ),
              child: Text(
                '“$translation”',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFF1F5F9),
                  fontSize: 13.5,
                  fontStyle: FontStyle.italic,
                  height: 1.55,
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          // Footer Branding
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'MENGAJI',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    sharedAtLabel,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SurahDetailShimmer extends StatelessWidget {
  const _SurahDetailShimmer();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest.withValues(alpha: 0.4);
    final highlight = cs.surface.withValues(alpha: 0.9);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LayoutTokens.maxReadingWidth,
        ),
        child: Shimmer.fromColors(
          baseColor: base,
          highlightColor: highlight,
          child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              height: 32,
              decoration: BoxDecoration(
                color: base,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: 6,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                return Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 32,
                            height: 12,
                            decoration: BoxDecoration(
                              color: base,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: base,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: base,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: base,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 24,
                        decoration: BoxDecoration(
                          color: base,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: base,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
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
}

class _TajweedInfo {
  final String title;
  final String description;
  final String howToRead;

  const _TajweedInfo({
    required this.title,
    required this.description,
    required this.howToRead,
  });
}

class _TopNotification extends StatefulWidget {
  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  const _TopNotification({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  @override
  State<_TopNotification> createState() => _TopNotificationState();
}

class _TopNotificationState extends State<_TopNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, -1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _controller.forward();

    // Otomatis tutup setelah 4 detik
  }

  void _dismiss() {
    if (!mounted) return;
    _controller.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Skema warna premium untuk notifikasi
    final Color bgColor;
    final Color contentColor = Colors.white;

    if (widget.isError) {
      bgColor = const Color(0xFFD32F2F); // Red 700
    } else {
      bgColor = isDark
          ? cs.primaryContainer.withValues(alpha: 0.95)
          : cs.primary;
    }

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LayoutTokens.maxBannerWidth,
            ),
            child: SlideTransition(
              position: _offsetAnimation,
            child: Material(
              elevation: 12,
              shadowColor: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Container(
                decoration: BoxDecoration(
                  color: bgColor,
                  boxShadow: [
                    BoxShadow(
                      color: (widget.isError ? Colors.red : cs.primary)
                          .withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        color: widget.isError
                            ? Colors.white.withValues(alpha: 0.5)
                            : cs.onPrimary.withValues(alpha: 0.4),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                widget.isError
                                    ? Icons.error_rounded
                                    : Icons.info_rounded,
                                color: contentColor,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  widget.message,
                                  style: TextStyle(
                                    color: contentColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    decoration: TextDecoration.none,
                                    fontFamily: 'Roboto',
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: _dismiss,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: contentColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
