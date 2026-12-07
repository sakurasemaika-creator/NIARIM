import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The fast distilled model and the higher-quality 40-step model share
/// the v4.1 voice-profile format. Only the app owner's fixed profile is
/// supported; ordinary users cannot register or upload voices.
enum IrodoriTtsQuality { standard, highQuality }

class _IrodoriModelSpec {
  const _IrodoriModelSpec({
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.url,
    required this.steps,
  });

  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String url;
  final int steps;
}

const _irodoriModelSpecs = <IrodoriTtsQuality, _IrodoriModelSpec>{
  IrodoriTtsQuality.standard: _IrodoriModelSpec(
    fileName: 'Irodori-TTS-866M-MF-v4.1-Q8_0.gguf',
    sizeBytes: 1207133984,
    sha256: '2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a',
    url: 'https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF/resolve/main/Irodori-TTS-866M-MF-v4.1-Q8_0.gguf?download=true',
    steps: 4,
  ),
  IrodoriTtsQuality.highQuality: _IrodoriModelSpec(
    fileName: 'Irodori-TTS-859M-v4.1-Q8_0.gguf',
    sizeBytes: 1199474528,
    sha256: '293668c68ed2eec670d69c8c30d570410eedd14678acbdb1a80b3d03117c1600',
    url: 'https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-GGUF/resolve/main/Irodori-TTS-859M-v4.1-Q8_0.gguf?download=true',
    steps: 40,
  ),
};

/// On-device Irodori-TTS v4.1 service with one shared owner voice profile.
class IrodoriTtsService {
  IrodoriTtsService._();
  static final IrodoriTtsService instance = IrodoriTtsService._();
  static const MethodChannel _channel = MethodChannel('com.niarim.niarim/irodori_tts');

  // Backwards-compatible manifest constants for the default standard model.
  static const String modelFileName = 'Irodori-TTS-866M-MF-v4.1-Q8_0.gguf';
  static const int standardModelSteps = 4;
  static const int highQualityModelSteps = 40;
  static const int modelSizeBytes = 1207133984;
  static const String modelSha256 = '2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a';
  static const String modelUrl = 'https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF/resolve/main/$modelFileName?download=true';
  static const String highQualityModelFileName = 'Irodori-TTS-859M-v4.1-Q8_0.gguf';
  static const int highQualityModelSizeBytes = 1199474528;
  static const String highQualityModelSha256 = '293668c68ed2eec670d69c8c30d570410eedd14678acbdb1a80b3d03117c1600';
  static const String highQualityModelUrl = 'https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-GGUF/resolve/main/$highQualityModelFileName?download=true';
  static const String voiceFileName = 'niarim_fixed_voice.voice.gguf';

  static const int maxReferenceDurationSeconds = 120;

  /// Validate the selected WAV files and return their combined audio duration.
  /// This runs before downloading the 1.2 GB inference model.
  static Future<Duration> validateReferenceWavs(List<File> referenceWavs) async {
    if (referenceWavs.isEmpty || referenceWavs.length > 32) {
      throw ArgumentError.value(
        referenceWavs.length,
        'referenceWavs',
        '参照音声は1〜32ファイル選択してください。',
      );
    }

    var totalMicroseconds = 0;
    for (final reference in referenceWavs) {
      if (!reference.path.toLowerCase().endsWith('.wav') ||
          !await reference.exists() ||
          await reference.length() <= 44) {
        throw ArgumentError.value(reference.path, 'referenceWavs');
      }

      final duration = await _readWavDuration(reference);
      totalMicroseconds += duration.inMicroseconds;
      if (totalMicroseconds > maxReferenceDurationSeconds * 1000000) {
        throw FormatException(
          '参照音声の合計が120秒を超えています。録音を短くするか、ファイルを減らしてください。',
        );
      }
    }
    return Duration(microseconds: totalMicroseconds);
  }

  static Future<Duration> _readWavDuration(File file) async {
    RandomAccessFile? input;
    try {
      input = await file.open(mode: FileMode.read);
      final fileLength = await input.length();
      final header = await input.read(12);
      if (header.length != 12 ||
          ascii.decode(header.sublist(0, 4), allowInvalid: true) != 'RIFF' ||
          ascii.decode(header.sublist(8, 12), allowInvalid: true) != 'WAVE') {
        throw FormatException('標準的なRIFF/WAVE形式のWAVを選択してください: ${file.path}');
      }

      final headerData = ByteData.sublistView(Uint8List.fromList(header));
      final riffEnd = headerData.getUint32(4, Endian.little) + 8;
      if (riffEnd < 12 || riffEnd > fileLength) {
        throw FormatException('WAVヘッダーのサイズが不正です: ${file.path}');
      }

      int? formatTag;
      int? channels;
      int? sampleRate;
      int? bytesPerSecond;
      int? blockAlign;
      int? bitsPerSample;
      var dataBytes = 0;
      var sawData = false;
      while (await input.position() < riffEnd) {
        final remaining = riffEnd - await input.position();
        if (remaining < 8) {
          throw FormatException('WAVチャンクのヘッダーが途中で切れています: ${file.path}');
        }
        final chunkHeader = await input.read(8);
        if (chunkHeader.length != 8) {
          throw FormatException('WAVチャンクを読み取れません: ${file.path}');
        }
        final chunkName = ascii.decode(chunkHeader.sublist(0, 4), allowInvalid: true);
        final chunkSize = ByteData.sublistView(
          Uint8List.fromList(chunkHeader),
        ).getUint32(4, Endian.little);
        final chunkStart = await input.position();
        final nextChunk = chunkStart + chunkSize + (chunkSize.isOdd ? 1 : 0);
        if (nextChunk > riffEnd) {
          throw FormatException('WAVチャンクのサイズが不正です: ${file.path}');
        }

        if (chunkName == 'fmt ') {
          if (formatTag != null || chunkSize < 16) {
            throw FormatException('WAVの音声形式情報が不足または重複しています: ${file.path}');
          }
          final format = await input.read(16);
          if (format.length != 16) {
            throw FormatException('WAVの音声形式情報を読み取れません: ${file.path}');
          }
          final fields = ByteData.sublistView(Uint8List.fromList(format));
          formatTag = fields.getUint16(0, Endian.little);
          channels = fields.getUint16(2, Endian.little);
          sampleRate = fields.getUint32(4, Endian.little);
          bytesPerSecond = fields.getUint32(8, Endian.little);
          blockAlign = fields.getUint16(12, Endian.little);
          bitsPerSample = fields.getUint16(14, Endian.little);
          if (formatTag == 0xfffe && chunkSize >= 40) {
            final extension = await input.read(24);
            if (extension.length != 24) {
              throw FormatException('WAV拡張形式を読み取れません: ${file.path}');
            }
            formatTag = ByteData.sublistView(
              Uint8List.fromList(extension),
            ).getUint16(8, Endian.little);
          }
        } else if (chunkName == 'data') {
          if (sawData) {
            throw FormatException('WAVの音声データチャンクが重複しています: ${file.path}');
          }
          sawData = true;
          dataBytes = chunkSize;
        }

        await input.setPosition(nextChunk);
      }

      final supportedPcm = formatTag == 1 &&
          (bitsPerSample == 16 || bitsPerSample == 24 || bitsPerSample == 32);
      final supportedFloat = formatTag == 3 && bitsPerSample == 32;
      if (channels == null || channels <= 0 ||
          sampleRate == null || sampleRate <= 0 ||
          bytesPerSecond == null || bytesPerSecond <= 0 ||
          blockAlign == null || blockAlign <= 0 ||
          bitsPerSample == null ||
          (!supportedPcm && !supportedFloat) ||
          !sawData || dataBytes <= 0) {
        throw FormatException(
          'WAVは16/24/32-bit PCMまたは32-bit floatで、音声データを含む必要があります: ${file.path}',
        );
      }

      final bytesPerSample = bitsPerSample ~/ 8;
      final expectedBlockAlign = channels * bytesPerSample;
      final expectedByteRate = sampleRate * expectedBlockAlign;
      if (blockAlign != expectedBlockAlign ||
          bytesPerSecond != expectedByteRate ||
          dataBytes % blockAlign != 0) {
        throw FormatException('WAVのサンプル形式・データ長が整合していません: ${file.path}');
      }
      final microseconds = (dataBytes * 1000000 / bytesPerSecond).round();
      if (microseconds <= 0) {
        throw FormatException('WAVの再生時間を判定できません: ${file.path}');
      }
      return Duration(microseconds: microseconds);
    } finally {
      await input?.close();
    }
  }
  bool _loaded = false;
  Future<void>? _loadInProgress;
  String? _loadedModelPath;
  String? _voiceProfilePath;

  _IrodoriModelSpec _specFor(IrodoriTtsQuality quality) =>
      _irodoriModelSpecs[quality]!;

  Future<Directory> _directory() async {
    // Use the exact Android filesDir path validated by MainActivity's
    // private-path guard, rather than relying on platform-specific path aliases.
    final path = await _channel.invokeMethod<String>('getStorageDirectory');
    if (path == null || path.isEmpty) {
      throw StateError('Irodori private storage is unavailable.');
    }
    final directory = Directory(path);
    await directory.create(recursive: true);
    return directory;
  }
  Future<File> modelFileFor(IrodoriTtsQuality quality) async =>
      File('${(await _directory()).path}/${_specFor(quality).fileName}');
  Future<File> get modelFile async => modelFileFor(IrodoriTtsQuality.standard);
  Future<File> get voiceProfileFile async =>
      File(_voiceProfilePath ?? '${(await _directory()).path}/$voiceFileName');

  Future<bool> _isValidVoiceProfile(File file) async {
    try {
      if (!await file.exists() || await file.length() <= 4) return false;
      final header = await file.openRead(0, 4).expand((chunk) => chunk).toList();
      return header.length == 4 && ascii.decode(header) == 'GGUF';
    } catch (_) {
      return false;
    }
  }

  /// True only when the single developer-owned profile has been installed.
  /// A missing/corrupt profile keeps the established Android system TTS path.
  Future<bool> hasFixedVoiceProfile() async {
    try {
      if (!await isRuntimeSupported()) return false;
      var file = await voiceProfileFile;
      if (await _isValidVoiceProfile(file)) return true;

      // The profile is supplied privately at build time, not committed to Git.
      // Copy the packaged asset into app-private storage on first use.
      final installedPath = await _channel.invokeMethod<String>(
        'installBundledVoiceProfile',
      );
      if (installedPath == null || installedPath.isEmpty) return false;
      _voiceProfilePath = installedPath;
      file = File(installedPath);
      return await _isValidVoiceProfile(file);
    } catch (_) {
      // Builds without the private voice profile keep using system TTS.
      return false;
    }
  }

  /// Check the already-created private profile without requiring free RAM
  /// for model inference. Exporting a profile does not load the TTS model.
  Future<bool> hasStoredFixedVoiceProfile() async {
    try {
      return await _isValidVoiceProfile(await voiceProfileFile);
    } catch (_) {
      return false;
    }
  }

  /// Recover app-private files left behind if Android killed the process during
  /// profile creation. A valid installed profile wins; otherwise restore a
  /// valid backup before discarding incomplete staging data.
  Future<void> recoverInterruptedVoiceProvisioningArtifacts() async {
    final directory = await _directory();
    final profile = File('${directory.path}/$voiceFileName');
    final staging = File('${profile.path}.new');
    final backup = File('${profile.path}.old');

    if (!await _isValidVoiceProfile(profile) &&
        await _isValidVoiceProfile(backup)) {
      if (await profile.exists()) await profile.delete();
      await backup.rename(profile.path);
    } else if (await backup.exists()) {
      await backup.delete();
    }
    if (await staging.exists()) await staging.delete();

    // These are temporary copies created only inside NIARIM's private folder.
    // Never touch the user-selected source WAVs at their original locations.
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is File) {
        final name = entry.uri.pathSegments.last;
        if (RegExp(r'^voice_reference_\d+_\d+\.wav$').hasMatch(name)) {
          await entry.delete();
        }
      }
    }
  }
  Future<String> runtimeInfo() async =>
      await _channel.invokeMethod<String>('runtimeInfo') ?? 'unknown';

  /// Check that this ABI includes the real speech.cpp backend. Unsupported
  /// ABIs keep using the system TTS path without attempting a model load.
  Future<bool> isRuntimeSupported() async {
    try {
      if (!(await runtimeInfo()).startsWith('speech.cpp ')) return false;
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'deviceMemoryInfo',
      );
      if (raw == null) return false;
      final lowRam = raw['lowRam'] as bool? ?? true;
      final total = (raw['totalMemoryBytes'] as num?)?.toInt() ?? 0;
      final available =
          (raw['availableMemoryBytes'] as num?)?.toInt() ?? 0;
      const gib = 1024 * 1024 * 1024;
      return !lowRam && total >= 6 * gib && available >= 2 * gib;
    } catch (_) {
      return false;
    }
  }

  Future<File> ensureModelDownloaded({
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final spec = _specFor(quality);
    final file = await modelFileFor(quality);
    final marker = File('${file.path}.sha256');
    if (await file.exists() && await file.length() == spec.sizeBytes) {
      if (await marker.exists() &&
          (await marker.readAsString()).trim() == spec.sha256) {
        return file;
      }
      final existingHash = await sha256.bind(file.openRead()).first;
      if (existingHash.toString() == spec.sha256) {
        await marker.writeAsString(spec.sha256, flush: true);
        return file;
      }
      await file.delete();
      if (await marker.exists()) await marker.delete();
    }

    final temporary = File('${file.path}.download');
    if (await temporary.exists()) await temporary.delete();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30)
      ..idleTimeout = const Duration(seconds: 60)
      ..autoUncompress = false;
    IOSink? sink;
    try {
      final uri = Uri.parse(spec.url);
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
      request.headers.set(HttpHeaders.userAgentHeader, 'NIARIM-Irodori-TTS/1.0');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Irodori model download returned HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      final total = response.contentLength > 0
          ? response.contentLength
          : spec.sizeBytes;
      if (total != spec.sizeBytes) {
        throw const FormatException('Unexpected Irodori model file size.');
      }

      sink = temporary.openWrite();
      var received = 0;
      await for (final chunk in response) {
        received += chunk.length;
        if (received > spec.sizeBytes) {
          throw const FormatException('Irodori model is larger than expected.');
        }
        sink.add(chunk);
        onProgress?.call(received, spec.sizeBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      final digest = await sha256.bind(temporary.openRead()).first;
      if (received != spec.sizeBytes || digest.toString() != spec.sha256) {
        throw const FormatException('Irodori model SHA-256 verification failed.');
      }
      if (await file.exists()) await file.delete();
      await temporary.rename(file.path);
      await marker.writeAsString(spec.sha256, flush: true);
      return file;
    } catch (_) {
      await sink?.close();
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Debug-only compatibility helper for a single owner-provided reference.
  Future<File> prepareFixedVoiceProfileFromReference(
    File referenceWav, {
    int threads = 2,
    void Function(int receivedBytes, int totalBytes)? onDownloadProgress,
  }) => prepareFixedVoiceProfileFromReferences(
    [referenceWav],
    threads: threads,
    onDownloadProgress: onDownloadProgress,
  );

  /// Debug-only helper for the app owner's own reference recordings.
  ///
  /// The original WAVs remain at their source paths. Temporary app-private
  /// copies are removed after profile generation, and the previous profile
  /// is preserved unless the new profile has been created and validated.
  /// Ordinary users cannot register voices; release builds reject this path.
  Future<File> prepareFixedVoiceProfileFromReferences(
    List<File> referenceWavs, {
    int threads = 2,
    void Function(int receivedBytes, int totalBytes)? onDownloadProgress,
    void Function()? onProfileGeneration,
  }) async {
    if (!kDebugMode) {
      throw UnsupportedError('Voice provisioning is disabled in release builds.');
    }
    if (!await isRuntimeSupported()) {
      throw UnsupportedError(
        'Irodori voice provisioning requires a supported ARM64 device with sufficient memory.',
      );
    }
    if (referenceWavs.isEmpty || referenceWavs.length > 32) {
      throw ArgumentError.value(
        referenceWavs.length,
        'referenceWavs',
        'Choose between 1 and 32 reference WAV files.',
      );
    }
    await validateReferenceWavs(referenceWavs);
    await recoverInterruptedVoiceProvisioningArtifacts();

    final model = await ensureModelDownloaded(onProgress: onDownloadProgress);
    final directory = await _directory();
    final profile = await voiceProfileFile;
    final staging = File('${profile.path}.new');
    final backup = File('${profile.path}.old');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final privateReferences = <File>[];
    var movedOldProfile = false;

    try {
      if (await staging.exists()) await staging.delete();
      if (await backup.exists()) await backup.delete();

      for (var index = 0; index < referenceWavs.length; index++) {
        final copy = File(
          '${directory.path}/voice_reference_${stamp}_${index + 1}.wav',
        );
        await referenceWavs[index].copy(copy.path);
        privateReferences.add(copy);
      }

      // A model already loaded for timeline synthesis holds the old voice
      // profile in native memory. Release it before replacing the on-disk
      // profile so the next synthesis loads the newly generated voice.
      await unload();
      onProfileGeneration?.call();

      final generated = await _channel.invokeMethod<String>(
        'prepareVoiceProfile',
        {
          'modelPath': model.path,
          'referenceWavPaths': privateReferences
              .map((reference) => reference.path)
              .toList(growable: false),
          'voicePath': staging.path,
          'threads': threads.clamp(1, 16),
        },
      );
      if (generated != staging.path || !await _isValidVoiceProfile(staging)) {
        throw StateError('Irodori fixed voice profile was not created.');
      }

      if (await profile.exists()) {
        await profile.rename(backup.path);
        movedOldProfile = true;
      }
      try {
        await staging.rename(profile.path);
      } catch (_) {
        if (movedOldProfile && await backup.exists()) {
          await backup.rename(profile.path);
          movedOldProfile = false;
        }
        rethrow;
      }
      if (movedOldProfile && await backup.exists()) {
        await backup.delete();
        movedOldProfile = false;
      }

      _voiceProfilePath = profile.path;
      return profile;
    } finally {
      for (final reference in privateReferences) {
        try {
          if (await reference.exists()) await reference.delete();
        } catch (_) {
          // Do not hide the profile-generation result because a temp file
          // could not be removed; the app-private copy is not user-visible.
        }
      }
      if (await staging.exists()) {
        try {
          await staging.delete();
        } catch (_) {}
      }
      if (movedOldProfile && await backup.exists() && !await profile.exists()) {
        await backup.rename(profile.path);
      } else if (await backup.exists()) {
        try {
          await backup.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> load({
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    int threads = 2,
    void Function(int, int)? onDownloadProgress,
  }) async {
    final model = await ensureModelDownloaded(
      quality: quality,
      onProgress: onDownloadProgress,
    );
    final pending = _loadInProgress;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {
        // A failed earlier load must not block trying the selected model.
      }
    }
    if (_loaded && _loadedModelPath == model.path) return;
    if (_loaded) await unload();

    final operation = _loadInternal(model, threads);
    _loadInProgress = operation;
    try {
      await operation;
    } finally {
      if (identical(_loadInProgress, operation)) _loadInProgress = null;
    }
  }

  Future<void> _loadInternal(File model, int threads) async {
    final voice = await voiceProfileFile;
    if (!await _isValidVoiceProfile(voice)) {
      throw StateError(
        'The NIARIM fixed voice profile is missing or is not a valid GGUF file.',
      );
    }
    try {
      final loaded = await _channel.invokeMethod<bool>('loadModel', {
        'modelPath': model.path,
        'voicePath': voice.path,
        'threads': threads.clamp(1, 16),
      });
      if (loaded != true) {
        throw StateError('Irodori-TTS reported that the model was not loaded.');
      }
      _loaded = true;
      _loadedModelPath = model.path;
    } catch (_) {
      _loaded = false;
      _loadedModelPath = null;
      rethrow;
    }
  }

  Future<File> synthesizeToFile({
    required String text,
    double speed = 1.0,
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    int? steps,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(text, 'text');
    if (trimmed.length > 3500) throw ArgumentError('Text is too long.');
    final inferenceSteps = steps ?? _specFor(quality).steps;
    if (inferenceSteps < 1 || inferenceSteps > 40) {
      throw ArgumentError.value(
        inferenceSteps,
        'steps',
        'Must be between 1 and 40.',
      );
    }
    await load(quality: quality);
    final directory = await _directory();
    final output = File(
      '${directory.path}/speech_${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    final path = await _channel.invokeMethod<String>('synthesizeToFile', {
      'text': trimmed,
      'outputPath': output.path,
      'speed': speed.clamp(0.25, 4.0),
      'steps': inferenceSteps,
    });
    final file = File(path ?? output.path);
    if (!await file.exists() || await file.length() <= 44) {
      throw StateError('Irodori-TTS did not create a valid WAV file.');
    }
    return file;
  }

  /// Export the generated private profile through Android's document picker.
  /// This is available only in debug builds so the owner can bundle the file
  /// privately for a release build without committing it to Git.
  Future<int?> exportFixedVoiceProfile() async {
    if (!kDebugMode) {
      throw UnsupportedError('Voice profile export is disabled in release builds.');
    }
    final profile = await voiceProfileFile;
    if (!await _isValidVoiceProfile(profile)) {
      throw StateError('A valid fixed voice profile has not been created yet.');
    }
    final exported = await _channel.invokeMapMethod<String, Object?>(
      'exportVoiceProfile',
      {'voicePath': profile.path},
    );
    if (exported == null) return null;
    final bytes = (exported['bytes'] as num?)?.toInt();
    if (bytes != await profile.length()) {
      throw StateError('The exported voice profile size does not match the source.');
    }
    return bytes;
  }

  Future<void> unload() async {
    // Do not free the native model while an asynchronous load is still
    // completing. The JNI side serializes model work, but this also keeps
    // Dart's loaded-state flag deterministic.
    final pending = _loadInProgress;
    if (pending != null) await pending;
    if (!_loaded) return;
    await _channel.invokeMethod<bool>('unloadModel');
    _loaded = false;
    _loadedModelPath = null;
  }
}
).hasMatch(name)) {
          await entry.delete();
        }
      }
    }
  }
  Future<String> runtimeInfo() async =>
      await _channel.invokeMethod<String>('runtimeInfo') ?? 'unknown';

  /// Check that this ABI includes the real speech.cpp backend. Unsupported
  /// ABIs keep using the system TTS path without attempting a model load.
  Future<bool> isRuntimeSupported() async {
    try {
      if (!(await runtimeInfo()).startsWith('speech.cpp ')) return false;
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'deviceMemoryInfo',
      );
      if (raw == null) return false;
      final lowRam = raw['lowRam'] as bool? ?? true;
      final total = (raw['totalMemoryBytes'] as num?)?.toInt() ?? 0;
      final available =
          (raw['availableMemoryBytes'] as num?)?.toInt() ?? 0;
      const gib = 1024 * 1024 * 1024;
      return !lowRam && total >= 6 * gib && available >= 2 * gib;
    } catch (_) {
      return false;
    }
  }

  Future<File> ensureModelDownloaded({
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final spec = _specFor(quality);
    final file = await modelFileFor(quality);
    final marker = File('${file.path}.sha256');
    if (await file.exists() && await file.length() == spec.sizeBytes) {
      if (await marker.exists() &&
          (await marker.readAsString()).trim() == spec.sha256) {
        return file;
      }
      final existingHash = await sha256.bind(file.openRead()).first;
      if (existingHash.toString() == spec.sha256) {
        await marker.writeAsString(spec.sha256, flush: true);
        return file;
      }
      await file.delete();
      if (await marker.exists()) await marker.delete();
    }

    final temporary = File('${file.path}.download');
    if (await temporary.exists()) await temporary.delete();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30)
      ..idleTimeout = const Duration(seconds: 60)
      ..autoUncompress = false;
    IOSink? sink;
    try {
      final uri = Uri.parse(spec.url);
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
      request.headers.set(HttpHeaders.userAgentHeader, 'NIARIM-Irodori-TTS/1.0');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Irodori model download returned HTTP ${response.statusCode}.',
          uri: uri,
        );
      }
      final total = response.contentLength > 0
          ? response.contentLength
          : spec.sizeBytes;
      if (total != spec.sizeBytes) {
        throw const FormatException('Unexpected Irodori model file size.');
      }

      sink = temporary.openWrite();
      var received = 0;
      await for (final chunk in response) {
        received += chunk.length;
        if (received > spec.sizeBytes) {
          throw const FormatException('Irodori model is larger than expected.');
        }
        sink.add(chunk);
        onProgress?.call(received, spec.sizeBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      final digest = await sha256.bind(temporary.openRead()).first;
      if (received != spec.sizeBytes || digest.toString() != spec.sha256) {
        throw const FormatException('Irodori model SHA-256 verification failed.');
      }
      if (await file.exists()) await file.delete();
      await temporary.rename(file.path);
      await marker.writeAsString(spec.sha256, flush: true);
      return file;
    } catch (_) {
      await sink?.close();
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Debug-only compatibility helper for a single owner-provided reference.
  Future<File> prepareFixedVoiceProfileFromReference(
    File referenceWav, {
    int threads = 2,
    void Function(int receivedBytes, int totalBytes)? onDownloadProgress,
  }) => prepareFixedVoiceProfileFromReferences(
    [referenceWav],
    threads: threads,
    onDownloadProgress: onDownloadProgress,
  );

  /// Debug-only helper for the app owner's own reference recordings.
  ///
  /// The original WAVs remain at their source paths. Temporary app-private
  /// copies are removed after profile generation, and the previous profile
  /// is preserved unless the new profile has been created and validated.
  /// Ordinary users cannot register voices; release builds reject this path.
  Future<File> prepareFixedVoiceProfileFromReferences(
    List<File> referenceWavs, {
    int threads = 2,
    void Function(int receivedBytes, int totalBytes)? onDownloadProgress,
    void Function()? onProfileGeneration,
  }) async {
    if (!kDebugMode) {
      throw UnsupportedError('Voice provisioning is disabled in release builds.');
    }
    if (!await isRuntimeSupported()) {
      throw UnsupportedError(
        'Irodori voice provisioning requires a supported ARM64 device with sufficient memory.',
      );
    }
    if (referenceWavs.isEmpty || referenceWavs.length > 32) {
      throw ArgumentError.value(
        referenceWavs.length,
        'referenceWavs',
        'Choose between 1 and 32 reference WAV files.',
      );
    }
    await validateReferenceWavs(referenceWavs);
    await recoverInterruptedVoiceProvisioningArtifacts();

    final model = await ensureModelDownloaded(onProgress: onDownloadProgress);
    final directory = await _directory();
    final profile = await voiceProfileFile;
    final staging = File('${profile.path}.new');
    final backup = File('${profile.path}.old');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final privateReferences = <File>[];
    var movedOldProfile = false;

    try {
      if (await staging.exists()) await staging.delete();
      if (await backup.exists()) await backup.delete();

      for (var index = 0; index < referenceWavs.length; index++) {
        final copy = File(
          '${directory.path}/voice_reference_${stamp}_${index + 1}.wav',
        );
        await referenceWavs[index].copy(copy.path);
        privateReferences.add(copy);
      }

      // A model already loaded for timeline synthesis holds the old voice
      // profile in native memory. Release it before replacing the on-disk
      // profile so the next synthesis loads the newly generated voice.
      await unload();
      onProfileGeneration?.call();

      final generated = await _channel.invokeMethod<String>(
        'prepareVoiceProfile',
        {
          'modelPath': model.path,
          'referenceWavPaths': privateReferences
              .map((reference) => reference.path)
              .toList(growable: false),
          'voicePath': staging.path,
          'threads': threads.clamp(1, 16),
        },
      );
      if (generated != staging.path || !await _isValidVoiceProfile(staging)) {
        throw StateError('Irodori fixed voice profile was not created.');
      }

      if (await profile.exists()) {
        await profile.rename(backup.path);
        movedOldProfile = true;
      }
      try {
        await staging.rename(profile.path);
      } catch (_) {
        if (movedOldProfile && await backup.exists()) {
          await backup.rename(profile.path);
          movedOldProfile = false;
        }
        rethrow;
      }
      if (movedOldProfile && await backup.exists()) {
        await backup.delete();
        movedOldProfile = false;
      }

      _voiceProfilePath = profile.path;
      return profile;
    } finally {
      for (final reference in privateReferences) {
        try {
          if (await reference.exists()) await reference.delete();
        } catch (_) {
          // Do not hide the profile-generation result because a temp file
          // could not be removed; the app-private copy is not user-visible.
        }
      }
      if (await staging.exists()) {
        try {
          await staging.delete();
        } catch (_) {}
      }
      if (movedOldProfile && await backup.exists() && !await profile.exists()) {
        await backup.rename(profile.path);
      } else if (await backup.exists()) {
        try {
          await backup.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> load({
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    int threads = 2,
    void Function(int, int)? onDownloadProgress,
  }) async {
    final model = await ensureModelDownloaded(
      quality: quality,
      onProgress: onDownloadProgress,
    );
    final pending = _loadInProgress;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {
        // A failed earlier load must not block trying the selected model.
      }
    }
    if (_loaded && _loadedModelPath == model.path) return;
    if (_loaded) await unload();

    final operation = _loadInternal(model, threads);
    _loadInProgress = operation;
    try {
      await operation;
    } finally {
      if (identical(_loadInProgress, operation)) _loadInProgress = null;
    }
  }

  Future<void> _loadInternal(File model, int threads) async {
    final voice = await voiceProfileFile;
    if (!await _isValidVoiceProfile(voice)) {
      throw StateError(
        'The NIARIM fixed voice profile is missing or is not a valid GGUF file.',
      );
    }
    try {
      final loaded = await _channel.invokeMethod<bool>('loadModel', {
        'modelPath': model.path,
        'voicePath': voice.path,
        'threads': threads.clamp(1, 16),
      });
      if (loaded != true) {
        throw StateError('Irodori-TTS reported that the model was not loaded.');
      }
      _loaded = true;
      _loadedModelPath = model.path;
    } catch (_) {
      _loaded = false;
      _loadedModelPath = null;
      rethrow;
    }
  }

  Future<File> synthesizeToFile({
    required String text,
    double speed = 1.0,
    IrodoriTtsQuality quality = IrodoriTtsQuality.standard,
    int? steps,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(text, 'text');
    if (trimmed.length > 3500) throw ArgumentError('Text is too long.');
    final inferenceSteps = steps ?? _specFor(quality).steps;
    if (inferenceSteps < 1 || inferenceSteps > 40) {
      throw ArgumentError.value(
        inferenceSteps,
        'steps',
        'Must be between 1 and 40.',
      );
    }
    await load(quality: quality);
    final directory = await _directory();
    final output = File(
      '${directory.path}/speech_${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    final path = await _channel.invokeMethod<String>('synthesizeToFile', {
      'text': trimmed,
      'outputPath': output.path,
      'speed': speed.clamp(0.25, 4.0),
      'steps': inferenceSteps,
    });
    final file = File(path ?? output.path);
    if (!await file.exists() || await file.length() <= 44) {
      throw StateError('Irodori-TTS did not create a valid WAV file.');
    }
    return file;
  }

  /// Export the generated private profile through Android's document picker.
  /// This is available only in debug builds so the owner can bundle the file
  /// privately for a release build without committing it to Git.
  Future<int?> exportFixedVoiceProfile() async {
    if (!kDebugMode) {
      throw UnsupportedError('Voice profile export is disabled in release builds.');
    }
    final profile = await voiceProfileFile;
    if (!await _isValidVoiceProfile(profile)) {
      throw StateError('A valid fixed voice profile has not been created yet.');
    }
    final exported = await _channel.invokeMapMethod<String, Object?>(
      'exportVoiceProfile',
      {'voicePath': profile.path},
    );
    if (exported == null) return null;
    final bytes = (exported['bytes'] as num?)?.toInt();
    if (bytes != await profile.length()) {
      throw StateError('The exported voice profile size does not match the source.');
    }
    return bytes;
  }

  Future<void> unload() async {
    // Do not free the native model while an asynchronous load is still
    // completing. The JNI side serializes model work, but this also keeps
    // Dart's loaded-state flag deterministic.
    final pending = _loadInProgress;
    if (pending != null) await pending;
    if (!_loaded) return;
    await _channel.invokeMethod<bool>('unloadModel');
    _loaded = false;
    _loadedModelPath = null;
  }
}
