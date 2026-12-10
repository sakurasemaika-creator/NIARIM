import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/irodori_tts_service.dart';

Future<File> _writeTestWav(
  Directory directory,
  String name,
  int seconds, {
  int formatTag = 1,
  int bitsPerSample = 16,
  int channels = 1,
  int? byteRateOverride,
  int? blockAlignOverride,
  int dataSizeAdjustment = 0,
}) async {
  const sampleRate = 8000;
  final bytesPerSample = bitsPerSample ~/ 8;
  final blockAlign = channels * bytesPerSample;
  final bytesPerSecond = sampleRate * blockAlign;
  final dataSize = bytesPerSecond * seconds + dataSizeAdjustment;
  final padBytes = dataSize.isOdd ? 1 : 0;
  final bytes = Uint8List(44 + dataSize + padBytes);
  void putAscii(int offset, String value) {
    for (var index = 0; index < value.length; index++) {
      bytes[offset + index] = value.codeUnitAt(index);
    }
  }

  final header = ByteData.sublistView(bytes);
  putAscii(0, 'RIFF');
  header.setUint32(4, 36 + dataSize + padBytes, Endian.little);
  putAscii(8, 'WAVE');
  putAscii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, formatTag, Endian.little);
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRateOverride ?? bytesPerSecond, Endian.little);
  header.setUint16(32, blockAlignOverride ?? blockAlign, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  putAscii(36, 'data');
  header.setUint32(40, dataSize, Endian.little);
  final file = File('${directory.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Irodori standard MF model manifest is pinned to Q5_K', () {
    expect(
      IrodoriTtsService.modelFileName,
      'Irodori-TTS-866M-MF-v4.1-Q5_K.gguf',
    );
    expect(IrodoriTtsService.modelSizeBytes, 949728032);
    expect(
      IrodoriTtsService.modelSha256,
      '9f5516a00afc6411d5e9cd825fccc8cf00ce4157f973f6657ebb2f9e04eacf60',
    );
    expect(
      IrodoriTtsService.modelUrl,
      contains('/resolve/9db7da1bec3d1069ef8e29732e0497be60c7b047/'),
    );
  });

  test('Irodori high-quality model is v5-Small Q5_K at 40 steps', () {
    expect(
      IrodoriTtsService.highQualityModelFileName,
      'Irodori-TTS-1.3B-v5-Q5_K.gguf',
    );
    expect(IrodoriTtsService.highQualityModelSizeBytes, 1250495200);
    expect(
      IrodoriTtsService.highQualityModelSha256,
      '69bda22a917dad8bae66084643f444329b1d4d67e5c28e3069efaf2f0cf407aa',
    );
    expect(
      IrodoriTtsService.highQualityModelUrl,
      contains('/resolve/2ee8d8a2446038ea34ef09d55f5c0ad51251af33/'),
    );
    expect(
      IrodoriTtsService.highQualityMinimumTotalMemoryBytes,
      8 * 1024 * 1024 * 1024,
    );
    expect(
      IrodoriTtsService.highQualityMinimumAvailableMemoryBytes,
      3 * 1024 * 1024 * 1024,
    );
  });

  test('quality step counts are distinct and pinned', () {
    expect(IrodoriTtsService.standardModelSteps, 4);
    expect(IrodoriTtsService.highQualityModelSteps, 40);
  });

  test('read-aloud settings persist locally without source recordings', () async {
    const channel = MethodChannel('com.niarim.niarim/irodori_tts');
    final directory = await Directory.systemTemp.createTemp(
      'irodori_read_aloud_settings_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getStorageDirectory') return directory.path;
          return null;
        });
    try {
      final service = IrodoriTtsService.instance;
      await service.saveSynthesisOptions({
        'voice': 'none',
        'speed': 1.25,
        'steps': 56,
        'instructions': '穏やかに、ゆっくり話す',
        'cfg_scale_text': 3.5,
        'cfg_guidance_mode': 'alternating',
        'original_text': '保存してはいけない元音声の文字起こし',
        'unexpected_option': 'ignored',
      });

      expect(await service.loadSavedSynthesisOptions(), {
        'voice': 'none',
        'speed': 1.25,
        'steps': 56,
        'instructions': '穏やかに、ゆっくり話す',
        'cfg_scale_text': 3.5,
        'cfg_guidance_mode': 'alternating',
      });
      final stored = await File(
        '${directory.path}/read_aloud_options.json',
      ).readAsString();
      expect(stored, isNot(contains('元音声')));
      expect(stored, isNot(contains('unexpected_option')));
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await directory.delete(recursive: true);
    }
  });

  test(
    'v5 high-quality mode requires more free RAM than standard mode',
    () async {
      const channel = MethodChannel('com.niarim.niarim/irodori_tts');
      var availableBytes = 2500 * 1024 * 1024;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'runtimeInfo':
                return 'speech.cpp 0.15.0 / C API 0.15 / devices 1';
              case 'deviceMemoryInfo':
                return {
                  'lowRam': false,
                  'totalMemoryBytes': 12 * 1024 * 1024 * 1024,
                  'availableMemoryBytes': availableBytes,
                };
              default:
                return null;
            }
          });
      try {
        final service = IrodoriTtsService.instance;
        expect(
          await service.isRuntimeSupported(quality: IrodoriTtsQuality.standard),
          isTrue,
        );
        expect(
          await service.isRuntimeSupported(
            quality: IrodoriTtsQuality.highQuality,
          ),
          isFalse,
        );
        availableBytes = 4 * 1024 * 1024 * 1024;
        expect(
          await service.isRuntimeSupported(
            quality: IrodoriTtsQuality.highQuality,
          ),
          isTrue,
        );
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    },
  );

  group('Irodori reference WAV validation', () {
    test('accepts a combined duration of exactly 120 seconds', () async {
      final directory = await Directory.systemTemp.createTemp(
        'irodori_wav_limit_',
      );
      try {
        final first = await _writeTestWav(directory, 'first.wav', 90);
        final second = await _writeTestWav(directory, 'second.wav', 30);
        final total = await IrodoriTtsService.validateReferenceWavs([
          first,
          second,
        ]);
        expect(total.inMicroseconds, 120 * 1000000);
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test(
      'rejects less than five seconds unless collecting another take',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'irodori_wav_min_',
        );
        try {
          final short = await _writeTestWav(directory, 'short.wav', 4);
          await expectLater(
            IrodoriTtsService.validateReferenceWavs([short]),
            throwsFormatException,
          );
          expect(
            (await IrodoriTtsService.validateReferenceWavs([
              short,
            ], requireMinimumDuration: false)).inSeconds,
            4,
          );
        } finally {
          await directory.delete(recursive: true);
        }
      },
    );

    test('rejects a combined duration longer than 120 seconds', () async {
      final directory = await Directory.systemTemp.createTemp(
        'irodori_wav_over_',
      );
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

    test('accepts 24-bit PCM and 32-bit float WAV recordings', () async {
      final directory = await Directory.systemTemp.createTemp(
        'irodori_wav_formats_',
      );
      try {
        final pcm24 = await _writeTestWav(
          directory,
          'pcm24.wav',
          2,
          bitsPerSample: 24,
        );
        final float32 = await _writeTestWav(
          directory,
          'float32.wav',
          3,
          formatTag: 3,
          bitsPerSample: 32,
        );
        expect(
          (await IrodoriTtsService.validateReferenceWavs([
            pcm24,
          ], requireMinimumDuration: false)).inSeconds,
          2,
        );
        expect(
          (await IrodoriTtsService.validateReferenceWavs([
            float32,
          ], requireMinimumDuration: false)).inSeconds,
          3,
        );
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('rejects unsupported WAV encoding and inconsistent headers', () async {
      final directory = await Directory.systemTemp.createTemp(
        'irodori_wav_header_',
      );
      try {
        final pcm8 = await _writeTestWav(
          directory,
          'pcm8.wav',
          1,
          bitsPerSample: 8,
        );
        final wrongRate = await _writeTestWav(
          directory,
          'wrong_rate.wav',
          1,
          byteRateOverride: 1234,
        );
        final wrongAlign = await _writeTestWav(
          directory,
          'wrong_align.wav',
          1,
          blockAlignOverride: 4,
        );
        final partialFrame = await _writeTestWav(
          directory,
          'partial_frame.wav',
          1,
          dataSizeAdjustment: -1,
        );
        for (final file in [pcm8, wrongRate, wrongAlign, partialFrame]) {
          await expectLater(
            IrodoriTtsService.validateReferenceWavs([file]),
            throwsFormatException,
            reason: file.path,
          );
        }
      } finally {
        await directory.delete(recursive: true);
      }
    });
    test('rejects files that are not RIFF/WAVE audio', () async {
      final directory = await Directory.systemTemp.createTemp(
        'irodori_wav_invalid_',
      );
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
        IrodoriTtsService.validateReferenceWavs(
          List<File>.filled(33, emptyPath),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Irodori interrupted profile provisioning recovery', () {
    const channel = MethodChannel('com.niarim.niarim/irodori_tts');

    test('rejects overlapping fixed voice profile generation', () async {
      final gate = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'runtimeInfo') {
              await gate.future;
              return 'unsupported test runtime';
            }
            return null;
          });
      try {
        final service = IrodoriTtsService.instance;
        final first = service.prepareFixedVoiceProfileFromReferences([
          File('/not-opened-first.wav'),
        ]);
        await expectLater(
          service.prepareFixedVoiceProfileFromReferences([
            File('/not-opened-second.wav'),
          ]),
          throwsA(isA<StateError>()),
        );
        gate.complete();
        await expectLater(first, throwsA(isA<UnsupportedError>()));
      } finally {
        if (!gate.isCompleted) gate.complete();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    });

    test(
      'restores the previous profile and removes interrupted temp files',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'irodori_recovery_',
        );
        try {
          final backup = File(
            '${directory.path}/${IrodoriTtsService.voiceFileName}.old',
          );
          final staging = File(
            '${directory.path}/${IrodoriTtsService.voiceFileName}.new',
          );
          final reference = File(
            '${directory.path}/voice_reference_123456_1.wav',
          );
          final unrelated = File('${directory.path}/voice_reference_notes.wav');
          await backup.writeAsBytes([0x47, 0x47, 0x55, 0x46, 1, 2, 3, 4]);
          await staging.writeAsBytes([0x47, 0x47, 0x55, 0x46, 9, 9, 9, 9]);
          await reference.writeAsBytes([1, 2, 3]);
          await unrelated.writeAsBytes([4, 5, 6]);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, (call) async {
                if (call.method == 'getStorageDirectory') return directory.path;
                return null;
              });
          await IrodoriTtsService.instance
              .recoverInterruptedVoiceProvisioningArtifacts();
          final profile = File(
            '${directory.path}/${IrodoriTtsService.voiceFileName}',
          );
          expect(await profile.exists(), isTrue);
          expect(await backup.exists(), isFalse);
          expect(await staging.exists(), isFalse);
          expect(await reference.exists(), isFalse);
          expect(await unrelated.exists(), isTrue);
          expect(await profile.readAsBytes(), [
            0x47,
            0x47,
            0x55,
            0x46,
            1,
            2,
            3,
            4,
          ]);
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          await directory.delete(recursive: true);
        }
      },
    );

    test(
      'keeps the installed profile and removes obsolete backup and staging',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'irodori_recovery_current_',
        );
        try {
          final profile = File(
            '${directory.path}/${IrodoriTtsService.voiceFileName}',
          );
          final backup = File('${profile.path}.old');
          final staging = File('${profile.path}.new');
          await profile.writeAsBytes([0x47, 0x47, 0x55, 0x46, 1, 2, 3, 4]);
          await backup.writeAsBytes([0x47, 0x47, 0x55, 0x46, 5, 6, 7, 8]);
          await staging.writeAsBytes([0x47, 0x47, 0x55, 0x46, 9, 9, 9, 9]);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, (call) async {
                if (call.method == 'getStorageDirectory') return directory.path;
                return null;
              });
          await IrodoriTtsService.instance
              .recoverInterruptedVoiceProvisioningArtifacts();
          expect(await profile.exists(), isTrue);
          expect(await backup.exists(), isFalse);
          expect(await staging.exists(), isFalse);
          expect(await profile.readAsBytes(), [
            0x47,
            0x47,
            0x55,
            0x46,
            1,
            2,
            3,
            4,
          ]);
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          await directory.delete(recursive: true);
        }
      },
    );
  });
  test('both qualities share the one fixed owner voice profile', () {
    expect(IrodoriTtsService.voiceFileName, 'niarim_fixed_voice.voice.gguf');
    expect(IrodoriTtsQuality.values, hasLength(2));
  });

  group('Irodori pending original audio retention', () {
    const channel = MethodChannel('com.niarim.niarim/irodori_tts');

    test(
      'copies reference WAVs into durable local staging and keeps them until explicitly cleared',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'irodori_pending_sources_',
        );
        final picked = await Directory.systemTemp.createTemp(
          'irodori_picked_sources_',
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'getStorageDirectory') return root.path;
              return null;
            });
        try {
          final original = await _writeTestWav(picked, 'picked.wav', 6);
          final service = IrodoriTtsService.instance;
          final preserved = await service.preservePendingReferenceWavs([
            original,
          ]);
          expect(preserved, hasLength(1));
          expect(preserved.single.path, contains('/voice_references/pending/'));
          expect(await preserved.single.exists(), isTrue);

          // A new screen/service lookup after a failed generation can recover it.
          final restored = await service.listPendingReferenceWavs();
          expect(restored, hasLength(1));
          expect(await restored.single.length(), await original.length());

          await service.clearPendingReferenceWavs();
          expect(await service.listPendingReferenceWavs(), isEmpty);
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          await root.delete(recursive: true);
          await picked.delete(recursive: true);
        }
      },
    );
  });

  group('Irodori .niavoice offline package sharing', () {
    const channel = MethodChannel('com.niarim.niarim/irodori_tts');

    test(
      'exports and imports a voice profile without replacing local profiles',
      () async {
        final sourceRoot = await Directory.systemTemp.createTemp(
          'niavoice_source_',
        );
        final destinationRoot = await Directory.systemTemp.createTemp(
          'niavoice_target_',
        );
        var storagePath = sourceRoot.path;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              if (call.method == 'getStorageDirectory') return storagePath;
              return null;
            });
        try {
          final voices = Directory('${sourceRoot.path}/voices');
          await voices.create(recursive: true);
          final voice = File('${voices.path}/voice_original.voice.gguf');
          final voiceBytes = <int>[0x47, 0x47, 0x55, 0x46, 1, 2, 3, 4, 5, 6];
          await voice.writeAsBytes(voiceBytes, flush: true);
          await File('${sourceRoot.path}/voice_profiles.json').writeAsString(
            jsonEncode({
              'selectedId': 'original',
              'profiles': [
                {
                  'id': 'original',
                  'name': 'My sample voice',
                  'fileName': 'voice_original.voice.gguf',
                  'createdAt': DateTime.utc(2026, 12, 9).toIso8601String(),
                },
              ],
            }),
          );

          final service = IrodoriTtsService.instance;
          final bundle = await service.exportVoiceProfileBundle('original');
          expect(bundle.path, endsWith('.niavoice'));
          expect(await bundle.exists(), isTrue);

          storagePath = destinationRoot.path;
          final imported = await service.importVoiceProfileBundle(bundle);
          expect(imported.name, 'My sample voice');
          expect(imported.id, isNot('original'));
          final importedFile = File(
            '${destinationRoot.path}/voices/${imported.fileName}',
          );
          expect(await importedFile.readAsBytes(), voiceBytes);
          expect(
            (await service.listVoiceProfiles()).map((item) => item.id),
            contains(imported.id),
          );
          await bundle.parent.delete(recursive: true);
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null);
          await sourceRoot.delete(recursive: true);
          await destinationRoot.delete(recursive: true);
        }
      },
    );

    test('rejects a non-archive file masquerading as .niavoice', () async {
      final directory = await Directory.systemTemp.createTemp(
        'niavoice_invalid_',
      );
      try {
        final invalid = File('${directory.path}/broken.niavoice');
        await invalid.writeAsBytes([1, 2, 3, 4, 5]);
        await expectLater(
          IrodoriTtsService.instance.importVoiceProfileBundle(invalid),
          throwsFormatException,
        );
      } finally {
        await directory.delete(recursive: true);
      }
    });
  });
}
