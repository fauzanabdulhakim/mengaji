// Test untuk AdhanAudioService
// Menguji enum AdhanAudioState
// Note: Test untuk AdhanAudioService yang butuh just_audio
// tidak bisa dijalankan di unit test murni karena butuh platform bindings

import 'package:flutter_test/flutter_test.dart';
import 'package:mengaji/core/audio/adhan_audio_service.dart';

void main() {
  group('AdhanAudioState Enum', () {
    test('harus memiliki semua status yang diperlukan', () {
      expect(AdhanAudioState.values, contains(AdhanAudioState.stopped));
      expect(AdhanAudioState.values, contains(AdhanAudioState.loading));
      expect(AdhanAudioState.values, contains(AdhanAudioState.playing));
      expect(AdhanAudioState.values, contains(AdhanAudioState.paused));
      expect(AdhanAudioState.values, contains(AdhanAudioState.error));
    });

    test('total jumlah status harus 5', () {
      expect(AdhanAudioState.values.length, 5);
    });

    test('setiap status harus memiliki nama yang unik', () {
      final names = AdhanAudioState.values.map((e) => e.name).toSet();
      expect(names.length, AdhanAudioState.values.length);
    });
  });
}
