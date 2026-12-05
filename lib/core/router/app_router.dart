import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/views/onboarding/onboarding_page.dart';
import 'package:mengaji/presentation/views/quran/surah_detail_page.dart';
import 'package:mengaji/presentation/views/smart_search/smart_search_page.dart';
import 'package:mengaji/presentation/widgets/scaffold_with_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<bool> _hasCompletedOnboarding() async {
  // Pada platform Web, langsung izinkan akses ke halaman utama/deep-link agar ramah mesin pencari (SEO)
  if (kIsWeb) return true;
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('settings_onboarding_completed') ?? false;
}

/// Widget pemuat Deep Link untuk rute `/surah/:surahNumber` dan `/qs/:surahNumber/:ayahNumber`
class DeepLinkSurahPage extends ConsumerWidget {
  final int surahNumber;
  final int? initialAyahNumber;

  const DeepLinkSurahPage({
    super.key,
    required this.surahNumber,
    this.initialAyahNumber,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahsAsync = ref.watch(surahListProvider);
    return surahsAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Mengaji')),
        body: Center(child: Text('Gagal memuat surah: $err')),
      ),
      data: (surahs) {
        final surah = surahs.firstWhere(
          (s) => s.number == surahNumber,
          orElse: () => surahs.first,
        );
        return SurahDetailPage(
          surah: surah,
          initialAyahNumber: initialAyahNumber,
        );
      },
    );
  }
}

final appRouter = GoRouter(
  initialLocation: kIsWeb ? '/quran' : '/onboarding',
  routes: <RouteBase>[
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingPage(),
    ),
    GoRoute(
      path: '/quran',
      builder: (context, state) => const ScaffoldWithNav(),
    ),
    GoRoute(
      path: '/surah/:surahNumber',
      builder: (context, state) {
        final num =
            int.tryParse(state.pathParameters['surahNumber'] ?? '1') ?? 1;
        return DeepLinkSurahPage(surahNumber: num.clamp(1, 114));
      },
    ),
    GoRoute(
      path: '/qs/:surahNumber/:ayahNumber',
      builder: (context, state) {
        final sNum =
            int.tryParse(state.pathParameters['surahNumber'] ?? '1') ?? 1;
        final aNum = int.tryParse(state.pathParameters['ayahNumber'] ?? '');
        return DeepLinkSurahPage(
          surahNumber: sNum.clamp(1, 114),
          initialAyahNumber: aNum,
        );
      },
    ),
    GoRoute(
      path: '/topik/:topicId',
      builder: (context, state) => const SmartSearchPage(),
    ),
    // Dukungan prefix /mengaji/* untuk Android App Links dari https://zhntopup.com/mengaji/*
    GoRoute(
      path: '/mengaji/surah/:surahNumber',
      builder: (context, state) {
        final num =
            int.tryParse(state.pathParameters['surahNumber'] ?? '1') ?? 1;
        return DeepLinkSurahPage(surahNumber: num.clamp(1, 114));
      },
    ),
    GoRoute(
      path: '/mengaji/qs/:surahNumber/:ayahNumber',
      builder: (context, state) {
        final sNum =
            int.tryParse(state.pathParameters['surahNumber'] ?? '1') ?? 1;
        final aNum = int.tryParse(state.pathParameters['ayahNumber'] ?? '');
        return DeepLinkSurahPage(
          surahNumber: sNum.clamp(1, 114),
          initialAyahNumber: aNum,
        );
      },
    ),
    GoRoute(
      path: '/mengaji/topik/:topicId',
      builder: (context, state) => const SmartSearchPage(),
    ),
  ],
  redirect: (BuildContext context, GoRouterState state) async {
    final loc = state.matchedLocation;
    final isDeepLink =
        loc.startsWith('/surah/') ||
        loc.startsWith('/qs/') ||
        loc.startsWith('/topik/') ||
        loc.startsWith('/mengaji/');
    if (isDeepLink) {
      return null;
    }

    final completed = await _hasCompletedOnboarding();
    final isOnboarding = loc == '/onboarding';

    if (!completed && !isOnboarding) {
      return '/onboarding';
    }
    if (completed && isOnboarding) {
      return '/quran';
    }
    return null;
  },
);
