import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/youtube_thumbnail_service.dart';
import 'package:niarim/services/youtube_upload_service.dart';
import 'package:niarim/services/youtube_video_edit_service.dart';

/// A client whose connection opens but never answers, honouring the
/// abort trigger the way the real IO client does.
class _HangingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final never = Completer<http.StreamedResponse>();
    if (request is http.AbortableRequest) {
      request.abortTrigger?.then(
        (_) => never.completeError(http.RequestAbortedException(request.url)),
      );
    }
    return never.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const short = Duration(milliseconds: 50);

  test('upload session creation gives up instead of waiting forever', () async {
    final directory = Directory.systemTemp.createTempSync('yt_timeout_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/test.mp4')
      ..writeAsBytesSync([0, 1, 2, 3]);
    final uploader = YoutubeUploadService(
      httpClient: _HangingClient(),
      sessionTimeout: short,
    );
    addTearDown(uploader.close);
    await expectLater(
      uploader.uploadVideo(
        file: file,
        accessToken: 'test-token',
        title: 'My film',
        containsSyntheticMedia: false,
        selfDeclaredMadeForKids: false,
      ),
      throwsA(isA<TimeoutException>()),
    );
  });

  test(
    'thumbnail processing poll gives up instead of waiting forever',
    () async {
      final service = YoutubeThumbnailService(
        client: MockClient((_) => Completer<http.Response>().future),
        pollTimeout: short,
      );
      addTearDown(service.close);
      await expectLater(
        service.waitUntilProcessed(
          videoId: 'abcdefghijk',
          accessToken: 'test-token',
          maxChecks: 1,
        ),
        throwsA(isA<TimeoutException>()),
      );
    },
  );

  test('video settings read gives up instead of waiting forever', () async {
    final service = YoutubeVideoEditService(
      client: MockClient((_) => Completer<http.Response>().future),
      requestTimeout: short,
    );
    await expectLater(
      service.read(videoId: 'abcdefghijk', accessToken: 'test-token'),
      throwsA(isA<TimeoutException>()),
    );
  });
}
