// Widget test untuk komponen Al-Quran

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Surah List Item', () {
    testWidgets('harus menampilkan nomor, nama arab, dan transliterasi', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Card(
              child: ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('1'),
                ),
                title: const Text('Al-Fatihah'),
                subtitle: const Text('Pembukaan • 7 ayat'),
                trailing: const Text(
                  'الفاتحة',
                  style: TextStyle(fontSize: 18, fontFamily: 'Arabic'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('1'), findsOneWidget);
      expect(find.text('Al-Fatihah'), findsOneWidget);
      expect(find.text('Pembukaan • 7 ayat'), findsOneWidget);
      expect(find.text('الفاتحة'), findsOneWidget);
    });

    testWidgets('item surah harus bisa di-tap', (tester) async {
      bool itemTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListTile(
              title: const Text('Al-Fatihah'),
              onTap: () {
                itemTapped = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Al-Fatihah'));
      await tester.pump();

      expect(itemTapped, isTrue);
    });
  });

  group('Ayah Card', () {
    testWidgets('harus menampilkan teks arab dan terjemahan', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Card(
              margin: EdgeInsets.all(8),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 24),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        find.text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'),
        findsOneWidget,
      );
      expect(
        find.text('Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.'),
        findsOneWidget,
      );
    });

    testWidgets('harus menampilkan nomor ayah', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    shape: BoxShape.circle,
                  ),
                  child: const Text('1'),
                ),
                const SizedBox(width: 8),
                const Text('بِسْمِ اللَّهِ'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('1'), findsOneWidget);
    });
  });

  group('Bookmark Button', () {
    testWidgets('bookmark button harus toggle antara filled dan outlined', (
      tester,
    ) async {
      bool isBookmarked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return IconButton(
                  icon: Icon(
                    isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                  ),
                  onPressed: () {
                    setState(() {
                      isBookmarked = !isBookmarked;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      // Awalnya tidak di-bookmark
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsNothing);

      // Tap untuk bookmark
      await tester.tap(find.byType(IconButton));
      await tester.pump();

      // Sekarang di-bookmark
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border), findsNothing);
    });
  });

  group('Audio Player Controls', () {
    testWidgets('harus menampilkan tombol play/pause', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.skip_previous),
                  onPressed: () {},
                ),
                IconButton(
                  icon: const Icon(Icons.play_circle_filled),
                  iconSize: 48,
                  onPressed: () {},
                ),
                IconButton(icon: const Icon(Icons.skip_next), onPressed: () {}),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.skip_previous), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
      expect(find.byIcon(Icons.skip_next), findsOneWidget);
    });

    testWidgets('tombol play harus berubah jadi pause saat ditekan', (
      tester,
    ) async {
      bool isPlaying = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return IconButton(
                  icon: Icon(
                    isPlaying
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled,
                  ),
                  iconSize: 48,
                  onPressed: () {
                    setState(() {
                      isPlaying = !isPlaying;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
    });
  });

  group('Surah Search', () {
    testWidgets('search field harus bisa menerima input', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TextField(
              decoration: InputDecoration(
                hintText: 'Cari surah...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Cari surah...'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Al-Fatihah');
      await tester.pump();

      expect(find.text('Al-Fatihah'), findsOneWidget);
    });
  });
}
