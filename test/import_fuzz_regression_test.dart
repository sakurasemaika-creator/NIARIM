import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/archive_security.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/niatra_serializer.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/stamp.dart';
import 'package:niarim/models/tone.dart';

/// Regressions from the 2026-12-17 parser fuzzing run (boundary values
/// plus tens of thousands of seeded mutations against ArchiveSecurity,
/// the manifest/transfer JSON readers and the brush/tone/stamp models).
Uint8List _zip(Map<String, Object?> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    final bytes = entry.value is String
        ? utf8.encode(entry.value as String)
        : utf8.encode(jsonEncode(entry.value));
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

Map<String, dynamic> _manifest([Map<String, Object?> changes = const {}]) => {
  'id': 'work1',
  'name': 'work',
  'fps': 24,
  'durationSeconds': 10,
  'backgroundColor': 0xFFFFFFFF,
  'exportWidth': 1920,
  'exportHeight': 1080,
  'drawingAreaScale': 2.0,
  'createdAt': '2026-12-17T00:00:00.000',
  'updatedAt': '2026-12-17T00:00:00.000',
  ...changes,
};

void main() {
  group('archive local/central header agreement', () {
    Uint8List base() => _zip({'data.json': '{"a":1}'});

    int centralOf(Uint8List zip) {
      for (var i = 0; i + 4 <= zip.length; i++) {
        if (zip[i] == 0x50 &&
            zip[i + 1] == 0x4b &&
            zip[i + 2] == 0x01 &&
            zip[i + 3] == 0x02) {
          return i;
        }
      }
      fail('no central directory');
    }

    test('a local compression method that differs is refused', () {
      // Validated as deflate from the central directory, the entry used
      // to be read as stored through its local header, so its content
      // had a different length than declared.
      final zip = base();
      ByteData.sublistView(zip).setUint16(8, 0, Endian.little);
      expect(() => ArchiveSecurity.decodeZip(zip), throwsFormatException);
    });

    test('a local encryption flag the central directory hides is refused', () {
      // Reading the content used to run the decryption path and throw a
      // RangeError instead of a FormatException.
      final zip = base();
      ByteData.sublistView(zip).setUint16(6, 0x01, Endian.little);
      expect(() => ArchiveSecurity.decodeZip(zip), throwsFormatException);
    });

    test('a central method that differs from the local one is refused', () {
      final zip = base();
      ByteData.sublistView(
        zip,
      ).setUint16(centralOf(zip) + 10, 0, Endian.little);
      expect(() => ArchiveSecurity.decodeZip(zip), throwsFormatException);
    });

    test('an agreeing archive still reads, content as declared', () {
      final archive = ArchiveSecurity.decodeZip(base());
      final file = archive.findFile('data.json')!;
      expect((file.content as List<int>).length, file.size);
    });
  });

  group('manifest limits and type errors', () {
    Uint8List work(Map<String, Object?> changes) =>
        _zip({'manifest.json': _manifest(changes)});

    test('a normal manifest reads', () {
      expect(NiaproSerializer.loadFromBytes(work({})).project.id, 'work1');
    });

    test('durationSeconds past the kept maximum is refused', () {
      expect(
        () => NiaproSerializer.loadFromBytes(
          work({'durationSeconds': (1 << 30) + 1}),
        ),
        throwsFormatException,
      );
      expect(
        NiaproSerializer.loadFromBytes(
          work({'durationSeconds': 1 << 30}),
        ).project.durationSeconds,
        1 << 30,
      );
    });

    test('a drawing-area scale past the offered maximum is refused', () {
      expect(
        () => NiaproSerializer.loadFromBytes(work({'drawingAreaScale': 1e308})),
        throwsFormatException,
      );
    });

    test('wrong-typed values are FormatException, not TypeError', () {
      for (final changes in [
        {'fps': '24'},
        {'fps': 24.0},
        {'durationSeconds': null},
        {'id': 3},
        {'createdAt': 0},
        {
          'tags': [1, 2],
        },
        {'appVersion': 2},
      ]) {
        expect(
          () => NiaproSerializer.loadFromBytes(work(changes)),
          throwsFormatException,
          reason: '$changes',
        );
      }
    });

    test('a manifest that is not an object is refused', () {
      expect(
        () => NiaproSerializer.loadFromBytes(_zip({'manifest.json': '[1]'})),
        throwsFormatException,
      );
    });
  });

  group('transfer file type errors', () {
    test('data.json that is not an object is refused', () {
      expect(
        () => NiatraSerializer.loadFromBytes(_zip({'data.json': '[1]'})),
        throwsFormatException,
      );
    });

    test('wrong-typed metadata is FormatException, not TypeError', () {
      for (final data in [
        {'settings': 'x'},
        {
          'brushes': [1],
        },
        {
          'brushes': [
            {'id': 1},
          ],
        },
        {
          'stamps': [
            {'id': 's', 'name': 's', 'density': 'x'},
          ],
        },
        {
          'projectFiles': [1],
        },
      ]) {
        final loaded = NiatraSerializer.loadFromBytes(
          _zip({'data.json': data}),
        );
        expect(
          () {
            NiatraSerializer.validateMetadata(loaded);
            NiatraSerializer.validateProjects(loaded);
          },
          throwsFormatException,
          reason: '$data',
        );
      }
    });
  });

  group('brush/tone/stamp JSON', () {
    test('wrong-typed values are FormatException, not TypeError', () {
      expect(() => Brush.fromJson({'id': 1}), throwsFormatException);
      expect(() => Tone.fromJson({'id': 1}), throwsFormatException);
      expect(() => Stamp.fromJson({'id': 1}), throwsFormatException);
    });

    test('stamp density and opacity stay finite and in range', () {
      Map<String, dynamic> stamp(Object? density, Object? opacity) => {
        'id': 's',
        'name': 's',
        'density': density,
        'opacity': opacity,
      };
      expect(Stamp.fromJson(stamp(100, 100)).density, 10.0);
      expect(Stamp.fromJson(stamp(0, 0)).density, 0.1);
      expect(Stamp.fromJson(stamp(1, 0)).opacity, 1);
      // 1e999 in JSON text reads as infinity.
      expect(
        () => Stamp.fromJson(stamp(double.infinity, 100)),
        throwsFormatException,
      );
      expect(
        () => Stamp.fromJson(stamp(1, double.infinity)),
        throwsFormatException,
      );
      expect(() => Stamp.fromJson(stamp('x', 100)), throwsFormatException);
    });
  });
}
