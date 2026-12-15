import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/youtube_upload_service.dart';

File _video(List<int> bytes) {
  final directory = Directory.systemTemp.createTempSync('upload_resume_');
  addTearDown(() => directory.deleteSync(recursive: true));
  return File('${directory.path}/test.mp4')..writeAsBytesSync(bytes);
}

void main() {
  test('the session is handed over before the first byte is sent', () async {
    final order = <String>[];
    final uploader = YoutubeUploadService(
      httpClient: MockClient((request) async {
        order.add(request.method);
        if (request.method == 'POST') {
          return http.Response(
            '',
            200,
            headers: {
              'location':
                  'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=1',
            },
          );
        }
        return http.Response('{"id":"v1"}', 200);
      }),
    );
    addTearDown(uploader.close);
    Uri? kept;
    final result = await uploader.uploadVideo(
      file: _video([0, 1, 2, 3]),
      accessToken: 'test-token',
      title: 'My film',
      containsSyntheticMedia: false,
      selfDeclaredMadeForKids: false,
      onSessionStarted: (sessionUri) async {
        order.add('kept');
        kept = sessionUri;
      },
    );
    expect(result.videoId, 'v1');
    expect(
      kept.toString(),
      'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=1',
    );
    expect(order, ['POST', 'kept', 'PUT']);
  });

  test(
    'a non-Google session Location is rejected before bytes are sent',
    () async {
      var puts = 0;
      final uploader = YoutubeUploadService(
        httpClient: MockClient((request) async {
          if (request.method == 'PUT') puts++;
          return http.Response(
            '',
            200,
            headers: {'location': 'https://example.invalid/session/foreign'},
          );
        }),
      );
      addTearDown(uploader.close);
      await expectLater(
        uploader.uploadVideo(
          file: _video([0, 1]),
          accessToken: 'test-token',
          title: 'My film',
          containsSyntheticMedia: false,
          selfDeclaredMadeForKids: false,
        ),
        throwsA(isA<YoutubeUploadException>()),
      );
      expect(puts, 0);
    },
  );

  test(
    'leaving mid-upload and resuming sends only the missing bytes',
    () async {
      final file = _video([0, 1, 2, 3]);
      Uri? kept;
      // First attempt: YouTube takes 2 of 4 bytes, then the app is left
      // (cancelled from outside, as dispose does) during the retry wait.
      final first = YoutubeUploadService(
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(
              '',
              200,
              headers: {
                'location':
                    'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=2',
              },
            );
          }
          return http.Response(
            '',
            308,
            headers: {'range': 'bytes=0-1', 'retry-after': '120'},
          );
        }),
      );
      addTearDown(first.close);
      final cancellation = YoutubeUploadCancellation();
      final attempt = expectLater(
        first.uploadVideo(
          file: file,
          accessToken: 'test-token',
          title: 'My film',
          containsSyntheticMedia: false,
          selfDeclaredMadeForKids: false,
          cancellation: cancellation,
          onSessionStarted: (sessionUri) async => kept = sessionUri,
        ),
        throwsA(isA<YoutubeUploadCancelled>()),
      );
      // Wait until the session exists and the first chunk was answered.
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (kept == null && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      if (kept == null) cancellation.cancel();
      await attempt.timeout(const Duration(seconds: 3));
      expect(kept, isNotNull, reason: 'the upload session was not persisted');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      cancellation.cancel();
      await attempt.timeout(const Duration(seconds: 3));

      // A new service (the app restarted) resumes the kept session: it
      // probes first, then sends bytes 2-3 only. No new session (POST),
      // so no second upload quota and no duplicate video.
      final requests = <String>[];
      final second = YoutubeUploadService(
        httpClient: MockClient((request) async {
          requests.add('${request.method} ${request.headers['content-range']}');
          if (request.headers['content-range'] == 'bytes */4') {
            return http.Response('', 308, headers: {'range': 'bytes=0-1'});
          }
          return http.Response('{"id":"resumed-video"}', 200);
        }),
      );
      addTearDown(second.close);
      final result = await second.resumeUpload(
        file: file,
        accessToken: 'test-token',
        sessionUri: kept!,
      );
      expect(result.videoId, 'resumed-video');
      expect(requests, ['PUT bytes */4', 'PUT bytes 2-3/4']);
    },
  );

  test('a video finished while away comes back with nothing re-sent', () async {
    var puts = 0;
    final uploader = YoutubeUploadService(
      httpClient: MockClient((request) async {
        puts++;
        return http.Response('{"id":"already-done"}', 200);
      }),
    );
    addTearDown(uploader.close);
    final result = await uploader.resumeUpload(
      file: _video([0, 1]),
      accessToken: 'test-token',
      sessionUri: Uri.parse(
        'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=3',
      ),
    );
    expect(result.videoId, 'already-done');
    expect(puts, 1); // the probe only
  });

  test(
    'an expired session answers 404 so the caller can start afresh',
    () async {
      final uploader = YoutubeUploadService(
        httpClient: MockClient(
          (request) async => http.Response('{"error":{"message":"gone"}}', 404),
        ),
      );
      addTearDown(uploader.close);
      await expectLater(
        uploader.resumeUpload(
          file: _video([0, 1]),
          accessToken: 'test-token',
          sessionUri: Uri.parse(
            'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=old',
          ),
        ),
        throwsA(
          isA<YoutubeUploadException>().having(
            (error) => error.statusCode,
            'statusCode',
            404,
          ),
        ),
      );
    },
  );

  test(
    'a session on another HTTPS host is refused before any request',
    () async {
      var calls = 0;
      final uploader = YoutubeUploadService(
        httpClient: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );
      addTearDown(uploader.close);
      await expectLater(
        uploader.resumeUpload(
          file: _video([0, 1]),
          accessToken: 'test-token',
          sessionUri: Uri.parse('https://example.invalid/session/foreign'),
        ),
        throwsArgumentError,
      );
      expect(calls, 0);
    },
  );

  test('a Google session URI on a non-standard port is refused', () async {
    var calls = 0;
    final uploader = YoutubeUploadService(
      httpClient: MockClient((request) async {
        calls++;
        return http.Response('', 200);
      }),
    );
    addTearDown(uploader.close);
    await expectLater(
      uploader.resumeUpload(
        file: _video([0, 1]),
        accessToken: 'test-token',
        sessionUri: Uri.parse(
          'https://www.googleapis.com:8443/upload/youtube/v3/videos?upload_id=foreign',
        ),
      ),
      throwsArgumentError,
    );
    expect(calls, 0);
  });

  test(
    'a Google HTTPS URL outside the YouTube upload path is refused',
    () async {
      var calls = 0;
      final uploader = YoutubeUploadService(
        httpClient: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );
      addTearDown(uploader.close);
      for (final uri in [
        Uri.parse('https://www.googleapis.com/oauth2/v2/token'),
        Uri.parse('https://www.googleapis.com/upload/youtube/v3/videos'),
        Uri.parse(
          'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=',
        ),
      ]) {
        await expectLater(
          uploader.resumeUpload(
            file: _video([0, 1]),
            accessToken: 'test-token',
            sessionUri: uri,
          ),
          throwsArgumentError,
        );
      }
      expect(calls, 0);
    },
  );

  test('a non-https session is refused before any request', () async {
    var calls = 0;
    final uploader = YoutubeUploadService(
      httpClient: MockClient((request) async {
        calls++;
        return http.Response('', 200);
      }),
    );
    addTearDown(uploader.close);
    await expectLater(
      uploader.resumeUpload(
        file: _video([0, 1]),
        accessToken: 'test-token',
        sessionUri: Uri.parse('http://example.invalid/session/4'),
      ),
      throwsArgumentError,
    );
    expect(calls, 0);
  });
}
