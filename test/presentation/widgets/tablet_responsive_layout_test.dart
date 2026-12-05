import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/theme/app_theme.dart';
import 'package:mengaji/presentation/views/smart_search/smart_search_page.dart';
import 'package:mengaji/presentation/views/tasbih/tasbih_page.dart';
import 'package:mengaji/presentation/widgets/responsive_container.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const tabletViewports = <String, Size>{
    'Tablet 7" Portrait (600x960)': Size(600, 960),
    'Tablet 7" Landscape (960x600)': Size(960, 600),
    'Tablet 11" Portrait (800x1280)': Size(800, 1280),
    'Pixel Tablet 11" Landscape (1280x800)': Size(1280, 800),
  };

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AdaptiveTwoPane & ResponsiveContainer Tests', () {
    testWidgets('AdaptiveTwoPane beralih dari Column (<840dp) ke Row (>=840dp)', (
      tester,
    ) async {
      // Lebar 600dp -> 1 kolom (Column)
      tester.view.physicalSize = const Size(600, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(null),
          home: const Scaffold(
            body: AdaptiveTwoPane(
              primary: Text('Panel Kiri'),
              secondary: Text('Panel Kanan'),
            ),
          ),
        ),
      );
      expect(find.byType(Column), findsOneWidget);
      expect(find.byType(Row), findsNothing);

      // Lebar 1280dp -> 2 kolom (Row)
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.byType(Row), findsOneWidget);
    });

    testWidgets('AppTheme membatasi lebar BottomSheet (640dp) dan Dialog (560dp)', (
      tester,
    ) async {
      final lightTheme = AppTheme.light(null);
      final darkTheme = AppTheme.dark(null);

      expect(
        lightTheme.bottomSheetTheme.constraints?.maxWidth,
        LayoutTokens.maxBottomSheetWidth,
      );
      expect(
        lightTheme.dialogTheme.constraints?.maxWidth,
        LayoutTokens.maxDialogWidth,
      );
      expect(
        darkTheme.bottomSheetTheme.constraints?.maxWidth,
        LayoutTokens.maxBottomSheetWidth,
      );
      expect(
        darkTheme.dialogTheme.constraints?.maxWidth,
        LayoutTokens.maxDialogWidth,
      );
    });
  });

  group('Verifikasi 4 Profil Viewport Tablet (7"–11") Bebas Overflow', () {
    for (final entry in tabletViewports.entries) {
      testWidgets('TasbihPage render bersih tanpa overflow di ${entry.key}', (
        tester,
      ) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(null),
              home: const Scaffold(body: TasbihPage(isEmbedded: true)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Reset'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('SmartSearchPage render bersih & terbatasi lebarnya di ${entry.key}', (
        tester,
      ) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(null),
              home: const SmartSearchPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Temukan Jawaban'), findsOneWidget);
        expect(find.text('Topik Populer'), findsOneWidget);
        final searchFieldWidth = tester.getSize(find.byType(TextField)).width;
        expect(searchFieldWidth, lessThanOrEqualTo(LayoutTokens.maxReadingWidth));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
