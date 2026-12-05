// Unit & Widget test untuk TasbihPage dan persistensi hitungan dzikir

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/presentation/views/tasbih/tasbih_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TasbihPage Widget Tests', () {
    testWidgets('harus memuat nilai hitungan dan target tersimpan dari SharedPreferences', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'tasbih_current_count': 15,
        'tasbih_current_target': 33,
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TasbihPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('15'), findsOneWidget);
      expect(find.textContaining('Target: 33'), findsOneWidget);
    });

    testWidgets('harus menambah hitungan saat tombol hitung ditekan', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'tasbih_current_count': 5,
        'tasbih_current_target': 33,
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TasbihPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap area lingkaran tasbih untuk menambah hitungan
      final counterFinder = find.text('5');
      expect(counterFinder, findsOneWidget);

      await tester.tap(counterFinder);
      await tester.pump();

      expect(find.text('6'), findsOneWidget);

      // Verifikasi nilai tersimpan di SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('tasbih_current_count'), equals(6));
    });

    testWidgets('tidak boleh overflow pada layar pendek / landscape', (
      WidgetTester tester,
    ) async {
      // Set ukuran layar pendek (misal tinggi 450dp pada ponsel landscape / tablet split-screen)
      tester.view.physicalSize = const Size(800, 450);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TasbihPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Memastikan widget SingleChildScrollView dirender tanpa error overflow
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.text('Target: 33'), findsOneWidget);
    });
  });
}
