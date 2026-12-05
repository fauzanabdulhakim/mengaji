import 'package:mengaji/domain/entities/quran.dart';

abstract class QuranRepository {
  Future<List<Surah>> getAllSurahs();
  Future<Surah> getSurahByNumber(int number);
  Future<List<Ayah>> getAyahsBySurah(int surahNumber);
  Future<Ayah> getAyahByNumber(int surahNumber, int ayahNumber);
  Future<void> downloadTranslation(String languageCode);
  Future<List<String>> getAvailableLanguages();
  Future<List<int>> getBookmarkedAyahsBySurah(int surahNumber);
  Future<void> toggleBookmark(int surahNumber, int ayahNumber);
  Future<List<AyahBookmark>> getLastAyahBookmarks({int limit = 50});
  Future<List<int>> getBookmarkedSurahNumbers();
  Future<List<SurahBookmark>> getBookmarkedSurahsWithTime();
  Future<bool> isSurahBookmarked(int surahNumber);
  Future<void> toggleSurahBookmark(int surahNumber);
  Future<List<AudioEdition>> getAyahAudioEditions();
  Future<List<AudioEdition>> getSurahAudioEditions();
}
