import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/irodori_tts_service.dart';

void main() {
  test('Irodori standard MF model manifest is pinned', () {
    expect(IrodoriTtsService.modelFileName,
        'Irodori-TTS-866M-MF-v4.1-Q8_0.gguf');
    expect(IrodoriTtsService.modelSizeBytes, 1207133984);
    expect(IrodoriTtsService.modelSha256,
        '2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a');
    expect(IrodoriTtsService.modelUrl,
        contains('Irodori-TTS-v4.1-Small-MF-GGUF/resolve/main/'));
  });

  test('Irodori high-quality 40-step model manifest is pinned', () {
    expect(IrodoriTtsService.highQualityModelFileName,
        'Irodori-TTS-859M-v4.1-Q8_0.gguf');
    expect(IrodoriTtsService.highQualityModelSizeBytes, 1199474528);
    expect(IrodoriTtsService.highQualityModelSha256,
        '293668c68ed2eec670d69c8c30d570410eedd14678acbdb1a80b3d03117c1600');
    expect(IrodoriTtsService.highQualityModelUrl,
        contains('Irodori-TTS-v4.1-Small-GGUF/resolve/main/'));
  });

  test('quality step counts are distinct and pinned', () {
    expect(IrodoriTtsService.standardModelSteps, 4);
    expect(IrodoriTtsService.highQualityModelSteps, 40);
  });

  test('both qualities share the one fixed owner voice profile', () {
    expect(IrodoriTtsService.voiceFileName,
        'niarim_fixed_voice.voice.gguf');
    expect(IrodoriTtsQuality.values, hasLength(2));
  });
}
