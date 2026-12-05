// Unit test untuk model dan data SmartSearch

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/data/datasources/local/quran_topics_data.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/smart_search_viewmodel.dart';

void main() {
  group('Smart Search Models & Data Tests', () {
    test('quranTopicsData tidak boleh kosong dan memiliki keyword yang valid', () {
      expect(quranTopicsData, isNotEmpty);
      for (final topic in quranTopicsData) {
        expect(topic.id, isNotEmpty);
        expect(topic.title, isNotEmpty);
        expect(topic.keywords, isNotEmpty);
        expect(topic.references, isNotEmpty);
      }
    });

    test('TopicSearchResult inisialisasi default menghasilkan list kosong', () {
      const result = TopicSearchResult();
      expect(result.query, isEmpty);
      expect(result.matchedTopics, isEmpty);
      expect(result.ayahs, isEmpty);
    });

    test('TopicAyahDetail menyimpan objek surah, ayah, dan note dengan benar', () {
      const surah = Surah(
        number: 1,
        nameArabic: 'الفاتحة',
        nameTransliteration: 'Al-Fatihah',
        nameTranslation: 'Pembukaan',
        numberOfAyahs: 7,
        revelationType: 'meccan',
      );

      const ayah = Ayah(
        number: 1,
        surahNumber: 1,
        juzNumber: 1,
        pageNumber: 1,
        textArabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        textUthmani: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
      );

      const detail = TopicAyahDetail(
        surah: surah,
        ayah: ayah,
        topicNote: 'Catatan topik',
      );

      expect(detail.surah.number, equals(1));
      expect(detail.ayah.number, equals(1));
      expect(detail.ayah.surahNumber, equals(1));
      expect(detail.topicNote, equals('Catatan topik'));
    });
  });
}
