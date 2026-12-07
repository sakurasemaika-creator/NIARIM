import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/irodori_tts_service.dart';

void main() {
  test('Irodori Small-MF model manifest is pinned', () {
    expect(IrodoriTtsService.modelSizeBytes, 1207133984);
    expect(IrodoriTtsService.modelSha256,
        '2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a');
    expect(IrodoriTtsService.modelUrl,
        contains('Irodori-TTS-v4.1-Small-MF-GGUF/resolve/main/'));
  });
  test('only one fixed voice profile is named', () {
    expect(IrodoriTtsService.voiceFileName, 'niarim_fixed_voice.voice.gguf');
  });
}
