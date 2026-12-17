import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/archive_security.dart';
import 'package:niarim/engine/audio_waveform_service.dart';
import 'package:niarim/engine/making_video.dart';
import 'package:niarim/models/material_asset.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player_windows.dart';
import 'package:niarim/utils/app_error_reporter.dart';

/// Regressions from the 2026-12-17 injection audit of the app itself:
/// attack strings in a received work's materials manifest, in file
/// names reaching FFmpeg, in ZIP entry names, in a video id reaching
/// the WebView2 page, and in error text reaching the copied log.
void main() {
  group('material storage name', () {
    MaterialAsset asset(String id, String originalFileName) => MaterialAsset(
      id: id,
      originalFileName: originalFileName,
      type: MaterialType.audio,
      sizeBytes: 1,
      addedAt: DateTime(2026),
    );

    test('a name this app writes is unchanged', () {
      expect(asset('Material0001', 'song.mp3').storageName, 'Material0001.mp3');
    });

    test('a traversing id from a received manifest stays a plain name', () {
      final name = asset('../../settings', 'x.json').storageName;
      expect(name, isNot(contains('/')));
      expect(name, isNot(contains(r'\')));
      expect(name, isNot(contains('..')));
    });

    test('a traversing extension stays a plain name', () {
      final name = asset('Material0001', 'x./../../evil').storageName;
      expect(name, isNot(contains('/')));
      expect(name, isNot(contains('..')));
    });

    test('quotes and spaces cannot reach a command line', () {
      final name = asset('a" -y b', 'x.mp3" -i http://evil').storageName;
      expect(name, isNot(contains('"')));
      expect(name, isNot(contains(' ')));
    });
  });

  group('waveform FFmpeg arguments', () {
    test('an attacking file name stays inside its one argument', () {
      const attack = '/tmp/a" -i http://evil.example/x -y "/tmp/b.mp3';
      final args = AudioWaveformService.waveformArguments(
        attack,
        '/tmp/out.png',
        sourceStartSeconds: 1.5,
        durationSeconds: 2,
      );
      expect(args.where((a) => a == attack), hasLength(1));
      expect(args[args.indexOf('-i') + 1], attack);
      expect(args.last, '/tmp/out.png');
      expect(args, isNot(contains('http://evil.example/x')));
    });
  });

  group('ZIP entry names', () {
    Uint8List zipOf(String name) {
      final bytes = utf8.encode('hello');
      final archive = Archive()
        ..addFile(ArchiveFile(name, bytes.length, bytes));
      return Uint8List.fromList(ZipEncoder().encode(archive)!);
    }

    test('a traversing central name is refused', () {
      expect(
        () => ArchiveSecurity.decodeZip(zipOf('../../evil.txt')),
        throwsFormatException,
      );
      expect(
        () => ArchiveSecurity.decodeZip(zipOf(r'Materials\..\..\evil.txt')),
        throwsFormatException,
      );
    });

    test('a spoofed local name does not replace the checked name', () {
      // Same length, so only the local header's name bytes change: the
      // entry is checked and later read under the central name.
      final zip = zipOf('aaaaaaaaaaa');
      zip.setRange(30, 41, utf8.encode('../../evilx'));
      final archive = ArchiveSecurity.decodeZip(zip);
      expect(archive.files.single.name, 'aaaaaaaaaaa');
    });
  });

  group('WebView2 video id', () {
    test('an attacking id is refused and never interpolated raw', () {
      const attack = '");evil();//';
      expect(isValidWindowsYoutubeVideoId(attack), isFalse);
      final script = windowsYoutubeLoadScript(attack, autoplay: true);
      expect(script, 'window.niarimLoad(${jsonEncode(attack)}, true)');
      expect(script, isNot(contains('");evil')));
    });
  });

  group('concat list', () {
    test('a quote in a part path is escaped', () {
      final list = MakingVideo.concatList(["/tmp/a'b.mp4"], [24], 24);
      expect(list, contains(r"file '/tmp/a'\''b.mp4'"));
    });
  });

  group('error log', () {
    tearDown(AppErrorReporter.recentErrors.clear);

    test('newlines in an error cannot forge a log entry', () {
      AppErrorReporter.record(
        'boom\n[2026-01-01 00:00:00] forged entry\r\nmore',
        null,
      );
      final entry = AppErrorReporter.recentErrors.single;
      expect(entry.split('\n'), hasLength(1));
      expect(entry, contains('boom [2026-01-01 00:00:00] forged entry'));
    });
  });
}
