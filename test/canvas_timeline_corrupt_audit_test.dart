// キャンバス・タイムライン・保存・取り込み・破損データ監査（順位4/9）。
//
// 手で書き換えた・壊れた保存の中の無限大（JSONの1e999）や範囲外の値が、
// 開いた後に保存できなくしたり、保存の一覧から保存を消したりしないこと。
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/camera_keyframe.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/layer_keyframe.dart';
import 'package:niarim/models/layer_mask.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/models/text_object.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _inf = '__INF__';

Project _project(String id) {
  final at = DateTime.utc(2026, 5, 1, 12);
  return Project(
    id: id,
    name: '作品',
    fps: 12,
    durationSeconds: 1,
    backgroundColor: 0xFFFFFFFF,
    createdAt: at,
    updatedAt: at,
    totalWorkSeconds: 0,
    exportWidth: 640,
    exportHeight: 360,
  );
}

Future<Uint8List> _saveWork(Directory dir) async {
  final tiles = TileManager(canvasWidth: 640, canvasHeight: 360);
  addTearDown(tiles.dispose);
  final layer = Layer(
    id: 'Layer0001',
    name: 'テキスト',
    type: LayerType.text,
    opacity: 80,
    videoVolume: 0.5,
    watermarkAngle: 10,
    watermarkScale: 0.25,
    keyframes: const [LayerKeyframe(frameIndex: 0, x: 5, scale: 2)],
    mask: const LayerMask(),
    textObject: const TextObject(
      id: 'Layer0001',
      text: 'あ',
      fontSize: 24,
      position: Offset(10, 20),
    ),
  );
  final scenes = [
    Scene(
      id: 'Scene0001',
      index: 0,
      frames: [
        Frame(index: 0, layers: [layer]),
      ],
      cameraKeyframes: const [CameraKeyframe(frameIndex: 0, zoom: 1.5)],
    ),
  ];
  final path = '${dir.path}/p1.niapro';
  await NiaproSerializer.saveToPath(
    filePath: path,
    project: _project('p1'),
    scenes: scenes,
    tileManager: tiles,
  );
  return File(path).readAsBytesSync();
}

/// frames.jsonの数値を[_inf]へ置き換えた保存（1e999＝無限大として読まれる）。
Uint8List _withInfFrames(
  Uint8List bytes,
  void Function(Map<String, dynamic> frames) edit,
) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final out = Archive();
  for (final f in archive.files) {
    if (!f.isFile) continue;
    if (f.name.endsWith('frames.json')) {
      final json =
          jsonDecode(utf8.decode(f.content as List<int>))
              as Map<String, dynamic>;
      edit(json);
      final text = utf8.encode(jsonEncode(json).replaceAll('"$_inf"', '1e999'));
      out.addFile(ArchiveFile(f.name, text.length, text));
    } else {
      out.addFile(ArchiveFile(f.name, f.size, f.content as List<int>));
    }
  }
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('niarim-audit4-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => dir.path);
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test(
    'infinite scene values are read finite and the work saves again',
    () async {
      final bytes = await _saveWork(dir);
      final damaged = _withInfFrames(bytes, (json) {
        final camera =
            (json['cameraKeyframes'] as List).single as Map<String, dynamic>;
        camera['x'] = _inf;
        camera['zoom'] = _inf;
        camera['rotation'] = _inf;
        final frame = (json['frames'] as List).single as Map<String, dynamic>;
        final layer = (frame['layers'] as List).single as Map<String, dynamic>;
        layer['opacity'] = 99999;
        layer['videoVolume'] = _inf;
        layer['watermarkAngle'] = _inf;
        layer['watermarkScale'] = _inf;
        final key = (layer['keyframes'] as List).single as Map<String, dynamic>;
        key['x'] = _inf;
        key['scale'] = _inf;
        key['rotation'] = _inf;
        final mask = layer['mask'] as Map<String, dynamic>;
        mask['width'] = _inf;
        mask['feather'] = _inf;
        final text = layer['textObject'] as Map<String, dynamic>;
        text['fontSize'] = _inf;
        text['lineHeight'] = _inf;
        text['positionX'] = _inf;
        text['scale'] = _inf;
        text['opacity'] = _inf;
      });
      final data = NiaproSerializer.loadFromBytes(damaged);
      final scene = data.scenes.single;
      final layer = scene.frames.single.layers.single;
      final values = <double>[
        scene.cameraKeyframes.single.x,
        scene.cameraKeyframes.single.zoom,
        scene.cameraKeyframes.single.rotation,
        layer.videoVolume,
        layer.watermarkAngle,
        layer.watermarkScale,
        layer.keyframes.single.x,
        layer.keyframes.single.scale,
        layer.keyframes.single.rotation,
        layer.mask!.width,
        layer.mask!.feather,
        layer.textObject!.fontSize,
        layer.textObject!.lineHeight,
        layer.textObject!.position.dx,
        layer.textObject!.scale,
        layer.textObject!.opacity,
      ];
      for (final value in values) {
        expect(value.isFinite, isTrue, reason: '$value');
      }
      expect(layer.opacity, inInclusiveRange(0, 100));
      expect(scene.cameraKeyframes.single.zoom, greaterThan(0));
      expect(layer.textObject!.fontSize, greaterThan(0));
      expect(layer.textObject!.opacity, inInclusiveRange(0, 1));

      // 開いた作品をそのまま保存し直せる（無限大が残るとJSONに書けない）。
      final tiles = TileManager(canvasWidth: 640, canvasHeight: 360);
      addTearDown(tiles.dispose);
      await NiaproSerializer.saveToPath(
        filePath: '${dir.path}/again.niapro',
        project: data.project,
        scenes: data.scenes,
        tileManager: tiles,
      );
    },
  );

  test('a save tree cycle does not hide the saves', () async {
    final ps = ProjectService();
    await ps.init();
    final p = await ps.createProject(
      name: 'cycle',
      fps: 2,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      exportWidth: 64,
      exportHeight: 36,
    );
    final saveDir = Directory('${dir.path}/niarim/projects/${p.id}/SaveTree')
      ..createSync(recursive: true);
    for (final id in ['save_1000_0', 'save_2000_0', 'save_3000_0']) {
      File('${saveDir.path}/$id.niapro').writeAsBytesSync([1]);
    }
    // Aの親はB、Bの親はA（循環）、Cの親はC自身。
    File('${saveDir.path}/index.json').writeAsStringSync(
      jsonEncode({
        'nodes': [
          {
            'id': 'save_1000_0',
            'savedAt': '2026-05-01T00:00:00.000',
            'parentId': 'save_2000_0',
            'slotIndex': -1,
          },
          {
            'id': 'save_2000_0',
            'savedAt': '2026-05-01T00:01:00.000',
            'parentId': 'save_1000_0',
            'slotIndex': -1,
          },
          {
            'id': 'save_3000_0',
            'savedAt': '2026-05-01T00:02:00.000',
            'parentId': 'save_3000_0',
            'slotIndex': -1,
          },
        ],
      }),
    );
    final service = SaveTreeService()..setTreeMode(true);
    await service.init();
    final nodes = service.getNodes(p.id);
    expect(nodes, hasLength(3));
    // 根からたどって全ての保存へ届く（画面のツリーに出る）。
    final reached = <String>{};
    final stack = service.getChildren(p.id, null);
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      if (!reached.add(node.id)) continue;
      stack.addAll(service.getChildren(p.id, node.id));
    }
    expect(reached, {'save_1000_0', 'save_2000_0', 'save_3000_0'});
  });

  test(
    'a save file with an overflowing timestamp id is still listed',
    () async {
      final ps = ProjectService();
      await ps.init();
      final p = await ps.createProject(
        name: 'orphan',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 36,
      );
      final saveDir = Directory('${dir.path}/niarim/projects/${p.id}/SaveTree')
        ..createSync(recursive: true);
      File(
        '${saveDir.path}/save_99999999999999999999999_0.niapro',
      ).writeAsBytesSync([1]);
      final service = SaveTreeService()..setTreeMode(true);
      await service.init();
      expect(service.getNodes(p.id), hasLength(1));
    },
  );

  test('an infinite brush size is read finite and saves again', () async {
    final service = BrushService();
    await service.init();
    addTearDown(service.dispose);
    final base = service.brushes.firstWhere((b) => b.id == 'Brush0002');
    final json = base.copyWith(id: 'custom_inf', name: 'inf').toJson();
    json['size'] = _inf;
    json['density'] = _inf;
    json['scatter'] = _inf;
    json['outlineWidth'] = _inf;
    final text = jsonEncode(json).replaceAll('"$_inf"', '1e999');
    final read = Brush.fromJson(jsonDecode(text) as Map<String, dynamic>);
    expect(read.size.isFinite, isTrue);
    expect(read.size, greaterThan(0));
    expect(read.density.isFinite, isTrue);
    expect(read.scatter.isFinite, isTrue);
    expect(read.outlineWidth.isFinite, isTrue);
    // 一覧へ保存し直せる。
    expect(() => jsonEncode(read.toJson()), returnsNormally);
  });
}
