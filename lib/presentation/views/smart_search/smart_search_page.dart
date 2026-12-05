import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/data/datasources/local/quran_topics_data.dart';
import 'package:mengaji/presentation/viewmodels/smart_search_viewmodel.dart';
import 'package:mengaji/presentation/views/quran/surah_detail_page.dart';

class SmartSearchPage extends ConsumerStatefulWidget {
  const SmartSearchPage({super.key});

  @override
  ConsumerState<SmartSearchPage> createState() => _SmartSearchPageState();
}

class _SmartSearchPageState extends ConsumerState<SmartSearchPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    if (query.isNotEmpty) {
      ref.read<SmartSearchNotifier>(smartSearchProvider.notifier).search(query);
    }
  }

  void _onTopicSelected(QuranTopic topic) {
    _searchController.text = topic.keywords.first;
    _onSearch(topic.keywords.first);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<TopicSearchResult> searchState = ref
        .watch<AsyncValue<TopicSearchResult>>(smartSearchProvider);
    final List<QuranTopic> allTopics = ref.watch<List<QuranTopic>>(
      allTopicsProvider,
    );
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final metrics = context.responsive;

    return Scaffold(
      appBar: AppBar(title: const Text('Temukan Jawaban'), centerTitle: true),
      body: Column(
        children: [
          // Search Bar Area
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: metrics.pageMargin,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LayoutTokens.maxReadingWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Apa yang sedang kamu rasakan?',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _searchController,
                      onSubmitted: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Contoh: sedih, marah, putus asa...',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: cs.surfaceContainerHighest.withValues(
                          alpha: 0.5,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Content Area
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LayoutTokens.maxReadingWidth,
                ),
                child: searchState.when(
              data: (result) {
                // State Awal: Tampilkan rekomendasi topik
                if (result.query.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Topik Populer',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 12,
                        children: allTopics.map((topic) {
                          return ActionChip(
                            avatar: Text(topic.emoji),
                            label: Text(topic.title),
                            onPressed: () => _onTopicSelected(topic),
                            backgroundColor: cs.surfaceContainerLow,
                            side: BorderSide(
                              color: cs.outlineVariant.withValues(alpha: 0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  );
                }

                // State Hasil Pencarian Kosong
                if (result.ayahs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off_outlined,
                          size: 64,
                          color: cs.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tidak ditemukan ayat terkait "${result.query}"',
                          style: textTheme.bodyLarge?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Coba kata kunci lain seperti "sedih", "takut", dll.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // State Menampilkan Hasil
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: result.ayahs.length,
                  itemBuilder: (context, index) {
                    final item = result.ayahs[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: cs.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: InkWell(
                        onTap: () {
                          // Navigasi ke detail surah dan scroll ke ayat
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  SurahDetailPage(
                                    surah: item.surah,
                                    initialAyahNumber: item.ayah.number,
                                  ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Header: Surah & Note
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'QS. ${item.surah.nameTransliteration}: ${item.ayah.number}',
                                          style: textTheme.labelLarge?.copyWith(
                                            color: cs.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        if (item.topicNote.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.secondaryContainer,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              item.topicNote,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        cs.onSecondaryContainer,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right, size: 20),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Arabic Text (menggunakan font Scheherazade yang dibundel secara lokal)
                              Text(
                                item.ayah.textUthmani,
                                style: TextStyle(
                                  fontFamily: 'Scheherazade',
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  height: 2.0,
                                  color: cs.onSurface,
                                ),
                                textAlign: TextAlign.right,
                              ),
                              const SizedBox(height: 12),

                              // Translation
                              Text(
                                item.ayah.translation ?? '',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              error: (err, stack) =>
                  Center(child: Text('Terjadi kesalahan: $err')),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
