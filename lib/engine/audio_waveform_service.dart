import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_video/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 音声素材の波形画像（PNG）を生成・キャッシュするサービス。
///
/// タイムラインの音声トラックは従来プレーンな色帯だけを表示していたが、
/// どこに音が鳴っている箇所があるかが視覚的に分からず不便だった
/// （「音声素材はただのトラック表示だけでなく波形も表示するように」）。
///
/// クリップごとに指定された素材内区間だけを波形画像として生成し、
/// タイムライン上の該当クリップ帯に表示する。同じ素材を使う複数クリップも
/// 区間・キャッシュを共有しない。動画コンテナを音声トラック素材として使う場合も、
/// 明示的に先頭の音声ストリームを選択して映像ストリームと競合させない。
///
/// 生成にはffmpegの`showwavespic`フィルターを使う。既存のエクスポート
/// 処理（export_engine.dart）と同じ`FFmpegKit.execute`呼び出しパターン
/// を踏襲し、新規パッケージの追加は行わない。
///
/// 生成結果はメモリ・ディスク（一時ディレクトリ）の二段でキャッシュし、
/// タイムラインのスクロールやドラッグ操作のたびにffmpegを再実行しない
/// ようにする。
class AudioWaveformService {
  AudioWaveformService._();

  static const int renderWidth = 800;
  static const int renderHeight = 120;

  /// How many waveforms (and remembered failures) stay in memory. The
  /// key names the clip's exact source interval, so trimming a clip
  /// makes a new entry each time; without a bound a long editing
  /// session kept every intermediate waveform (and its file) forever.
  static const int maxMemoryCacheEntries = 64;

  static final Map<String, Uint8List?> _memoryCache = {};
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  @visibleForTesting
  static int get memoryCacheEntryCountForTest => _memoryCache.length;

  /// Remembers [bytes] for [key], dropping the least recently used
  /// entries past [maxMemoryCacheEntries] (their files go too; a
  /// waveform still on screen holds its bytes already).
  static void _remember(String key, Uint8List? bytes) {
    _memoryCache.remove(key);
    _memoryCache[key] = bytes;
    while (_memoryCache.length > maxMemoryCacheEntries) {
      final oldest = _memoryCache.keys.first;
      _memoryCache.remove(oldest);
      _deleteCacheFile(oldest);
    }
  }

  static void _deleteCacheFile(String key) {
    final safeKey = key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    () async {
      try {
        final dir = await _cacheDir();
        final file = File('${dir.path}/wf_$safeKey.png');
        if (await file.exists()) await file.delete();
      } catch (_) {
        // A leftover waveform file is cleaned with the temporary
        // directory; it must not fail the waveform being shown.
      }
    }();
  }

  static Future<Uint8List?> getWaveform({
    required String filePath,
    required String cacheKey,
    required double sourceStartSeconds,
    required double durationSeconds,
  }) {
    final key = cacheKey;
    if (_memoryCache.containsKey(key)) {
      final bytes = _memoryCache.remove(key);
      _remember(key, bytes);
      return Future.value(bytes);
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;
    final future = _generate(
      filePath,
      key,
      sourceStartSeconds: sourceStartSeconds,
      durationSeconds: durationSeconds,
    );
    _inFlight[key] = future;
    future.whenComplete(() => _inFlight.remove(key));
    return future;
  }

  static Future<Uint8List?> _generate(
    String filePath,
    String key, {
    required double sourceStartSeconds,
    required double durationSeconds,
  }) async {
    try {
      final srcFile = File(filePath);
      if (!await srcFile.exists()) {
        _remember(key, null);
        return null;
      }
      if (!sourceStartSeconds.isFinite ||
          !durationSeconds.isFinite ||
          sourceStartSeconds < 0 ||
          durationSeconds <= 0) {
        _remember(key, null);
        return null;
      }
      final safeKey = key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final cacheDir = await _cacheDir();
      final outFile = File('${cacheDir.path}/wf_$safeKey.png');
      if (await outFile.exists() && await outFile.length() > 0) {
        final bytes = await outFile.readAsBytes();
        _remember(key, bytes);
        return bytes;
      }
      // Generate only the source interval represented by this timeline clip.
      // This keeps the waveform's left/right edges aligned with the clip's
      // sourceStartFrame and lengthFrames rather than stretching the whole file.
      final session = await FFmpegKit.executeWithArguments(
        waveformArguments(
          srcFile.path,
          outFile.path,
          sourceStartSeconds: sourceStartSeconds,
          durationSeconds: durationSeconds,
        ),
      );
      final rc = await session.getReturnCode();
      if (!ReturnCode.isSuccess(rc) || !await outFile.exists()) {
        _remember(key, null);
        return null;
      }
      final bytes = await outFile.readAsBytes();
      _remember(key, bytes);
      return bytes;
    } catch (_) {
      _remember(key, null);
      return null;
    }
  }

  /// FFmpeg arguments that draw the waveform of [sourcePath] from
  /// [sourceStartSeconds] for [durationSeconds] into [outputPath].
  /// Arguments, never one command string: a material file name holding
  /// a quote or spaces (a received work names its bundled materials)
  /// used to break out of the quoted `-i "..."` of the string form
  /// and add FFmpeg options of its own.
  @visibleForTesting
  static List<String> waveformArguments(
    String sourcePath,
    String outputPath, {
    required double sourceStartSeconds,
    required double durationSeconds,
  }) {
    final start = sourceStartSeconds.toStringAsFixed(6);
    final duration = durationSeconds.toStringAsFixed(6);
    return [
      '-y',
      '-i',
      sourcePath,
      '-filter_complex',
      '[0:a:0]atrim=start=$start:duration=$duration,'
          'asetpts=PTS-STARTPTS,'
          'showwavespic=s=${renderWidth}x$renderHeight:colors=white:draw=full:scale=sqrt[wave]',
      '-map',
      '[wave]',
      '-frames:v',
      '1',
      outputPath,
    ];
  }

  static Future<Directory> _cacheDir() async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory('${tempDir.path}/niarim_waveforms');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @visibleForTesting
  static void clearMemoryCacheForTest() {
    _memoryCache.clear();
    _inFlight.clear();
  }
}
