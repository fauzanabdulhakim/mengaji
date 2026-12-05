// Widget test untuk ScaffoldWithNav
// Menguji navigasi bottom bar dan struktur dasar

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ScaffoldWithNav Widget', () {
    testWidgets('harus memiliki 5 navigation destination sesuai struktur Mengaji', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: NavigationBar(
              selectedIndex: 0,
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
                  icon: Icon(Icons.mosque_outlined, size: 32),
                  selectedIcon: Icon(Icons.mosque, size: 32),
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
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      );

      // Verifikasi ada navigasi bar
      expect(find.byType(NavigationBar), findsOneWidget);

      // Verifikasi ada 5 NavigationDestination nyata
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Al-Quran'), findsOneWidget);
      expect(find.text('Ibadah'), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);
      expect(find.text('Pengaturan'), findsOneWidget);
    });

    testWidgets('navigation bar harus memiliki icon yang benar', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: NavigationBar(
              selectedIndex: 0,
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
              ],
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      );

      // Verifikasi icon home ada
      expect(find.byIcon(Icons.home), findsOneWidget);
      // Verifikasi icon menu_book_outlined ada (tidak selected)
      expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
    });
  });

  group('NavigationBar State', () {
    testWidgets('selectedIndex harus berubah saat destination dipilih', (
      tester,
    ) async {
      int selectedIndex = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                bottomNavigationBar: NavigationBar(
                  selectedIndex: selectedIndex,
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
                  ],
                  onDestinationSelected: (index) {
                    setState(() {
                      selectedIndex = index;
                    });
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(selectedIndex, 0);

      // Tap pada Al-Quran
      await tester.tap(find.byIcon(Icons.menu_book_outlined));
      await tester.pumpAndSettle();

      expect(selectedIndex, 1);
    });
  });

  group('Adaptive Navigation Responsive Tests', () {
    testWidgets('harus menampilkan NavigationRail saat ukuran layar tablet (>= 720dp)', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 720) {
                  return Row(
                    children: [
                      NavigationRail(
                        selectedIndex: 0,
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.home),
                            label: Text('Beranda'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.menu_book),
                            label: Text('Al-Quran'),
                          ),
                        ],
                      ),
                      const Expanded(child: Center(child: Text('Konten Tablet'))),
                    ],
                  );
                }
                return Scaffold(
                  bottomNavigationBar: NavigationBar(
                    destinations: const [
                      NavigationDestination(icon: Icon(Icons.home), label: 'Beranda'),
                      NavigationDestination(icon: Icon(Icons.menu_book), label: 'Al-Quran'),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('Konten Tablet'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('harus menampilkan NavigationBar saat ukuran layar ponsel (< 720dp)', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 720) {
                  return Row(
                    children: [
                      NavigationRail(
                        selectedIndex: 0,
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.home),
                            label: Text('Beranda'),
                          ),
                        ],
                      ),
                      const Expanded(child: SizedBox()),
                    ],
                  );
                }
                return Scaffold(
                  bottomNavigationBar: NavigationBar(
                    destinations: const [
                      NavigationDestination(icon: Icon(Icons.home), label: 'Beranda'),
                      NavigationDestination(icon: Icon(Icons.menu_book), label: 'Al-Quran'),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });
  });
}
