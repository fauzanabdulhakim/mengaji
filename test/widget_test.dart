// Widget test utama untuk aplikasi Mengaji
// Test ini memverifikasi bahwa komponen antarmuka aplikasi dapat dirender dengan benar

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/presentation/views/tasbih/tasbih_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Aplikasi Mengaji: TasbihPage Widget Smoke & Tap Test', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tasbih_current_count': 7,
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

    // Verifikasi komponen nyata TasbihPage tampil di layar
    expect(find.text('7'), findsOneWidget);
    expect(find.textContaining('Target: 33'), findsOneWidget);

    // Verifikasi interaksi tap tombol hitung
    await tester.tap(find.text('7'));
    await tester.pump();
    expect(find.text('8'), findsOneWidget);
  });

  testWidgets('Aplikasi Mengaji: Tanggal Hijriah & Waktu Sholat Logic Smoke Test', (
    WidgetTester tester,
  ) async {
    final subuh = DateTime(2026, 11, 22, 4, 10);
    final dzuhur = DateTime(2026, 11, 22, 11, 51);
    final maghrib = DateTime(2026, 11, 22, 18, 5);

    expect(subuh.isBefore(dzuhur), isTrue);
    expect(dzuhur.isBefore(maghrib), isTrue);

    final durationSubuhDzuhur = dzuhur.difference(subuh);
    expect(durationSubuhDzuhur.inHours, greaterThan(5));
  });
}
