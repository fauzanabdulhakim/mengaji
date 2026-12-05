import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:mengaji/core/constants/api_constants.dart';
import 'package:mengaji/data/datasources/local/quran_topics_data.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';

// State untuk menyimpan hasil pencarian
class TopicSearchResult {
  final String query;
  final List<QuranTopic> matchedTopics;
  final List<TopicAyahDetail> ayahs;

  const TopicSearchResult({
    this.query = '',
    this.matchedTopics = const [],
    this.ayahs = const [],
  });
}

// Model detail ayat hasil pencarian
class TopicAyahDetail {
  final Surah surah;
  final Ayah ayah;
  final String topicNote;

  const TopicAyahDetail({
    required this.surah,
    required this.ayah,
    required this.topicNote,
  });
}

class SmartSearchNotifier extends StateNotifier<AsyncValue<TopicSearchResult>> {
  final Ref _ref;
  List<QuranTopic>? _cachedTopics;

  SmartSearchNotifier(this._ref)
    : super(const AsyncValue.data(TopicSearchResult()));

  Future<List<QuranTopic>> _loadTopics() async {
    if (_cachedTopics != null && _cachedTopics!.isNotEmpty) {
      return _cachedTopics!;
    }
    try {
      final resp = await http
          .get(Uri.parse(kVpsTopicsApiUrl))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final List<dynamic> list = jsonDecode(resp.body) as List<dynamic>;
        final parsed = list
            .whereType<Map<String, dynamic>>()
            .map((m) {
              final refs = (m['references'] as List<dynamic>? ?? [])
                  .whereType<Map<String, dynamic>>()
                  .map(
                    (r) => TopicAyahReference(
                      surahNumber: (r['surahNumber'] as num).toInt(),
                      ayahNumber: (r['ayahNumber'] as num).toInt(),
                      note: (r['note'] as String?) ?? '',
                    ),
                  )
                  .toList();
              return QuranTopic(
                id: (m['id'] as String?) ?? '',
                title: (m['title'] as String?) ?? '',
                emoji: (m['emoji'] as String?) ?? '📖',
                keywords: (m['keywords'] as List<dynamic>? ?? [])
                    .whereType<String>()
                    .toList(),
                references: refs,
              );
            })
            .where((t) => t.id.isNotEmpty && t.references.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          _cachedTopics = parsed;
          return parsed;
        }
      }
    } catch (_) {
      // Fallback ke data topik lokal jika offline
    }
    _cachedTopics = quranTopicsData;
    return quranTopicsData;
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      state = const AsyncValue.data(TopicSearchResult());
      return;
    }

    state = const AsyncValue.loading();

    try {
      final topicsSource = await _loadTopics();
      final normalizedQuery = query.toLowerCase().trim();
      final matchedTopics = <QuranTopic>[];
      final uniqueReferences = <String, TopicAyahReference>{};

      // 1. Cari topik yang cocok berdasarkan keyword
      for (final topic in topicsSource) {
        bool isMatch = false;

        // Exact partial match
        if (topic.keywords.any(
          (k) => normalizedQuery.contains(k) || k.contains(normalizedQuery),
        )) {
          isMatch = true;
        }

        // Fuzzy match (optional, bisa pakai package string_similarity jika ada, tapi manual dulu)
        // Kita pakai simple inclusion check di atas.

        if (isMatch) {
          matchedTopics.add(topic);
          for (final ref in topic.references) {
            final key = '${ref.surahNumber}:${ref.ayahNumber}';
            if (!uniqueReferences.containsKey(key)) {
              uniqueReferences[key] = ref;
            }
          }
        }
      }

      // 2. Fetch detail ayat dari repository (Optimasi: ambil surah list sekali di luar loop)
      final repo = await _ref.read(quranRepositoryProvider.future);
      final surahList = await repo.getAllSurahs();
      final surahMap = {for (final s in surahList) s.number: s};
      final resultAyahs = <TopicAyahDetail>[];

      for (final ref in uniqueReferences.values) {
        final surah = surahMap[ref.surahNumber];
        if (surah == null) continue;

        final ayah = await repo.getAyahByNumber(
          ref.surahNumber,
          ref.ayahNumber,
        );

        resultAyahs.add(
          TopicAyahDetail(surah: surah, ayah: ayah, topicNote: ref.note),
        );
      }

      state = AsyncValue.data(
        TopicSearchResult(
          query: query,
          matchedTopics: matchedTopics,
          ayahs: resultAyahs,
        ),
      );
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final smartSearchProvider =
    StateNotifierProvider<SmartSearchNotifier, AsyncValue<TopicSearchResult>>((
      Ref ref,
    ) {
      return SmartSearchNotifier(ref);
    });

// Provider untuk semua topik (untuk ditampilkan di chip awal)
final allTopicsProvider = Provider<List<QuranTopic>>((ref) {
  return quranTopicsData;
});
