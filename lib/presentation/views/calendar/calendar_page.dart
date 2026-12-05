import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/presentation/viewmodels/fasting_calendar_viewmodel.dart';
import 'package:mengaji/presentation/widgets/responsive_container.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../../core/constants/feature_flags.dart';

class CalendarPage extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const CalendarPage({super.key, this.isEmbedded = false});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  final GlobalKey _calendarHeaderKey = GlobalKey();
  final GlobalKey _todayCardKey = GlobalKey();
  final GlobalKey _monthNavigatorKey = GlobalKey();
  final GlobalKey _legendKey = GlobalKey();
  final GlobalKey _calendarGridKey = GlobalKey();
  final GlobalKey _selectedDetailKey = GlobalKey();
  bool _hasStartedCalendarTour = false;

  void _startCalendarTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedCalendarTour) {
      return;
    }
    _hasStartedCalendarTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed =
            prefs.getBool('tour_calendar_page_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_calendar_page_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _calendarHeaderKey,
          _todayCardKey,
          _monthNavigatorKey,
          _legendKey,
          _calendarGridKey,
          _selectedDetailKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildCalendarTourContainer(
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
    if (!kEnableTourGuide) {
      final FastingCalendarState state = ref.watch(fastingCalendarProvider);
      final FastingCalendarNotifier notifier = ref.read(
        fastingCalendarProvider.notifier,
      );
      final TextTheme textTheme = Theme.of(context).textTheme;

      final DateTime now = DateTime.now();
      final DateTime today = DateTime(now.year, now.month, now.day);
      final FastingDayInfo todayInfo = notifier.buildDayInfo(today);
      final FastingDayInfo selectedInfo = notifier.buildDayInfo(
        state.selectedDate,
      );

      final metrics = context.responsive;

      final calendarPane = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _MonthNavigator(
            state: state,
            onPrev: notifier.goToPreviousMonth,
            onNext: notifier.goToNextMonth,
            onToday: notifier.goToToday,
          ),
          const SizedBox(height: 4),
          const _FastingLegend(),
          const SizedBox(height: 8),
          _CalendarGrid(state: state, notifier: notifier),
        ],
      );

      final infoPane = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _TodayFastingCard(info: todayInfo),
          const SizedBox(height: 12),
          _SelectedDayDetail(date: state.selectedDate, info: selectedInfo),
        ],
      );

      return SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: metrics.useTwoPane
                  ? LayoutTokens.maxContentWidth
                  : LayoutTokens.maxReadingWidth,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                metrics.pageMargin,
                12,
                metrics.pageMargin,
                24,
              ),
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.isEmbedded) ...[
                    Container(
                      width: double.infinity,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Kalender Puasa',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 760) {
                        return AdaptiveTwoPane(
                          breakpoint: 760,
                          secondaryWidth: LayoutTokens.supportingPaneWidth,
                          primary: calendarPane,
                          secondary: infoPane,
                        );
                      }

                      // Portrait / sempit: Status hari ini di atas, lalu kalender, lalu detail
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _TodayFastingCard(info: todayInfo),
                          const SizedBox(height: 12),
                          calendarPane,
                          const SizedBox(height: 12),
                          _SelectedDayDetail(
                            date: state.selectedDate,
                            info: selectedInfo,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // ignore: deprecated_member_use
    return ShowCaseWidget(
      builder: (showcaseContext) {
        final FastingCalendarState state = ref.watch(fastingCalendarProvider);
        final FastingCalendarNotifier notifier = ref.read(
          fastingCalendarProvider.notifier,
        );
        final TextTheme textTheme = Theme.of(context).textTheme;

        final DateTime now = DateTime.now();
        final DateTime today = DateTime(now.year, now.month, now.day);
        final FastingDayInfo todayInfo = notifier.buildDayInfo(today);
        final FastingDayInfo selectedInfo = notifier.buildDayInfo(
          state.selectedDate,
        );

        _startCalendarTourIfNeeded(showcaseContext);

        return SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              if (!widget.isEmbedded)
                Showcase.withWidget(
                  key: _calendarHeaderKey,
                  container: _buildCalendarTourContainer(
                    showcaseContext,
                    title: 'Halaman Kalender Puasa',
                    description:
                        'Lihat dan rencanakan jadwal puasa sunnah dan Ramadhan dalam tampilan kalender.',
                    showBack: false,
                  ),
                  child: Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                    child: Text(
                      'Kalender Puasa',
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Showcase.withWidget(
                  key: _todayCardKey,
                  container: _buildCalendarTourContainer(
                    showcaseContext,
                    title: 'Status Puasa Hari Ini',
                    description:
                        'Kartu ini memberi ringkasan status puasa sunnah atau wajib untuk hari ini.',
                    showBack: true,
                  ),
                  child: _TodayFastingCard(info: todayInfo),
                ),
              ),
              Showcase.withWidget(
                key: _monthNavigatorKey,
                container: _buildCalendarTourContainer(
                  showcaseContext,
                  title: 'Navigator Bulan',
                  description:
                      'Gunakan panah dan teks bulan untuk berpindah bulan atau kembali ke bulan ini.',
                  showBack: true,
                ),
                child: _MonthNavigator(
                  state: state,
                  onPrev: notifier.goToPreviousMonth,
                  onNext: notifier.goToNextMonth,
                  onToday: notifier.goToToday,
                ),
              ),
              const SizedBox(height: 4),
              Showcase.withWidget(
                key: _legendKey,
                container: _buildCalendarTourContainer(
                  showcaseContext,
                  title: 'Legenda Jenis Puasa',
                  description:
                      'Warna-warna ini menjelaskan jenis puasa (Ramadhan, Arafah, Asyura, dan lainnya).',
                  showBack: true,
                ),
                child: const _FastingLegend(),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Showcase.withWidget(
                  key: _calendarGridKey,
                  container: _buildCalendarTourContainer(
                    showcaseContext,
                    title: 'Kalender Bulanan',
                    description:
                        'Setiap tanggal dapat disentuh untuk melihat detail, dengan titik warna mewakili jenis puasa.',
                    showBack: true,
                  ),
                  child: _CalendarGrid(
                    state: state,
                    notifier: notifier,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Showcase.withWidget(
                  key: _selectedDetailKey,
                  container: _buildCalendarTourContainer(
                    showcaseContext,
                    title: 'Detail Puasa Tanggal Terpilih',
                    description:
                        'Bagian ini menjelaskan detail jenis puasa pada tanggal yang kamu pilih di kalender.',
                    showBack: true,
                    isLastStep: true,
                  ),
                  child: _SelectedDayDetail(
                    date: state.selectedDate,
                    info: selectedInfo,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
  );
      },
    );
  }
}

class _TodayFastingCard extends StatelessWidget {
  const _TodayFastingCard({required this.info});

  final FastingDayInfo info;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime date = info.date;

    const String title = 'Status Puasa Hari Ini';
    final String dateText = _formatFullDateId(date);
    final String description = _buildDescription(info);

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
            dateText,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: textTheme.bodyMedium?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  static String _buildDescription(FastingDayInfo info) {
    if (!info.hasAnyFasting) {
      return 'Tidak ada puasa khusus yang ditandai hari ini (di luar kebiasaan pribadi).';
    }

    final bool hasRamadhan = info.types.contains(FastingType.ramadhan);
    final bool hasSyawal = info.types.contains(FastingType.syawal);
    final bool hasSeninKamis = info.types.contains(FastingType.seninKamis);
    final bool hasAyyamulBidh = info.types.contains(FastingType.ayyamulBidh);
    final bool hasArafah = info.types.contains(FastingType.arafah);
    final bool hasAsyura = info.types.contains(FastingType.asyura);
    final bool hasTasua = info.types.contains(FastingType.tasua);
    final bool hasDaud = info.types.contains(FastingType.daud);

    final List<String> parts = <String>[];

    if (hasRamadhan) {
      parts.add(
        'Bulan Ramadhan: puasa wajib pada siang hari bagi yang tidak memiliki udzur.',
      );
    }
    if (hasSyawal) {
      parts.add(
        'Bulan Syawal: disunnahkan puasa 6 hari di bulan ini (puasa Syawal).',
      );
    }
    if (hasArafah) {
      parts.add(
        'Hari Arafah (9 Dzulhijjah): disunnahkan puasa bagi yang tidak sedang wukuf.',
      );
    }
    if (hasAsyura || hasTasua) {
      final String hari = hasAsyura && hasTasua
          ? 'Tasu\'a (9) dan Asyura (10) Muharram'
          : hasTasua
          ? 'Tasu\'a (9 Muharram)'
          : 'Asyura (10 Muharram)';
      parts.add(
        'Hari $hari: disunnahkan puasa sebagai bentuk syukur dan penghapusan dosa.',
      );
    }
    if (hasAyyamulBidh) {
      parts.add(
        'Ayyamul Bidh (13-15 Hijriah): disunnahkan puasa 3 hari setiap bulan.',
      );
    }
    if (hasSeninKamis) {
      parts.add(
        'Puasa Senin-Kamis: disunnahkan karena amal diangkat pada hari-hari tersebut.',
      );
    }
    if (hasDaud) {
      parts.add(
        'Puasa Daud: pola puasa selang-seling. Kalender ini menandai hari ganjil '
        'Hijriah (di luar Ramadhan dan hari raya/tasyrik) sebagai panduan umum.',
      );
    }

    return parts.join('\n');
  }
}

class _MonthNavigator extends StatelessWidget {
  const _MonthNavigator({
    required this.state,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final FastingCalendarState state;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme cs = Theme.of(context).colorScheme;

    final String monthText = _formatMonthId(state.visibleMonth);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: GestureDetector(
              onTap: onToday,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    monthText,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Ketuk untuk kembali ke bulan ini',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
        ],
      ),
    );
  }
}

class _FastingLegend extends StatelessWidget {
  const _FastingLegend();

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        children: [
          _LegendItem(
            color: _fastingTypeColor(FastingType.ramadhan, cs),
            label: 'Ramadhan',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.syawal, cs),
            label: 'Syawal',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.arafah, cs),
            label: 'Arafah',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.asyura, cs),
            label: 'Asyura / Tasu\'a',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.ayyamulBidh, cs),
            label: 'Ayyamul Bidh',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.seninKamis, cs),
            label: 'Senin-Kamis',
          ),
          _LegendItem(
            color: _fastingTypeColor(FastingType.daud, cs),
            label: 'Daud',
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}

class _SelectedDayDetail extends StatelessWidget {
  const _SelectedDayDetail({required this.date, required this.info});

  final DateTime date;
  final FastingDayInfo info;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String titleDate = _formatFullDateId(date);
    final List<String> lines = _buildDetailLines(info);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Detail puasa tanggal',
            style: textTheme.labelMedium?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            titleDate,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final String line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '• $line',
                style: textTheme.bodySmall?.copyWith(
                  color: cs.onSurface.withValues(alpha: 0.85),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static List<String> _buildDetailLines(FastingDayInfo info) {
    if (!info.hasAnyFasting) {
      return <String>[
        'Tidak ada puasa sunnah tertentu yang ditandai pada tanggal ini.',
      ];
    }

    final List<String> lines = <String>[];

    if (info.types.contains(FastingType.ramadhan)) {
      lines.add(
        'Bulan Ramadhan: puasa wajib pada siang hari kecuali bagi yang memiliki udzur.',
      );
    }
    if (info.types.contains(FastingType.syawal)) {
      lines.add('Bulan Syawal: disunnahkan puasa 6 hari (puasa Syawal).');
    }
    if (info.types.contains(FastingType.arafah)) {
      lines.add(
        'Puasa Arafah (9 Dzulhijjah): dianjurkan bagi yang tidak sedang wukuf di Arafah.',
      );
    }
    final bool hasTasua = info.types.contains(FastingType.tasua);
    final bool hasAsyura = info.types.contains(FastingType.asyura);
    if (hasTasua || hasAsyura) {
      if (hasTasua && hasAsyura) {
        lines.add(
          'Puasa Tasu\'a dan Asyura (9-10 Muharram): puasa sunnah dengan keutamaan besar.',
        );
      } else if (hasTasua) {
        lines.add(
          'Puasa Tasu\'a (9 Muharram): dianjurkan untuk menyempurnakan puasa Asyura.',
        );
      } else {
        lines.add(
          'Puasa Asyura (10 Muharram): puasa sunnah sebagai bentuk syukur.',
        );
      }
    }
    if (info.types.contains(FastingType.ayyamulBidh)) {
      lines.add(
        'Ayyamul Bidh (13-15 Hijriah): puasa sunnah 3 hari setiap bulan.',
      );
    }
    if (info.types.contains(FastingType.seninKamis)) {
      lines.add(
        'Puasa Senin-Kamis: disunnahkan karena amal diangkat pada hari-hari tersebut.',
      );
    }
    if (info.types.contains(FastingType.daud)) {
      lines.add(
        'Puasa Daud: pola puasa selang-seling. Tanda di kalender bersifat panduan umum, '
        'silakan sesuaikan dengan jadwal pribadi.',
      );
    }

    return lines;
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({required this.state, required this.notifier});

  final FastingCalendarState state;
  final FastingCalendarNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<DateTime> days = notifier.buildDaysInVisibleMonth();
    if (days.isEmpty) {
      return const SizedBox.shrink();
    }

    final DateTime first = days.first;
    final int firstWeekday = first.weekday; // 1 = Senin, 7 = Minggu
    final int leadingEmpty = (firstWeekday - 1) % 7;
    final int totalCells = leadingEmpty + days.length;
    final int rowCount = (totalCells / 7).ceil();

    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);

    final cellHeight = context.responsive.isTabletOrLarger ? 56.0 : 48.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _WeekdayHeader(),
        const SizedBox(height: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(rowCount, (int row) {
            return SizedBox(
              height: cellHeight,
              child: Row(
                children: List<Widget>.generate(7, (int column) {
                  final int index = row * 7 + column;
                  if (index < leadingEmpty ||
                      index >= leadingEmpty + days.length) {
                    return const Expanded(child: SizedBox());
                  }
                  final int dayIndex = index - leadingEmpty;
                  final DateTime date = days[dayIndex];
                  final FastingDayInfo info = notifier.buildDayInfo(date);
                  final bool isSelected = _isSameDate(
                    date,
                    state.selectedDate,
                  );
                  final bool isToday = _isSameDate(date, today);

                  return Expanded(
                    child: _CalendarCell(
                      info: info,
                      isSelected: isSelected,
                      isToday: isToday,
                      onTap: () => notifier.selectDate(date),
                      cs: cs,
                      textTheme: textTheme,
                    ),
                  );
                }),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme cs = Theme.of(context).colorScheme;

    const List<String> labels = <String>[
      'Sen',
      'Sel',
      'Rab',
      'Kam',
      'Jum',
      'Sab',
      'Min',
    ];

    return Row(
      children: labels
          .map(
            (String label) => Expanded(
              child: Center(
                child: Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _CalendarCell extends StatelessWidget {
  const _CalendarCell({
    required this.info,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
    required this.cs,
    required this.textTheme,
  });

  final FastingDayInfo info;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;
  final ColorScheme cs;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final List<FastingType> types = info.types;

    Color bgColor = Colors.transparent;
    Border? border;
    Color textColor = cs.onSurface;

    if (types.isNotEmpty) {
      const List<FastingType> priority = <FastingType>[
        FastingType.ramadhan,
        FastingType.arafah,
        FastingType.asyura,
        FastingType.tasua,
        FastingType.syawal,
        FastingType.ayyamulBidh,
        FastingType.daud,
        FastingType.seninKamis,
      ];
      FastingType? primaryType;
      for (final FastingType type in priority) {
        if (types.contains(type)) {
          primaryType = type;
          break;
        }
      }
      if (primaryType != null) {
        final base = _fastingTypeColor(primaryType, cs);
        bgColor = base.withValues(alpha: 0.08);
      }
    }
    if (isSelected) {
      border = Border.all(color: cs.primary, width: 1.4);
      textColor = cs.primary;
    }
    if (isToday && !isSelected) {
      border ??= Border.all(color: cs.secondary, width: 1.2);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: border,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${info.date.day}',
                style: textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontWeight:
                      isSelected || isToday ? FontWeight.bold : FontWeight.w600,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 3),
              if (types.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final FastingType type in types) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _fastingTypeColor(type, cs),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                  ],
                )
              else
                const SizedBox(height: 7),
            ],
          ),
        ),
      ),
    );
  }
}

bool _isSameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _formatFullDateId(DateTime date) {
  final DateFormat formatter = DateFormat.yMMMMEEEEd('id_ID');
  return formatter.format(date);
}

String _formatMonthId(DateTime month) {
  final DateFormat formatter = DateFormat.yMMMM('id_ID');
  return formatter.format(month);
}

Color _fastingTypeColor(FastingType type, ColorScheme cs) {
  switch (type) {
    case FastingType.ramadhan:
      return cs.primary;
    case FastingType.syawal:
      return Colors.orange;
    case FastingType.arafah:
      return cs.error;
    case FastingType.asyura:
    case FastingType.tasua:
      return cs.tertiary;
    case FastingType.ayyamulBidh:
      return cs.surfaceTint;
    case FastingType.seninKamis:
      return cs.outline;
    case FastingType.daud:
      return cs.outlineVariant;
  }
}
