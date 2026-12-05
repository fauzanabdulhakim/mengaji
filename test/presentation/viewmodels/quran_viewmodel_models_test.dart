// Test untuk ReadingProgressStats dan AyahRecommendation

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';

void main() {
  group('ReadingProgressStats', () {
    test('harus membuat instance dengan benar', () {
      const stats = ReadingProgressStats(
        ayahBookmarks: 10,
        surahBookmarks: 5,
        dailyStreak: 3,
        weeklyActivity: [1, 2, 3, 4, 5, 0, 0],
      );

      expect(stats.ayahBookmarks, 10);
      expect(stats.surahBookmarks, 5);
      expect(stats.dailyStreak, 3);
    });

    test('harus dapat memiliki nilai 0', () {
      const stats = ReadingProgressStats(
        ayahBookmarks: 0,
        surahBookmarks: 0,
        dailyStreak: 0,
        weeklyActivity: [0, 0, 0, 0, 0, 0, 0],
      );

      expect(stats.ayahBookmarks, 0);
      expect(stats.surahBookmarks, 0);
      expect(stats.dailyStreak, 0);
    });
  });

  group('AyahRecommendation', () {
    test('harus membuat instance dengan benar', () {
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      const ayah = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'بِسْمِ اللَّهِ',
        textUthmani: 'بِسْمِ اللَّهِ',
        juzNumber: 1,
        pageNumber: 1,
      );

      const recommendation = AyahRecommendation(
        surah: surah,
        ayah: ayah,
        slotLabel: 'Pagi',
      );

      expect(recommendation.surah.number, 1);
      expect(recommendation.ayah.number, 1);
      expect(recommendation.slotLabel, 'Pagi');
    });

    test('slotLabel harus sesuai dengan waktu', () {
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      const ayah = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'test',
        textUthmani: 'test',
        juzNumber: 1,
        pageNumber: 1,
      );

      final validSlots = ['Subuh', 'Pagi', 'Siang', 'Sore', 'Malam'];

      for (final slot in validSlots) {
        final recommendation = AyahRecommendation(
          surah: surah,
          ayah: ayah,
          slotLabel: slot,
        );
        expect(recommendation.slotLabel, slot);
      }
    });
  });
}
