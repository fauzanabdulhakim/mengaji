import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/presentation/views/calendar/calendar_page.dart';
import 'package:mengaji/presentation/views/prayer/prayer_page.dart';

class SchedulePage extends ConsumerWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useCompactHorizontalTabs = context.responsive.isTabletOrLarger;

    // Gunakan DefaultTabController untuk mengelola state tab secara sederhana
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: TabBar(
                    tabs: useCompactHorizontalTabs
                        ? const [
                            Tab(
                              height: 48,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.access_time_filled, size: 18),
                                  SizedBox(width: 8),
                                  Text('Waktu Adzan'),
                                ],
                              ),
                            ),
                            Tab(
                              height: 48,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.calendar_month, size: 18),
                                  SizedBox(width: 8),
                                  Text('Kalender Puasa'),
                                ],
                              ),
                            ),
                          ]
                        : const [
                            Tab(
                              icon: Icon(Icons.access_time_filled),
                              text: 'Waktu Adzan',
                            ),
                            Tab(
                              icon: Icon(Icons.calendar_month),
                              text: 'Kalender Puasa',
                            ),
                          ],
                  ),
                ),
              ),
              const Expanded(
                child: TabBarView(
                  children: [
                    PrayerPage(isEmbedded: true),
                    CalendarPage(isEmbedded: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
