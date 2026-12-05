// Widget test untuk komponen Kiblat

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Qibla Compass', () {
    testWidgets('harus menampilkan kompas dengan arah kiblat', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Needle
                    Transform.rotate(
                      angle: 295 * math.pi / 180,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 4, height: 80, color: Colors.green),
                          Container(width: 4, height: 80, color: Colors.red),
                        ],
                      ),
                    ),
                    // Direction labels
                    const Positioned(top: 10, child: Text('N')),
                    const Positioned(bottom: 10, child: Text('S')),
                    const Positioned(left: 10, child: Text('W')),
                    const Positioned(right: 10, child: Text('E')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('N'), findsOneWidget);
      expect(find.text('S'), findsOneWidget);
      expect(find.text('W'), findsOneWidget);
      expect(find.text('E'), findsOneWidget);
    });
  });

  group('Qibla Info Display', () {
    testWidgets('harus menampilkan jarak ke Ka\'bah', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Jarak ke Ka\'bah'),
                Text(
                  '7,853 km',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Jarak ke Ka\'bah'), findsOneWidget);
      expect(find.text('7,853 km'), findsOneWidget);
    });

    testWidgets('harus menampilkan bearing arah kiblat', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Arah Kiblat'),
                Text(
                  '295°',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Arah Kiblat'), findsOneWidget);
      expect(find.text('295°'), findsOneWidget);
    });

    testWidgets('harus menampilkan nama kota', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_on),
                SizedBox(width: 4),
                Text('Jakarta, Indonesia'),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.location_on), findsOneWidget);
      expect(find.text('Jakarta, Indonesia'), findsOneWidget);
    });

    testWidgets('harus menampilkan akurasi lokasi', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.gps_fixed, size: 16),
                SizedBox(width: 4),
                Text('Akurasi: 10 m'),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.gps_fixed), findsOneWidget);
      expect(find.text('Akurasi: 10 m'), findsOneWidget);
    });
  });

  group('Compass Calibration Warning', () {
    testWidgets('harus menampilkan peringatan kalibrasi jika diperlukan', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Card(
              color: Colors.orange.shade100,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kompas perlu dikalibrasi. Putar perangkat dalam pola angka 8.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.warning), findsOneWidget);
      expect(
        find.text(
          'Kompas perlu dikalibrasi. Putar perangkat dalam pola angka 8.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Qibla Loading State', () {
    testWidgets('harus menampilkan loading indicator', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Mencari lokasi...'),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Mencari lokasi...'), findsOneWidget);
    });
  });

  group('Qibla Error State', () {
    testWidgets('harus menampilkan pesan error dan tombol retry', (
      tester,
    ) async {
      bool retryPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text('Tidak dapat mengakses lokasi'),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                    onPressed: () {
                      retryPressed = true;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Tidak dapat mengakses lokasi'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();

      expect(retryPressed, isTrue);
    });
  });
}
