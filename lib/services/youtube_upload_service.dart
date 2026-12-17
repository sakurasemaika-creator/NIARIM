import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:characters/characters.dart';
import 'package:http/http.dart' as http;

/// YouTube Data API `videos.insert` のresumable upload結果。
class YoutubeUploadResult {
  const YoutubeUploadResult({required this.videoId});

  /// YouTubeが発行した一意の動画ID。この値をNIARIMのworkIdとしてそのまま使う。
  final String videoId;
}

typedef YoutubeUploadProgress =
    void Function(int uploadedBytes, int totalBytes);

/// Called with the resumable session URI as soon as YouTube creates the
/// session, before any video bytes are sent, and awaited. The caller keeps
/// the URI (with the file and the form) so an app closed mid-upload can
/// resume the same session instead of uploading the video again, which
/// would spend the upload quota twice and could leave a duplicate video.
/// The URI is a capability: keep it in app-private storage only.
typedef YoutubeUploadSessionStarted = Future<void> Function(Uri sessionUri);

/// An upload can be stopped while sending, probing, or waiting to retry.
class YoutubeUploadCancellation {
  final _trigger = Completer<void>();

  bool get isCancelled => _trigger.isCompleted;

  void cancel() {
    if (!isCancelled) _trigger.complete();
  }

  void _check() {
    if (isCancelled) throw const YoutubeUploadCancelled();
  }
}

class YoutubeUploadCancelled implements Exception {
  const YoutubeUploadCancelled();
}

/// YouTube Data API v3へ動画を直接アップロードするクライアント。
///
/// Lambdaを動画中継に使わず、端末→YouTubeへ直接送る。大きい動画をRAMへ
/// 全読み込みせず、8MiB（256KiBの整数倍）ずつresumable sessionへPUTする。
/// 通信断や5xxではセッションへ現在位置を問い合わせ、YouTube側で受信済みの
/// byte位置から再開する。
class YoutubeUploadService {
  YoutubeUploadService({
    http.Client? httpClient,
    this.maxRetries = 5,
    this.sessionTimeout = const Duration(seconds: 30),
    this.chunkTimeout = const Duration(seconds: 120),
  }) : _http = httpClient ?? http.Client();

  /// Bound for session creation and status queries. Without one, a
  /// half-open connection (tunnel, coverage edge, dead proxy) leaves the
  /// post screen sending forever and the retry design never runs.
  final Duration sessionTimeout;

  /// Bound for one [defaultChunkSize] chunk, scaled by the chunk's size
  /// and never shorter. A timeout aborts the request and lands in the
  /// same status-query retry as a dropped connection.
  final Duration chunkTimeout;

  static final Uri _createVideoUri = Uri.parse(
    'https://www.googleapis.com/upload/youtube/v3/videos'
    '?uploadType=resumable&part=snippet,status',
  );

  static const int defaultChunkSize = 8 * 1024 * 1024;

  /// The session URI is a bearer capability. Never send the OAuth access
  /// token to a host other than the Google API that created the session.
  static bool isValidSessionUri(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host == _createVideoUri.host &&
      uri.port == 443 &&
      uri.path == _createVideoUri.path &&
      (uri.queryParameters['upload_id']?.isNotEmpty ?? false) &&
      uri.userInfo.isEmpty &&
      uri.fragment.isEmpty;

  final http.Client _http;
  final int maxRetries;

  /// [accessToken] はGoogle認証IDトークンではなく、
  /// `https://www.googleapis.com/auth/youtube.upload` のOAuthアクセストークン。
  Future<YoutubeUploadResult> uploadVideo({
    required File file,
    required String accessToken,
    required String title,
    required bool containsSyntheticMedia,
    required bool selfDeclaredMadeForKids,
    String description = '',
    List<String> tags = const <String>[],
    String privacyStatus = 'private',
    DateTime? scheduledPublishAt,
    String? mimeType,
    YoutubeUploadProgress? onProgress,
    YoutubeUploadCancellation? cancellation,
    YoutubeUploadSessionStarted? onSessionStarted,
    int chunkSize = defaultChunkSize,
  }) async {
    cancellation?._check();
    if (accessToken.isEmpty) {
      throw ArgumentError.value(accessToken, 'accessToken', '空です');
    }
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', '空です');
    }
    // Checked before the session is created, so a title YouTube would
    // refuse does not spend the day's post or leave a half-made video.
    if (title.trim().characters.length > 100 ||
        title.contains('<') ||
        title.contains('>') ||
        title.contains('\n') ||
        title.contains('\r')) {
      throw ArgumentError('YouTubeのタイトルは100文字以内で入力し、< と > と改行は使用しないでください');
    }
    if (utf8.encode(description).length > 5000 ||
        description.contains('<') ||
        description.contains('>')) {
      throw ArgumentError('YouTubeの説明欄は5,000バイト以内で入力し、< と > は使用しないでください');
    }
    if (!_validPrivacyStatuses.contains(privacyStatus)) {
      throw ArgumentError.value(
        privacyStatus,
        'privacyStatus',
        'public / unlisted / private のいずれかにしてください',
      );
    }
    if (scheduledPublishAt != null) {
      if (privacyStatus != 'private') {
        throw ArgumentError('予約投稿は非公開の動画にのみ設定できます');
      }
      if (!scheduledPublishAt.isAfter(
        DateTime.now().toUtc().add(const Duration(minutes: 2)),
      )) {
        throw ArgumentError('予約公開日時は現在から2分以上先を指定してください');
      }
    }
    if (chunkSize <= 0 || chunkSize % (256 * 1024) != 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', '256KiBの正の整数倍にしてください');
    }
    if (!await file.exists()) {
      throw FileSystemException('アップロード対象ファイルが存在しません', file.path);
    }

    final totalBytes = await file.length();
    if (totalBytes <= 0) {
      throw FileSystemException('空ファイルはアップロードできません', file.path);
    }

    final uploadMimeType = mimeType ?? _mimeTypeFor(file.path);
    final sessionUri = await _startSession(
      accessToken: accessToken,
      totalBytes: totalBytes,
      mimeType: uploadMimeType,
      title: title.trim(),
      description: description,
      tags: tags,
      containsSyntheticMedia: containsSyntheticMedia,
      selfDeclaredMadeForKids: selfDeclaredMadeForKids,
      privacyStatus: privacyStatus,
      scheduledPublishAt: scheduledPublishAt,
      cancellation: cancellation,
    );

    // Let the caller keep the session before the first byte goes out: an
    // app closed after this point resumes from YouTube's received offset.
    await onSessionStarted?.call(sessionUri);
    cancellation?._check();

    return _sendChunks(
      file: file,
      totalBytes: totalBytes,
      sessionUri: sessionUri,
      accessToken: accessToken,
      mimeType: uploadMimeType,
      onProgress: onProgress,
      cancellation: cancellation,
      chunkSize: chunkSize,
      initialOffset: 0,
    );
  }

  /// Resumes an upload session kept from an earlier attempt (the app was
  /// closed, or the screen was left, mid-upload). The session is probed
  /// first: a video that already finished while the app was away comes
  /// back by its videoId with nothing re-sent, and an unfinished one
  /// continues from the byte YouTube last received. A session YouTube no
  /// longer knows answers 404/410 ([YoutubeUploadException.statusCode]);
  /// the caller then drops it and starts a fresh upload.
  Future<YoutubeUploadResult> resumeUpload({
    required File file,
    required String accessToken,
    required Uri sessionUri,
    String? mimeType,
    YoutubeUploadProgress? onProgress,
    YoutubeUploadCancellation? cancellation,
    int chunkSize = defaultChunkSize,
  }) async {
    cancellation?._check();
    if (accessToken.isEmpty) {
      throw ArgumentError.value(accessToken, 'accessToken', '空です');
    }
    if (!isValidSessionUri(sessionUri)) {
      throw ArgumentError.value(
        sessionUri,
        'sessionUri',
        'YouTubeのHTTPSアップロードURLにしてください',
      );
    }
    if (chunkSize <= 0 || chunkSize % (256 * 1024) != 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', '256KiBの正の整数倍にしてください');
    }
    if (!await file.exists()) {
      throw FileSystemException('アップロード対象ファイルが存在しません', file.path);
    }
    final totalBytes = await file.length();
    if (totalBytes <= 0) {
      throw FileSystemException('空ファイルはアップロードできません', file.path);
    }
    final status = await _queryStatus(
      sessionUri: sessionUri,
      accessToken: accessToken,
      totalBytes: totalBytes,
      fallback: 0,
      cancellation: cancellation,
    );
    if (status.videoId case final String id) {
      onProgress?.call(totalBytes, totalBytes);
      return YoutubeUploadResult(videoId: id);
    }
    if (status.nextOffset < 0 || status.nextOffset >= totalBytes) {
      // All bytes received but no video resource yet, or a range past the
      // end: this session cannot be continued as-is.
      throw const YoutubeUploadException(
        'YouTubeのアップロードセッションを再開できませんでした',
        statusCode: 410,
      );
    }
    onProgress?.call(status.nextOffset, totalBytes);
    return _sendChunks(
      file: file,
      totalBytes: totalBytes,
      sessionUri: sessionUri,
      accessToken: accessToken,
      mimeType: mimeType ?? _mimeTypeFor(file.path),
      onProgress: onProgress,
      cancellation: cancellation,
      chunkSize: chunkSize,
      initialOffset: status.nextOffset,
    );
  }

  Future<YoutubeUploadResult> _sendChunks({
    required File file,
    required int totalBytes,
    required Uri sessionUri,
    required String accessToken,
    required String mimeType,
    required YoutubeUploadProgress? onProgress,
    required YoutubeUploadCancellation? cancellation,
    required int chunkSize,
    required int initialOffset,
  }) async {
    final uploadMimeType = mimeType;
    final handle = await file.open(mode: FileMode.read);
    try {
      var offset = initialOffset;
      var retry = 0;
      onProgress?.call(offset, totalBytes);

      while (offset < totalBytes) {
        cancellation?._check();
        await handle.setPosition(offset);
        final remaining = totalBytes - offset;
        final wanted = math.min(chunkSize, remaining);
        final bytes = await handle.read(wanted);
        if (bytes.isEmpty) {
          throw const YoutubeUploadException('動画ファイルを途中までしか読み込めませんでした');
        }

        try {
          final response = await _putChunk(
            sessionUri: sessionUri,
            accessToken: accessToken,
            bytes: bytes,
            start: offset,
            totalBytes: totalBytes,
            mimeType: uploadMimeType,
            cancellation: cancellation,
          );

          if (_isSuccess(response.statusCode)) {
            final id = _videoIdFrom(response);
            onProgress?.call(totalBytes, totalBytes);
            return YoutubeUploadResult(videoId: id);
          }

          cancellation?._check();
          if (response.statusCode == 308) {
            final next = _nextOffset(response, fallback: offset + bytes.length);
            if (next > offset && next <= totalBytes) {
              offset = next;
              retry = 0;
              onProgress?.call(offset, totalBytes);
              continue;
            }
            // A 308 that does not move forward (or points past the end)
            // would resend the same chunk forever. Treat it like a
            // retriable failure: probe the session, and give up after
            // maxRetries instead of looping.
            if (retry >= maxRetries) {
              throw const YoutubeUploadException('YouTubeへの動画送信が進みませんでした');
            }
            retry++;
            await _backoff(
              retry,
              response.headers['retry-after'],
              cancellation,
            );
            final status = await _queryStatus(
              sessionUri: sessionUri,
              accessToken: accessToken,
              totalBytes: totalBytes,
              fallback: offset,
              cancellation: cancellation,
            );
            if (status.videoId case final String id) {
              onProgress?.call(totalBytes, totalBytes);
              return YoutubeUploadResult(videoId: id);
            }
            if (status.nextOffset > offset && status.nextOffset <= totalBytes) {
              offset = status.nextOffset;
              onProgress?.call(offset, totalBytes);
            }
            continue;
          }

          if (_isRetriable(response.statusCode)) {
            if (retry >= maxRetries) {
              throw YoutubeUploadException.fromResponse(response);
            }
            retry++;
            await _backoff(
              retry,
              response.headers['retry-after'],
              cancellation,
            );
            final status = await _queryStatus(
              sessionUri: sessionUri,
              accessToken: accessToken,
              totalBytes: totalBytes,
              fallback: offset,
              cancellation: cancellation,
            );
            if (status.videoId case final String id) {
              onProgress?.call(totalBytes, totalBytes);
              return YoutubeUploadResult(videoId: id);
            }
            if (status.nextOffset > offset && status.nextOffset <= totalBytes) {
              offset = status.nextOffset;
            }
            onProgress?.call(offset, totalBytes);
            continue;
          }

          throw YoutubeUploadException.fromResponse(response);
        } on YoutubeUploadCancelled {
          rethrow;
        } on YoutubeUploadException {
          rethrow;
        } on Object catch (error) {
          cancellation?._check();
          if (retry >= maxRetries) {
            throw YoutubeUploadException('YouTubeへの動画送信に失敗しました', cause: error);
          }
          retry++;
          await _backoff(retry, null, cancellation);
          try {
            final status = await _queryStatus(
              sessionUri: sessionUri,
              accessToken: accessToken,
              totalBytes: totalBytes,
              fallback: offset,
              cancellation: cancellation,
            );
            if (status.videoId case final String id) {
              onProgress?.call(totalBytes, totalBytes);
              return YoutubeUploadResult(videoId: id);
            }
            if (status.nextOffset > offset && status.nextOffset <= totalBytes) {
              offset = status.nextOffset;
            }
            onProgress?.call(offset, totalBytes);
          } on YoutubeUploadCancelled {
            rethrow;
          } on Object {
            // 状態照会自体が一時的に失敗した場合は同じchunkを再送する。
          }
        }
      }
    } finally {
      await handle.close();
    }

    throw const YoutubeUploadException('YouTubeがアップロード完了レスポンスを返しませんでした');
  }

  Future<Uri> _startSession({
    required String accessToken,
    required int totalBytes,
    required String mimeType,
    required String title,
    required bool containsSyntheticMedia,
    required bool selfDeclaredMadeForKids,
    required String description,
    required List<String> tags,
    required String privacyStatus,
    required DateTime? scheduledPublishAt,
    required YoutubeUploadCancellation? cancellation,
  }) async {
    http.AbortableRequest build(Future<void> abortTrigger) =>
        http.AbortableRequest(
            'POST',
            _createVideoUri,
            abortTrigger: abortTrigger,
          )
          ..headers.addAll(<String, String>{
            'authorization': 'Bearer $accessToken',
            'content-type': 'application/json; charset=UTF-8',
            'x-upload-content-length': '$totalBytes',
            'x-upload-content-type': mimeType,
          })
          ..body = jsonEncode(<String, Object>{
            'snippet': <String, Object>{
              'title': title,
              if (description.isNotEmpty) 'description': description,
              if (tags.isNotEmpty) 'tags': tags,
            },
            'status': <String, Object>{
              'privacyStatus': privacyStatus,
              'containsSyntheticMedia': containsSyntheticMedia,
              'selfDeclaredMadeForKids': selfDeclaredMadeForKids,
              if (scheduledPublishAt != null)
                'publishAt': scheduledPublishAt.toUtc().toIso8601String(),
            },
          });

    final response = await _send(build, cancellation, sessionTimeout);
    if (!_isSuccess(response.statusCode)) {
      throw YoutubeUploadException.fromResponse(response);
    }
    final location = response.headers['location'];
    if (location == null || location.isEmpty) {
      throw const YoutubeUploadException(
        'YouTubeがresumable upload URLを返しませんでした',
      );
    }
    final uri = Uri.tryParse(location);
    if (uri == null || !isValidSessionUri(uri)) {
      throw const YoutubeUploadException('YouTubeが不正なupload URLを返しました');
    }
    return uri;
  }

  Future<http.Response> _putChunk({
    required Uri sessionUri,
    required String accessToken,
    required List<int> bytes,
    required int start,
    required int totalBytes,
    required String mimeType,
    required YoutubeUploadCancellation? cancellation,
  }) async {
    final end = start + bytes.length - 1;
    http.AbortableRequest build(Future<void> abortTrigger) =>
        http.AbortableRequest('PUT', sessionUri, abortTrigger: abortTrigger)
          ..headers.addAll(<String, String>{
            'authorization': 'Bearer $accessToken',
            'content-type': mimeType,
            'content-range': 'bytes $start-$end/$totalBytes',
          })
          ..bodyBytes = bytes;
    final scaled = Duration(
      milliseconds:
          chunkTimeout.inMilliseconds * bytes.length ~/ defaultChunkSize,
    );
    return _send(
      build,
      cancellation,
      scaled > chunkTimeout ? scaled : chunkTimeout,
    );
  }

  /// `Content-Range: bytes */total` で現在位置を照会する。
  /// 308なら次に送るbyte位置、既に完了済みなら2xxのvideo resourceから
  /// videoIdを返す。最終chunkのレスポンスだけ端末へ届かなかった場合でも、
  /// 同じ動画を二重アップロードせず完了扱いへ復旧できる。
  Future<_YoutubeUploadStatus> _queryStatus({
    required Uri sessionUri,
    required String accessToken,
    required int totalBytes,
    required int fallback,
    required YoutubeUploadCancellation? cancellation,
  }) async {
    http.AbortableRequest build(Future<void> abortTrigger) =>
        http.AbortableRequest('PUT', sessionUri, abortTrigger: abortTrigger)
          ..headers.addAll(<String, String>{
            'authorization': 'Bearer $accessToken',
            'content-length': '0',
            'content-range': 'bytes */$totalBytes',
          });
    final response = await _send(build, cancellation, sessionTimeout);
    if (response.statusCode == 308) {
      return _YoutubeUploadStatus(
        nextOffset: _nextOffset(response, fallback: fallback),
      );
    }
    if (_isSuccess(response.statusCode)) {
      return _YoutubeUploadStatus(
        nextOffset: totalBytes,
        videoId: _videoIdFrom(response),
      );
    }
    if (_isRetriable(response.statusCode)) {
      return _YoutubeUploadStatus(nextOffset: fallback);
    }
    throw YoutubeUploadException.fromResponse(response);
  }

  int _nextOffset(http.Response response, {required int fallback}) {
    final range = response.headers['range'];
    if (range == null || range.isEmpty) return fallback;
    final match = RegExp(r'(?:bytes=)?\d+-(\d+)').firstMatch(range);
    final lastByte = int.tryParse(match?.group(1) ?? '');
    return lastByte == null ? fallback : lastByte + 1;
  }

  String _videoIdFrom(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final id = decoded['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    } on Object {
      // 下の共通エラーへ落とす。
    }
    throw const YoutubeUploadException('YouTubeの完了レスポンスにvideoIdがありません');
  }

  /// Sends one request with a hard bound: when [timeout] passes, the
  /// request is aborted (not merely abandoned) and a [TimeoutException]
  /// is thrown, so the caller's retry/error path runs. The bound covers
  /// reading the response body too.
  Future<http.Response> _send(
    http.AbortableRequest Function(Future<void> abortTrigger) build,
    YoutubeUploadCancellation? cancellation,
    Duration timeout,
  ) async {
    cancellation?._check();
    final abort = Completer<void>();
    var timedOut = false;
    final timer = Timer(timeout, () {
      timedOut = true;
      if (!abort.isCompleted) abort.complete();
    });
    try {
      final request = build(
        Future.any([
          abort.future,
          if (cancellation != null) cancellation._trigger.future,
        ]),
      );
      // The abort stops the connection; the timeout is the backstop
      // that frees the caller even if a client ignores the abort.
      Future<http.Response> send() async =>
          http.Response.fromStream(await _http.send(request));
      return await send().timeout(timeout);
    } on http.RequestAbortedException {
      cancellation?._check();
      if (timedOut) {
        throw TimeoutException('YouTubeへの送信が時間内に終わりませんでした', timeout);
      }
      rethrow;
    } finally {
      timer.cancel();
    }
  }

  Future<void> _backoff(
    int retry,
    String? retryAfter,
    YoutubeUploadCancellation? cancellation,
  ) async {
    cancellation?._check();
    final serverSeconds = int.tryParse(retryAfter ?? '');
    final seconds = serverSeconds ?? math.min(1 << (retry - 1), 16);
    final elapsed = Completer<void>();
    final timer = Timer(Duration(seconds: seconds), elapsed.complete);
    try {
      await Future.any([
        elapsed.future,
        if (cancellation != null) cancellation._trigger.future,
      ]);
      cancellation?._check();
    } finally {
      timer.cancel();
    }
  }

  static bool _isSuccess(int status) => status >= 200 && status < 300;
  static bool _isRetriable(int status) =>
      status == 408 || status == 429 || (status >= 500 && status < 600);

  static const Set<String> _validPrivacyStatuses = <String>{
    'public',
    'unlisted',
    'private',
  };

  static String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.avi')) return 'video/x-msvideo';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    return 'application/octet-stream';
  }

  void close() => _http.close();
}

class _YoutubeUploadStatus {
  const _YoutubeUploadStatus({required this.nextOffset, this.videoId});

  final int nextOffset;
  final String? videoId;
}

class YoutubeUploadException implements Exception {
  const YoutubeUploadException(this.message, {this.statusCode, this.cause});

  factory YoutubeUploadException.fromResponse(http.Response response) {
    String? youtubeMessage;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          youtubeMessage = error['message'] as String?;
        }
      }
    } on Object {
      // JSONでなければstatusだけで返す。
    }
    return YoutubeUploadException(
      youtubeMessage ?? 'YouTube APIがエラーを返しました',
      statusCode: response.statusCode,
    );
  }

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => statusCode == null
      ? 'YoutubeUploadException: $message'
      : 'YoutubeUploadException($statusCode): $message';
}
