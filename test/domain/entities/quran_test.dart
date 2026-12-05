// Test untuk domain entities Quran
// Menguji Surah, Ayah, AyahBookmark, AudioEdition, TajweedData, TajweedMark

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/domain/entities/quran.dart';

void main() {
  group('Surah Entity', () {
    test('harus membuat instance Surah dengan benar', () {
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      expect(surah.number, 1);
      expect(surah.nameArabic, 'الفاتحة');
      expect(surah.nameTransliteration, 'Al-Fatihah');
      expect(surah.nameTranslation, 'Pembukaan');
      expect(surah.numberOfAyahs, 7);
      expect(surah.revelationType, 'Meccan');
    });

    test('dua Surah dengan nilai sama harus equal (Equatable)', () {
      const surah1 = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      const surah2 = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      expect(surah1, equals(surah2));
    });

    test('dua Surah dengan nilai berbeda harus tidak equal', () {
      const surah1 = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      const surah2 = Surah(
        number: 2,
        nameArabic: 'البقرة',
        nameTransliteration: 'Al-Baqarah',
        nameTranslation: 'Sapi Betina',
        numberOfAyahs: 286,
        revelationType: 'Medinan',
      );

      expect(surah1, isNot(equals(surah2)));
    });
  });

  group('Ayah Entity', () {
    test('harus membuat instance Ayah dengan benar', () {
      const ayah = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        textUthmani: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        juzNumber: 1,
        pageNumber: 1,
        translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
      );

      expect(ayah.number, 1);
      expect(ayah.surahNumber, 1);
      expect(ayah.juzNumber, 1);
      expect(ayah.pageNumber, 1);
      expect(ayah.textArabic, isNotEmpty);
      expect(ayah.translation, isNotNull);
    });

    test('Ayah tanpa tajweed dan translation harus valid', () {
      const ayah = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'بِسْمِ اللَّهِ',
        textUthmani: 'بِسْمِ اللَّهِ',
        juzNumber: 1,
        pageNumber: 1,
      );

      expect(ayah.tajweedData, isNull);
      expect(ayah.translation, isNull);
    });

    test('dua Ayah dengan nilai sama harus equal', () {
      const ayah1 = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'test',
        textUthmani: 'test',
        juzNumber: 1,
        pageNumber: 1,
      );

      const ayah2 = Ayah(
        number: 1,
        surahNumber: 1,
        textArabic: 'test',
        textUthmani: 'test',
        juzNumber: 1,
        pageNumber: 1,
      );

      expect(ayah1, equals(ayah2));
    });
  });

  group('AyahBookmark Entity', () {
    test('harus membuat instance AyahBookmark dengan benar', () {
      final createdAt = DateTime.now().millisecondsSinceEpoch;
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );
      final bookmark = AyahBookmark(
        surah: surah,
        ayahNumber: 1,
        createdAt: createdAt,
      );

      expect(bookmark.surah.number, 1);
      expect(bookmark.ayahNumber, 1);
      expect(bookmark.surah.nameTransliteration, 'Al-Fatihah');
      expect(bookmark.createdAt, createdAt);
    });

    test('dua AyahBookmark dengan nilai sama harus equal', () {
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'Meccan',
      );

      const bookmark1 = AyahBookmark(
        surah: surah,
        ayahNumber: 1,
        createdAt: 1234567890,
      );

      const bookmark2 = AyahBookmark(
        surah: surah,
        ayahNumber: 1,
        createdAt: 1234567890,
      );

      expect(bookmark1, equals(bookmark2));
    });
  });

  group('AudioEdition Entity', () {
    test('harus membuat instance AudioEdition dengan benar', () {
      const edition = AudioEdition(
        id: 'ar.alafasy',
        name: 'Mishary Rashid Alafasy',
        englishName: 'Alafasy',
        originalName: 'مشاري العفاسي',
      );

      expect(edition.id, 'ar.alafasy');
      expect(edition.name, 'Mishary Rashid Alafasy');
      expect(edition.englishName, 'Alafasy');
      expect(edition.originalName, 'مشاري العفاسي');
    });

    test('AudioEdition tanpa optional fields harus valid', () {
      const edition = AudioEdition(id: 'test', name: 'Test Edition');

      expect(edition.englishName, isNull);
      expect(edition.originalName, isNull);
    });
  });

  group('TajweedData Entity', () {
    test('harus membuat instance TajweedData dengan benar', () {
      const tajweed = TajweedData(
        marks: [
          TajweedMark(
            startIndex: 0,
            endIndex: 5,
            type: TajweedType.ikhfa,
            explanation: 'Ikhfa Haqiqi',
          ),
        ],
      );

      expect(tajweed.marks.length, 1);
      expect(tajweed.marks.first.type, TajweedType.ikhfa);
    });
  });

  group('TajweedMark Entity', () {
    test('harus membuat instance TajweedMark dengan benar', () {
      const mark = TajweedMark(
        startIndex: 0,
        endIndex: 5,
        type: TajweedType.idgham,
        explanation: 'Idgham bighunnah',
      );

      expect(mark.startIndex, 0);
      expect(mark.endIndex, 5);
      expect(mark.type, TajweedType.idgham);
      expect(mark.explanation, 'Idgham bighunnah');
    });
  });

  group('TajweedType Enum', () {
    test('harus memiliki semua nilai yang diperlukan', () {
      expect(TajweedType.values, contains(TajweedType.ikhfa));
      expect(TajweedType.values, contains(TajweedType.idgham));
      expect(TajweedType.values, contains(TajweedType.iqlab));
      expect(TajweedType.values, contains(TajweedType.ghunnah));
      expect(TajweedType.values, contains(TajweedType.qalqalah));
      expect(TajweedType.values, contains(TajweedType.mad));
      expect(TajweedType.values, contains(TajweedType.madWajib));
      expect(TajweedType.values, contains(TajweedType.madJaiz));
      expect(TajweedType.values, contains(TajweedType.madLazim));
    });
  });
}
