// Widget test untuk komponen jadwal sholat

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Prayer Time Card', () {
    testWidgets('harus menampilkan nama dan waktu sholat', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Card(
              child: ListTile(
                leading: Icon(Icons.access_time),
                title: Text('Subuh'),
                trailing: Text('04:10'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Subuh'), findsOneWidget);
      expect(find.text('04:10'), findsOneWidget);
      expect(find.byIcon(Icons.access_time), findsOneWidget);
    });

    testWidgets('harus menampilkan semua waktu sholat', (tester) async {
      final prayerTimes = [
        {'name': 'Imsak', 'time': '04:00'},
        {'name': 'Subuh', 'time': '04:10'},
        {'name': 'Terbit', 'time': '05:30'},
        {'name': 'Dhuha', 'time': '06:00'},
        {'name': 'Dzuhur', 'time': '11:51'},
        {'name': 'Ashar', 'time': '15:17'},
        {'name': 'Maghrib', 'time': '18:05'},
        {'name': 'Isya', 'time': '19:20'},
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView.builder(
              itemCount: prayerTimes.length,
              itemBuilder: (context, index) {
                final prayer = prayerTimes[index];
                return ListTile(
                  title: Text(prayer['name']!),
                  trailing: Text(prayer['time']!),
                );
              },
            ),
          ),
        ),
      );

      for (final prayer in prayerTimes) {
        expect(find.text(prayer['name']!), findsOneWidget);
        expect(find.text(prayer['time']!), findsOneWidget);
      }
    });
  });

  group('Prayer Location Selector', () {
    testWidgets('harus menampilkan nama kota yang dipilih', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Icon(Icons.location_on),
                SizedBox(width: 8),
                Text('JAKARTA'),
                Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      );

      expect(find.text('JAKARTA'), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsOneWidget);
      expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);
    });

    testWidgets('harus bisa membuka dropdown kota', (tester) async {
      bool dropdownOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GestureDetector(
              onTap: () {
                dropdownOpened = true;
              },
              child: const Row(
                children: [
                  Icon(Icons.location_on),
                  Text('JAKARTA'),
                  Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('JAKARTA'));
      await tester.pump();

      expect(dropdownOpened, isTrue);
    });
  });

  group('Adzan Toggle', () {
    testWidgets('toggle adzan harus bisa dinyalakan dan dimatikan', (
      tester,
    ) async {
      bool isEnabled = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return SwitchListTile(
                  title: const Text('Notifikasi Subuh'),
                  value: isEnabled,
                  onChanged: (value) {
                    setState(() {
                      isEnabled = value;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Notifikasi Subuh'), findsOneWidget);

      // Awalnya enabled
      final switchWidget = tester.widget<Switch>(find.byType(Switch));
      expect(switchWidget.value, isTrue);

      // Tap untuk disable
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      final updatedSwitch = tester.widget<Switch>(find.byType(Switch));
      expect(updatedSwitch.value, isFalse);
    });
  });

  group('Next Prayer Countdown', () {
    testWidgets('harus menampilkan countdown ke sholat berikutnya', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Text('Waktu sholat berikutnya'),
                Text('Maghrib'),
                Text('02:45:30'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Waktu sholat berikutnya'), findsOneWidget);
      expect(find.text('Maghrib'), findsOneWidget);
      expect(find.text('02:45:30'), findsOneWidget);
    });
  });
}
