import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mengaji/core/utils/app_logger.dart';

/// Service singleton untuk memutar audio adzan dengan dukungan background playback.
/// Menggunakan audio_service untuk foreground service dan just_audio untuk pemutaran.
/// Audio adzan subuh berbeda dengan adzan biasa.
/// Mendukung kontrol dari notification bar, hardware buttons, dll.
class AdhanAudioService {
  AdhanAudioService._internal();

  static final AdhanAudioService instance = AdhanAudioService._internal();

  AdhanAudioHandler? _audioHandler;

  bool _initialized = false;
  String? _currentAdhanType; // 'subuh' atau 'biasa'
  String? _currentPrayerId;

  // Stream controller untuk broadcast status pemutaran
  final StreamController<AdhanAudioState> _stateController =
      StreamController<AdhanAudioState>.broadcast();

  Stream<AdhanAudioState> get stateStream => _stateController.stream;
  bool get isPlaying => _audioHandler?.isPlaying ?? false;
  String? get currentAdhanType => _currentAdhanType;
  String? get currentPrayerId => _currentPrayerId;

  /// Inisialisasi audio service dengan foreground notification
  Future<void> init() async {
    if (_initialized) {
      return;
    }

    AppLogger.debug(
      'AdhanAudioService.init: mulai inisialisasi audio player dengan foreground service',
    );

    try {
      // Inisialisasi AudioService dengan handler
      _audioHandler = await AudioService.init(
        builder: () => AdhanAudioHandler(
          onStateChanged: _handleStateChange,
          onStopped: _handleStopped,
        ),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.zantech.mengaji.adhan_audio',
          androidNotificationChannelName: 'Audio Adzan',
          androidNotificationChannelDescription:
              'Kontrol pemutaran audio adzan',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationIcon: 'mipmap/ic_launcher',
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
        ),
      );

      _initialized = true;
      AppLogger.info(
        'AdhanAudioService.init: selesai inisialisasi audio player dengan foreground service',
      );
    } catch (e, st) {
      AppLogger.error(
        'AdhanAudioService.init: gagal inisialisasi audio service',
        e,
        st,
      );
    }
  }

  void _handleStateChange(AdhanAudioState state) {
    _stateController.add(state);
    if (state == AdhanAudioState.playing) {
      AppLogger.debug('AdhanAudioService: status berubah ke playing');
    } else if (state == AdhanAudioState.paused) {
      AppLogger.debug('AdhanAudioService: status berubah ke paused');
    }
  }

  void _handleStopped() {
    _currentAdhanType = null;
    _currentPrayerId = null;
    _stateController.add(AdhanAudioState.stopped);
    AppLogger.info('AdhanAudioService: audio selesai atau dihentikan');
  }

  /// Putar audio adzan berdasarkan jenis waktu sholat.
  /// [prayerId] - ID waktu sholat (subuh, dzuhur, ashar, maghrib, isya, dll)
  /// Untuk subuh, akan memutar audio adzan subuh khusus.
  Future<void> playAdhan({required String prayerId}) async {
    await init();

    if (_audioHandler == null) {
      AppLogger.error(
        'AdhanAudioService.playAdhan: audio handler belum terinisialisasi',
      );
      return;
    }

    // Tentukan apakah ini adzan subuh atau biasa
    final bool isSubuh = prayerId.toLowerCase() == 'subuh';
    final String adhanType = isSubuh ? 'subuh' : 'biasa';
    final String label = _getLabelForPrayerId(prayerId);

    AppLogger.info(
      'AdhanAudioService.playAdhan: memutar audio adzan untuk $prayerId (tipe=$adhanType)',
    );

    // Stop jika sedang memutar audio lain
    if (isPlaying) {
      AppLogger.debug(
        'AdhanAudioService.playAdhan: menghentikan audio sebelumnya',
      );
      await stop();
    }

    _currentAdhanType = adhanType;
    _currentPrayerId = prayerId;
    _stateController.add(AdhanAudioState.loading);

    try {
      await _audioHandler!.playAdhan(
        prayerId: prayerId,
        isSubuh: isSubuh,
        label: label,
      );

      _stateController.add(AdhanAudioState.playing);
      AppLogger.info(
        'AdhanAudioService.playAdhan: audio adzan $adhanType mulai diputar',
      );
    } catch (e, st) {
      AppLogger.error(
        'AdhanAudioService.playAdhan: gagal memutar audio adzan $adhanType',
        e,
        st,
      );
      _currentAdhanType = null;
      _currentPrayerId = null;
      _stateController.add(AdhanAudioState.error);
    }
  }

  /// Hentikan pemutaran audio adzan
  Future<void> stop() async {
    AppLogger.info(
      'AdhanAudioService.stop: menghentikan audio adzan $_currentAdhanType',
    );

    try {
      await _audioHandler?.stop();
      _currentAdhanType = null;
      _currentPrayerId = null;
      _stateController.add(AdhanAudioState.stopped);
    } catch (e, st) {
      AppLogger.error(
        'AdhanAudioService.stop: gagal menghentikan audio',
        e,
        st,
      );
    }
  }

  /// Pause pemutaran audio adzan
  Future<void> pause() async {
    if (!isPlaying) {
      return;
    }

    AppLogger.debug('AdhanAudioService.pause: pause audio adzan');

    try {
      await _audioHandler?.pause();
      _stateController.add(AdhanAudioState.paused);
    } catch (e, st) {
      AppLogger.error('AdhanAudioService.pause: gagal pause audio', e, st);
    }
  }

  /// Resume pemutaran audio adzan yang di-pause
  Future<void> resume() async {
    AppLogger.debug('AdhanAudioService.resume: resume audio adzan');

    try {
      await _audioHandler?.play();
      _stateController.add(AdhanAudioState.playing);
    } catch (e, st) {
      AppLogger.error('AdhanAudioService.resume: gagal resume audio', e, st);
    }
  }

  String _getLabelForPrayerId(String prayerId) {
    switch (prayerId.toLowerCase()) {
      case 'imsak':
        return 'Imsak';
      case 'subuh':
        return 'Subuh';
      case 'terbit':
        return 'Terbit';
      case 'dhuha':
        return 'Dhuha';
      case 'dzuhur':
        return 'Dzuhur';
      case 'ashar':
        return 'Ashar';
      case 'maghrib':
        return 'Maghrib';
      case 'isya':
        return 'Isya';
      default:
        return prayerId;
    }
  }

  /// Dispose resources
  Future<void> dispose() async {
    await _stateController.close();
  }
}

/// AudioHandler untuk menangani pemutaran audio adzan di background
class AdhanAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  final void Function(AdhanAudioState) onStateChanged;
  final void Function() onStopped;

  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;

  AdhanAudioHandler({required this.onStateChanged, required this.onStopped}) {
    // Listen to player state changes
    _player.playerStateStream.listen(_handlePlayerState);
    _player.playingStream.listen(_handlePlayingState);
  }

  void _handlePlayerState(PlayerState state) {
    if (state.processingState == ProcessingState.completed) {
      AppLogger.info('AdhanAudioHandler: audio selesai diputar');
      _isPlaying = false;
      onStopped();

      // Update playback state dan hentikan foreground service agar tidak berjalan di background
      playbackState.add(
        playbackState.value.copyWith(
          controls: [],
          processingState: AudioProcessingState.idle,
          playing: false,
        ),
      );
      super.stop();
    }
  }

  void _handlePlayingState(bool playing) {
    _isPlaying = playing;
    if (playing) {
      onStateChanged(AdhanAudioState.playing);
    }
  }

  /// Putar audio adzan
  Future<void> playAdhan({
    required String prayerId,
    required bool isSubuh,
    required String label,
  }) async {
    final String assetPath = isSubuh
        ? 'assets/audio/adzan_subuh.mp3'
        : 'assets/audio/adzan_biasa.mp3';

    AppLogger.debug('AdhanAudioHandler: memuat audio dari asset: $assetPath');

    // Set media item untuk notification
    final mediaItem = MediaItem(
      id: 'adhan_$prayerId',
      title: 'Adzan $label',
      artist: 'Mengaji',
      album: 'Adzan',
      displayTitle: 'Adzan $label',
      displaySubtitle: 'Sudah masuk waktu $label',
      artUri: null,
      duration: null,
      playable: true,
    );

    this.mediaItem.add(mediaItem);

    // Load dan putar audio
    await _player.setAsset(assetPath);
    await _player.setVolume(1.0);

    // Update playback state
    playbackState.add(
      playbackState.value.copyWith(
        controls: [MediaControl.pause, MediaControl.stop],
        systemActions: const {
          MediaAction.pause,
          MediaAction.stop,
          MediaAction.play,
        },
        processingState: AudioProcessingState.ready,
        playing: true,
      ),
    );

    await _player.play();
    _isPlaying = true;
    AppLogger.info('AdhanAudioHandler: audio adzan mulai diputar');
  }

  @override
  Future<void> play() async {
    AppLogger.debug('AdhanAudioHandler.play: resume audio');
    await _player.play();
    _isPlaying = true;
    onStateChanged(AdhanAudioState.playing);

    playbackState.add(
      playbackState.value.copyWith(
        controls: [MediaControl.pause, MediaControl.stop],
        playing: true,
      ),
    );
  }

  @override
  Future<void> pause() async {
    AppLogger.debug('AdhanAudioHandler.pause: pause audio');
    await _player.pause();
    _isPlaying = false;
    onStateChanged(AdhanAudioState.paused);

    playbackState.add(
      playbackState.value.copyWith(
        controls: [MediaControl.play, MediaControl.stop],
        playing: false,
      ),
    );
  }

  @override
  Future<void> stop() async {
    AppLogger.info('AdhanAudioHandler.stop: menghentikan audio');
    await _player.stop();
    _isPlaying = false;
    onStopped();

    playbackState.add(
      playbackState.value.copyWith(
        controls: [],
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );

    // Tutup foreground service
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  /// Dipanggil ketika user menekan tombol media (headphone, bluetooth, dll)
  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.media:
        if (_isPlaying) {
          await pause();
        } else {
          await play();
        }
        break;
      case MediaButton.next:
        // Tidak ada next untuk adzan
        break;
      case MediaButton.previous:
        // Tidak ada previous untuk adzan
        break;
    }
  }

  /// Cleanup resources
  Future<void> dispose() async {
    await _player.dispose();
  }
}

/// Status pemutaran audio adzan
enum AdhanAudioState { stopped, loading, playing, paused, error }
