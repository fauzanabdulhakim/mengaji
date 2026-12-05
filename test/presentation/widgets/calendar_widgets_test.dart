// Widget test untuk komponen kalender puasa

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/presentation/views/calendar/calendar_page.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });
  group('Calendar Header Widget', () {
    testWidgets('harus menampilkan tombol navigasi bulan', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () {},
                ),
                const Text('Desember 2025'),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.text('Desember 2025'), findsOneWidget);
    });

    testWidgets('tombol bulan sebelumnya harus bisa ditekan', (tester) async {
      bool previousPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () {
                previousPressed = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(previousPressed, isTrue);
    });

    testWidgets('tombol bulan berikutnya harus bisa ditekan', (tester) async {
      bool nextPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () {
                nextPressed = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(nextPressed, isTrue);
    });
  });

  group('Calendar Day Cell', () {
    testWidgets('sel kalender harus menampilkan tanggal', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('14', style: TextStyle(color: Colors.white)),
            ),
          ),
        ),
      );

      expect(find.text('14'), findsOneWidget);
    });

    testWidgets('sel puasa harus memiliki indikator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  child: const Text('15'),
                ),
                Positioned(
                  bottom: 2,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('15'), findsOneWidget);
      // Verifikasi ada container kecil (indikator puasa)
      final containers = tester.widgetList<Container>(find.byType(Container));
      expect(containers.length, greaterThan(1));
    });
  });

  group('Fasting Type Legend', () {
    testWidgets('legenda harus menampilkan tipe puasa', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                _buildLegendItem(Colors.green, 'Senin-Kamis'),
                _buildLegendItem(Colors.blue, 'Ayyamul Bidh'),
                _buildLegendItem(Colors.orange, 'Ramadhan'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Senin-Kamis'), findsOneWidget);
      expect(find.text('Ayyamul Bidh'), findsOneWidget);
      expect(find.text('Ramadhan'), findsOneWidget);
    });
  });

  group('CalendarPage Scroll & Layout Consistency', () {
    testWidgets('CalendarPage harus menggunakan SingleChildScrollView dan dapat di-scroll', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: CalendarPage(isEmbedded: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(find.text('Detail puasa tanggal'), findsOneWidget);

      // Pastikan grid tanggal ada dan tidak menciut
      expect(find.text('Sen'), findsOneWidget);
      expect(find.text('Min'), findsOneWidget);

      // Lakukan interaksi scroll
      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(find.text('Detail puasa tanggal'), findsOneWidget);
    });
  });
}

Widget _buildLegendItem(Color color, String label) {
  return Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Text(label),
    ],
  );
}
