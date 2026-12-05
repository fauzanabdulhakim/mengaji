// Widget test untuk komponen Settings

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Settings Page Structure', () {
    testWidgets('harus menampilkan section dengan judul', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text('Pengaturan')),
            body: ListView(
              children: const [
                _SettingsSection(title: 'Tampilan', children: []),
                _SettingsSection(title: 'Notifikasi', children: []),
                _SettingsSection(title: 'Tentang', children: []),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Tampilan'), findsOneWidget);
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Tentang'), findsOneWidget);
    });
  });

  group('Theme Settings', () {
    testWidgets('harus menampilkan opsi tema', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.brightness_6),
                  title: Text('Tema'),
                  subtitle: Text('Sistem'),
                  trailing: Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.brightness_6), findsOneWidget);
      expect(find.text('Tema'), findsOneWidget);
      expect(find.text('Sistem'), findsOneWidget);
    });

    testWidgets('tema dropdown harus memiliki 3 opsi', (tester) async {
      String selectedTheme = 'Sistem';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return DropdownButton<String>(
                  value: selectedTheme,
                  items: const [
                    DropdownMenuItem(value: 'Terang', child: Text('Terang')),
                    DropdownMenuItem(value: 'Gelap', child: Text('Gelap')),
                    DropdownMenuItem(value: 'Sistem', child: Text('Sistem')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        selectedTheme = value;
                      });
                    }
                  },
                );
              },
            ),
          ),
        ),
      );

      // Tap dropdown
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();

      // Verifikasi 3 opsi muncul
      expect(find.text('Terang'), findsWidgets);
      expect(find.text('Gelap'), findsWidgets);
      expect(find.text('Sistem'), findsWidgets);
    });
  });

  group('Notification Settings', () {
    testWidgets('harus menampilkan toggle notifikasi adzan', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwitchListTile(
              title: const Text('Notifikasi Adzan'),
              subtitle: const Text('Aktifkan notifikasi saat waktu sholat'),
              value: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Notifikasi Adzan'), findsOneWidget);
      expect(
        find.text('Aktifkan notifikasi saat waktu sholat'),
        findsOneWidget,
      );
      expect(find.byType(Switch), findsOneWidget);
    });
  });

  group('About Section', () {
    testWidgets('harus menampilkan versi aplikasi', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Versi'),
              trailing: Text('1.0.0'),
            ),
          ),
        ),
      );

      expect(find.text('Versi'), findsOneWidget);
      expect(find.text('1.0.0'), findsOneWidget);
    });

    testWidgets('harus menampilkan link ke kebijakan privasi', (tester) async {
      bool linkTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Kebijakan Privasi'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () {
                linkTapped = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Kebijakan Privasi'));
      await tester.pump();

      expect(linkTapped, isTrue);
    });

    testWidgets('harus menampilkan link rate app', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('Beri Rating'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Beri Rating'), findsOneWidget);
      expect(find.byIcon(Icons.star_outline), findsOneWidget);
    });

    testWidgets('harus menampilkan link share app', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Bagikan Aplikasi'),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Bagikan Aplikasi'), findsOneWidget);
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
    });
  });

  group('Font Size Settings', () {
    testWidgets('slider ukuran font harus bisa diubah', (tester) async {
      double fontSize = 16.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    const Text('Ukuran Font Quran'),
                    Slider(
                      value: fontSize,
                      min: 12.0,
                      max: 32.0,
                      divisions: 10,
                      label: fontSize.round().toString(),
                      onChanged: (value) {
                        setState(() {
                          fontSize = value;
                        });
                      },
                    ),
                    Text('Preview: ${fontSize.round()}'),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Ukuran Font Quran'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
    });
  });
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        ...children,
      ],
    );
  }
}
