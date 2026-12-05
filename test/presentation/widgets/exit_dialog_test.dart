// Widget test untuk Dialog konfirmasi keluar

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Exit Confirmation Dialog', () {
    testWidgets('harus menampilkan dialog dengan title dan content', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<bool>(
                    context: context,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: const Text('Keluar aplikasi'),
                        content: const Text(
                          'Apakah Anda yakin ingin menutup aplikasi?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                            child: const Text('Batal'),
                          ),
                          FilledButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(true);
                            },
                            child: const Text('Keluar'),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text('Show Dialog'),
              ),
            ),
          ),
        ),
      );

      // Tap tombol untuk menampilkan dialog
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      // Verifikasi dialog muncul
      expect(find.text('Keluar aplikasi'), findsOneWidget);
      expect(
        find.text('Apakah Anda yakin ingin menutup aplikasi?'),
        findsOneWidget,
      );
      expect(find.text('Batal'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
    });

    testWidgets('tombol Batal harus menutup dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<bool>(
                    context: context,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: const Text('Keluar aplikasi'),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                            child: const Text('Batal'),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text('Show Dialog'),
              ),
            ),
          ),
        ),
      );

      // Tampilkan dialog
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      // Tap Batal
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Dialog harus tertutup
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('tombol Keluar harus menutup dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<bool>(
                    context: context,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: const Text('Keluar aplikasi'),
                        actions: [
                          FilledButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(true);
                            },
                            child: const Text('Keluar'),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text('Show Dialog'),
              ),
            ),
          ),
        ),
      );

      // Tampilkan dialog
      await tester.tap(find.text('Show Dialog'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      // Tap Keluar
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();

      // Dialog harus tertutup
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('Adhan Playing Dialog', () {
    testWidgets('dialog adzan harus memiliki pesan yang tepat', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<bool>(
                    context: context,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: const Text('Adzan Sedang Diputar'),
                        content: const Text(
                          'Audio adzan sedang diputar. Apakah Anda ingin menghentikannya dan keluar?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                            child: const Text('Batal'),
                          ),
                          FilledButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(true);
                            },
                            child: const Text('Hentikan & Keluar'),
                          ),
                        ],
                      );
                    },
                  );
                },
                child: const Text('Show Adhan Dialog'),
              ),
            ),
          ),
        ),
      );

      // Tampilkan dialog
      await tester.tap(find.text('Show Adhan Dialog'));
      await tester.pumpAndSettle();

      // Verifikasi konten dialog
      expect(find.text('Adzan Sedang Diputar'), findsOneWidget);
      expect(
        find.text(
          'Audio adzan sedang diputar. Apakah Anda ingin menghentikannya dan keluar?',
        ),
        findsOneWidget,
      );
      expect(find.text('Hentikan & Keluar'), findsOneWidget);
    });
  });
}
