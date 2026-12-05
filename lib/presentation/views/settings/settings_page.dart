import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/responsive/window_size_class.dart';
import 'package:mengaji/core/widgets/home_progress_widget_service.dart';
import 'package:mengaji/domain/entities/quran.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';
import 'package:mengaji/presentation/views/quran/surah_detail_page.dart';
import 'package:mengaji/presentation/widgets/responsive_container.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/feature_flags.dart';
import '../../viewmodels/backup_viewmodel.dart';
import '../../viewmodels/user_profile_viewmodel.dart';
import '../backup/backup_bottom_sheet.dart';

final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  final version = info.version;
  return 'v$version';
});

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final GlobalKey _settingsHeaderKey = GlobalKey();
  final GlobalKey _settingsProfileCardKey = GlobalKey();
  final GlobalKey _settingsAppSettingsKey = GlobalKey();
  bool _hasStartedSettingsTour = false;

  int _selectedBookmarkTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(backupViewModelProvider).initialize();
    });
  }

  void _startSettingsTourIfNeeded(BuildContext showcaseContext) {
    // Hindari multiple calls pada satu lifecycle
    if (_hasStartedSettingsTour) {
      return;
    }
    _hasStartedSettingsTour = true;

    // Delay untuk memastikan widget tree sudah stabil
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final completed =
            prefs.getBool('tour_settings_page_completed') ?? false;
        if (!mounted || completed) {
          return;
        }
        await prefs.setBool('tour_settings_page_completed', true);

        if (!mounted) return;
        if (!showcaseContext.mounted) return;

        // ignore: deprecated_member_use
        ShowCaseWidget.of(showcaseContext).startShowCase(<GlobalKey>[
          _settingsHeaderKey,
          _settingsProfileCardKey,
          _settingsAppSettingsKey,
        ]);
      } catch (e) {
        // Ignore showcase errors - fitur tour guide tidak kritikal
        debugPrint('Showcase error: $e');
      }
    });
  }

  Widget _buildTabButton(
    int index,
    String label,
    ColorScheme cs,
    TextTheme textTheme,
  ) {
    final isSelected = _selectedBookmarkTab == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedBookmarkTab = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: textTheme.bodyMedium?.copyWith(
            color: isSelected ? cs.onPrimary : cs.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildBookmarkList(
    BuildContext context,
    List<dynamic> items,
    bool isAyah,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            isAyah ? 'Belum ada bookmark ayat' : 'Belum ada bookmark surat',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    // Logic "Lihat Semua" dipindah ke parent, jadi di sini hanya render list
    // Ambil max 2 item untuk preview
    final visible = items.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in visible) ...[
          _buildItemCard(context, item, isAyah),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildItemCard(BuildContext context, dynamic item, bool isAyah) {
    String title;
    String subtitle;
    int createdAtData = 0;
    VoidCallback? onTap;

    if (isAyah && item is AyahBookmark) {
      final b = item;
      title = b.ayahNumber <= 0
          ? 'QS. ${b.surah.nameTransliteration} ${b.surah.number}'
          : 'QS. ${b.surah.nameTransliteration} ${b.surah.number}:${b.ayahNumber}';
      createdAtData = b.createdAt;

      final date = DateTime.fromMillisecondsSinceEpoch(createdAtData);
      final formattedDate = DateFormat('dd MMM yyyy HH:mm').format(date);
      subtitle = '${b.surah.nameTranslation} • $formattedDate';

      onTap = () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SurahDetailPage(
              surah: b.surah,
              initialAyahNumber: b.ayahNumber,
            ),
          ),
        );
      };
    } else if (!isAyah && item is SurahBookmark) {
      final b = item;
      final s = b.surah;
      title = 'QS. ${s.nameTransliteration} ${s.number}';
      createdAtData = b.createdAt;

      final date = DateTime.fromMillisecondsSinceEpoch(createdAtData);
      final formattedDate = DateFormat('dd MMM yyyy HH:mm').format(date);
      subtitle = '${s.numberOfAyahs} Ayat • $formattedDate';

      onTap = () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => SurahDetailPage(surah: s)),
        );
      };
    } else {
      title = '?';
      subtitle = '?';
    }

    return _BookmarkCard(title: title, subtitle: subtitle, onTap: onTap);
  }

  void _showAllBookmarks(
    BuildContext context,
    List<dynamic> items,
    bool isAyah,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          isAyah ? 'Bookmark Ayat' : 'Bookmark Surat',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      return _buildItemCard(ctx, items[index], isAyah);
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSettingsTourContainer(
    BuildContext context, {
    required String title,
    required String description,
    required bool showBack,
    bool isLastStep = false,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: textTheme.bodySmall?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (showBack)
                TextButton(
                  onPressed: () {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).previous();
                  },
                  child: const Text('Mundur'),
                ),
              if (showBack) const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  if (isLastStep) {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).dismiss();
                  } else {
                    // ignore: deprecated_member_use
                    ShowCaseWidget.of(context).next();
                  }
                },
                child: Text(isLastStep ? 'Selesai' : 'Lanjut'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditNameDialog() async {
    final controller = TextEditingController(
      text: ref.read(userProfileProvider).name,
    );

    final String? newName = await showDialog<String>(
      context: context,
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            final currentText = controller.text.trim();
            final isValid = currentText.length >= 2;
            final isChanged =
                currentText != ref.read(userProfileProvider).name.trim();
            final canSave = isValid && isChanged;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 0),
              contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              title: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: cs.primary.withValues(alpha: 0.16),
                    child: Icon(Icons.person, size: 20, color: cs.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Edit Profil',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Nama akan ditampilkan di beranda dan profil.',
                          style: textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'Nama lengkap',
                      hintText: 'Masukkan nama lengkap kamu',
                      prefixIcon: const Icon(Icons.edit),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cs.primary, width: 1.6),
                      ),
                    ),
                    onChanged: (_) {
                      setState(() {});
                    },
                    onSubmitted: (_) {
                      if (canSave) {
                        Navigator.of(dialogContext).pop(controller.text.trim());
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: isValid ? 0.0 : 1.0,
                          child: Text(
                            'Minimal 2 karakter.',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.error,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '${currentText.length} huruf',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: canSave
                      ? () {
                          Navigator.of(
                            dialogContext,
                          ).pop(controller.text.trim());
                        }
                      : null,
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (newName != null && newName.isNotEmpty) {
      ref.read(userProfileProvider.notifier).updateName(newName);
    }
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 85,
    );
    if (picked == null) return;

    final appDir = await getApplicationDocumentsDirectory();
    final fileName =
        'profile_avatar_${DateTime.now().millisecondsSinceEpoch}.png';
    final savedImage = await File(picked.path).copy('${appDir.path}/$fileName');

    ref.read(userProfileProvider.notifier).updateAvatarPath(savedImage.path);
  }

  Future<void> _showProfileActionsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Edit Profil',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.photo),
                title: const Text('Ubah foto profil'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _pickAvatar();
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Ubah nama'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _showEditNameDialog();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProfile = ref.watch(userProfileProvider);
    final userName = userProfile.name;
    final avatarFile = userProfile.avatarPath != null
        ? File(userProfile.avatarPath!)
        : null;
    final avatarUrl = userProfile.avatarUrl;

    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    // Jika tour guide dinonaktifkan, langsung return layout tanpa ShowCaseWidget
    if (!kEnableTourGuide) {
      final metrics = context.responsive;
      final profileAndBookmarksPane = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Profile Card
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  cs.primary.withValues(alpha: 0.12),
                  cs.primaryContainer.withValues(alpha: 0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfileHeader(
                      name: userName,
                      avatarFile: avatarFile,
                      avatarUrl: avatarUrl,
                      onEdit: _showProfileActionsSheet,
                    ),
                    const SizedBox(height: 12),
                    const _ReadingStatsRow(),
                  ],
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    tooltip: 'Bagikan aplikasi',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (ctx) => _ProfileSharePreviewPage(
                            userName: userName,
                            avatarFile: avatarFile,
                            avatarUrl: avatarUrl,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Bookmarks
          Consumer(
            builder: (context, ref, _) {
              final asyncAyahBookmarks = ref.watch(lastAyahBookmarksProvider);
              final asyncSurahBookmarks = ref.watch(bookmarkedSurahsProvider);

              final List<dynamic> currentItems = _selectedBookmarkTab == 0
                  ? (asyncAyahBookmarks.asData?.value ?? [])
                  : (asyncSurahBookmarks.asData?.value ?? []);

              final bool showSeeAll = currentItems.length > 2;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bookmark Terakhir',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildTabButton(0, 'Ayat', cs, textTheme),
                            _buildTabButton(1, 'Surat', cs, textTheme),
                          ],
                        ),
                      ),
                      if (showSeeAll)
                        TextButton(
                          onPressed: () {
                            _showAllBookmarks(
                              context,
                              currentItems,
                              _selectedBookmarkTab == 0,
                            );
                          },
                          child: const Text('Lihat Semua'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_selectedBookmarkTab == 0)
                    asyncAyahBookmarks.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, s) => const SizedBox.shrink(),
                      data: (items) => _buildBookmarkList(context, items, true),
                    )
                  else
                    asyncSurahBookmarks.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, s) => const SizedBox.shrink(),
                      data: (items) =>
                          _buildBookmarkList(context, items, false),
                    ),
                ],
              );
            },
          ),
        ],
      );

      final appSettingsPane = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pengaturan Aplikasi',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const _AccountSettingsList(),
        ],
      );

      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: metrics.useTwoPane
                  ? LayoutTokens.maxContentWidth
                  : LayoutTokens.maxReadingWidth,
            ),
            child: Scrollbar(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  metrics.pageMargin,
                  20,
                  metrics.pageMargin,
                  24,
                ),
                child: AdaptiveTwoPane(
                  breakpoint: 760,
                  primaryWidth: 380,
                  primary: profileAndBookmarksPane,
                  secondary: appSettingsPane,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // ignore: deprecated_member_use
    return ShowCaseWidget(
      builder: (showcaseContext) {
        _startSettingsTourIfNeeded(showcaseContext);
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              const SizedBox(height: 16),
              Showcase.withWidget(
                key: _settingsProfileCardKey,
                container: _buildSettingsTourContainer(
                  showcaseContext,
                  title: 'Kartu Profil & Progres',
                  description:
                      'Di sini kamu bisa melihat dan mengedit nama, foto profil, serta ringkasan progres bacaan Al-Quran.',
                  showBack: true,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        cs.primary.withValues(alpha: 0.12),
                        cs.primaryContainer.withValues(alpha: 0.05),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Stack(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ProfileHeader(
                            name: userName,
                            avatarFile: avatarFile,
                            avatarUrl: avatarUrl,
                            onEdit: _showProfileActionsSheet,
                          ),
                          const SizedBox(height: 12),
                          const _ReadingStatsRow(),
                        ],
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: 'Bagikan aplikasi',
                          icon: const Icon(Icons.share_outlined),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (ctx) => _ProfileSharePreviewPage(
                                  userName: userName,
                                  avatarFile: avatarFile,
                                  avatarUrl: avatarUrl,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Consumer(
                builder: (context, ref, _) {
                  final asyncAyahBookmarks = ref.watch(
                    lastAyahBookmarksProvider,
                  );
                  final asyncSurahBookmarks = ref.watch(
                    bookmarkedSurahsProvider,
                  );

                  final List<dynamic> currentItems = _selectedBookmarkTab == 0
                      ? (asyncAyahBookmarks.asData?.value ?? [])
                      : (asyncSurahBookmarks.asData?.value ?? []);

                  final bool showSeeAll = currentItems.length > 2;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bookmark Terakhir',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            padding: const EdgeInsets.all(4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildTabButton(0, 'Ayat', cs, textTheme),
                                _buildTabButton(1, 'Surat', cs, textTheme),
                              ],
                            ),
                          ),
                          if (showSeeAll)
                            TextButton(
                              onPressed: () {
                                _showAllBookmarks(
                                  context,
                                  currentItems,
                                  _selectedBookmarkTab == 0,
                                );
                              },
                              child: const Text('Lihat Semua'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_selectedBookmarkTab == 0)
                        asyncAyahBookmarks.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, s) => const SizedBox.shrink(),
                          data: (items) =>
                              _buildBookmarkList(context, items, true),
                        )
                      else
                        asyncSurahBookmarks.when(
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (e, s) => const SizedBox.shrink(),
                          data: (items) =>
                              _buildBookmarkList(context, items, false),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(
                'Pengaturan Aplikasi',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Showcase.withWidget(
                key: _settingsAppSettingsKey,
                container: _buildSettingsTourContainer(
                  showcaseContext,
                  title: 'Pengaturan Aplikasi',
                  description:
                      'Atur preferensi aplikasi seperti tema, ukuran teks, dan pengaturan lainnya di bagian ini.',
                  showBack: true,
                  isLastStep: true,
                ),
                child: const _AccountSettingsList(),
              ),
            ],
          ),
        ),
      ),
    );
  },
    );
  }
}

class _ProfileSharePreviewPage extends StatefulWidget {
  final String userName;
  final File? avatarFile;
  final String? avatarUrl;

  const _ProfileSharePreviewPage({
    required this.userName,
    required this.avatarFile,
    required this.avatarUrl,
  });

  @override
  State<_ProfileSharePreviewPage> createState() =>
      _ProfileSharePreviewPageState();
}

class _ProfileSharePreviewPageState extends State<_ProfileSharePreviewPage> {
  final GlobalKey _previewKey = GlobalKey();

  Future<void> _shareProfileAsImage() async {
    try {
      final boundary =
          _previewKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyiapkan tampilan untuk dibagikan.'),
          ),
        );
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/mengaji_profile_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Profil dan progres Mengaji saya di aplikasi Mengaji.',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Terjadi kesalahan saat membuat gambar untuk dibagikan.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final sharedAtLabel = DateFormat('d MMMM yyyy', 'id_ID').format(now);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Preview',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              RepaintBoundary(
                key: _previewKey,
                child: _buildShareCard(cs, textTheme, sharedAtLabel),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: _shareProfileAsImage,
                icon: const Icon(Icons.share),
                label: const Text('Bagikan gambar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShareCard(
    ColorScheme cs,
    TextTheme textTheme,
    String sharedAtLabel,
  ) {
    final name = widget.userName.trim().isEmpty
        ? 'Sahabat Mengaji'
        : widget.userName.trim();

    return Container(
      width: 380,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F172A),
            Color(0xFF1E293B),
            Color(0xFF0A1120),
          ],
        ),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Profil
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: const Color(0xFF1E293B),
                backgroundImage: widget.avatarFile != null
                    ? FileImage(widget.avatarFile!)
                    : widget.avatarUrl != null
                    ? NetworkImage(widget.avatarUrl!) as ImageProvider
                    : null,
                child: widget.avatarFile == null && widget.avatarUrl == null
                    ? Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF38BDF8),
                          fontSize: 26,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Baris Statistik Membaca
          const _ShareReadingStatsSection(),
          const SizedBox(height: 20),
          // Kutipan Hadits
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B).withValues(alpha: 0.6),
            ),
            child: const Text(
              '“Sebaik-baik kalian adalah orang yang belajar Al-Qur\'an dan mengajarkannya.”\n(HR. Bukhari)',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 12,
                fontStyle: FontStyle.italic,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 22),
          // Footer Branding
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'MENGAJI',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    sharedAtLabel,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShareReadingStatsSection extends ConsumerWidget {
  const _ShareReadingStatsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(readingProgressStatsProvider);
    final stats = asyncStats.asData?.value;
    final ayahVal = stats?.ayahBookmarks.toString() ?? '0';
    final streakVal = stats?.dailyStreak.toString() ?? '0';
    final surahVal = stats?.surahBookmarks.toString() ?? '0';

    return Row(
      children: [
        Expanded(
          child: _buildShareStatItem(
            icon: Icons.menu_book_rounded,
            iconColor: const Color(0xFF4ADE80),
            label: 'Ayat Dibaca',
            value: ayahVal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildShareStatItem(
            icon: Icons.local_fire_department_rounded,
            iconColor: const Color(0xFFFB923C),
            label: 'Streak Hari',
            value: streakVal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildShareStatItem(
            icon: Icons.task_alt_rounded,
            iconColor: const Color(0xFF2DD4BF),
            label: 'Surah Selesai',
            value: surahVal,
          ),
        ),
      ],
    );
  }

  Widget _buildShareStatItem({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.9),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String name;
  final File? avatarFile;
  final String? avatarUrl;
  final VoidCallback onEdit;

  const _ProfileHeader({
    required this.name,
    required this.avatarFile,
    required this.avatarUrl,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: cs.primary.withValues(alpha: 0.15),
              backgroundImage: avatarFile != null
                  ? FileImage(avatarFile!)
                  : avatarUrl != null
                  ? NetworkImage(avatarUrl!) as ImageProvider
                  : null,
              child: avatarFile == null && avatarUrl == null
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: cs.primary,
                      ),
                    )
                  : null,
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Icon(Icons.edit, size: 16, color: cs.onPrimary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          name,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _ReadingStatsRow extends ConsumerWidget {
  const _ReadingStatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStats = ref.watch(readingProgressStatsProvider);

    return asyncStats.when(
      loading: () {
        final cs = Theme.of(context).colorScheme;
        final base = cs.surfaceContainerHighest.withValues(alpha: 0.5);
        final highlight = cs.surface.withValues(alpha: 0.9);
        return Shimmer.fromColors(
          baseColor: base,
          highlightColor: highlight,
          child: const Row(
            children: [
              Expanded(
                child: _StatsCard(
                  icon: Icons.menu_book,
                  iconColor: Colors.green,
                  label: 'Ayat Selesai',
                  value: '-',
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _StatsCard(
                  icon: Icons.local_fire_department,
                  iconColor: Colors.orange,
                  label: 'Harian Streak',
                  value: '-',
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _StatsCard(
                  icon: Icons.task_alt,
                  iconColor: Colors.teal,
                  label: 'Surah Selesai',
                  value: '-',
                ),
              ),
            ],
          ),
        );
      },
      error: (err, stack) => const Row(
        children: [
          Expanded(
            child: _StatsCard(
              icon: Icons.menu_book,
              iconColor: Colors.green,
              label: 'Ayat Selesai',
              value: '0',
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: _StatsCard(
              icon: Icons.local_fire_department,
              iconColor: Colors.orange,
              label: 'Harian Streak',
              value: '0',
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: _StatsCard(
              icon: Icons.task_alt,
              iconColor: Colors.teal,
              label: 'Surah Selesai',
              value: '0',
            ),
          ),
        ],
      ),
      data: (stats) {
        HomeProgressWidgetService.updateStats(
          ayahDone: stats.ayahBookmarks,
          surahDone: stats.surahBookmarks,
          dailyStreak: stats.dailyStreak,
        );

        return Row(
          children: [
            Expanded(
              child: _StatsCard(
                icon: Icons.menu_book,
                iconColor: Colors.green,
                label: 'Ayat Selesai',
                value: stats.ayahBookmarks.toString(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatsCard(
                icon: Icons.local_fire_department,
                iconColor: Colors.orange,
                label: 'Harian Streak',
                value: stats.dailyStreak.toString(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatsCard(
                icon: Icons.task_alt,
                iconColor: Colors.teal,
                label: 'Surah Selesai',
                value: stats.surahBookmarks.toString(),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatsCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _StatsCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    // Paksa label menjadi dua baris dengan memecah pada spasi pertama jika ada.
    final String labelForDisplay;
    final firstSpace = label.indexOf(' ');
    if (firstSpace != -1) {
      labelForDisplay =
          '${label.substring(0, firstSpace)}\n${label.substring(firstSpace + 1)}';
    } else {
      labelForDisplay = label;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 24, color: iconColor),
        const SizedBox(height: 8),
        Text(
          labelForDisplay,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _BookmarkCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _BookmarkCard({
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.bookmark, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountSettingsList extends ConsumerWidget {
  const _AccountSettingsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch<AppSettings>(appSettingsProvider);
    final isDark = settings.theme == AppThemePreference.dark;
    final appVersion = ref.watch(appVersionProvider);

    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile.adaptive(
            value: isDark,
            onChanged: (value) {
              final target = value
                  ? AppThemePreference.dark
                  : AppThemePreference.light;
              ref
                  .read<AppSettingsNotifier>(appSettingsProvider.notifier)
                  .setTheme(target);
            },
            secondary: Icon(Icons.dark_mode, color: cs.primary),
            title: const Text('Mode gelap'),
            subtitle: Text(
              'Aktifkan tema gelap untuk aplikasi',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          SwitchListTile.adaptive(
            value: settings.showTajweed,
            onChanged: (value) {
              ref
                  .read<AppSettingsNotifier>(appSettingsProvider.notifier)
                  .setShowTajweed(value);
            },
            secondary: Icon(Icons.visibility, color: cs.primary),
            title: const Text('Tampilkan warna tajwid'),
            subtitle: Text(
              'Warna pada teks ayat sesuai aturan tajwid',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.format_size, color: cs.primary),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Ukuran huruf Arab'),
                          Text(
                            'Sesuaikan ukuran teks ayat Al-Qur\'an (${settings.arabicFontSize.round()} pt)',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: settings.arabicFontSize.clamp(20.0, 44.0),
                  min: 20.0,
                  max: 44.0,
                  divisions: 12,
                  label: '${settings.arabicFontSize.round()} pt',
                  onChanged: (value) {
                    ref
                        .read<AppSettingsNotifier>(appSettingsProvider.notifier)
                        .setArabicFontSize(value);
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          ListTile(
            leading: Icon(Icons.cloud_sync, color: cs.primary),
            title: const Text('Backup & Restore'),
            subtitle: Text(
              'Simpan dan pulihkan data ke Google Drive',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: cs.onSurface.withValues(alpha: 0.6),
            ),
            onTap: () {
              showBackupBottomSheet(context);
            },
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          ListTile(
            leading: Icon(Icons.star_rate_rounded, color: cs.primary),
            title: const Text('Beri Rating 5 Bintang'),
            subtitle: Text(
              'Dukung dakwah Aplikasi Mengaji di Google Play Store',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
            trailing: Icon(
              Icons.open_in_new,
              size: 18,
              color: cs.onSurface.withValues(alpha: 0.6),
            ),
            onTap: () async {
              final uri = Uri.parse(
                'https://play.google.com/store/apps/details?id=com.zantech.mengaji',
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          ListTile(
            leading: Icon(Icons.share_outlined, color: cs.primary),
            title: const Text('Bagikan Aplikasi Mengaji'),
            subtitle: Text(
              'Ajak keluarga & sahabat mengaji bersama',
              style: textTheme.bodySmall?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: cs.onSurface.withValues(alpha: 0.6),
            ),
            onTap: () async {
              await SharePlus.instance.share(
                ShareParams(
                  text:
                      'Yuk baca Al-Qur\'an 30 Juz lengkap dengan tajwid berwarna, jadwal sholat & alarm adzan, arah kiblat, dan tasbih digital di Aplikasi Mengaji!\n\n'
                      'Download gratis di Google Play Store:\n'
                      'https://play.google.com/store/apps/details?id=com.zantech.mengaji\n'
                      'Portal Web: https://mengaji.zhntopup.com',
                ),
              );
            },
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          if (ref.watch(backupViewModelProvider).isAuthenticated) ...[
            ListTile(
              leading: Icon(Icons.logout, color: cs.primary),
              title: const Text(
                'Keluar',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Keluar dari Akun Google'),
                    content: const Text(
                      'Anda akan terputus dari akun Google. Data di HP ini tetap aman.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: cs.error,
                          foregroundColor: cs.onError,
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          ref.read(backupViewModelProvider).signOut();
                          ref
                              .read(userProfileProvider.notifier)
                              .resetToDefault();
                        },
                        child: const Text('Keluar'),
                      ),
                    ],
                  ),
                );
              },
            ),
            Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: appVersion.when(
              data: (version) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Versi aplikasi',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      version,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              },
              loading: () {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Versi aplikasi',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      ),
                    ),
                  ],
                );
              },
              error: (error, stackTrace) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Versi aplikasi',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      'Tidak tersedia',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
