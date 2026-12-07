import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/irodori_tts_service.dart';

Future<File> _writeTestWav(Directory directory, String name, int seconds) async {
  const sampleRate = 8000;
  const channels = 1;
  const bytesPerSample = 2;
  const bytesPerSecond = sampleRate * channels * bytesPerSample;
  final dataSize = bytesPerSecond * seconds;
  final bytes = Uint8List(44 + dataSize);
  void putAscii(int offset, String value) {
    for (var index = 0; index < value.length; index++) {
      bytes[offset + index] = value.codeUnitAt(index);
    }
  }

  final header = ByteData.sublistView(bytes);
  putAscii(0, 'RIFF');
  header.setUint32(4, 36 + dataSize, Endian.little);
  putAscii(8, 'WAVE');
  putAscii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, bytesPerSecond, Endian.little);
  header.setUint16(32, channels * bytesPerSample, Endian.little);
  header.setUint16(34, bytesPerSample * 8, Endian.little);
  putAscii(36, 'data');
  header.setUint32(40, dataSize, Endian.little);
  final file = File('${directory.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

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


  group('Irodori reference WAV validation', () {
    test('accepts a combined duration of exactly 120 seconds', () async {
      final directory = await Directory.systemTemp.createTemp('irodori_wav_limit_');
      try {
        final first = await _writeTestWav(directory, 'first.wav', 90);
        final second = await _writeTestWav(directory, 'second.wav', 30);
        final total = await IrodoriTtsService.validateReferenceWavs([first, second]);
        expect(total.inMicroseconds, 120 * 1000000);
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('rejects a combined duration longer than 120 seconds', () async {
      final directory = await Directory.systemTemp.createTemp('irodori_wav_over_');
      try {
        final first = await _writeTestWav(directory, 'first.wav', 90);
        final second = await _writeTestWav(directory, 'second.wav', 31);
        await expectLater(
          IrodoriTtsService.validateReferenceWavs([first, second]),
          throwsFormatException,
        );
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('rejects files that are not RIFF/WAVE audio', () async {
      final directory = await Directory.systemTemp.createTemp('irodori_wav_invalid_');
      try {
        final invalid = File('${directory.path}/invalid.wav');
        await invalid.writeAsBytes(List<int>.filled(80, 0));
        await expectLater(
          IrodoriTtsService.validateReferenceWavs([invalid]),
          throwsFormatException,
        );
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('rejects more than 32 reference files before reading them', () async {
      final emptyPath = File('/not/opened.wav');
      await expectLater(
        IrodoriTtsService.validateReferenceWavs(List<File>.filled(33, emptyPath)),
        throwsArgumentError,
      );
    });
  });

  test('both qualities share the one fixed owner voice profile', () {
    expect(IrodoriTtsService.voiceFileName,
        'niarim_fixed_voice.voice.gguf');
    expect(IrodoriTtsQuality.values, hasLength(2));
  });
}
