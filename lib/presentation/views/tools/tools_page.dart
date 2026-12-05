import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/presentation/views/mosque/nearest_mosque_page.dart';
import 'package:mengaji/presentation/views/qibla/qibla_page.dart';
import 'package:mengaji/presentation/views/tasbih/tasbih_page.dart';

class ToolsPage extends ConsumerWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = context.responsive;
    final useCompactHorizontalTabs = metrics.isTabletOrLarger;

    return DefaultTabController(
      length: 3,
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
                                  Icon(Icons.mosque, size: 18),
                                  SizedBox(width: 8),
                                  Text('Masjid'),
                                ],
                              ),
                            ),
                            Tab(
                              height: 48,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.explore, size: 18),
                                  SizedBox(width: 8),
                                  Text('Kiblat'),
                                ],
                              ),
                            ),
                            Tab(
                              height: 48,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.fingerprint, size: 18),
                                  SizedBox(width: 8),
                                  Text('Tasbih'),
                                ],
                              ),
                            ),
                          ]
                        : const [
                            Tab(icon: Icon(Icons.mosque), text: 'Masjid'),
                            Tab(icon: Icon(Icons.explore), text: 'Kiblat'),
                            Tab(icon: Icon(Icons.fingerprint), text: 'Tasbih'),
                          ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  physics: useCompactHorizontalTabs
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  children: const [
                    NearestMosquePage(isEmbedded: true),
                    QiblaPage(),
                    TasbihPage(isEmbedded: true),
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
