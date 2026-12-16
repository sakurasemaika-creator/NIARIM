import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player_windows.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  group('canRunWebView2Bootstrapper', () {
    test('only an existing, signature-verified bootstrapper may run', () {
      expect(
        canRunWebView2Bootstrapper(
          bootstrapperExists: true,
          signatureValid: true,
        ),
        isTrue,
      );
      expect(
        canRunWebView2Bootstrapper(
          bootstrapperExists: true,
          signatureValid: false,
        ),
        isFalse,
      );
      expect(
        canRunWebView2Bootstrapper(
          bootstrapperExists: false,
          signatureValid: true,
        ),
        isFalse,
      );
      expect(
        canRunWebView2Bootstrapper(
          bootstrapperExists: false,
          signatureValid: false,
        ),
        isFalse,
      );
    });
  });

  group('verifyWebView2BootstrapperSignature', () {
    const channel = MethodChannel('test/authenticode');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('passes the path and accepts only a true answer', () async {
      Object? seenArguments;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'verifyMicrosoftSignature');
            seenArguments = call.arguments;
            return true;
          });
      expect(
        await verifyWebView2BootstrapperSignature(
          r'C:\app\MicrosoftEdgeWebview2Setup.exe',
          channel: channel,
        ),
        isTrue,
      );
      expect(seenArguments, {'path': r'C:\app\MicrosoftEdgeWebview2Setup.exe'});
    });

    test('fails closed on false, null, and channel errors', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async => false);
      expect(
        await verifyWebView2BootstrapperSignature('x', channel: channel),
        isFalse,
      );
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(
        await verifyWebView2BootstrapperSignature('x', channel: channel),
        isFalse,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'verify_failed');
      });
      expect(
        await verifyWebView2BootstrapperSignature('x', channel: channel),
        isFalse,
      );
      // No handler at all (non-Windows / older runner): also false.
      messenger.setMockMethodCallHandler(channel, null);
      expect(
        await verifyWebView2BootstrapperSignature('x', channel: channel),
        isFalse,
      );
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
