import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player_windows.dart';

void main() {
  group('parseWindowsYoutubeMessage', () {
    test('ready', () {
      final parsed = parseWindowsYoutubeMessage('{"type":"ready"}');
      expect(parsed?.type, 'ready');
      expect(parsed?.state, isNull);
    });

    test('state playing / paused / ended', () {
      expect(
        parseWindowsYoutubeMessage('{"type":"state","state":1}')?.state,
        1,
      );
      expect(
        parseWindowsYoutubeMessage('{"type":"state","state":2}')?.state,
        2,
      );
      expect(
        parseWindowsYoutubeMessage('{"type":"state","state":0}')?.state,
        0,
      );
    });

    test('error code', () {
      final parsed = parseWindowsYoutubeMessage('{"type":"error","code":153}');
      expect(parsed?.type, 'error');
      expect(parsed?.code, 153);
    });

    test('rejects non-JSON and non-string messages', () {
      expect(parseWindowsYoutubeMessage('not json'), isNull);
      expect(parseWindowsYoutubeMessage(42), isNull);
      expect(parseWindowsYoutubeMessage(null), isNull);
      expect(parseWindowsYoutubeMessage('{"state":1}'), isNull);
      expect(parseWindowsYoutubeMessage('{"type":"navigate"}'), isNull);
    });
  });

  group('isValidWindowsYoutubeVideoId', () {
    test('accepts a real 11-character video ID', () {
      expect(isValidWindowsYoutubeVideoId('dQw4w9WgXcQ'), isTrue);
      expect(isValidWindowsYoutubeVideoId('a-b_c123456'), isTrue);
    });

    test('rejects script-injection and malformed IDs', () {
      expect(isValidWindowsYoutubeVideoId('");evil();//'), isFalse);
      expect(isValidWindowsYoutubeVideoId('short'), isFalse);
      expect(isValidWindowsYoutubeVideoId('dQw4w9WgXcQQ'), isFalse);
      expect(isValidWindowsYoutubeVideoId(''), isFalse);
      expect(isValidWindowsYoutubeVideoId('dQw4w9WgXc/'), isFalse);
    });
  });

  group('windowsYoutubePlayerHtml', () {
    test('uses the official IFrame API on the privacy-enhanced host', () {
      expect(
        windowsYoutubePlayerHtml,
        contains('https://www.youtube.com/iframe_api'),
      );
      expect(
        windowsYoutubePlayerHtml,
        contains('https://www.youtube-nocookie.com'),
      );
    });

    test('keeps YouTube controls and reports state through the bridge', () {
      expect(windowsYoutubePlayerHtml, contains('controls: 1'));
      expect(windowsYoutubePlayerHtml, contains('onStateChange'));
      expect(windowsYoutubePlayerHtml, contains('chrome.webview.postMessage'));
    });
  });
}
