import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/audio/adhan_audio_service.dart';
import 'package:mengaji/core/notifications/adhan_notification_service.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/core/utils/app_logger.dart';

/// Widget wrapper untuk menangani interaksi global saat adzan berkumandang.
/// Menangani:
/// 1. Tombol Volume (saat app foreground untuk mematikan adzan)
/// 2. Floating Banner notifikasi aktif adzan dengan tombol Hentikan Adzan
/// Catatan: Tidak mematikan adzan pada background / layar mati agar adzan tetap berbunyi,
/// serta tidak mematikan adzan secara prematur hanya karena sentuhan acak pada layar.
class GlobalAdhanHandler extends StatefulWidget {
  final Widget child;

  const GlobalAdhanHandler({super.key, required this.child});

  @override
  State<GlobalAdhanHandler> createState() => _GlobalAdhanHandlerState();
}

class _GlobalAdhanHandlerState extends State<GlobalAdhanHandler> {
  StreamSubscription<AdhanAudioState>? _stateSubscription;
  bool _isPlaying = false;
  String? _prayerId;

  @override
  void initState() {
    super.initState();
    // Menambahkan handler untuk event keyboard (tombol volume fisik)
    HardwareKeyboard.instance.addHandler(_onKey);

    _isPlaying = AdhanAudioService.instance.isPlaying;
    _prayerId = AdhanAudioService.instance.currentPrayerId;

    _stateSubscription = AdhanAudioService.instance.stateStream.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == AdhanAudioState.playing;
          _prayerId = AdhanAudioService.instance.currentPrayerId;
        });
      }
    });
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    // Deteksi jika tombol volume ditekan saat adzan sedang berkumandang
    if (event is KeyDownEvent && _isPlaying) {
      if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp ||
          event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
        _stopAdhan('Tombol Volume Fisik');
        // Return false agar volume sistem tetap berubah
        return false;
      }
    }
    return false;
  }

  void _stopAdhan(String reason) {
    if (AdhanAudioService.instance.isPlaying || _isPlaying) {
      final prayerId = AdhanAudioService.instance.currentPrayerId ?? _prayerId;
      AppLogger.info('GlobalAdhanHandler: Menghentikan adzan karena: $reason');

      // Stop Audio
      AdhanAudioService.instance.stop();

      // Stop Notification
      if (prayerId != null) {
        AdhanNotificationService.instance.cancelNotificationForToday(prayerId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_isPlaying)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LayoutTokens.maxBannerWidth,
                    ),
                    child: Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(16),
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.volume_up_rounded,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Adzan Berkumandang',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                  Text(
                                    _prayerId != null && _prayerId!.isNotEmpty
                                        ? 'Waktu ${_prayerId![0].toUpperCase()}${_prayerId!.substring(1)} telah tiba'
                                        : 'Waktu sholat telah tiba',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  _stopAdhan('Tombol Stop di Banner'),
                              icon: const Icon(Icons.stop_rounded, size: 18),
                              label: const Text(
                                'Hentikan',
                                style: TextStyle(fontSize: 12),
                              ),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
