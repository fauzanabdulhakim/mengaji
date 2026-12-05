import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart' as rv;
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:mengaji/data/datasources/local/app_database.dart';
import 'package:mengaji/data/datasources/local/quran_dao.dart';
import 'package:mengaji/data/datasources/remote/quran_remote_datasource.dart';
import 'package:mengaji/data/repositories/quran_repository_impl.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/domain/repositories/quran_repository.dart';
import 'package:mengaji/domain/usecases/get_surahs_usecase.dart';
import 'package:mengaji/domain/usecases/toggle_bookmark_usecase.dart';
import 'package:sqflite/sqflite.dart';

final dbProvider = rv.FutureProvider<Database>((ref) async {
  return AppDatabase.instance();
});

final quranDaoProvider = rv.FutureProvider<QuranDao>((ref) async {
  final db = await ref.watch(dbProvider.future);
  return QuranDao(db);
});

final quranRemoteDataSourceProvider = rv.Provider<QuranRemoteDataSource>((ref) {
  return QuranRemoteDataSource();
});

final quranRepositoryProvider = rv.FutureProvider<QuranRepository>((ref) async {
  final dao = await ref.watch(quranDaoProvider.future);
  final remote = ref.watch(quranRemoteDataSourceProvider);
  return QuranRepositoryImpl(dao, remote);
});

final getSurahsUseCaseProvider = rv.FutureProvider<GetSurahsUseCase>((ref) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return GetSurahsUseCase(repo);
});

final toggleBookmarkUseCaseProvider =
    rv.FutureProvider<ToggleBookmarkUseCase>((ref) async {
      final repo = await ref.watch(quranRepositoryProvider.future);
      return ToggleBookmarkUseCase(repo);
    });

final surahListProvider = rv.FutureProvider<List<Surah>>((ref) async {
  final useCase = await ref.watch(getSurahsUseCaseProvider.future);
  return useCase();
});

final ayahListBySurahProvider = rv.FutureProvider.family<List<Ayah>, int>((
  ref,
  surahNumber,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getAyahsBySurah(surahNumber);
});

final bookmarkedAyahsBySurahProvider = rv.FutureProvider.family<List<int>, int>(
  (ref, surahNumber) async {
    final repo = await ref.watch(quranRepositoryProvider.future);
    return repo.getBookmarkedAyahsBySurah(surahNumber);
  },
);

final bookmarkedSurahNumbersProvider = rv.FutureProvider<List<int>>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getBookmarkedSurahNumbers();
});

final bookmarkedSurahsProvider = rv.FutureProvider<List<SurahBookmark>>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getBookmarkedSurahsWithTime();
});

final lastAyahBookmarksProvider = rv.FutureProvider<List<AyahBookmark>>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getLastAyahBookmarks(limit: 50);
});
final ayahAudioEditionsProvider = rv.FutureProvider<List<AudioEdition>>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getAyahAudioEditions();
});

final surahAudioEditionsProvider = rv.FutureProvider<List<AudioEdition>>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.getSurahAudioEditions();
});

final surahBookmarkedProvider = rv.FutureProvider.family<bool, int>((
  ref,
  surahNumber,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  return repo.isSurahBookmarked(surahNumber);
});

class ReadingProgressStats {
  final int ayahBookmarks;
  final int surahBookmarks;
  final int dailyStreak;
  final List<int>
  weeklyActivity; // Count of bookmarks for the last 7 days (today at index 6)

  const ReadingProgressStats({
    required this.ayahBookmarks,
    required this.surahBookmarks,
    required this.dailyStreak,
    required this.weeklyActivity,
  });
}

final readingProgressStatsProvider = rv.FutureProvider<ReadingProgressStats>((
  ref,
) async {
  final dao = await ref.watch(quranDaoProvider.future);

  final ayahCount = await dao.countAyahBookmarks();
  final bookmarkedSurahs = await dao.queryBookmarkedSurahs();
  final surahCount = bookmarkedSurahs.length;
  final createdAtList = await dao.queryAllBookmarkCreatedAt();
  final streak = _computeDailyStreak(createdAtList);
  final weekly = _computeWeeklyActivity(createdAtList);

  return ReadingProgressStats(
    ayahBookmarks: ayahCount,
    surahBookmarks: surahCount,
    dailyStreak: streak,
    weeklyActivity: weekly,
  );
});

List<int> _computeWeeklyActivity(List<int> timestamps) {
  // Initialize with 0 for last 7 days
  final activity = List<int>.filled(7, 0);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  for (final ms in timestamps) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final date = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(date).inDays;

    if (diff >= 0 && diff < 7) {
      // Index 6 is today, 5 is yesterday, etc.
      activity[6 - diff]++;
    }
  }
  return activity;
}

int _computeDailyStreak(List<int> timestamps) {
  if (timestamps.isEmpty) return 0;

  // Konversi ke tanggal (tanpa jam) dan hilangkan duplikat.
  final dates = timestamps
      .map((ms) => DateTime.fromMillisecondsSinceEpoch(ms))
      .map((dt) => DateTime(dt.year, dt.month, dt.day))
      .toSet()
      .toList();

  if (dates.isEmpty) return 0;

  dates.sort((a, b) => b.compareTo(a)); // descending

  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);

  if (dates.first.isAfter(todayDate)) {
    // Aktivitas di masa depan (seharusnya tidak ada), abaikan.
    return 0;
  }

  // Jika bookmark terakhir bukan hari ini dan bukan kemarin, streak putus (0).
  // TAPI, jika bookmark terakhir adalah KEMARIN, streak masih lanjut.
  // Logic asli: if (dates.first != todayDate) -> return 0.
  // Ini berarti kalau user belum bookmark HARI INI, streak jadi 0.
  // Biasanya streak itu "current streak", jadi kalau kemarin ada, hari ini belum, masih dihitung (pending).
  // Namun untuk simplifikasi "Active Streak", kita bisa anggap:
  // - Kalau last == today: streak berjalan.
  // - Kalau last == yesterday: streak berjalan.
  // - Kalau last < yesterday: streak 0.

  final lastDate = dates.first;
  final diff = todayDate.difference(lastDate).inDays;

  if (diff > 1) {
    return 0;
  }

  var streak = 1;
  var current = lastDate;

  for (var i = 1; i < dates.length; i++) {
    final expectedPrev = current.subtract(const Duration(days: 1));
    if (dates[i] == expectedPrev) {
      streak++;
      current = expectedPrev;
    } else if (dates[i].isBefore(expectedPrev)) {
      // Ada hari yang bolong, hentikan perhitungan streak.
      break;
    } else {
      continue;
    }
  }

  return streak;
}

class AyahRecommendation {
  final Surah surah;
  final Ayah ayah;
  final String slotLabel;

  const AyahRecommendation({
    required this.surah,
    required this.ayah,
    required this.slotLabel,
  });
}

final ayahRecommendationProvider = rv.FutureProvider<AyahRecommendation>((
  ref,
) async {
  final repo = await ref.watch(quranRepositoryProvider.future);
  final now = DateTime.now();
  final slotLabel = _currentTimeSlotLabel(now);
  final dateOnly = DateTime(now.year, now.month, now.day);
  final seed = dateOnly.millisecondsSinceEpoch ^ slotLabel.hashCode;
  final random = Random(seed);

  final surahs = await repo.getAllSurahs();
  if (surahs.isEmpty) {
    throw Exception('Tidak ada data surah untuk rekomendasi.');
  }

  final surah = surahs[random.nextInt(surahs.length)];
  final ayahNumber = 1 + random.nextInt(surah.numberOfAyahs);
  final ayah = await repo.getAyahByNumber(surah.number, ayahNumber);

  HomeProgressWidgetService.updateAyahWidget(
    arabic: ayah.textArabic,
    translation: ayah.translation ?? 'Terjemahan tidak tersedia',
    surah: 'QS. ${surah.nameTransliteration}: ${ayah.number}',
  );

  return AyahRecommendation(surah: surah, ayah: ayah, slotLabel: slotLabel);
});

String _currentTimeSlotLabel(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour < 6) {
    return 'Subuh';
  } else if (hour >= 6 && hour < 11) {
    return 'Pagi';
  } else if (hour >= 11 && hour < 15) {
    return 'Siang';
  } else if (hour >= 15 && hour < 18) {
    return 'Sore';
  } else {
    return 'Malam';
  }
}
