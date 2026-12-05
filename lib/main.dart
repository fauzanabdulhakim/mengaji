import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/router/app_router.dart';
import 'package:mengaji/core/theme/app_theme.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';
import 'package:mengaji/presentation/widgets/global_adhan_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  // Catatan: AdhanAudioService.instance.init() tidak lagi dipanggil saat startup
  // agar tidak menjalankan Foreground Media Playback Service secara permanen di background.
  // Inisialisasi akan dilakukan secara lazy hanya ketika adzan benar-benar diputar.

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  // Widget ini adalah akar (root) dari aplikasi.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(
      appSettingsProvider.select((s) => s.theme.toThemeMode()),
    );

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp.router(
          title: 'Aplikasi Mengaji',
          theme: AppTheme.light(lightDynamic),
          darkTheme: AppTheme.dark(darkDynamic),
          themeMode: themeMode,
          routerConfig: appRouter,
          builder: (context, child) {
            // Jembatan kompatibilitas sementara agar paket pihak ketiga yang masih
            // memakai package:flutter/material.dart (showcaseview, flutter_map)
            // tetap dapat mengakses Theme dan MaterialLocalizations dengan aman.
            // Hapus jembatan ini setelah seluruh paket pihak ketiga bermigrasi ke material_ui.
            // ignore: deprecated_member_use
            return MaterialUiCompatibilityBridge(
              child: GlobalAdhanHandler(
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
        );
      },
    );
  }
}
