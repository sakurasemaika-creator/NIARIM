import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// On-device Irodori-TTS v4.1 Small-MF service. Only one developer-owned
/// fixed voice profile is supported; user voice registration is not exposed.
class IrodoriTtsService {
  IrodoriTtsService._();
  static final IrodoriTtsService instance = IrodoriTtsService._();
  static const MethodChannel _channel = MethodChannel('com.niarim.niarim/irodori_tts');

  static const String modelFileName = 'Irodori-TTS-866M-MF-v4.1-Q8_0.gguf';
  static const int modelSizeBytes = 1207133984;
  static const String modelSha256 = '2d161b0bbcd74f906f6b07e03d031075f8ae916db1b8bd4daf16cb37b451086a';
  static const String modelUrl = 'https://huggingface.co/sakasegawa/Irodori-TTS-v4.1-Small-MF-GGUF/resolve/main/$modelFileName?download=true';
  static const String voiceFileName = 'niarim_fixed_voice.voice.gguf';

  bool _loaded = false;
  Future<void>? _loadInProgress;
  String? _voiceProfilePath;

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
  Future<File> get modelFile async => File('${(await _directory()).path}/$modelFileName');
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
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final file = await modelFile;
    final marker = File('${file.path}.sha256');
    if (await file.exists() && await file.length() == modelSizeBytes) {
      if (await marker.exists() && (await marker.readAsString()).trim() == modelSha256) return file;
      final existingHash = await sha256.bind(file.openRead()).first;
      if (existingHash.toString() == modelSha256) {
        await marker.writeAsString(modelSha256, flush: true);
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
      final uri = Uri.parse(modelUrl);
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
      request.headers.set(HttpHeaders.userAgentHeader, 'NIARIM-Irodori-TTS/1.0');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Irodori model download returned HTTP ${response.statusCode}.', uri: uri);
      }
      final total = response.contentLength > 0 ? response.contentLength : modelSizeBytes;
      if (total != modelSizeBytes) throw const FormatException('Unexpected Irodori model file size.');

      sink = temporary.openWrite();
      var received = 0;
      await for (final chunk in response) {
        received += chunk.length;
        if (received > modelSizeBytes) throw const FormatException('Irodori model is larger than expected.');
        sink.add(chunk);
        onProgress?.call(received, modelSizeBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      // Hash the completed file as a stream. This keeps memory usage bounded
      // for the 1.2 GB model and avoids buffering the complete file in RAM.
      final digest = await sha256.bind(temporary.openRead()).first;
      if (received != modelSizeBytes || digest.toString() != modelSha256) {
        throw const FormatException('Irodori model SHA-256 verification failed.');
      }
      if (await file.exists()) await file.delete();
      await temporary.rename(file.path);
      await marker.writeAsString(modelSha256, flush: true);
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
    for (final reference in referenceWavs) {
      if (!reference.path.toLowerCase().endsWith('.wav') ||
          !await reference.exists() ||
          await reference.length() <= 44) {
        throw ArgumentError.value(reference.path, 'referenceWavs');
      }
    }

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

  Future<void> load({int threads = 2, void Function(int, int)? onDownloadProgress}) async {
    if (_loaded) return;
    final pending = _loadInProgress;
    if (pending != null) { await pending; return; }
    final operation = _loadInternal(threads, onDownloadProgress);
    _loadInProgress = operation;
    try { await operation; } finally { _loadInProgress = null; }
  }

  Future<void> _loadInternal(int threads, void Function(int, int)? onProgress) async {
    final model = await ensureModelDownloaded(onProgress: onProgress);
    final voice = await voiceProfileFile;
    if (!await _isValidVoiceProfile(voice)) {
      throw StateError('The NIARIM fixed voice profile is missing or is not a valid GGUF file.');
    }
    await _channel.invokeMethod<bool>('loadModel', {
      'modelPath': model.path,
      'voicePath': voice.path,
      'threads': threads.clamp(1, 16),
    });
    _loaded = true;
  }

  Future<File> synthesizeToFile({required String text, double speed = 1.0, int steps = 4}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(text, 'text');
    if (trimmed.length > 3500) throw ArgumentError('Text is too long.');
    await load();
    final directory = await _directory();
    final output = File('${directory.path}/speech_${DateTime.now().microsecondsSinceEpoch}.wav');
    final path = await _channel.invokeMethod<String>('synthesizeToFile', {
      'text': trimmed,
      'outputPath': output.path,
      'speed': speed.clamp(0.25, 4.0),
      'steps': steps.clamp(1, 16),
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
  }
}
