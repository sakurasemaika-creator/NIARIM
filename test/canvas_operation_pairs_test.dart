// キャンバスの操作を2つ続けたときにだけ出る不具合を探す。
//
// 1つの画面・1つの操作ずつの確かめでは、「テキストツールで文字を動かして
// からペンで描くと、線が文字のレイヤーに入り、文字を直すと消えた」
// （d8cc9c7d）のような、前の操作が残した状態で次の操作が壊れる不具合は
// 見つからない。ここでは本物のキャンバスの画面を開き、利用者と同じように
// ツールバー・パネル・キャンバスを押して、操作A→操作B→確かめの線（ペン）の
// 順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない
//   - 確かめの線は、画面が今のレイヤーとして示すレイヤーにだけ入る
//     （ロック・文字のレイヤーなら描かずに知らせる）
//   - 画面に出ている絵がレイヤーの画素と同じ
//   - 1回の取り消しで確かめの線だけが消え、全部取り消すと最初の作品に、
//     全部やり直すと確かめの線の後に戻る
//   - 開いたままのダイアログ・シート・入力の止まったままのキャンバスが無い
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）
//
// 何も指定しないと、見張りの組（[_guardPairs]：見つかった不具合の組と、
// 代表の組）と、文字の重なり・PCの選択範囲の確かめだけを流す（数分）。
// 全部の組（操作の数の2乗、約1200組・1組5秒ほど）は環境変数で流す：
//   PAIRS_ALL=1          … 全部の組
//   PAIRS_A=pen,eraser   … 最初の操作を絞る（全部の組から）
//   PAIRS_B=undo         … 2つ目の操作を絞る（全部の組から）
//   PAIRS_ONLY=pen>undo,eraser>pen … その組だけ
//   PAIRS_PC=all         … PCの画面の組（選択範囲を残して文字を扱う）
//   PAIRS_WIDTH=320      … 画面の幅（既定390）
//   PAIRS_SCALE=2        … 文字の倍率（既定1）
//   PAIRS_EXTRA=1        … 文字が重なったときの確かめ
//   PAIRS_SEQ=20         … ランダムな操作の並び（既定6手、PAIRS_SEQ_LEN・
//                          PAIRS_SEEDで変える。落ちた並びはPAIRS_CHAIN=a,b,cで）
// 全部を流すときは、PAIRS_Aで分けて別々に流すとよい（1つ30分ほど）。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/layer_compositor.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/engine/text_render.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/widgets/layer_state_icons.dart' show FilterSparkleIcon;
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/brush_size_slider.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/mesh_transform_panel.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/screens/canvas/widgets/pen_sub_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/tall_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/widgets/onion_skin_icon.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/filter_focus_window.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/pick_filter_card.dart';
import 'helpers/fake_path_provider.dart';

const int _w = 320;
const int _h = 180;

// ─── Where each operation works on the 320×180 work ─────────────────────
// Each operation has its own place so that one does not undo another's work
// by drawing over it.
const _penLine = [Offset(10, 30), Offset(55, 30)];
const _barRect = Rect.fromLTRB(70, 22, 120, 38); // red bar (eraser, eyedropper)
const _eraserLine = [Offset(68, 30), Offset(122, 30)];
const _outlineRect = Rect.fromLTRB(140, 10, 180, 50); // bucket inside
const _bucketPoint = Offset(160, 30);
const _lassoFillLoop = [
  Offset(205, 15),
  Offset(245, 15),
  Offset(245, 45),
  Offset(205, 45),
  Offset(205, 17),
];
const _lassoFillPoint = Offset(225, 30);

// The bucket button shows the lasso-fill mark while lasso fill is the tool, so
// it is found by its name, not by its mark.
Finder _bucketButton(_Ctx c) => find.byTooltip(c.l10n.toolbarBucketTooltip);
const _shapeDrag = [Offset(262, 12), Offset(308, 50)];
const _blobRect = Rect.fromLTRB(10, 70, 40, 100); // green blob (move)
/// Whether the selection window's 選択範囲を反転 can be pressed (it is shown,
/// greyed out, while nothing is selected).
bool _invertEnabled({bool skipOffstage = true}) => find
    .descendant(
      of: find.byKey(selectionInvertKey, skipOffstage: skipOffstage),
      matching: find.byType(InkWell, skipOffstage: skipOffstage),
    )
    .evaluate()
    .any((e) => (e.widget as InkWell).onTap != null);

/// Whether the canvas shows a selection now.
bool _selectionShown(_Ctx c) {
  final dynamic painter = c.tester
      .widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(CanvasArea),
          matching: find.byType(CustomPaint),
        ),
      )
      .map((paint) => paint.painter)
      .firstWhere(
        (painter) => painter.runtimeType.toString() == '_CanvasPainter',
      );
  return painter.selectionClip != null;
}

const _selectDrag = [Offset(5, 65), Offset(45, 105)];
const _moveDrag = [Offset(25, 85), Offset(45, 85)];
const _lassoSelectLoop = [
  Offset(150, 70),
  Offset(190, 70),
  Offset(190, 120),
  Offset(150, 120),
  Offset(150, 72),
];
const _textPosition = Offset(70, 72);
const _textMoveDelta = Offset(20, 12);
const _textPlacePoint = Offset(232, 96);
const _probeLine = [Offset(110, 150), Offset(210, 150)];

const _red = 0xFFC81E1E;
const _green = 0xFF1EA03C;
const _picked = 0xFF2060FF;

// ─── Snapshots of the work ──────────────────────────────────────────────

class _Snap {
  _Snap(this.layers, this.tiles, this.frameCount);

  /// 'frame index' → layers from the top, as a description string each.
  final Map<int, List<String>> layers;

  /// Layer key → tile key → pixels (transparent tiles left out).
  final Map<String, Map<String, Uint8List>> tiles;
  final int frameCount;

  int alphaAt(String key, int x, int y) => _px(key, x, y)?[3] ?? 0;

  List<int>? _px(String key, int x, int y) {
    final tile = tiles[key]?['${x ~/ 256},${y ~/ 256}'];
    if (tile == null) return null;
    final i = ((y % 256) * 256 + (x % 256)) * 4;
    return [tile[i], tile[i + 1], tile[i + 2], tile[i + 3]];
  }

  /// Keys whose pixels differ from [other]'s.
  Set<String> changedKeys(_Snap other) {
    final out = <String>{};
    for (final key in {...tiles.keys, ...other.tiles.keys}) {
      final a = tiles[key] ?? const {};
      final b = other.tiles[key] ?? const {};
      if (a.length != b.length) {
        out.add(key);
        continue;
      }
      for (final t in a.keys) {
        final pa = a[t];
        final pb = b[t];
        if (pb == null || !listEquals(pa, pb)) {
          out.add(key);
          break;
        }
      }
    }
    return out;
  }

  /// A short account of what differs from [other] (empty when equal).
  List<String> differences(_Snap other) {
    final out = <String>[];
    if (frameCount != other.frameCount) {
      out.add('frames ${other.frameCount} → $frameCount');
    }
    for (final f in {...layers.keys, ...other.layers.keys}) {
      final a = layers[f] ?? const [];
      final b = other.layers[f] ?? const [];
      if (!listEquals(a, b)) out.add('layers of frame $f: $b → $a');
    }
    final keys = changedKeys(other);
    if (keys.isNotEmpty) out.add('pixels of $keys');
    return out;
  }
}

String _describeLayer(model.Layer l) =>
    '${l.id}|${l.type.name}|${l.name}|vis=${l.isVisible}|lock=${l.isLocked}'
    '|olock=${l.opacityLocked}|op=${l.opacity}|${l.blendMode.name}'
    '|clip=${l.hasClipping}|in=${l.parentFolderId}'
    '${l.textObject == null ? '' : '|text=${l.textObject!.text}@${l.textObject!.position}'}';

bool _transparent(Uint8List tile) {
  for (var i = 3; i < tile.length; i += 4) {
    if (tile[i] != 0) return false;
  }
  return true;
}

// ─── One run of a pair ──────────────────────────────────────────────────

class _Ctx {
  _Ctx(this.tester);

  final WidgetTester tester;
  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(CanvasScreen)))!;
  late ProjectService service;
  late app_undo.UndoManager undo;
  late BrushService brushes;
  late String id;
  late String sceneId;
  late String contentLayerId;
  late String lowerLayerId;
  late String textLayerId;
  final List<String> problems = [];
  final List<String> log = [];
  bool desktop = false;

  /// What an operation noted while it ran (the layer it drew on, …).
  final Map<String, Object?> notes = {};

  Project get project => service.projects.firstWhere((p) => p.id == id);

  CanvasArea get area => tester.widget<CanvasArea>(find.byType(CanvasArea));

  bool get onCanvas => find.byType(CanvasArea).evaluate().isNotEmpty;

  String keyOf(int frame, String layerId) =>
      service.tileKeyFor(id, sceneId, frame, layerId);

  String get currentKey => keyOf(area.currentFrame, area.currentLayerId!);

  model.Layer? layerOf(int frame, String layerId) => service
      .layersOf(id, sceneId, frame)
      .where((l) => l.id == layerId)
      .firstOrNull;

  model.Layer? get currentLayer =>
      layerOf(area.currentFrame, area.currentLayerId!);

  /// Whether drawing on the current layer is refused (and said so).
  bool get currentRefuses {
    final l = currentLayer;
    if (l == null) return true;
    return l.isLocked ||
        l.type == model.LayerType.text ||
        model.isTimelineMaterialLayerType(l.type) ||
        l.type == model.LayerType.folder;
  }

  _Snap snap() {
    final scenes = service.scenesOf(id);
    final scene = scenes.firstWhere((s) => s.id == sceneId);
    final layers = <int, List<String>>{
      for (var f = 0; f < scene.frames.length; f++)
        f: [for (final l in scene.frames[f].layers) _describeLayer(l)],
    };
    final all = service.tileManagerOf(id).exportAll();
    final tiles = <String, Map<String, Uint8List>>{};
    final inWork = {
      for (var f = 0; f < scene.frames.length; f++)
        for (final l in scene.frames[f].layers) keyOf(f, l.id),
    };
    for (final e in all.entries) {
      // A removed layer's tiles stay for its redo; they are not the work's.
      if (!inWork.contains(e.key)) continue;
      final kept = <String, Uint8List>{};
      for (final t in e.value.entries) {
        final bytes = Uint8List.fromList(t.value);
        if (!_transparent(bytes)) kept[t.key] = bytes;
      }
      if (kept.isNotEmpty) tiles[e.key] = kept;
    }
    return _Snap(layers, tiles, scene.frames.length);
  }

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }
}

typedef _Check = void Function(_Ctx c, _Snap before, _Snap after);

class _Op {
  const _Op(
    this.name,
    this.run, {
    this.check,
    this.lastingCheck,
    this.undoable = true,
    this.lostBy = const {},
  });

  final String name;
  final Future<void> Function(_Ctx c) run;

  /// The operation did what it is for ([before] → [after] around it).
  final _Check? check;

  /// What the operation did is still there after the next one
  /// ([before] is the state before this operation, [after] after the next).
  final _Check? lastingCheck;

  /// Whether what it does is one step of the work's history.
  final bool undoable;

  /// Operations after which what this one did may rightly be gone.
  final Set<String> lostBy;
}

/// The pairs run when nothing is chosen: those that found a bug (fixed on
/// 2026-12-01; they failed before) and a few that show the ordinary flow
/// still works. The whole matrix: PAIRS_ALL=1 (about 100 minutes).
const _guardPairs = {
  // The eyedropper takes a transparent colour from the white paper, so the
  // pen erases afterwards.
  'eraser>eyedropper',
  'hideLayer>eyedropper',
  'eyedropperPaper>pen',
  // After 投げ縄塗り the pen keeps the lasso fill's sub-tool: its size goes
  // to that sub-tool, not to the brush.
  'lassoFill>brushSize',
  // 自由変形 → 適用 keeps the selection and returns to the selection tool
  // (the owner's request, 2026-12-06); leaving the tool with its × ends
  // the selection, so the pen draws anywhere again.
  'selFreeTransform>pen',
  // A drawing held for more cells (保持セル数): the held cell shows it, the
  // strip chooses the drawing for it, a copy takes the hold with it, and the
  // canvas draws on the drawing.
  'holdFrame>switchFrame',
  'holdFrame>duplicateFrame',
  'holdFrame>pen',
  'holdFrame>undo',
  'duplicateFrame>holdFrame',
  'addFrame>holdFrame',
  // While 投げ縄塗り is the tool, the bucket button shows its mark; choosing
  // the bucket again must still work.
  'lassoFill>bucket',
  // After canvas → timeline → canvas, the chosen layer and the onion skin
  // were back to the start.
  'switchLayer>timeline',
  'onionToggle>timeline',
  // The ordinary flow.
  'textMove>pen',
  'textEdit>copyPaste',
  'pen>undo',
  'selectRectMove>filterApply',
  'copyPaste>undo',
  'duplicateFrame>textEdit',
  'pinchZoom>textMove',
  'switchFrame>pen',
  'lockLayer>eraser',
  'filterApply>twoFingerUndo',
  'addLayer>switchFrame',
  'timeline>pen',
  // The view flips (only how the canvas is shown) and the layer flips (the
  // layer's own pixels), 2026-12-04: drawing, selecting, moving text and
  // pinching in a flipped view land where the pointer is.
  'viewFlipH>pen',
  'viewFlipV>eraser',
  'viewFlipH>selectRectMove',
  'viewFlipV>textMove',
  'viewFlipH>pinchZoom',
  'pinchZoom>viewFlipV',
  'viewFlipH>viewFlipV',
  'viewFlipH>switchFrame',
  'pen>layerFlipH',
  'layerFlipV>undo',
  'lockLayer>layerFlipH',
  'textPlace>layerFlipV',
};

/// Operations whose lasting check looks for what they drew at its place on
/// the current layer: the layer flips (layerFlipH, layerFlipV) rightly move
/// it to the mirrored place.
const _movedByLayerFlip = {
  'pen',
  'eraser',
  'selectRectMove',
  'copyPaste',
  'bucket',
  'lassoFill',
  'shapeRect',
};

/// Variants of the screen (PAIRS_WIDTH, PAIRS_SCALE).
final double? _variantWidth = double.tryParse(
  Platform.environment['PAIRS_WIDTH'] ?? '',
);
final double? _variantTextScale = double.tryParse(
  Platform.environment['PAIRS_SCALE'] ?? '',
);
final double? _variantHeight = double.tryParse(
  Platform.environment['PAIRS_HEIGHT'] ?? '',
);
final String _variantLanguage = Platform.environment['PAIRS_LANG'] ?? 'ja';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_pairs_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    installFakePathProvider(() => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': _variantLanguage,
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  // ─── Driving the screen ───────────────────────────────────────────────

  Future<void> settle(_Ctx c, [int rounds = 4]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The current view transform of the canvas (zoom, rotation, pan).
  Matrix4 viewTransform(_Ctx c) {
    final boundary = find
        .descendant(
          of: find.byType(CanvasArea),
          matching: find.byType(RepaintBoundary),
        )
        .first;
    final transform = find
        .ancestor(of: boundary, matching: find.byType(Transform))
        .first;
    return c.tester.widget<Transform>(transform).transform;
  }

  /// The screen position of the work's pixel (x, y).
  Offset toScreen(_Ctx c, Offset p) {
    final areaRect = c.tester.getRect(find.byType(CanvasArea));
    final drawing = canvasDrawingRectFor(
      areaRect.size,
      c.project,
      lift: canvasPaperLift(c.tester),
    );
    final scale = drawing.width / _w;
    final local = drawing.topLeft + p * scale;
    return areaRect.topLeft +
        MatrixUtils.transformPoint(viewTransform(c), local);
  }

  /// Drags with the mouse through [points] (the work's pixels), as the
  /// reference tests do: the touch-only screen-edge strip is not in the way.
  Future<void> dragCanvas(
    _Ctx c,
    List<Offset> points, {
    int steps = 6,
    PointerDeviceKind kind = PointerDeviceKind.mouse,
  }) async {
    final screen = [for (final p in points) toScreen(c, p)];
    final gesture = await c.tester.startGesture(
      screen.first,
      kind: kind,
      buttons: kind == PointerDeviceKind.mouse
          ? kPrimaryMouseButton
          : kPrimaryButton,
    );
    await c.tester.pump();
    for (var s = 1; s < screen.length; s++) {
      for (var i = 1; i <= steps; i++) {
        await gesture.moveTo(Offset.lerp(screen[s - 1], screen[s], i / steps)!);
        await c.tester.pump(const Duration(milliseconds: 16));
      }
    }
    await gesture.up();
    await settle(c, 4);
  }

  Future<void> tapCanvas(_Ctx c, Offset p) async {
    final gesture = await c.tester.startGesture(
      toScreen(c, p),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await c.tester.pump(const Duration(milliseconds: 30));
    await gesture.up();
    await settle(c, 4);
  }

  /// Waits (as a user would) until nothing lies over [f], e.g. the
  /// description a long press shows along the bottom for a few seconds.
  Future<void> waitHittable(_Ctx c, Finder f) async {
    for (var i = 0; i < 30; i++) {
      if (f.hitTestable().evaluate().isNotEmpty) return;
      await c.tester.pump(const Duration(milliseconds: 250));
    }
    c.log.add('(still covered after 7.5s: $f)');
  }

  /// Whether a touch at [global] reaches the canvas (not a window over it).
  bool hitsCanvas(_Ctx c, Offset global) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, global, c.tester.view.viewId);
    final canvas = c.tester.renderObject(find.byType(CanvasArea));
    return result.path.any((e) => identical(e.target, canvas));
  }

  /// The top of the hit-test path at [global], for the log when a press
  /// does not land: whatever lies over the target names itself here
  /// (a toast, a panel barrier, a sheet), even when the target still
  /// counts as hit-testable further down the path.
  String hitPathAt(_Ctx c, Offset global) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, global, c.tester.view.viewId);
    return result.path
        .take(20)
        .map((e) => e.target.runtimeType.toString())
        .join('>');
  }

  Finder inToolbar(Finder f) =>
      find.descendant(of: find.byType(ToolbarWidget), matching: f);

  /// Undo and Redo live in the canvas top bar, not in the drawing-tool bar.
  /// Prefer the PC button's stable key; on compact layouts find the same icon
  /// without depending on the translated tooltip text.
  Finder canvasTopBarButton(IconData icon) {
    final key = icon == Icons.undo
        ? const ValueKey('pcCanvasUndo')
        : const ValueKey('pcCanvasRedo');
    final pcButton = find.byKey(key);
    return pcButton.evaluate().isNotEmpty ? pcButton : find.byIcon(icon).first;
  }

  /// 片側ドック（タブレット縦800×1024等）では、左右どちらかの列が
  /// 細い帯に畳まれ、その列の窓の中身は作られない。畳まれた窓は
  /// 帯の印（dockExpand-<panel>）を押して開くのが実ユーザーの
  /// 持ち替え方で、開いた列が最近使った側になり反対側が畳まれる。
  /// 選択の窓が畳まれたままだと自由変形・全解除のボタンが無く、
  /// 選択範囲だけが残って次の描画が切り取られる（exhaustive
  /// #348 の107-profile-tablet-800-ko）。帯があれば開いてtrue。
  Future<bool> expandDockPanel(_Ctx c, String panel) async {
    final expand = find.byKey(ValueKey('dockExpand-$panel'));
    if (expand.evaluate().isEmpty) return false;
    await c.tester.ensureVisible(expand.first);
    await c.tester.pump();
    await waitHittable(c, expand.first);
    if (expand.hitTestable().evaluate().isEmpty) {
      c.log.add('(the folded $panel dock strip is not hittable)');
      return false;
    }
    c.log.add('(expanded the folded $panel dock)');
    await c.tester.tap(expand.hitTestable().first);
    await settle(c, 4);
    return true;
  }

  /// 広い画面で残っている選択範囲を、実ユーザーの導線で解除する：
  /// 選択の窓の全解除、窓が畳まれていれば帯を開いてから全解除、
  /// フィルター等の配置で選択の窓自体が無いときはレイヤーパレット
  /// の選択範囲リセット。押下の取りこぼしに備え、選択が消えたか
  /// 確かめながら押し方を替えて押し直す。
  Future<void> clearDesktopSelection(_Ctx c) async {
    for (var attempt = 0; attempt < 5 && _selectionShown(c); attempt++) {
      // ドックのスクロールの下に隠れたボタンは offstage でも
      // ensureVisible で送って押せるので、そちらも探す。
      final deselect = find.descendant(
        of: find.byKey(
          const ValueKey('selection-tool-action-bar'),
          skipOffstage: false,
        ),
        matching: find.text(
          c.l10n.canvasDeselectAllButton,
          skipOffstage: false,
        ),
      );
      final reset = find.byKey(
        const ValueKey('selectionLayerReset'),
        skipOffstage: false,
      );
      final target = deselect.evaluate().isNotEmpty
          ? deselect
          : reset.evaluate().isNotEmpty
          ? reset
          : null;
      if (target == null) {
        if (await expandDockPanel(c, 'selection')) continue;
        if (await expandDockPanel(c, 'layer')) continue;
        c.log.add('(selection shown on desktop but no way to clear it)');
        return;
      }
      await c.tester.ensureVisible(target.first);
      await c.tester.pump();
      await waitHittable(c, target.first);
      if (target.hitTestable().evaluate().isEmpty) {
        c.log.add('(the selection-clearing button is not hittable)');
        if (await expandDockPanel(c, 'selection')) continue;
        if (await expandDockPanel(c, 'layer')) continue;
        return;
      }
      c.log.add(
        '(clearing the selection with '
        '${identical(target, deselect) ? 'the dock 全解除' : 'the layer reset'})',
      );
      if (attempt.isEven) {
        await c.tester.tap(target.hitTestable().first);
      } else {
        final gesture = await c.tester.startGesture(
          c.tester.getCenter(target.hitTestable().first),
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryMouseButton,
        );
        await c.tester.pump(const Duration(milliseconds: 30));
        await gesture.up();
      }
      await settle(c, 4);
    }
    if (_selectionShown(c)) {
      c.log.add('(selection still shown after clearing presses)');
    }
  }

  /// Leaves a focus window (its ×) before picking another tool, as a
  /// user must on a phone where it hides the tool bar; leaving by the
  /// × clears the selection there. On a wide screen there is no such
  /// window over the canvas and the rail stays visible beside the
  /// selection dock, but leaving by the rail alone keeps the
  /// selection mask, so the next tool's paint is clipped to the old
  /// selection and the probe line outside it draws nothing: clear a
  /// selection that is still shown with the dock's 全解除 first.
  /// The PC check that keeps its selection on purpose notes
  /// selectionKept, and is left alone.
  Future<void> reachToolbar(_Ctx c) async {
    for (final key in const [
      'selection-focus-menu',
      'filter-focus-menu',
      'color-adjust-focus-menu',
      'image-placement-focus-menu',
    ]) {
      final menu = find.byKey(ValueKey(key));
      if (menu.evaluate().isEmpty) continue;
      final close = find.descendant(
        of: menu,
        matching: find.byKey(const ValueKey('focus-mode-menu-close')),
      );
      if (close.evaluate().isEmpty) continue;
      c.log.add('(left the $key window with its ×)');
      await c.tester.tap(close.first);
      await settle(c, 4);
      break;
    }
    if (!c.desktop || c.notes['selectionKept'] == true || !c.onCanvas) {
      return;
    }
    if (!_selectionShown(c)) return;
    await clearDesktopSelection(c);
  }

  /// 新しい選択範囲を作る操作の前に、前の操作が残した選択範囲を
  /// 解除する。選択範囲の中・ハンドルからのドラッグは製品仕様で
  /// 新規選択ではなく既存選択の移動・拡大縮小になる
  /// （canvas_area.dart の _beginSelectionTransformIfHit）ので、
  /// 残したまま矩形／投げ縄を引くと中身が動いてしまう。以前は
  /// tapToolbar が毎回選択の窓を×で閉じて解除していたが、
  /// chooseSelectTool が「既にその種類なら何もしない／窓の手法行
  /// で切り替える」ようになって残るようになった（75ef821。
  /// selFreeTransform>selectRectMove、selectAll>lassoSelect が
  /// exhaustive #348 で落ちた形）。スマホは窓の×（フィルター等の
  /// 窓に隠れていれば先にそちらを閉じてから）、広い画面は
  /// [clearDesktopSelection] で、消えたか確かめながら解除する。
  Future<void> clearExistingSelection(_Ctx c) async {
    if (!c.onCanvas || c.notes['selectionKept'] == true) return;
    for (var attempt = 0; attempt < 5 && _selectionShown(c); attempt++) {
      await reachToolbar(c);
    }
    if (_selectionShown(c)) {
      c.log.add('(selection still shown before a new selection)');
    }
  }

  /// Scrolls the frame strip until [cell] can be pressed, as a user
  /// would: with several frames the strip keeps the current cell in the
  /// middle and the add cell (or frame 1) can sit past the edge, not
  /// built at all.
  Future<void> revealFrameCell(_Ctx c, Finder cell, {bool toEnd = true}) async {
    await reachToolbar(c);
    for (var i = 0; i < 40; i++) {
      if (cell.hitTestable().evaluate().isNotEmpty) return;
      // A notice along the bottom (the selection change, a layer flip)
      // lies over the frame strip for a few seconds; a user waits for
      // it to fade instead of pressing through it.
      if (find.byType(SnackBar).evaluate().isNotEmpty) {
        await c.tester.pump(const Duration(milliseconds: 500));
        continue;
      }
      if (cell.evaluate().isNotEmpty) {
        await c.tester.ensureVisible(cell.first);
        await c.tester.pump();
        if (cell.hitTestable().evaluate().isNotEmpty) return;
      }
      final strip = find.byType(FrameStripWidget);
      if (strip.evaluate().isEmpty) return;
      await c.tester.drag(strip.first, Offset(toEnd ? -160 : 160, 0));
      await settle(c, 2);
    }
  }

  /// コマのメニューを開く。セルは長押しと右クリック（副ボタン）の
  /// どちらでも同じメニューを開く（frame_strip_widget.dart）。
  /// 実エンジン（Linux e2e #343）では、1回目のメニューは長押しで
  /// 開いたのに、複製・保持の後の2回目は3秒保持×4回でも開かず、
  /// リセットのタップでもコマが移らなかった（cellはhittable、
  /// 通知なし）。長押しは横スクロールのドラッグ認識・帯の吸着と
  /// アリーナで競合するので、競合しない右クリックを優先し、
  /// 長押しは交互の予備に回す。長押しのときは決まった長さで
  /// 離さず、項目が出るまで（最大3秒）押し続ける。
  /// 2回目からは、まずセルをタップして半端に開いた状態・帯の位置を
  /// リセットしてから押し直す。
  Future<bool> openFrameMenu(_Ctx c, Finder cell, Key menuKey) async {
    if (find.byKey(menuKey).evaluate().isNotEmpty) return true;
    for (var attempt = 0; attempt < 4; attempt++) {
      await revealFrameCell(c, cell, toEnd: false);
      await settle(c, 3);
      if (cell.evaluate().isEmpty) {
        c.log.add('openFrameMenu $menuKey attempt ${attempt + 1}: no cell');
        continue;
      }
      await waitHittable(c, cell.first);
      if (attempt > 0 && cell.hitTestable().evaluate().isNotEmpty) {
        c.log.add(
          'openFrameMenu $menuKey attempt ${attempt + 1}: '
          'tapping the cell to reset first',
        );
        await c.tester.tap(cell.hitTestable().first);
        await settle(c, 3);
        await revealFrameCell(c, cell, toEnd: false);
        await settle(c, 3);
        if (cell.evaluate().isEmpty) {
          c.log.add(
            'openFrameMenu $menuKey attempt ${attempt + 1}: '
            'no cell after the reset tap',
          );
          continue;
        }
        await waitHittable(c, cell.first);
      }
      final rect = c.tester.getRect(cell.first);
      final hittable = cell.hitTestable().evaluate().length;
      final hitPath = hitPathAt(c, rect.center);
      // 右クリック（副ボタン）優先、長押しは交互の予備。
      final secondary = attempt.isEven;
      var waited = Duration.zero;
      if (secondary) {
        // onSecondaryTapUpは離したときに発火する。副ボタンは
        // タップ・長押し・横ドラッグの認識と競合しない。
        final gesture = await c.tester.startGesture(
          rect.center,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await c.tester.pump(const Duration(milliseconds: 50));
        await gesture.up();
        while (waited < const Duration(seconds: 1) &&
            find.byKey(menuKey).evaluate().isEmpty) {
          await c.tester.pump(const Duration(milliseconds: 100));
          waited += const Duration(milliseconds: 100);
        }
      } else {
        final gesture = await c.tester.startGesture(rect.center);
        while (waited < const Duration(seconds: 3) &&
            find.byKey(menuKey).evaluate().isEmpty) {
          await c.tester.pump(const Duration(milliseconds: 100));
          waited += const Duration(milliseconds: 100);
        }
        await gesture.up();
      }
      await settle(c, 3);
      final opened = find.byKey(menuKey).evaluate().isNotEmpty;
      c.log.add(
        'openFrameMenu $menuKey attempt ${attempt + 1}: '
        '${secondary ? 'secondary click' : 'long press'}, cell $rect '
        'hittable $hittable, held ${waited.inMilliseconds}ms, '
        'menu ${opened ? 'open' : 'not open'}, '
        'frame ${c.area.currentFrame}, '
        'snackbars ${find.byType(SnackBar).evaluate().length}, '
        'hit $hitPath',
      );
      if (opened) return true;
    }
    c.problem('frame menu $menuKey did not open');
    return false;
  }

  Future<void> tapToolbar(_Ctx c, Finder f, {bool long = false}) async {
    await reachToolbar(c);
    final target = inToolbar(f).first;
    await c.tester.ensureVisible(target);
    await c.tester.pump();
    await waitHittable(c, target);
    if (long) {
      await c.tester.longPress(target);
    } else {
      await c.tester.tap(target);
    }
    await settle(c, 4);
  }

  Future<void> choosePen(_Ctx c) => tapToolbar(c, find.byIcon(Icons.brush));

  /// 押下そのものがジェスチャーアリーナで取りこぼされることがある
  /// （バケツで実証済み。#343/#350）ので、同じ所を押し直すときは
  /// タッチのタップとマウスの主ボタンを交互に使う。
  Future<void> pressFinder(_Ctx c, Finder f, int tries) async {
    if (tries.isEven) {
      await c.tester.tap(f);
    } else {
      final gesture = await c.tester.startGesture(
        c.tester.getCenter(f),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await c.tester.pump(const Duration(milliseconds: 30));
      await gesture.up();
    }
  }

  /// 選択の種類（矩形／投げ縄／自動選択）へ持ち替える。
  ///
  /// Linux e2e #355 の
  /// duplicateFrame>brushSwitch>selFreeTransform>layerFlipV>eraser>
  /// brushSwitch>pinchZoom>bucket>lassoSelect>redo では、選択ボタンの
  /// 長押しの後に種別の行が無く、find.text(...).last で例外になった。
  /// 同じ実行で selectRectMove／selFreeTransform の長押しは3回とも
  /// 通っているので、常に出ないのではなく長押しが取りこぼされた形
  /// （バケツのタップと同じく、縦レールのスクロール認識・二回タップ
  /// 説明とアリーナで競合する）。実ユーザーの持ち替え方を、状態を
  /// 確かめながら順に使う：種別の行が既に出ていればその行（メニュー・
  /// シート・選択の窓の手法行）、無ければ長押し→右クリックの種別
  /// メニュー（副ボタンは Listener が直接拾いアリーナを通らない）→
  /// 普通のタップ（最後に使った種類ならそのまま持ち替わる）→
  /// マウスで押し続ける、の順に開き直す。どの状態で何をしたか残す。
  Future<void> chooseSelectTool(
    _Ctx c,
    DrawingTool kind,
    String kindLabel,
  ) async {
    String state() =>
        'tool ${c.area.currentTool}, '
        'kindRows ${find.text(kindLabel).evaluate().length}, '
        'sheets ${find.byType(BottomSheet).evaluate().length}, '
        'menus ${find.byType(PopupMenuItem<DrawingTool>).evaluate().length}, '
        'snackbars ${find.byType(SnackBar).evaluate().length}';
    var route = 0;
    var rowTries = 0;
    for (
      var attempt = 0;
      attempt < 8 && c.area.currentTool != kind;
      attempt++
    ) {
      c.log.add(
        'chooseSelectTool $kindLabel: attempt ${attempt + 1}, ${state()}',
      );
      // 種別の行が既に出ていれば、そこから選ぶ（開く途中のシートは
      // 押せないので待つ）。窓の手法行なら見える所まで送ってから。
      final row = find.text(kindLabel);
      if (row.evaluate().isNotEmpty) {
        final menuOpen =
            find.byType(BottomSheet).evaluate().isNotEmpty ||
            find.byType(PopupMenuItem<DrawingTool>).evaluate().isNotEmpty;
        if (menuOpen) {
          await waitHittable(c, row.last);
        } else if (row.hitTestable().evaluate().isEmpty) {
          await c.tester.ensureVisible(row.last);
          await c.tester.pump();
          await waitHittable(c, row.last);
        }
        if (row.hitTestable().evaluate().isNotEmpty) {
          await pressFinder(c, row.hitTestable().last, rowTries++);
          await settle(c, 3);
          continue;
        }
        c.log.add('chooseSelectTool $kindLabel: the kind row is not hittable');
        if (menuOpen) {
          // 押せないメニュー／シートが残っているとツールバーへ
          // 届かないので、Escで閉じてから開き直す。
          await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(c, 3);
          continue;
        }
      }
      // 種別メニューを開く（普通のタップだけは、最後に使った種類と
      // 同じならメニューなしで持ち替わる）。
      await reachToolbar(c);
      final target = inToolbar(
        find.byTooltip(c.l10n.toolbarSelectTooltip),
      ).first;
      await c.tester.ensureVisible(target);
      await c.tester.pump();
      await waitHittable(c, target);
      final rect = c.tester.getRect(target);
      final how = switch (route % 4) {
        0 => 'long press',
        1 => 'right click',
        2 => 'tap',
        _ => 'mouse hold',
      };
      c.log.add(
        'chooseSelectTool $kindLabel: $how on the select button $rect '
        'hittable ${target.hitTestable().evaluate().length}, '
        'hit ${hitPathAt(c, rect.center)}',
      );
      switch (route++ % 4) {
        case 0:
          await c.tester.longPress(target);
        case 1:
          final gesture = await c.tester.startGesture(
            rect.center,
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await c.tester.pump(const Duration(milliseconds: 50));
          await gesture.up();
        case 2:
          await c.tester.tap(target);
        default:
          final gesture = await c.tester.startGesture(
            rect.center,
            kind: PointerDeviceKind.mouse,
            buttons: kPrimaryMouseButton,
          );
          await c.tester.pump(const Duration(milliseconds: 700));
          await gesture.up();
      }
      await settle(c, 3);
    }
    if (c.area.currentTool != kind) {
      c.problem('the $kindLabel tool did not switch (${state()})');
    }
  }

  Future<void> closePanel(_Ctx c, Type panel) async {
    // In the dock layout the panels are windows that stay open; closing
    // one is not part of the operation (and its × is the window's, not
    // the panel's).
    if (c.desktop) return;
    final close = find.descendant(
      of: find.byType(panel),
      matching: find.byIcon(Icons.close),
    );
    if (close.evaluate().isEmpty) {
      c.problem('no close button on $panel');
      return;
    }
    await c.tester.tap(close.first);
    await settle(c, 3);
  }

  Future<void> openLayerPanel(_Ctx c) async {
    // Already open (the dock layout starts with it open): the toolbar
    // button would close it instead.
    for (
      var attempt = 0;
      attempt < 4 && find.byType(LayerPanel).evaluate().isEmpty;
      attempt++
    ) {
      // 片側ドックでレイヤーの列が畳まれているときは、帯の印で開く
      // （ツールバーのボタンは表示中の窓を閉じてしまう）。
      if (c.desktop && await expandDockPanel(c, 'layer')) continue;
      await tapToolbar(c, find.byIcon(Icons.layers));
    }
    if (find.byType(LayerPanel).evaluate().isEmpty) {
      c.problem('the layer panel did not open');
    }
  }

  Future<void> openEditMenuItem(_Ctx c, String item) async {
    if (c.desktop) {
      // The dock layout puts filter on the left toolbar and onion on the header;
      // they toggle their dock window, so only press when it is shut.
      final (key, panel) = switch (item) {
        'filter' => ('pcToolbarFilter', FilterPanel),
        'onion' => ('pcCanvasEditOnion', OnionSkinPanel),
        _ => (null, null),
      };
      if (key != null && panel != null) {
        // トグルなので、開いていないことを確かめてから押す。押下が
        // 取りこぼされると開かないまま次へ進んでしまう（バケツと
        // 同じ形）ので、開くまで押し方を替えて押し直す。
        for (
          var attempt = 0;
          attempt < 4 && find.byType(panel).evaluate().isEmpty;
          attempt++
        ) {
          final button = find.byKey(ValueKey(key));
          if (button.evaluate().isEmpty) break;
          await c.tester.ensureVisible(button.first);
          await c.tester.pump();
          await waitHittable(c, button.first);
          final rect = c.tester.getRect(button.first);
          c.log.add(
            'openEditMenuItem $item: attempt ${attempt + 1}, '
            'button $rect hittable '
            '${button.hitTestable().evaluate().length}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}',
          );
          await pressFinder(c, button.first, attempt);
          await settle(c, 4);
        }
        return;
      }
    }
    await c.tester.tap(find.byIcon(Icons.settings).first);
    await settle(c, 3);
    // オニオンスキンとフィルターの印は描いたアイコン
    // （OnionSkinIcon / FilterSparkleIcon）。
    final entry = find.descendant(
      of: find.byType(BottomSheet),
      matching: item == 'onion'
          ? find.byType(OnionSkinIcon)
          : find.byType(FilterSparkleIcon),
    );
    if (entry.evaluate().isEmpty) {
      // The sheet's list is lazy at large text sizes: scroll it until
      // the entry is built, as a user would.
      final sheet = find.byType(BottomSheet);
      final scrollable = find.descendant(
        of: sheet,
        matching: find.byType(Scrollable),
      );
      if (scrollable.evaluate().isNotEmpty) {
        await c.tester.scrollUntilVisible(
          entry,
          120,
          scrollable: scrollable.first,
        );
      }
    }
    await c.tester.ensureVisible(entry.first);
    await c.tester.pump();
    await c.tester.tap(entry.first);
    await settle(c, 4);
  }

  /// Closes the filter panel in either layout (the dock window's toggle
  /// on wide screens, the focus window's × on phones).
  Future<void> closeFilter(_Ctx c) async {
    if (c.desktop) {
      // トグルなので、開いていることを確かめてから押す。1回の押下が
      // 取りこぼされるとフィルターの窓が残り、左ドックがフィルター
      // 用の配置のままになる（色の窓が出ない。Linux e2e #355 の
      // textPlace>eyedropper>filterCancel>colour の候補）ので、
      // 閉じるまで押し方を替えて押し直す。
      for (
        var attempt = 0;
        attempt < 4 && find.byType(FilterPanel).evaluate().isNotEmpty;
        attempt++
      ) {
        final button = find.byKey(const ValueKey('pcToolbarFilter'));
        if (button.evaluate().isEmpty) break;
        await c.tester.ensureVisible(button.first);
        await c.tester.pump();
        await waitHittable(c, button.first);
        final rect = c.tester.getRect(button.first);
        c.log.add(
          'closeFilter: attempt ${attempt + 1}, button $rect hittable '
          '${button.hitTestable().evaluate().length}, '
          'snackbars ${find.byType(SnackBar).evaluate().length}, '
          'hit ${hitPathAt(c, rect.center)}',
        );
        await pressFinder(c, button.first, attempt);
        await settle(c, 4);
      }
      if (find.byType(FilterPanel).evaluate().isNotEmpty) {
        c.log.add('(the filter panel is still open after closing presses)');
      }
      return;
    }
    await closeFilterPanel(c.tester);
    await settle(c, 4);
  }

  Future<void> sendShortcut(_Ctx c, LogicalKeyboardKey key) async {
    await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await c.tester.sendKeyEvent(key);
    await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(c, 4);
  }

  /// The fixture's text on the current frame: its own layer on frame 1, or
  /// the copy a duplicated frame holds (another id).
  String? fixtureText(_Ctx c) {
    final layers = c.service.layersOf(c.id, c.sceneId, c.area.currentFrame);
    if (layers.any((l) => l.id == c.textLayerId)) return c.textLayerId;
    return layers
        .where((l) => l.textObject != null && l.textObject!.text != 'AB')
        .firstOrNull
        ?.id;
  }

  /// The text layer's drawn bounds on the current frame (null: not here).
  Rect? textBounds(_Ctx c, String layerId) {
    if (c.layerOf(c.area.currentFrame, layerId) == null) return null;
    return c.service
        .tileManagerOf(c.id)
        .contentBounds(c.keyOf(c.area.currentFrame, layerId));
  }

  Future<void> submitTextDialog(_Ctx c, String text, String title) async {
    final dialog = find.byType(AlertDialog);
    if (dialog.evaluate().isEmpty || find.text(title).evaluate().isEmpty) {
      c.problem('the "$title" dialog did not open');
      return;
    }
    await c.tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)).first,
      text,
    );
    await c.tester.pump();
    await c.tester.tap(
      find.descendant(
        of: dialog,
        matching: find.widgetWithText(FilledButton, c.l10n.commonOk),
      ),
    );
    await settle(c, 8);
  }

  // ─── Checks used by several operations ────────────────────────────────

  /// A drawing tool's result: [point] got paint on [key] (the layer the
  /// screen showed as current when it drew), and nothing else changed;
  /// or, on a layer that refuses drawing, nothing changed at all.
  void expectDrawn(
    _Ctx c,
    String op,
    _Snap before,
    _Snap after, {
    required Offset point,
    bool erases = false,
  }) {
    final key = c.notes['$op.key'] as String?;
    final refused = c.notes['$op.refused'] == true;
    if (key == null) return;
    final changed = after.changedKeys(before);
    if (refused) {
      if (changed.isNotEmpty) {
        c.problem('$op on a layer that refuses drawing changed $changed');
      }
      return;
    }
    // A layer sharing another's tiles (a paste) notes the shared tile
    // key, while the snapshot names the change under the layer itself.
    final layerId = c.notes['$op.layerId'] as String?;
    final frame = int.tryParse(key.split('#')[1]);
    final allowed = {
      key,
      if (layerId != null && frame != null) c.keyOf(frame, layerId),
    };
    if (changed.difference(allowed).isNotEmpty) {
      c.problem(
        '$op changed other layers than the current one ($key): $changed '
        '(layer before drag ${c.notes['$op.layerBeforeDrag']}, '
        'after drag ${c.notes['$op.layerAfterDrag']}, '
        'now ${c.area.currentLayerId})',
      );
    }
    final x = point.dx.round();
    final y = point.dy.round();
    if (erases) {
      final was = before.alphaAt(key, x, y);
      final now = after.alphaAt(key, x, y);
      if (was > 0 && now >= was) {
        c.problem('$op did not erase at $point on $key ($was → $now)');
      }
    } else if (allowed.every((k) => after.alphaAt(k, x, y) == 0)) {
      c.problem('$op left no paint at $point on the current layer $key');
    }
  }

  /// Notes the layer the screen shows as current before a drawing tool.
  void noteTarget(_Ctx c, String op) {
    c.notes['$op.key'] = c.currentKey;
    c.notes['$op.layerId'] = c.area.currentLayerId;
    c.notes['$op.refused'] = c.currentRefuses;
    c.notes['$op.undoCount'] = c.undo.undoCount;
  }

  /// [op] drew into the key it noted and that paint is still there.
  void expectStillDrawn(_Ctx c, String op, _Snap after, Offset point) {
    final key = c.notes['$op.key'] as String?;
    if (key == null || c.notes['$op.refused'] == true) return;
    final before = c.notes['$op.alpha'] as int?;
    if (before == null || before == 0) return;
    if (after.alphaAt(key, point.dx.round(), point.dy.round()) == 0) {
      c.problem('the paint of $op at $point on $key is gone');
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  Future<void> drawWith(
    _Ctx c,
    String op,
    Finder tool,
    List<Offset> line,
    Offset point,
  ) async {
    await tapToolbar(c, tool);
    noteTarget(c, op);
    await dragCanvas(c, line);
    c.notes['$op.alpha'] = c.snap().alphaAt(
      c.notes['$op.key']! as String,
      point.dx.round(),
      point.dy.round(),
    );
  }

  final ops = <_Op>[
    _Op(
      'pen',
      (c) => drawWith(
        c,
        'pen',
        find.byIcon(Icons.brush),
        _penLine,
        _penLine[0] + const Offset(20, 0),
      ),
      check: (c, b, a) =>
          expectDrawn(c, 'pen', b, a, point: const Offset(30, 30)),
      lastingCheck: (c, b, a) =>
          expectStillDrawn(c, 'pen', a, const Offset(30, 30)),
    ),
    _Op(
      'eraser',
      (c) => drawWith(
        c,
        'eraser',
        find.byTooltip(c.l10n.toolbarItemEraser),
        _eraserLine,
        _barRect.center,
      ),
      check: (c, b, a) =>
          expectDrawn(c, 'eraser', b, a, point: _barRect.center, erases: true),
      lastingCheck: (c, b, a) {
        final key = c.notes['eraser.key'] as String?;
        if (key == null || c.notes['eraser.refused'] == true) return;
        final now = a.alphaAt(key, 95, 30);
        final erased = c.notes['eraser.alpha'] as int? ?? 0;
        if (now > erased + 8) {
          c.problem('what the eraser took away at (95,30) on $key came back');
        }
      },
      // A blur spreads the bar's red over the erased line again.
      lostBy: {'filterApply'},
    ),
    _Op(
      'textMove',
      (c) async {
        await tapToolbar(c, find.byIcon(Icons.text_fields));
        c.notes['textMove.layer'] = c.area.currentLayerId;
        final textId = fixtureText(c);
        c.notes['textMove.text'] = textId;
        final bounds = textId == null ? null : textBounds(c, textId);
        if (bounds == null) {
          c.log.add('textMove: no text on this frame');
          return;
        }
        c.notes['textMove.from'] = c
            .layerOf(c.area.currentFrame, textId!)!
            .textObject!
            .position;
        c.notes['textMove.frame'] = c.area.currentFrame;
        await dragCanvas(c, [
          bounds.center,
          bounds.center + _textMoveDelta,
        ], steps: 8);
      },
      check: (c, b, a) {
        final from = c.notes['textMove.from'] as Offset?;
        if (from == null) return;
        final frame = c.notes['textMove.frame']! as int;
        final textId = c.notes['textMove.text']! as String;
        final layer = c.layerOf(frame, textId);
        final locked = layer?.isLocked ?? false;
        final to = layer?.textObject?.position;
        if (!locked &&
            (to == null || (to - (from + _textMoveDelta)).distance > 2)) {
          c.problem('the text did not move: $from → $to');
        }
        if (c.area.currentLayerId != c.notes['textMove.layer']) {
          c.problem(
            'moving a text changed the current layer to '
            '${c.area.currentLayerId}',
          );
        }
        final changed = a.changedKeys(b);
        if (changed.difference({c.keyOf(frame, textId)}).isNotEmpty) {
          c.problem('moving the text changed other layers: $changed');
        }
      },
      lastingCheck: (c, b, a) {
        final from = c.notes['textMove.from'] as Offset?;
        if (from == null) return;
        final frame = c.notes['textMove.frame']! as int;
        final textId = c.notes['textMove.text']! as String;
        final to = c.layerOf(frame, textId)?.textObject?.position;
        final locked = c.layerOf(frame, textId)?.isLocked ?? false;
        if (!locked &&
            to != null &&
            (to - (from + _textMoveDelta)).distance > 2) {
          c.problem('the moved text is back at $to');
        }
      },
    ),
    _Op(
      'textEdit',
      (c) async {
        c.notes['textEdit.locked'] = false;
        await tapToolbar(c, find.byIcon(Icons.text_fields));
        c.notes['textEdit.layer'] = c.area.currentLayerId;
        final textId = fixtureText(c);
        c.notes['textEdit.text'] = textId;
        final bounds = textId == null ? null : textBounds(c, textId);
        if (bounds == null) {
          c.log.add('textEdit: no text on this frame');
          return;
        }
        c.notes['textEdit.frame'] = c.area.currentFrame;
        await tapCanvas(c, bounds.center);
        if (c.layerOf(c.area.currentFrame, textId!)?.isLocked ?? false) {
          c.notes['textEdit.locked'] = true;
          return;
        }
        final was = c.layerOf(c.area.currentFrame, textId)?.textObject?.text;
        final next = was == 'NIXX' ? 'NIXXX' : 'NIXX';
        c.notes['textEdit.new'] = next;
        await submitTextDialog(c, next, c.l10n.canvasTextEditTitle);
      },
      check: (c, b, a) {
        final frame = c.notes['textEdit.frame'] as int?;
        if (frame == null || c.notes['textEdit.locked'] == true) return;
        final textId = c.notes['textEdit.text']! as String;
        final text = c.layerOf(frame, textId)?.textObject?.text;
        if (text != c.notes['textEdit.new']) {
          c.problem('the text was not edited: $text');
        }
        if (c.area.currentLayerId != c.notes['textEdit.layer']) {
          c.problem(
            'editing a text changed the current layer to '
            '${c.area.currentLayerId}',
          );
        }
        final key = c.keyOf(frame, textId);
        if (!a.changedKeys(b).contains(key)) {
          c.problem('the edited text was not drawn again');
        }
      },
      lastingCheck: (c, b, a) {
        final frame = c.notes['textEdit.frame'] as int?;
        if (frame == null || c.notes['textEdit.locked'] == true) return;
        final text = c
            .layerOf(frame, c.notes['textEdit.text']! as String)
            ?.textObject
            ?.text;
        if (text != c.notes['textEdit.new']) {
          c.problem('the edited text is back to $text');
        }
      },
    ),
    _Op(
      'textPlace',
      (c) async {
        await tapToolbar(c, find.byIcon(Icons.text_fields));
        c.notes['textPlace.layer'] = c.area.currentLayerId;
        c.notes['textPlace.frame'] = c.area.currentFrame;
        c.notes['textPlace.count'] = c.service
            .layersOf(c.id, c.sceneId, c.area.currentFrame)
            .length;
        // Where no text is yet (pressing a text edits it instead).
        final texts = [
          for (final l in c.service.layersOf(
            c.id,
            c.sceneId,
            c.area.currentFrame,
          ))
            if (l.textObject != null)
              c.service
                  .tileManagerOf(c.id)
                  .contentBounds(c.keyOf(c.area.currentFrame, l.id)),
        ].whereType<Rect>();
        final point =
            [
              _textPlacePoint,
              const Offset(232, 128),
              const Offset(285, 128),
              const Offset(240, 165),
              const Offset(290, 165),
            ].firstWhere(
              (p) => texts.every((t) => !t.inflate(14).contains(p)),
              orElse: () => const Offset(300, 60),
            );
        c.notes['textPlace.point'] = point;
        await tapCanvas(c, point);
        await submitTextDialog(c, 'AB', c.l10n.canvasTextInputTitle);
      },
      check: (c, b, a) {
        final frame = c.notes['textPlace.frame']! as int;
        final point = c.notes['textPlace.point']! as Offset;
        final placed = c.service
            .layersOf(c.id, c.sceneId, frame)
            .where(
              (l) =>
                  l.textObject?.text == 'AB' &&
                  (l.textObject!.position - point).distance < 2,
            )
            .toList();
        if (placed.length != 1) {
          c.problem('placing a text made ${placed.length} text layers');
          return;
        }
        c.notes['textPlace.id'] = placed.single.id;
        final key = c.keyOf(frame, placed.single.id);
        final bounds = c.service.tileManagerOf(c.id).contentBounds(key);
        if (bounds == null || !bounds.inflate(30).contains(point)) {
          c.problem('the placed text is not where it was placed: $bounds');
        }
        if (c.area.currentLayerId != c.notes['textPlace.layer']) {
          c.problem(
            'placing a text changed the current layer to '
            '${c.area.currentLayerId}',
          );
        }
      },
      lastingCheck: (c, b, a) {
        final placedId = c.notes['textPlace.id'] as String?;
        if (placedId == null) return;
        final frame = c.notes['textPlace.frame']! as int;
        final layer = c.layerOf(frame, placedId);
        if (layer == null) {
          c.problem('the placed text layer is gone');
        } else if (!a.tiles.containsKey(c.keyOf(frame, placedId))) {
          c.problem('the placed text lost its pixels');
        }
      },
    ),
    _Op(
      'selectRectMove',
      (c) async {
        await clearExistingSelection(c);
        await chooseSelectTool(
          c,
          DrawingTool.selectRect,
          c.l10n.toolbarSelectRect,
        );
        noteTarget(c, 'selectRectMove');
        await dragCanvas(c, _selectDrag);
        // On a narrow screen the selection's window (from the bottom) can lie
        // over what was selected: fold it away for the move, as a user would
        // (the window's place is the owner's decision, 2026-11-27).
        final surface = find.byKey(const ValueKey('focus-mode-menu-surface'));
        final toggle = find.byKey(const ValueKey('focus-mode-menu-toggle'));
        final covered =
            surface.evaluate().isNotEmpty &&
            c.tester
                .getRect(surface.first)
                .contains(toScreen(c, _moveDrag.first));
        if (covered && toggle.evaluate().isNotEmpty) {
          c.log.add('(the selection window lay over the selection: folded)');
          await c.tester.tap(toggle.first);
          await settle(c, 3);
        }
        await dragCanvas(c, _moveDrag, steps: 8);
        if (covered && toggle.evaluate().isNotEmpty) {
          await c.tester.tap(toggle.first);
          await settle(c, 3);
        }
      },
      // The selection goes with what is moved, past where it was too
      // (test/selection_transform_commit_test.dart).
      check: (c, b, a) {
        final key = c.notes['selectRectMove.key']! as String;
        final changed = a.changedKeys(b);
        if (changed.difference({key}).isNotEmpty) {
          c.problem('moving the selection changed other layers: $changed');
        }
        if (c.notes['selectRectMove.refused'] == true) {
          if (changed.isNotEmpty) {
            c.problem(
              'moving a selection on a refusing layer changed $changed',
            );
          }
          return;
        }
        if (b.alphaAt(key, 15, 85) > 0 &&
            (a.alphaAt(key, 15, 85) > 0 || a.alphaAt(key, 35, 85) == 0)) {
          c.problem('the selected blob did not move by 20px on $key');
        }
        // Paint just inside the right edge of the selection goes past it.
        if (b.alphaAt(key, 40, 85) > 0 && a.alphaAt(key, 60, 85) == 0) {
          c.problem('what was moved out of the old selection was cut off');
        }
      },
      lastingCheck: (c, b, a) {
        final key = c.notes['selectRectMove.key']! as String;
        if (c.notes['selectRectMove.refused'] == true) return;
        if (b.alphaAt(key, 15, 85) > 0 &&
            (a.alphaAt(key, 35, 85) < 100 || a.alphaAt(key, 15, 85) > 40)) {
          c.problem('the moved blob is not at its new place on $key');
        }
      },
      // Both work on the same place again.
      lostBy: {'selectRectMove', 'selFreeTransform'},
    ),
    _Op(
      'selFreeTransform',
      (c) async {
        await clearExistingSelection(c);
        await chooseSelectTool(
          c,
          DrawingTool.selectRect,
          c.l10n.toolbarSelectRect,
        );
        noteTarget(c, 'selFreeTransform');
        await dragCanvas(c, _selectDrag);
        // 自由変形のチップは選択の操作バーの中だけを探す（変形の窓の
        // 手法行にも同じ文言があり、変形に入った後そちらを押しても
        // 分割数が1に戻るだけ）。適用はスマホでは操作バー、広い画面
        // では埋め込みのメッシュパネルの中にある。
        Finder chip({bool skipOffstage = true}) => find.descendant(
          of: find.byKey(
            const ValueKey('selection-tool-action-bar'),
            skipOffstage: skipOffstage,
          ),
          matching: find.text(
            c.l10n.canvasSelectionFreeTransform,
            skipOffstage: skipOffstage,
          ),
        );
        Finder applyButton({bool skipOffstage = true}) {
          final bar = find.descendant(
            of: find.byKey(
              const ValueKey('mesh-transform-action-bar'),
              skipOffstage: skipOffstage,
            ),
            matching: find.text(
              c.l10n.meshTransformApplyButton,
              skipOffstage: skipOffstage,
            ),
          );
          return bar.evaluate().isNotEmpty
              ? bar
              : find.descendant(
                  of: find.byType(
                    MeshTransformPanel,
                    skipOffstage: skipOffstage,
                  ),
                  matching: find.text(
                    c.l10n.meshTransformApplyButton,
                    skipOffstage: skipOffstage,
                  ),
                );
        }

        bool inMesh() => c.area.currentTool == DrawingTool.meshTransform;
        String state() =>
            'tool ${c.area.currentTool}, '
            'chip ${chip().evaluate().length}'
            '/${chip(skipOffstage: false).evaluate().length} offstage-incl '
            'hittable ${chip().hitTestable().evaluate().length}, '
            'panel ${find.byType(MeshTransformPanel).evaluate().length}'
            '/${find.byType(MeshTransformPanel, skipOffstage: false).evaluate().length} offstage-incl, '
            'bar ${find.byKey(const ValueKey('mesh-transform-action-bar')).evaluate().length}, '
            'apply ${applyButton().evaluate().length}'
            '/${applyButton(skipOffstage: false).evaluate().length} offstage-incl '
            'hittable ${applyButton().hitTestable().evaluate().length}, '
            'dockExpand selection '
            '${find.byKey(const ValueKey('dockExpand-selection')).evaluate().length} '
            'transform '
            '${find.byKey(const ValueKey('dockExpand-transform')).evaluate().length}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'selectionShown ${_selectionShown(c)}';
        void noteOutcome() {
          c.notes['selFreeTransform.toolAfterApply'] = c.area.currentTool;
          // 適用 keeps the selection and goes back to the selection tool
          // (the owner's request, 2026-12-06; until then it ended the
          // selection and went to the pen).
          c.notes['selFreeTransform.selectionLeft'] = _selectionShown(c);
        }

        // チップを1回押しただけで変形に入ったと決めない。片側ドック
        // （タブレット縦800等、exhaustive #349 の
        // 107-profile-tablet-800-ko）では、選択の帯を開いてチップを
        // 押すとツールは meshTransform になるのに、変形の窓はまだ
        // 一度も触られていない窓として最近使った側の判定で負け
        // （同点でもツール側が畳まれる）、細い帯に畳まれて中身が
        // 作られない。そのため MeshTransformPanel も適用も無く、
        // 帯の印（dockExpand-transform）を押して開くのが実ユーザー
        // の導線になる。逆にチップの押下そのものがジェスチャー
        // アリーナで取りこぼされる形（バケツ等で実証済み）もあり
        // 得るので、currentTool が meshTransform になったか確かめ
        // ながら、押し方（タップ／マウスの主ボタン）を替えて押し
        // 直す。入る前に隅を引くと既存選択の移動・拡大縮小になって
        // しまうので、ドラッグは入ったことを確かめてからにする。
        var scrolledChip = false;
        for (var attempt = 0; attempt < 6 && !inMesh(); attempt++) {
          c.log.add(
            'selFreeTransform: chip attempt ${attempt + 1}, ${state()}',
          );
          if (chip().evaluate().isEmpty) {
            // ドック／窓のスクロールの下に隠れているだけなら、
            // ensureVisible で送って出す。
            if (!scrolledChip &&
                chip(skipOffstage: false).evaluate().isNotEmpty) {
              scrolledChip = true;
              await c.tester.ensureVisible(chip(skipOffstage: false).last);
              await c.tester.pump();
              await settle(c, 2);
              continue;
            }
            // 片側ドックで選択の窓が畳まれた列にあるときは、帯の印
            // で開けばチップが出る。
            if (c.desktop && await expandDockPanel(c, 'selection')) {
              continue;
            }
            await settle(c, 2);
            continue;
          }
          // The selection window starts showing its end (the apply
          // row); at large text or in a long language the transform
          // chips at the top of its scroll are above the fold, so
          // scroll the chip into view as a user would before
          // pressing it.
          await c.tester.ensureVisible(chip().last);
          await c.tester.pump();
          await waitHittable(c, chip().last);
          if (chip().evaluate().isEmpty) continue;
          final hittable = chip().hitTestable();
          final rect = c.tester.getRect(chip().last);
          c.log.add(
            'selFreeTransform: pressing 自由変形 '
            '(attempt ${attempt + 1}) $rect '
            'hittable ${hittable.evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}, ${state()}',
          );
          if (hittable.evaluate().isEmpty) {
            // 通知等が覆っているなら消えるまで待って押し直す
            // （waitHittable で待ち切れなかった形）。
            for (
              var i = 0;
              i < 24 && find.byType(SnackBar).evaluate().isNotEmpty;
              i++
            ) {
              await c.tester.pump(const Duration(milliseconds: 250));
            }
            continue;
          }
          await pressFinder(c, hittable.last, attempt);
          await settle(c, 6);
          c.log.add(
            'selFreeTransform: after pressing 自由変形 '
            '(attempt ${attempt + 1}), ${state()}',
          );
          // 入ったのに適用が無いときは、変形の窓が畳まれた列／窓に
          // ある。帯の印で開いてから適用を探す。
          if (inMesh() && applyButton().evaluate().isEmpty && c.desktop) {
            await expandDockPanel(c, 'transform');
            c.log.add(
              'selFreeTransform: after expanding the transform dock, '
              '${state()}',
            );
          }
        }
        if (!inMesh()) {
          c.problem(
            'the 自由変形 chip did not enter the free transform '
            '(${state()})',
          );
          noteOutcome();
          return;
        }
        // Pull the lower right corner out a little.
        await dragCanvas(c, [
          _selectDrag[1],
          _selectDrag[1] + const Offset(6, 6),
        ]);
        c.log.add('selFreeTransform: after the corner drag, ${state()}');
        // 適用も1回押しただけで済んだと決めない。窓が畳まれて
        // いれば帯を開き、スクロールの下なら送って出し、押下が
        // 取りこぼされたら押し方を替えて、変形を抜けたか確かめ
        // ながら押し直す。
        var scrolledApply = false;
        for (var attempt = 0; attempt < 5 && inMesh(); attempt++) {
          c.log.add(
            'selFreeTransform: apply attempt ${attempt + 1}, ${state()}',
          );
          if (applyButton().evaluate().isEmpty) {
            if (!scrolledApply &&
                applyButton(skipOffstage: false).evaluate().isNotEmpty) {
              scrolledApply = true;
              await c.tester.ensureVisible(
                applyButton(skipOffstage: false).first,
              );
              await c.tester.pump();
              await settle(c, 2);
              continue;
            }
            if (c.desktop && await expandDockPanel(c, 'transform')) {
              continue;
            }
            await settle(c, 2);
            continue;
          }
          await c.tester.ensureVisible(applyButton().first);
          await c.tester.pump();
          await waitHittable(c, applyButton().first);
          if (applyButton().evaluate().isEmpty) continue;
          final hittable = applyButton().hitTestable();
          final rect = c.tester.getRect(applyButton().first);
          c.log.add(
            'selFreeTransform: pressing 適用 '
            '(attempt ${attempt + 1}) $rect '
            'hittable ${hittable.evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}, ${state()}',
          );
          if (hittable.evaluate().isEmpty) {
            for (
              var i = 0;
              i < 24 && find.byType(SnackBar).evaluate().isNotEmpty;
              i++
            ) {
              await c.tester.pump(const Duration(milliseconds: 250));
            }
            continue;
          }
          await pressFinder(c, hittable.first, attempt);
          await settle(c, 8);
          c.log.add(
            'selFreeTransform: after pressing 適用 '
            '(attempt ${attempt + 1}), ${state()}',
          );
        }
        if (inMesh()) {
          c.problem('no 適用 for the free transform took effect (${state()})');
        }
        noteOutcome();
      },
      check: (c, b, a) {
        final key = c.notes['selFreeTransform.key']! as String;
        final changed = a.changedKeys(b);
        if (changed.difference({key}).isNotEmpty) {
          c.problem('the free transform changed other layers: $changed');
        }
        final tool = c.notes['selFreeTransform.toolAfterApply'];
        if (tool != DrawingTool.selectRect) {
          c.problem('after 適用 the tool is $tool');
        }
        if (c.notes['selFreeTransform.selectionLeft'] != true) {
          c.problem('the selection is gone after 適用');
        }
      },
    ),
    _Op(
      'lassoSelect',
      (c) async {
        await clearExistingSelection(c);
        await chooseSelectTool(
          c,
          DrawingTool.selectLasso,
          c.l10n.toolbarSelectLasso,
        );
        await dragCanvas(c, _lassoSelectLoop);
      },
      check: (c, b, a) {
        if (a.differences(b).isNotEmpty) {
          c.problem('a lasso selection changed the work: ${a.differences(b)}');
        }
        if (!_invertEnabled() && !_selectionShown(c)) {
          c.problem('no selection after drawing a lasso');
        }
      },
      undoable: false,
    ),
    _Op(
      'selectAll',
      (c) async {
        // 狭幅では全選択は選択ツールの窓（selection-focus-menu）の中の
        // 操作バーにしか無い。Linux e2e #355 の
        // lassoSelect>…>lassoFill>viewFlipV>selectAll では、選択ボタン
        // を4回押しても全選択が出なかった。同じ実行の後の並びでは
        // selectAll が2回とも通っているので、常に出ないのではなく
        // 前の操作が残した状態次第である。考えられる状態は：
        //  - 選択ボタンのタップがジェスチャーアリーナで取りこぼされ、
        //    ツールが切り替わっていない（バケツで実証済みの形。
        //    #343/#350。同じ押し方を繰り返しても届かない）
        //  - ツールは選択だが窓が最小化されている／フィルター等の
        //    別の窓に譲って隠れている（どちらも Visibility で
        //    maintainState のまま offstage になり、find.text では
        //    見えない。tapToolbar は reachToolbar で窓を×で閉じて
        //    から押し直すので、閉じる押下まで取りこぼされると
        //    ツールバー自体が畳まれたままになる）
        //  - 長押し化して種別シートが開いたままになっている
        // 実ユーザーの持ち替え方を、状態を確かめながら順に使う：
        // 種別シートが開いていればその行、窓が畳まれていれば展開の
        // 矢印、別の窓が覆っていればその×、ツールが違えば普通の
        // タップ→右クリックの種別メニュー（副ボタンは Listener が
        // 直接拾いアリーナを通らない）→長押しの種別シート→通知が
        // 消えてからマウスの主ボタン。どの状態で何をしたか残す。
        // 全選択はコマ複数選択バーにも同じ文言があるので、操作バー
        // の中だけを探す。
        Finder chip({bool skipOffstage = true}) => find.descendant(
          of: find.byKey(
            const ValueKey('selection-tool-action-bar'),
            skipOffstage: skipOffstage,
          ),
          matching: find.text(
            c.l10n.canvasSelectAllButton,
            skipOffstage: skipOffstage,
          ),
        );
        bool isSelectionTool() =>
            c.area.currentTool == DrawingTool.selectRect ||
            c.area.currentTool == DrawingTool.selectLasso ||
            c.area.currentTool == DrawingTool.selectMagicWand;
        // 選択範囲の外接矩形（作品の画素）。全選択が届いたかは
        // 作品全体を覆っているかで確かめる（前の投げ縄選択が残って
        // いても「選択がある」だけでは届いたことにならない）。
        Rect? selectionBounds() {
          final dynamic painter = c.tester
              .widgetList<CustomPaint>(
                find.descendant(
                  of: find.byType(CanvasArea),
                  matching: find.byType(CustomPaint),
                ),
              )
              .map((paint) => paint.painter)
              .firstWhere(
                (painter) => painter.runtimeType.toString() == '_CanvasPainter',
              );
          return (painter.selectionClip as Path?)?.getBounds();
        }

        bool allSelected() {
          final bounds = selectionBounds();
          return bounds != null &&
              bounds.left <= 1 &&
              bounds.top <= 1 &&
              bounds.right >= _w - 1 &&
              bounds.bottom >= _h - 1;
        }

        String state() =>
            'tool ${c.area.currentTool}, '
            'chip ${chip().evaluate().length}'
            '/${chip(skipOffstage: false).evaluate().length} offstage-incl, '
            'windows ${[
              for (final key in const ['selection-focus-menu', 'filter-focus-menu', 'color-adjust-focus-menu', 'image-placement-focus-menu'])
                if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) key,
            ]}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'sheets ${find.byType(BottomSheet).evaluate().length}, '
            'bounds ${selectionBounds()}';

        // 押下そのものが取りこぼされることがあるので、同じ所を
        // 押し直すときはタップとマウスの主ボタンを交互に使う。
        Future<void> press(Finder f, int tries) async {
          if (tries.isEven) {
            await c.tester.tap(f);
          } else {
            final gesture = await c.tester.startGesture(
              c.tester.getCenter(f),
              kind: PointerDeviceKind.mouse,
              buttons: kPrimaryMouseButton,
            );
            await c.tester.pump(const Duration(milliseconds: 30));
            await gesture.up();
          }
        }

        var route = 0;
        var reopened = false;
        var kindTries = 0;
        var closeOtherTries = 0;
        var expandTries = 0;
        var scrolledChip = false;
        for (
          var attempt = 0;
          attempt < 10 && chip().evaluate().isEmpty;
          attempt++
        ) {
          c.log.add('selectAll: attempt ${attempt + 1}, ${state()}');
          // 種別シート／メニューが開いていれば、そこから投げ縄選択を
          // 選ぶ（開く途中のシートは押せないので待つ）。
          final kind = find.text(c.l10n.toolbarSelectLasso);
          if (kind.evaluate().isNotEmpty &&
              (find.byType(BottomSheet).evaluate().isNotEmpty ||
                  find
                      .byType(PopupMenuItem<DrawingTool>)
                      .evaluate()
                      .isNotEmpty)) {
            await waitHittable(c, kind.last);
            if (kind.hitTestable().evaluate().isNotEmpty) {
              await press(kind.hitTestable().last, kindTries++);
              await settle(c, 3);
              continue;
            }
            c.log.add('selectAll: the kind row is not hittable');
          }
          // 別の窓が選択の窓に譲らせて覆っているなら、その窓を×で
          // 閉じて戻る（reachToolbar は選択の窓を先に閉じてしまう
          // ので、ここでは選択以外の窓だけを閉じる）。
          var closedOther = false;
          for (final key in const [
            'filter-focus-menu',
            'color-adjust-focus-menu',
            'image-placement-focus-menu',
          ]) {
            final menu = find.byKey(ValueKey(key));
            if (menu.evaluate().isEmpty) continue;
            final close = find.descendant(
              of: menu,
              matching: find.byKey(const ValueKey('focus-mode-menu-close')),
            );
            if (close.evaluate().isEmpty) continue;
            c.log.add('selectAll: closing the $key window over it');
            await press(close.first, closeOtherTries++);
            await settle(c, 4);
            closedOther = true;
            break;
          }
          if (closedOther) continue;
          // 窓が最小化されていれば展開の矢印で開く。開いているのに
          // 全選択が見えないままなら、一度×で閉じて選び直す。
          final window = find.byKey(const ValueKey('selection-focus-menu'));
          if (window.evaluate().isNotEmpty) {
            final toggle = find.descendant(
              of: window,
              matching: find.byKey(const ValueKey('focus-mode-menu-toggle')),
            );
            final minimized = find.descendant(
              of: toggle,
              matching: find.byIcon(Icons.expand_less),
            );
            if (minimized.evaluate().isNotEmpty && expandTries < 3) {
              c.log.add('selectAll: expanding the minimized window');
              await press(toggle.first, expandTries++);
              await settle(c, 4);
              continue;
            }
            if (!reopened) {
              reopened = true;
              final close = find.descendant(
                of: window,
                matching: find.byKey(const ValueKey('focus-mode-menu-close')),
              );
              if (close.evaluate().isNotEmpty) {
                c.log.add(
                  'selectAll: window open but no chip; closing to reopen',
                );
                await press(close.first, expandTries);
                await settle(c, 4);
                continue;
              }
            }
          }
          // 片側ドックで選択の窓が畳まれた列にあるときは、帯の印で
          // 開けば操作バーが出る（107-profile-tablet-800-ko）。
          // ドックのスクロールの下に隠れているだけなら送って出す。
          if (c.desktop &&
              !scrolledChip &&
              chip(skipOffstage: false).evaluate().isNotEmpty) {
            scrolledChip = true;
            await c.tester.ensureVisible(chip(skipOffstage: false).last);
            await c.tester.pump();
            await settle(c, 2);
            continue;
          }
          if (c.desktop && await expandDockPanel(c, 'selection')) {
            continue;
          }
          // PCのドックが畳まれて操作バーが offstage のときは、選択
          // ボタンを押しても同じツールのままでは開かない。一度ペンに
          // 持ち替えてから選び直すとドックが開く。
          if (isSelectionTool() &&
              chip(skipOffstage: false).evaluate().isNotEmpty) {
            c.log.add('selectAll: chip offstage with no window; via pen');
            await choosePen(c);
            continue;
          }
          // ツールが選択でない（タップが届いていない）なら、押し方を
          // 替えて持ち替える。
          switch (route++) {
            case 0:
              await tapToolbar(c, find.byTooltip(c.l10n.toolbarSelectTooltip));
            case 1:
              // 右クリックで種別メニューを開き、上の行の処理で選ぶ。
              await reachToolbar(c);
              final target = inToolbar(
                find.byTooltip(c.l10n.toolbarSelectTooltip),
              ).first;
              await c.tester.ensureVisible(target);
              await c.tester.pump();
              await waitHittable(c, target);
              final rect = c.tester.getRect(target);
              c.log.add(
                'selectAll: right-clicking the select button $rect '
                'hittable ${target.hitTestable().evaluate().length}, '
                'hit ${hitPathAt(c, rect.center)}',
              );
              final gesture = await c.tester.startGesture(
                rect.center,
                kind: PointerDeviceKind.mouse,
                buttons: kSecondaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 50));
              await gesture.up();
              await settle(c, 3);
            case 2:
              await tapToolbar(
                c,
                find.byTooltip(c.l10n.toolbarSelectTooltip),
                long: true,
              );
            default:
              // 通知が消えるまで待ってから、マウスの主ボタンで押す。
              for (
                var i = 0;
                i < 24 && find.byType(SnackBar).evaluate().isNotEmpty;
                i++
              ) {
                await c.tester.pump(const Duration(milliseconds: 250));
              }
              await reachToolbar(c);
              final target = inToolbar(
                find.byTooltip(c.l10n.toolbarSelectTooltip),
              ).first;
              await c.tester.ensureVisible(target);
              await c.tester.pump();
              await waitHittable(c, target);
              final gesture = await c.tester.startGesture(
                c.tester.getCenter(target),
                kind: PointerDeviceKind.mouse,
                buttons: kPrimaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 30));
              await gesture.up();
              await settle(c, 3);
          }
          await settle(c, 3);
        }
        if (chip().evaluate().isEmpty) {
          c.problem('no 全選択 in the selection window (${state()})');
          return;
        }
        // 窓の中でスクロールが必要な位置（下の段）にあることがある
        // ので、見える所まで送ってから押す。押下が取りこぼされたら
        // 押し方を替えて押し直し、作品全体が選ばれたかで確かめる。
        for (var attempt = 0; attempt < 4 && !allSelected(); attempt++) {
          await c.tester.ensureVisible(chip().last);
          await c.tester.pump();
          await waitHittable(c, chip().last);
          final hittable = chip().hitTestable();
          final rect = c.tester.getRect(chip().last);
          c.log.add(
            'selectAll: pressing 全選択 (attempt ${attempt + 1}) $rect '
            'hittable ${hittable.evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}, ${state()}',
          );
          if (hittable.evaluate().isEmpty) {
            // 通知が覆っているなら消えるまで待つ。
            for (
              var i = 0;
              i < 24 && find.byType(SnackBar).evaluate().isNotEmpty;
              i++
            ) {
              await c.tester.pump(const Duration(milliseconds: 250));
            }
            continue;
          }
          if (attempt.isEven) {
            await c.tester.tap(hittable.last);
          } else {
            final gesture = await c.tester.startGesture(
              c.tester.getCenter(hittable.last),
              kind: PointerDeviceKind.mouse,
              buttons: kPrimaryMouseButton,
            );
            await c.tester.pump(const Duration(milliseconds: 30));
            await gesture.up();
          }
          await settle(c, 4);
        }
        if (!allSelected()) {
          c.log.add('selectAll: not all selected after pressing, ${state()}');
        }
      },
      check: (c, b, a) {
        if (a.differences(b).isNotEmpty) {
          c.problem('select all changed the work: ${a.differences(b)}');
        }
        if (!_invertEnabled() && !_selectionShown(c)) {
          c.problem('no selection after 全選択');
        }
      },
      undoable: false,
    ),
    _Op(
      'copyPaste',
      (c) async {
        c.notes['copyPaste.frame'] = c.area.currentFrame;
        c.notes['copyPaste.source'] = c.area.currentLayerId;
        c.notes['copyPaste.ids'] = {
          for (final l in c.service.layersOf(
            c.id,
            c.sceneId,
            c.area.currentFrame,
          ))
            l.id,
        };
        await sendShortcut(c, LogicalKeyboardKey.keyC);
        await sendShortcut(c, LogicalKeyboardKey.keyV);
      },
      check: (c, b, a) {
        final frame = c.notes['copyPaste.frame']! as int;
        final before = c.notes['copyPaste.ids']! as Set<String>;
        final added = c.service
            .layersOf(c.id, c.sceneId, frame)
            .where((l) => !before.contains(l.id))
            .toList();
        if (added.length != 1) {
          c.problem('Ctrl+C, Ctrl+V added ${added.length} layers');
          return;
        }
        c.notes['copyPaste.id'] = added.single.id;
        final source = c.notes['copyPaste.source']! as String;
        final srcTiles = a.tiles[c.keyOf(frame, source)] ?? const {};
        final copyTiles = a.tiles[c.keyOf(frame, added.single.id)] ?? const {};
        if (srcTiles.length != copyTiles.length ||
            srcTiles.keys.any((k) => !listEquals(srcTiles[k], copyTiles[k]))) {
          c.problem('the pasted layer is not a copy of the copied one');
        }
        if (c.area.currentLayerId != added.single.id) {
          c.problem('the pasted layer is not the current one');
        }
      },
      lastingCheck: (c, b, a) {
        final copy = c.notes['copyPaste.id'] as String?;
        if (copy == null) return;
        final frame = c.notes['copyPaste.frame']! as int;
        if (c.layerOf(frame, copy) == null) {
          c.problem('the pasted layer is gone');
        }
      },
    ),
    _Op(
      'bucket',
      (c) async {
        // 投げ縄塗りの後、バケツボタンのタップが実エンジンで届かない
        // ことがあった（Linux e2e #343/#350: 4回押してもlassoのまま）。
        // #350の診断では、ボタン中心のhit path先頭は
        // TextSpan>RenderParagraph>RenderPositionedBox>
        // RenderConstrainedBox>RenderExcludeSemantics>
        // RenderSemanticsAnnotations>RenderConstrainedBox>RenderPadding
        // で、snackbarもシートも無かった。これは何かの説明カードや
        // ツールチップが覆っているのではなく、ボタン自身のアイコン
        // （Icon＝Semantics>ExcludeSemantics>SizedBox>Center>RichText、
        // その外がCanvasIconButtonのPadding>SizedBox）である。初回説明は
        // fixtureで全て表示済み、長押し説明の通知も消えている。つまり
        // 中心は塞がれておらず、押下がジェスチャーアリーナ側で
        // 取りこぼされている。実ユーザーと同じ持ち替え方を順に使う：
        // まず普通に押し、駄目なら右クリックで塗り方メニューを開いて
        // ベタ塗り行で選ぶ（_subToolFlyoutは副ボタンの押下をListenerで
        // 直接拾うのでアリーナを通らない。コマメニューと同じ回避）、
        // 塗りの窓が開いていれば手法行の「バケツ塗り」チップでも選び、
        // それでも駄目なら長押しメニュー、マウスの主ボタンの順に試す。
        // どの段階で切り替わったかと、押す前のhit pathを残す。
        for (
          var attempt = 0;
          attempt < 5 && c.area.currentTool != DrawingTool.bucket;
          attempt++
        ) {
          await reachToolbar(c);
          final target = inToolbar(_bucketButton(c)).first;
          await c.tester.ensureVisible(target);
          await c.tester.pump();
          await waitHittable(c, target);
          final rect = c.tester.getRect(target);
          c.log.add(
            'bucket: attempt ${attempt + 1}, tool ${c.area.currentTool}, '
            'button $rect hittable '
            '${target.hitTestable().evaluate().length}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'sheets ${find.byType(BottomSheet).evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}',
          );
          switch (attempt) {
            case 0:
              await c.tester.tap(target);
            case 1:
              // 右クリック（副ボタン）で塗り方メニューを開き、下の
              // ベタ塗り行で選ぶ。副ボタンの押下はListenerが直接拾う。
              final gesture = await c.tester.startGesture(
                rect.center,
                kind: PointerDeviceKind.mouse,
                buttons: kSecondaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 50));
              await gesture.up();
            case 2:
              // 塗りの窓（ドック／浮かぶパネル）が開いていれば、手法行の
              // 「バケツ塗り」チップで持ち替える。無ければ長押しで
              // 塗り方シートを開き、下のベタ塗り行で選ぶ。
              final chip = find.text(c.l10n.settingsBucketTitle);
              if (chip.hitTestable().evaluate().isNotEmpty) {
                await c.tester.tap(chip.hitTestable().first);
              } else {
                await c.tester.longPress(target);
              }
            case 3:
              // 長押しで塗り方シートを開き、下のベタ塗り行で選ぶ。
              await c.tester.longPress(target);
            default:
              // 通知が消えるまで待ってから、マウスの主ボタンで押す
              // （タッチのタップ認識・通知のスワイプ認識と競合しない）。
              for (
                var i = 0;
                i < 24 && find.byType(SnackBar).evaluate().isNotEmpty;
                i++
              ) {
                await c.tester.pump(const Duration(milliseconds: 250));
              }
              await c.tester.ensureVisible(target);
              await c.tester.pump();
              await waitHittable(c, target);
              final gesture = await c.tester.startGesture(
                c.tester.getCenter(target),
                kind: PointerDeviceKind.mouse,
                buttons: kPrimaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 30));
              await gesture.up();
          }
          await settle(c, 3);
          // 長押し化して塗り方メニューが開いていたらベタ塗りを選ぶ。
          // シートの中だけを探す（ドックの投げ縄塗りのベタ塗り行と
          // 取り違えない）。開く途中のシートは押せないので、押せる
          // ようになるまで待つ。
          final flat = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(c.l10n.toolbarBucketFlatFill),
          );
          if (c.area.currentTool != DrawingTool.bucket &&
              flat.evaluate().isNotEmpty) {
            await waitHittable(c, flat.first);
            if (flat.hitTestable().evaluate().isNotEmpty) {
              await c.tester.tap(flat.hitTestable().first);
              await settle(c, 3);
            } else {
              c.log.add('bucket: the sheet flat fill is not hittable');
            }
          }
          c.log.add(
            'bucket: attempt ${attempt + 1} left tool '
            '${c.area.currentTool}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'sheets ${find.byType(BottomSheet).evaluate().length}',
          );
        }
        if (c.area.currentTool != DrawingTool.bucket) {
          c.problem(
            'bucket: the tool did not switch (now ${c.area.currentTool})',
          );
        }
        noteTarget(c, 'bucket');
        // 塗れるまで待つ：押した所に色が入ったか確かめ、入って
        // いなければ（通知に取られた等）押し直す。描けない
        // レイヤーでは色は入らないので繰り返さない。
        var alpha = 0;
        for (
          var attempt = 0;
          attempt < 4 && c.area.currentTool == DrawingTool.bucket;
          attempt++
        ) {
          await tapCanvas(c, _bucketPoint);
          await settle(c, 6);
          alpha = c.snap().alphaAt(c.notes['bucket.key']! as String, 160, 30);
          if (alpha > 0 || c.notes['bucket.refused'] == true) break;
          c.log.add(
            'bucket: no paint yet (attempt ${attempt + 1}, '
            'tool ${c.area.currentTool}); tapping again',
          );
        }
        c.notes['bucket.alpha'] = alpha;
      },
      check: (c, b, a) => expectDrawn(c, 'bucket', b, a, point: _bucketPoint),
      lastingCheck: (c, b, a) => expectStillDrawn(c, 'bucket', a, _bucketPoint),
    ),
    _Op(
      'lassoFill',
      (c) async {
        await tapToolbar(c, _bucketButton(c), long: true);
        await c.tester.tap(find.text(c.l10n.penSubToolTabLassoFill).last);
        await settle(c, 4);
        final flat = find.descendant(
          of: find.byType(LassoFillToneSheet),
          matching: find.text(c.l10n.toolbarBucketFlatFill),
        );
        if (flat.evaluate().isEmpty) {
          c.problem('the lasso fill sheet did not open');
        } else {
          await c.tester.ensureVisible(flat.first);
          await c.tester.pump();
          await waitHittable(c, flat.first);
          if (flat.hitTestable().evaluate().isEmpty) {
            c.problem('the lasso fill flat fill is not hittable');
          } else {
            await c.tester.tap(flat.hitTestable().first);
            await settle(c, 4);
          }
        }
        noteTarget(c, 'lassoFill');
        await dragCanvas(c, _lassoFillLoop);
        await settle(c, 4);
        c.notes['lassoFill.alpha'] = c.snap().alphaAt(
          c.notes['lassoFill.key']! as String,
          225,
          30,
        );
      },
      check: (c, b, a) =>
          expectDrawn(c, 'lassoFill', b, a, point: _lassoFillPoint),
      lastingCheck: (c, b, a) =>
          expectStillDrawn(c, 'lassoFill', a, _lassoFillPoint),
    ),
    _Op(
      'shapeRect',
      (c) async {
        await tapToolbar(c, find.byTooltip(c.l10n.toolbarShapeTooltip));
        await c.tester.tap(find.text(c.l10n.canvasShapeRect).last);
        await settle(c, 3);
        noteTarget(c, 'shapeRect');
        c.notes['shapeRect.layerBeforeDrag'] = c.area.currentLayerId;
        await dragCanvas(c, _shapeDrag);
        c.notes['shapeRect.layerAfterDrag'] = c.area.currentLayerId;
        c.notes['shapeRect.alpha'] = c.snap().alphaAt(
          c.notes['shapeRect.key']! as String,
          285,
          12,
        );
      },
      check: (c, b, a) =>
          expectDrawn(c, 'shapeRect', b, a, point: const Offset(285, 12)),
      lastingCheck: (c, b, a) =>
          expectStillDrawn(c, 'shapeRect', a, const Offset(285, 12)),
    ),
    _Op(
      'addLayer',
      (c) async {
        c.notes['addLayer.frame'] = c.area.currentFrame;
        c.notes['addLayer.ids'] = {
          for (final l in c.service.layersOf(
            c.id,
            c.sceneId,
            c.area.currentFrame,
          ))
            l.id,
        };
        await openLayerPanel(c);
        final addLayer = find.descendant(
          of: find.byType(LayerPanel),
          matching: find.byTooltip(c.l10n.layerPanelNewLayerButton),
        );
        await c.tester.ensureVisible(addLayer.first);
        await c.tester.pump();
        await c.tester.tap(addLayer.first);
        await settle(c, 3);
        await closePanel(c, LayerPanel);
      },
      check: (c, b, a) {
        final frame = c.notes['addLayer.frame']! as int;
        final before = c.notes['addLayer.ids']! as Set<String>;
        final added = c.service
            .layersOf(c.id, c.sceneId, frame)
            .where((l) => !before.contains(l.id))
            .toList();
        if (added.length != 1) {
          c.problem('adding a layer added ${added.length}');
          return;
        }
        c.notes['addLayer.id'] = added.single.id;
        if (c.area.currentLayerId != added.single.id) {
          c.problem('the added layer is not the current one');
        }
      },
      lastingCheck: (c, b, a) {
        final added = c.notes['addLayer.id'] as String?;
        if (added == null) return;
        if (c.layerOf(c.notes['addLayer.frame']! as int, added) == null) {
          c.problem('the added layer is gone');
        }
      },
    ),
    _Op(
      'switchLayer',
      (c) async {
        c.notes['switchLayer.done'] = false;
        await openLayerPanel(c);
        final row = find.descendant(
          of: find.byType(LayerPanel),
          matching: find.byKey(ValueKey(c.lowerLayerId)),
        );
        if (row.evaluate().isEmpty) {
          c.log.add('switchLayer: the lower layer is not on this frame');
        } else {
          final name = find.descendant(
            of: row.first,
            matching: find.text('下塗り'),
          );
          await c.tester.ensureVisible(name.first);
          await c.tester.pump();
          await c.tester.tap(name.first);
          await settle(c, 3);
          c.notes['switchLayer.done'] = true;
        }
        await closePanel(c, LayerPanel);
      },
      check: (c, b, a) {
        if (c.notes['switchLayer.done'] != true) return;
        if (c.area.currentLayerId != c.lowerLayerId) {
          c.problem('choosing 下塗り did not make it current');
        }
        if (a.differences(b).isNotEmpty) {
          c.problem('choosing a layer changed the work: ${a.differences(b)}');
        }
      },
      lastingCheck: (c, b, a) {
        if (c.notes['switchLayer.done'] != true) return;
        if (c.area.currentFrame == 0 &&
            c.layerOf(0, c.lowerLayerId) != null &&
            c.area.currentLayerId != c.lowerLayerId) {
          c.problem(
            'the chosen layer 下塗り is no longer the current one '
            '(now ${c.currentLayer?.name})',
          );
        }
      },
      lostBy: {'addLayer', 'copyPaste', 'undo', 'twoFingerUndo'},
      undoable: false,
    ),
    _Op(
      'hideLayer',
      (c) async {
        final id = c.area.currentLayerId!;
        c.notes['hideLayer.id'] = id;
        c.notes['hideLayer.frame'] = c.area.currentFrame;
        c.notes['hideLayer.was'] = c.currentLayer?.isVisible;
        await openLayerPanel(c);
        final row = find.descendant(
          of: find.byType(LayerPanel),
          matching: find.byKey(ValueKey(id)),
        );
        final eye = row.evaluate().isEmpty
            ? find.byIcon(Icons.visibility_off)
            : find.descendant(
                of: row.first,
                matching: find.byIcon(Icons.visibility),
              );
        if (row.evaluate().isEmpty || eye.evaluate().isEmpty) {
          c.log.add('hideLayer: the current layer is not shown');
        } else {
          await c.tester.ensureVisible(eye.first);
          await c.tester.pump();
          await c.tester.tap(eye.first);
          await settle(c, 3);
        }
        await closePanel(c, LayerPanel);
      },
      check: (c, b, a) {
        final layer = c.layerOf(
          c.notes['hideLayer.frame']! as int,
          c.notes['hideLayer.id']! as String,
        );
        if (c.notes['hideLayer.was'] == true && layer?.isVisible != false) {
          c.problem('the layer was not hidden');
        }
      },
      lastingCheck: (c, b, a) {
        final layer = c.layerOf(
          c.notes['hideLayer.frame']! as int,
          c.notes['hideLayer.id']! as String,
        );
        if (c.notes['hideLayer.was'] == true && layer?.isVisible == true) {
          c.problem('the hidden layer is shown again');
        }
      },
      lostBy: {'hideLayer'},
    ),
    _Op(
      'lockLayer',
      (c) async {
        final id = c.area.currentLayerId!;
        c.notes['lockLayer.id'] = id;
        c.notes['lockLayer.frame'] = c.area.currentFrame;
        c.notes['lockLayer.was'] = c.currentLayer?.isLocked;
        await openLayerPanel(c);
        final frame = c.notes['lockLayer.frame']! as int;
        final target = !(c.notes['lockLayer.was'] as bool? ?? false);
        c.notes['lockLayer.target'] = target;
        bool reached() => c.layerOf(frame, id)?.isLocked == target;
        if (c.desktop) {
          // ドックでは⋮シートにロックのスイッチは無く、上部
          // インスペクタのボタンが入口。
          final toggle = find.byKey(const ValueKey('pcInspectorLayerLock'));
          for (var attempt = 0; attempt < 4 && !reached(); attempt++) {
            if (toggle.evaluate().isEmpty) {
              await settle(c, 3);
              continue;
            }
            await c.tester.ensureVisible(toggle.first);
            await c.tester.pump();
            await waitHittable(c, toggle.first);
            await c.tester.tap(toggle.first);
            await settle(c, 3);
          }
        } else {
          final menu = find.byKey(ValueKey('canvasLayerMenu_$id'));
          final lock = find.widgetWithText(
            SwitchListTile,
            c.l10n.layerPanelLockLabel,
          );
          for (var attempt = 0; attempt < 4 && !reached(); attempt++) {
            if (lock.evaluate().isEmpty) {
              final sheetOpen = find
                  .byKey(const ValueKey('layerOptionsRename'))
                  .evaluate()
                  .isNotEmpty;
              if (!sheetOpen && menu.evaluate().isNotEmpty) {
                await c.tester.ensureVisible(menu.first);
                await c.tester.pump();
                await waitHittable(c, menu.first);
                await c.tester.tap(menu.first);
              }
              await settle(c, 3);
              continue;
            }
            await c.tester.ensureVisible(lock.first);
            await c.tester.pump();
            await waitHittable(c, lock.first);
            await c.tester.tap(lock.first);
            await settle(c, 3);
          }
          if (!reached() &&
              find
                  .byKey(const ValueKey('layerOptionsRename'))
                  .evaluate()
                  .isNotEmpty) {
            await c.tester.tapAt(const Offset(195, 60));
            await settle(c, 3);
          }
        }
        if (!reached()) {
          c.log.add(
            'lockLayer: still not ${target ? 'locked' : 'unlocked'} '
            '(desktop ${c.desktop})',
          );
        }
        await closePanel(c, LayerPanel);
      },
      check: (c, b, a) {
        final layer = c.layerOf(
          c.notes['lockLayer.frame']! as int,
          c.notes['lockLayer.id']! as String,
        );
        final target = c.notes['lockLayer.target'] as bool?;
        if (target != null && layer?.isLocked != target) {
          c.problem('the layer was not ${target ? 'locked' : 'unlocked'}');
        }
      },
      lastingCheck: (c, b, a) {
        final layer = c.layerOf(
          c.notes['lockLayer.frame']! as int,
          c.notes['lockLayer.id']! as String,
        );
        final target = c.notes['lockLayer.target'] as bool?;
        if (target != null && layer != null && layer.isLocked != target) {
          c.problem('the layer did not stay ${target ? 'locked' : 'unlocked'}');
        }
      },
      lostBy: {'lockLayer'},
    ),
    _Op(
      'reorderLayer',
      (c) async {
        c.notes['reorderLayer.single'] = false;
        final id = c.area.currentLayerId!;
        c.notes['reorderLayer.id'] = id;
        c.notes['reorderLayer.frame'] = c.area.currentFrame;
        c.notes['reorderLayer.order'] = [
          for (final l in c.service.layersOf(
            c.id,
            c.sceneId,
            c.area.currentFrame,
          ))
            l.id,
        ];
        await openLayerPanel(c);
        final row = find.descendant(
          of: find.byType(LayerPanel),
          matching: find.byKey(ValueKey(id)),
        );
        if (row.evaluate().isEmpty) {
          c.log.add('reorderLayer: the current layer is not shown');
          c.notes['reorderLayer.single'] = true;
          await closePanel(c, LayerPanel);
          return;
        }
        final order = c.notes['reorderLayer.order']! as List<String>;
        if (order.length < 2) {
          c.log.add('reorderLayer: one layer on this frame');
          c.notes['reorderLayer.single'] = true;
          await closePanel(c, LayerPanel);
          return;
        }
        List<String> orderNow() => [
          for (final l in c.service.layersOf(
            c.id,
            c.sceneId,
            c.notes['reorderLayer.frame']! as int,
          ))
            l.id,
        ];
        for (
          var attempt = 0;
          attempt < 4 && listEquals(orderNow(), order);
          attempt++
        ) {
          await c.tester.ensureVisible(row.first);
          await c.tester.pump();
          final handle = find.descendant(
            of: row.first,
            matching: find.byIcon(Icons.drag_handle),
          );
          if (handle.evaluate().isEmpty) {
            await settle(c, 3);
            continue;
          }
          await waitHittable(c, handle.first);
          final start = c.tester.getCenter(handle.first);
          final rowHeight = c.tester.getSize(row.first).height;
          // Up when it is the bottom row, down otherwise.
          final down = orderNow().last != id;
          final gesture = await c.tester.startGesture(
            start,
            kind: PointerDeviceKind.mouse,
            buttons: kPrimaryMouseButton,
          );
          await c.tester.pump(const Duration(milliseconds: 100));
          for (var i = 1; i <= 12; i++) {
            await gesture.moveTo(
              start + Offset(0, (down ? 1 : -1) * rowHeight * 1.6 * i / 12),
            );
            await c.tester.pump(const Duration(milliseconds: 32));
          }
          // 隙間が開いて挿入位置が確定するまで保持してから離す。
          await c.tester.pump(const Duration(milliseconds: 300));
          await gesture.up();
          await settle(c, 4);
        }
        if (listEquals(orderNow(), order)) {
          c.log.add(
            'reorderLayer: order still $order, '
            'row rect ${c.tester.getRect(row.first)}',
          );
        }
        await closePanel(c, LayerPanel);
      },
      check: (c, b, a) {
        final frame = c.notes['reorderLayer.frame']! as int;
        final order = [
          for (final l in c.service.layersOf(c.id, c.sceneId, frame)) l.id,
        ];
        if (c.notes['reorderLayer.single'] != true &&
            listEquals(order, c.notes['reorderLayer.order'] as List<String>)) {
          c.problem('dragging the layer\'s handle did not reorder the layers');
        }
        if (c.area.currentLayerId != c.notes['reorderLayer.id']) {
          c.problem('reordering changed the current layer');
        }
      },
    ),
    _Op(
      'addFrame',
      (c) async {
        await reachToolbar(c);
        final add = find.byKey(const ValueKey('frameStripAddCell'));
        await revealFrameCell(c, add);
        await settle(c, 3);
        c.notes['addFrame.count'] = c.service.frameCount(c.id, c.sceneId);
        c.notes['addFrame.current'] = c.area.currentFrame;
        c.notes['addFrame.addRect'] = add.evaluate().isEmpty
            ? null
            : c.tester.getRect(add.first);
        c.notes['addFrame.addHittable'] = add.hitTestable().evaluate().length;
        await waitHittable(c, add.first);
        await c.tester.tap(add.first);
        await settle(c, 4);
      },
      check: (c, b, a) {
        if (a.frameCount != (c.notes['addFrame.count']! as int) + 1) {
          c.problem('adding a frame made ${a.frameCount} frames');
        }
        if (c.area.currentFrame != c.notes['addFrame.current']) {
          c.problem(
            'adding a frame changed the current frame '
            '(${c.notes['addFrame.current']} -> ${c.area.currentFrame}, '
            'count ${c.notes['addFrame.count']} -> ${a.frameCount}, '
            'add cell ${c.notes['addFrame.addRect']}, '
            'hittable ${c.notes['addFrame.addHittable']})',
          );
        }
      },
      lastingCheck: (c, b, a) {
        if (a.frameCount < (c.notes['addFrame.count']! as int) + 1) {
          c.problem('the added frame is gone');
        }
      },
    ),
    _Op(
      'switchFrame',
      (c) async {
        await reachToolbar(c);
        final cell = find.byKey(const ValueKey('frameStripCell1'));
        await revealFrameCell(c, cell);
        await c.tester.tap(cell.first);
        await settle(c, 4);
      },
      check: (c, b, a) {
        // A held cell chooses the drawing it shows.
        final expected = c.service.drawnFrameIndex(c.id, c.sceneId, 1);
        if (c.area.currentFrame != expected) {
          c.problem('tapping frame 2 left frame ${c.area.currentFrame + 1}');
        }
        if (a.differences(b).isNotEmpty) {
          c.problem('choosing a frame changed the work: ${a.differences(b)}');
        }
      },
      undoable: false,
    ),
    _Op(
      'duplicateFrame',
      (c) async {
        await reachToolbar(c);
        c.notes['duplicateFrame.count'] = c.service.frameCount(c.id, c.sceneId);
        // A drawing held for several cells is copied with its hold.
        c.notes['duplicateFrame.hold'] = c.service.frameHold(
          c.id,
          c.sceneId,
          0,
        );
        final cell = find.byKey(const ValueKey('frameStripCell0'));
        if (!await openFrameMenu(
          c,
          cell,
          const Key('frameStripMenuDuplicate'),
        )) {
          return;
        }
        await c.tester.tap(find.byKey(const Key('frameStripMenuDuplicate')));
        await settle(c, 4);
      },
      check: (c, b, a) {
        final hold = c.notes['duplicateFrame.hold']! as int;
        if (a.frameCount != (c.notes['duplicateFrame.count']! as int) + hold) {
          c.problem('duplicating a frame made ${a.frameCount} frames');
        }
        if (c.area.currentFrame != hold) {
          c.problem(
            'after duplicating frame 1 the current frame is '
            '${c.area.currentFrame + 1}, not the copy',
          );
        }
        if (c.service.frameHold(c.id, c.sceneId, hold) != hold) {
          c.problem('the copy is not held for $hold cells');
        }
        final f0 = c.service.layersOf(c.id, c.sceneId, 0);
        final f1 = c.service.layersOf(c.id, c.sceneId, hold);
        if (f0.length != f1.length) {
          c.problem(
            'the copied frame has ${f1.length} layers, not ${f0.length}',
          );
        } else {
          for (var i = 0; i < f0.length; i++) {
            final p0 = a.tiles[c.keyOf(0, f0[i].id)] ?? const {};
            final p1 = a.tiles[c.keyOf(hold, f1[i].id)] ?? const {};
            if (p0.length != p1.length ||
                p0.keys.any((k) => !listEquals(p0[k], p1[k]))) {
              c.problem('layer ${i + 1} of the copied frame differs');
            }
          }
        }
      },
      lastingCheck: (c, b, a) {
        if (a.frameCount < (c.notes['duplicateFrame.count']! as int) + 1) {
          c.problem('the copied frame is gone');
        }
      },
    ),
    _Op(
      'holdFrame',
      (c) async {
        await reachToolbar(c);
        c.notes['holdFrame.count'] = c.service.frameCount(c.id, c.sceneId);
        c.notes['holdFrame.hold'] = c.service.frameHold(c.id, c.sceneId, 0);
        final cell = find.byKey(const ValueKey('frameStripCell0'));
        if (!await openFrameMenu(c, cell, const Key('frameStripMenuHold'))) {
          return;
        }
        await c.tester.tap(find.byKey(const Key('frameStripMenuHold')));
        await settle(c, 3);
        final dialog = find.byType(AlertDialog);
        await c.tester.tap(find.byKey(const Key('frameStripHoldShift')));
        await c.tester.pump();
        await c.tester.tap(
          find.descendant(of: dialog, matching: find.byIcon(Icons.add)),
        );
        await c.tester.pump();
        await c.tester.tap(
          find.descendant(of: dialog, matching: find.byType(FilledButton)),
        );
        await settle(c, 4);
      },
      check: (c, b, a) {
        final hold = (c.notes['holdFrame.hold']! as int) + 1;
        if (a.frameCount != (c.notes['holdFrame.count']! as int) + 1) {
          c.problem('holding frame 1 one cell longer made ${a.frameCount}');
        }
        if (c.service.frameHold(c.id, c.sceneId, 0) != hold) {
          c.problem(
            'frame 1 is held for '
            '${c.service.frameHold(c.id, c.sceneId, 0)} cells, not $hold',
          );
        }
        // The held cell shows frame 1's drawing, read from frame 1.
        for (final layer in c.service.layersOf(c.id, c.sceneId, 0)) {
          if (c.keyOf(hold - 1, layer.id) != c.keyOf(0, layer.id)) {
            c.problem('the held cell reads ${c.keyOf(hold - 1, layer.id)}');
          }
        }
        if (c.service.drawnFrameIndex(c.id, c.sceneId, c.area.currentFrame) !=
            c.area.currentFrame) {
          c.problem('the canvas is on a held cell');
        }
      },
      lastingCheck: (c, b, a) {
        if (c.service.frameHold(c.id, c.sceneId, 0) < 2 &&
            a.frameCount > (c.notes['holdFrame.count']! as int)) {
          c.problem('frame 1 is no longer held');
        }
      },
    ),
    _Op(
      'undo',
      (c) async {
        c.notes['undo.count'] = c.undo.undoCount;
        await c.tester.tap(canvasTopBarButton(Icons.undo));
        await settle(c, 4);
      },
      check: (c, b, a) {
        final was = c.notes['undo.count']! as int;
        if (was > 0 && c.undo.undoCount != was - 1) {
          c.problem(
            '取り消し did not take back a step ($was → ${c.undo.undoCount})',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'twoFingerUndo',
      (c) async {
        c.notes['twoFingerUndo.count'] = c.undo.undoCount;
        c.notes['twoFingerUndo.redo'] = c.undo.redoCount;
        // Two fingers where nothing (the selection's window) lies over the
        // canvas.
        var at = const Offset(160, 90);
        for (final p in const [
          Offset(160, 90),
          Offset(160, 40),
          Offset(240, 40),
          Offset(80, 40),
        ]) {
          if (hitsCanvas(c, toScreen(c, p - const Offset(30, 0))) &&
              hitsCanvas(c, toScreen(c, p + const Offset(30, 0)))) {
            at = p;
            break;
          }
        }
        final f1 = await c.tester.startGesture(
          toScreen(c, at - const Offset(30, 0)),
          kind: PointerDeviceKind.touch,
        );
        await c.tester.pump(const Duration(milliseconds: 20));
        final f2 = await c.tester.startGesture(
          toScreen(c, at + const Offset(30, 0)),
          kind: PointerDeviceKind.touch,
        );
        await c.tester.pump(const Duration(milliseconds: 40));
        await f1.up();
        await f2.up();
        await settle(c, 4);
      },
      check: (c, b, a) {
        final was = c.notes['twoFingerUndo.count']! as int;
        final redo = c.notes['twoFingerUndo.redo']! as int;
        if (was > 0 &&
            (c.undo.undoCount != was - 1 || c.undo.redoCount != redo + 1)) {
          c.problem(
            'a two-finger tap (取り消し) did not take back one step '
            '(undo $was → ${c.undo.undoCount}, redo $redo → '
            '${c.undo.redoCount})',
          );
        }
        if (was == 0 && a.differences(b).isNotEmpty) {
          c.problem(
            'a two-finger tap with nothing to undo changed the work: '
            '${a.differences(b)}',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'redo',
      (c) async {
        c.notes['redo.count'] = c.undo.redoCount;
        await c.tester.tap(canvasTopBarButton(Icons.redo));
        await settle(c, 4);
      },
      check: (c, b, a) {
        final was = c.notes['redo.count']! as int;
        if (was > 0 && c.undo.redoCount != was - 1) {
          c.problem('やり直し did not redo a step ($was → ${c.undo.redoCount})');
        }
      },
      undoable: false,
    ),
    _Op(
      'filterApply',
      (c) async {
        noteTarget(c, 'filterApply');
        // A selection keeps the filter inside it (it may hold nothing).
        c.notes['filterApply.inSelection'] = _invertEnabled();
        await openEditMenuItem(c, 'filter');
        if (find.byType(FilterPanel).evaluate().isEmpty) {
          c.problem('the filter panel did not open');
          return;
        }
        await pickFilterCard(c.tester, 'Filter0001');
        await settle(c, 4);
        // Use the button's stable key. An icon lookup can match a
        // selected/offstage filter-card checkmark before the actual Apply
        // button, producing a tap on a non-interactive widget.
        final apply = find.byKey(const ValueKey('filter-apply-button'));
        if (apply.evaluate().isNotEmpty) {
          await c.tester.ensureVisible(apply.first);
          await c.tester.pump();
          await waitHittable(c, apply.first);
        }
        final tappableApply = apply.hitTestable();
        if (tappableApply.evaluate().isEmpty) {
          c.log.add('filterApply: 適用 is disabled or not visible');
        } else {
          await c.tester.tap(tappableApply.first);
          await settle(c, 14);
        }
        await closeFilter(c);
      },
      check: (c, b, a) {
        final key = c.notes['filterApply.key']! as String;
        final changed = a.changedKeys(b);
        if (changed.difference({key}).isNotEmpty) {
          c.problem('the filter changed other layers than $key: $changed');
        }
        if (c.notes['filterApply.refused'] == true && changed.isNotEmpty) {
          c.problem(
            'the filter changed a layer that refuses editing: $changed',
          );
        }
        if (c.notes['filterApply.refused'] != true &&
            c.notes['filterApply.inSelection'] != true &&
            b.tiles.containsKey(key) &&
            !changed.contains(key)) {
          c.problem('applying a blur did not change the current layer $key');
        }
      },
    ),
    _Op(
      'filterCancel',
      (c) async {
        await openEditMenuItem(c, 'filter');
        if (find.byType(FilterPanel).evaluate().isEmpty) {
          c.problem('the filter panel did not open');
          return;
        }
        await pickFilterCard(c.tester, 'Filter0001');
        await settle(c, 6);
        await closeFilter(c);
      },
      check: (c, b, a) {
        if (a.differences(b).isNotEmpty) {
          c.problem(
            'closing a filter unapplied changed the work: '
            '${a.differences(b)}',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'colour',
      (c) async {
        await reachToolbar(c);
        final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
        final panel = find.byType(ColorPickerPanel);
        final field = find.descendant(
          of: panel,
          matching: find.byType(TextField),
        );
        // 色見本はトグル。ドックでは最初から開いていることがあるので、
        // 欄が見えていないときだけ押す（開いているのに押すと閉じる）。
        // Linux e2e #355/#356 の
        // textPlace>eyedropper>filterCancel>colour>… では、フィルターを
        // 閉じてスポイトの配置（色の窓だけ表示）に戻っても欄が出な
        // かった。ドックの色の窓はカラーサークル／スライダーのタブ制
        // で、HEX欄はスライダータブ側にしか無い（color_picker_panel
        // .dart。既定はサークル側で、タブはアプリを閉じるまで覚える
        // ので、前にスライダー側へ替えた実行では最初から欄が出て
        // 通っていた）。窓があるのに欄が無いのはこの形で、実ユーザー
        // は窓左上のタブ切替（color-picker-tab-toggle）を押す。
        // 欄が出ないほかの状態も押し方が違う：
        //  - フィルターの窓が閉じ切れていない（左ドックがフィルター
        //    用の配置のまま。先にフィルターを閉じる）
        //  - 色の窓がドックで畳まれている（本文が作られず欄が無い。
        //    色見本を押すと閉じてしまうので、畳まれた窓の印を押して
        //    開く）
        //  - 色見本の押下がアリーナで取りこぼされる（バケツと同じ形。
        //    同じタップを繰り返さず、マウスの主ボタンと交互に押す）
        // 状態を確かめてから、その状態に合った持ち替え方をする。
        final tabToggle = find.descendant(
          of: panel,
          matching: find.byKey(const ValueKey('color-picker-tab-toggle')),
        );
        String state() =>
            'tool ${c.area.currentTool}, '
            'panel ${panel.evaluate().length}'
            '/${find.byType(ColorPickerPanel, skipOffstage: false).evaluate().length} offstage-incl, '
            'field ${field.evaluate().length}, '
            'tabToggle ${tabToggle.evaluate().length}'
            '/${tabToggle.hitTestable().evaluate().length} hittable, '
            'expand ${find.byKey(const ValueKey('dockExpand-colorPicker')).evaluate().length}, '
            'filter ${find.byType(FilterPanel).evaluate().length}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'sheets ${find.byType(BottomSheet).evaluate().length}';
        var swatchTries = 0;
        var expandTries = 0;
        var toggleTries = 0;
        for (
          var attempt = 0;
          attempt < 8 && field.evaluate().isEmpty;
          attempt++
        ) {
          c.log.add('colour: attempt ${attempt + 1}, ${state()}');
          // 畳まれた色の窓は、その印を押して開く。
          final expand = find.byKey(const ValueKey('dockExpand-colorPicker'));
          if (expand.evaluate().isNotEmpty) {
            await c.tester.ensureVisible(expand.first);
            await c.tester.pump();
            await waitHittable(c, expand.first);
            if (expand.hitTestable().evaluate().isNotEmpty) {
              c.log.add('colour: expanding the folded colour window');
              await pressFinder(c, expand.hitTestable().first, expandTries++);
              await settle(c, 4);
              continue;
            }
            c.log.add('colour: the folded colour window is not hittable');
          }
          // フィルターの窓が残っていれば先に閉じる（閉じると今の
          // ツールの配置に戻り、色の窓が最初から出ることがある）。
          if (c.desktop && find.byType(FilterPanel).evaluate().isNotEmpty) {
            c.log.add('colour: the filter window is still open; closing it');
            await closeFilter(c);
            await settle(c, 3);
            continue;
          }
          // 窓はあるのに欄が無いときはカラーサークルのタブ側にいる。
          // 色見本を押すと窓自体が閉じてしまうので、窓のタブ切替を
          // 押してスライダー側（HEX欄のある側）へ替える。
          if (tabToggle.evaluate().isNotEmpty) {
            await c.tester.ensureVisible(tabToggle.first);
            await c.tester.pump();
            await waitHittable(c, tabToggle.first);
            if (tabToggle.hitTestable().evaluate().isNotEmpty) {
              final rect = c.tester.getRect(tabToggle.first);
              c.log.add(
                'colour: switching the colour window to the sliders '
                'tab, toggle $rect, hit ${hitPathAt(c, rect.center)}',
              );
              await pressFinder(
                c,
                tabToggle.hitTestable().first,
                toggleTries++,
              );
              await settle(c, 4);
              continue;
            }
            c.log.add('colour: the tab toggle is not hittable');
            await settle(c, 3);
            continue;
          }
          // 窓はあるのに欄もタブ切替も無いときは、色見本を押すと窓
          // 自体が閉じてしまう。見える所まで送って待つ。
          if (panel.evaluate().isNotEmpty) {
            c.log.add('colour: panel present but no field; revealing it');
            await c.tester.ensureVisible(panel.first);
            await c.tester.pump();
            await settle(c, 4);
            continue;
          }
          if (swatch.evaluate().isEmpty) {
            c.log.add('colour: no colour swatch in the toolbar');
            await settle(c, 3);
            continue;
          }
          await c.tester.ensureVisible(swatch);
          await c.tester.pump();
          await waitHittable(c, swatch);
          final rect = c.tester.getRect(swatch);
          c.log.add(
            'colour: pressing the swatch $rect hittable '
            '${swatch.hitTestable().evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}',
          );
          await pressFinder(c, swatch, swatchTries++);
          await settle(c, 3);
        }
        if (field.evaluate().isEmpty) {
          c.problem('the colour picker did not open (${state()})');
          return;
        }
        for (
          var attempt = 0;
          attempt < 3 && c.brushes.currentColor.toARGB32() != _picked;
          attempt++
        ) {
          await c.tester.ensureVisible(field.first);
          await c.tester.pump();
          await waitHittable(c, field.first);
          c.log.add(
            'colour: entering 2060FF (attempt ${attempt + 1}), '
            'colour ${c.brushes.currentColor}, '
            'field hittable ${field.hitTestable().evaluate().length}, '
            '${state()}',
          );
          await c.tester.enterText(field.first, '2060FF');
          await c.tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(c, 3);
        }
        await closePanel(c, ColorPickerPanel);
      },
      check: (c, b, a) {
        if (c.brushes.currentColor.toARGB32() != _picked) {
          c.problem('the colour is ${c.brushes.currentColor}, not #2060FF');
        }
      },
      lastingCheck: (c, b, a) {
        if (c.brushes.currentColor.toARGB32() != _picked) {
          c.problem('the chosen colour is now ${c.brushes.currentColor}');
        }
      },
      undoable: false,
      lostBy: {'eyedropper', 'eyedropperPaper'},
    ),
    _Op(
      'eyedropper',
      (c) async {
        await tapToolbar(c, find.byIcon(Icons.colorize));
        await tapCanvas(c, _barRect.center);
        c.notes['eyedropper.frame'] = c.area.currentFrame;
      },
      check: (c, b, a) {
        final expected = c.notes['shown.${_barRect.center}'] as int?;
        final got = c.brushes.currentColor.toARGB32();
        if (expected != null && got != expected) {
          c.problem(
            'the eyedropper took #${got.toRadixString(16)}, the canvas shows '
            '#${expected.toRadixString(16)} there',
          );
        }
      },
      undoable: false,
      lostBy: {'colour'},
    ),
    _Op(
      'eyedropperPaper',
      (c) async {
        await tapToolbar(c, find.byIcon(Icons.colorize));
        await tapCanvas(c, const Offset(300, 170));
      },
      check: (c, b, a) {
        final got = c.brushes.currentColor.toARGB32();
        if (got != 0xFFFFFFFF) {
          c.problem(
            'the eyedropper on the white paper took '
            '#${got.toRadixString(16).padLeft(8, '0')}, not the white the '
            'canvas shows (a transparent colour makes the pen an eraser)',
          );
        }
      },
      undoable: false,
      lostBy: {'colour', 'eyedropper'},
    ),
    _Op(
      'brushSwitch',
      (c) async {
        await reachToolbar(c);
        final current = c.brushes.currentBrush?.id;
        final other =
            c.brushes.brushes
                .where((b) => b.id != current && b.name.contains('丸'))
                .firstOrNull ??
            c.brushes.brushes.firstWhere((b) => b.id != current);
        c.notes['brushSwitch.to'] = other.id;
        // ペンボタンの長押し（と右クリック）はブラシ窓のトグルで、
        // 開く操作ではない。PCのペンの配置では色・ブラシ・太さの窓が
        // 最初から開いている（settings_service.dart の既定構成）ので、
        // 無条件に長押しすると開いていた窓を閉じてしまう。Linux e2e
        // #356 の duplicateFrame>brushSwitch>… はこの形で、タブも行も
        // 無かった（消しゴムの後の2回目は窓が閉じていたので長押しで
        // 開いて通った）。実ユーザーの持ち替え方を、状態を確かめながら
        // 使う：行が押せればその行、窓が畳まれていればその印、トーン／
        // スタンプのタブならブラシのタブ、一覧の外なら一覧を送る、
        // 窓自体が無ければペンへ持ち替える→長押し→右クリック→マウス
        // で押し続ける、の順に開く。トグルは窓が無いときだけ押す。
        final panel = find.byType(PenSubToolPanel);
        final brushTab = find.byTooltip(c.l10n.penSubToolTabBrush);
        final row = find.descendant(
          of: find.byType(BrushPanel),
          matching: find.byKey(ValueKey(other.id)),
        );
        final expand = find.byKey(const ValueKey('dockExpand-penSubTool'));
        String state() =>
            'tool ${c.area.currentTool}, '
            'brush ${c.brushes.currentBrush?.id}, '
            'panel ${panel.evaluate().length}'
            '/${find.byType(PenSubToolPanel, skipOffstage: false).evaluate().length} offstage-incl, '
            'brushPanel ${find.byType(BrushPanel).evaluate().length}, '
            'tab ${brushTab.evaluate().length}'
            '/${brushTab.hitTestable().evaluate().length} hittable, '
            'row ${row.evaluate().length}'
            '/${row.hitTestable().evaluate().length} hittable, '
            'expand ${expand.evaluate().length}, '
            'snackbars ${find.byType(SnackBar).evaluate().length}, '
            'sheets ${find.byType(BottomSheet).evaluate().length}';
        var route = 0;
        var rowTries = 0;
        var tabTries = 0;
        var expandTries = 0;
        var listScrolls = 0;
        for (
          var attempt = 0;
          attempt < 12 && c.brushes.currentBrush?.id != other.id;
          attempt++
        ) {
          c.log.add(
            'brushSwitch to ${other.id} (${other.name}): '
            'attempt ${attempt + 1}, ${state()}',
          );
          // 行が押せれば選ぶ。行の真ん中ではなく題のあたりを押す
          // （狭い幅ではお気に入り・メニューが真ん中を占める）。
          if (row.hitTestable().evaluate().isNotEmpty) {
            final rowRect = c.tester.getRect(row.hitTestable().first);
            final at = Offset(rowRect.left + 16, rowRect.top + 16);
            c.log.add(
              'brushSwitch: pressing the row $rowRect at $at, '
              'hit ${hitPathAt(c, at)}',
            );
            if ((rowTries++).isEven) {
              await c.tester.tapAt(at);
            } else {
              final gesture = await c.tester.startGesture(
                at,
                kind: PointerDeviceKind.mouse,
                buttons: kPrimaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 30));
              await gesture.up();
            }
            await settle(c, 3);
            continue;
          }
          // 行はあるのに押せない（ドックのスクロールの外・通知の下）。
          // 見える所まで送って待つ。
          if (row.evaluate().isNotEmpty) {
            await c.tester.ensureVisible(row.first);
            await c.tester.pump();
            await waitHittable(c, row.first);
            if (row.hitTestable().evaluate().isEmpty) {
              final rowRect = c.tester.getRect(row.first);
              c.log.add(
                'brushSwitch: the row $rowRect is still not hittable, '
                'hit ${hitPathAt(c, rowRect.center)}',
              );
              await settle(c, 3);
            }
            continue;
          }
          // 畳まれた窓は、その印を押して開く。
          if (expand.evaluate().isNotEmpty) {
            await c.tester.ensureVisible(expand.first);
            await c.tester.pump();
            await waitHittable(c, expand.first);
            if (expand.hitTestable().evaluate().isNotEmpty) {
              c.log.add('brushSwitch: expanding the folded brush window');
              await pressFinder(c, expand.hitTestable().first, expandTries++);
              await settle(c, 4);
              continue;
            }
            c.log.add('brushSwitch: the folded brush window is not hittable');
            await settle(c, 3);
            continue;
          }
          if (panel.evaluate().isNotEmpty) {
            if (find.byType(BrushPanel).evaluate().isEmpty) {
              // トーン／スタンプのタブ側にいる。ブラシのタブへ替える
              // （タブは名前が入らない幅ではアイコンだけだが、吹き出し
              // の名前は常にある）。
              if (brushTab.evaluate().isNotEmpty) {
                await c.tester.ensureVisible(brushTab.first);
                await c.tester.pump();
                await waitHittable(c, brushTab.first);
              }
              if (brushTab.hitTestable().evaluate().isNotEmpty) {
                c.log.add('brushSwitch: pressing the Brush tab');
                await pressFinder(c, brushTab.hitTestable().first, tabTries++);
                await settle(c, 3);
                continue;
              }
              c.log.add('brushSwitch: the Brush tab is not hittable');
              await settle(c, 3);
              continue;
            }
            // ブラシ一覧は遅延構築で、行が一覧の外にあると作られない。
            // 一覧を送って行を出す（下へ、駄目なら上へ）。
            final listScroll = find.descendant(
              of: find.byType(BrushPanel),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            );
            if (listScroll.evaluate().isEmpty) {
              c.log.add('brushSwitch: no brush list to scroll');
              await settle(c, 3);
              continue;
            }
            final delta = (listScrolls++).isEven ? 120.0 : -120.0;
            c.log.add(
              'brushSwitch: scrolling the brush list by $delta '
              'to reveal ${other.name}',
            );
            try {
              await c.tester.scrollUntilVisible(
                row,
                delta,
                scrollable: listScroll.first,
                maxScrolls: 20,
              );
              await c.tester.pump();
            } catch (e) {
              c.log.add('brushSwitch: the list scroll did not reveal it: $e');
            }
            await settle(c, 2);
            continue;
          }
          // 窓自体が無いときだけ開く操作をする。ペンへ持ち替えると
          // ペンの配置で窓が最初から出ることがあり、保存配置で閉じて
          // いれば長押し／右クリックのトグルで開く。
          await reachToolbar(c);
          final target = inToolbar(find.byIcon(Icons.brush)).first;
          await c.tester.ensureVisible(target);
          await c.tester.pump();
          await waitHittable(c, target);
          final rect = c.tester.getRect(target);
          final how = switch (route % 4) {
            0 => 'tap',
            1 => 'long press',
            2 => 'right click',
            _ => 'mouse hold',
          };
          c.log.add(
            'brushSwitch: $how on the pen button $rect '
            'hittable ${target.hitTestable().evaluate().length}, '
            'hit ${hitPathAt(c, rect.center)}',
          );
          switch (route++ % 4) {
            case 0:
              await c.tester.tap(target);
            case 1:
              await c.tester.longPress(target);
            case 2:
              final gesture = await c.tester.startGesture(
                rect.center,
                kind: PointerDeviceKind.mouse,
                buttons: kSecondaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 50));
              await gesture.up();
            default:
              final gesture = await c.tester.startGesture(
                rect.center,
                kind: PointerDeviceKind.mouse,
                buttons: kPrimaryMouseButton,
              );
              await c.tester.pump(const Duration(milliseconds: 700));
              await gesture.up();
          }
          await settle(c, 4);
        }
        if (c.brushes.currentBrush?.id != other.id) {
          c.problem('the brush did not switch to ${other.id} (${state()})');
        }
        if (panel.evaluate().isNotEmpty) {
          await closePanel(c, PenSubToolPanel);
        }
      },
      check: (c, b, a) {
        if (c.brushes.currentBrush?.id != c.notes['brushSwitch.to']) {
          c.problem(
            'the chosen brush is ${c.brushes.currentBrush?.id}, not '
            '${c.notes['brushSwitch.to']}',
          );
        }
      },
      lastingCheck: (c, b, a) {
        if (c.brushes.currentBrush?.id != c.notes['brushSwitch.to']) {
          c.problem('the chosen brush is now ${c.brushes.currentBrush?.id}');
        }
      },
      undoable: false,
    ),
    _Op(
      'brushSize',
      (c) async {
        await choosePen(c);
        final before = c.brushes.currentBrush?.size;
        c.notes['brushSize.before'] = before;
        c.notes['brushSize.brush'] = c.brushes.currentBrush?.id;
        final slider = find.byType(BrushSizeSlider);
        // The summary row's toggle, by its key: after a strength tool
        // (lasso fill) the row shows a speed icon instead of the
        // opacity one, and on a wide screen the sliders start open in
        // their dock window, so only press the toggle when shut. A
        // notice along the bottom can cover the row; wait for it.
        final toggle = find.descendant(
          of: slider,
          matching: find.byKey(const Key('brushSizeSliderToggle')),
        );
        var openedHere = false;
        if (find
            .descendant(of: slider, matching: find.byType(Slider))
            .evaluate()
            .isEmpty) {
          if (toggle.evaluate().isEmpty) {
            await settle(c, 3);
            await choosePen(c);
            await settle(c, 2);
          }
          if (toggle.evaluate().isEmpty &&
              find
                  .descendant(of: slider, matching: find.byType(Slider))
                  .evaluate()
                  .isEmpty) {
            c.problem(
              'the size slider did not open (tool ${c.area.currentTool}, '
              'slider widgets ${slider.evaluate().length}, '
              'toggle ${toggle.evaluate().length})',
            );
            return;
          }
          if (find
              .descendant(of: slider, matching: find.byType(Slider))
              .evaluate()
              .isEmpty) {
            await c.tester.ensureVisible(toggle.first);
            await c.tester.pump();
            await waitHittable(c, toggle.first);
            await c.tester.tap(toggle.first);
            await settle(c, 2);
            openedHere = true;
          }
        }
        final bar = find.descendant(of: slider, matching: find.byType(Slider));
        if (bar.evaluate().isEmpty) {
          c.problem(
            'the size slider did not open (tool ${c.area.currentTool}, '
            'slider widgets ${slider.evaluate().length}, '
            'toggle ${toggle.evaluate().length}, '
            'toggle hittable ${toggle.hitTestable().evaluate().length})',
          );
          return;
        }
        final rect = c.tester.getRect(bar.first);
        // Another size than the one it has (a second change is a change too).
        var share =
            ((c.notes['brushSize.before'] as double? ?? 5) - 5).abs() < 0.01
            ? 0.03
            : 0.07;
        // In a chain the same brush may already have the size this place
        // gives (an earlier brushSize): take the other place.
        final lastShare = c.notes['brushSize.share'] as double?;
        if (lastShare != null &&
            c.notes['brushSize.after'] == before &&
            lastShare == share) {
          share = share == 0.07 ? 0.03 : 0.07;
        }
        c.notes['brushSize.share'] = share;
        await c.tester.tapAt(
          Offset(rect.left + rect.width * share, rect.center.dy),
        );
        await settle(c, 2);
        if (openedHere && toggle.evaluate().isNotEmpty) {
          await waitHittable(c, toggle.first);
          await c.tester.tap(toggle.first);
          await settle(c, 2);
        }
        c.notes['brushSize.after'] = c.brushes.currentBrush?.size;
      },
      check: (c, b, a) {
        final before = c.notes['brushSize.before'] as double?;
        final after = c.notes['brushSize.after'] as double?;
        if (before == after) {
          c.problem(
            'changing the size with the pen did not change the pen\'s '
            'brush ${c.notes['brushSize.brush']} ($before → $after)',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'pinchZoom',
      (c) async {
        c.notes['pinchZoom.view'] = viewTransform(c).clone();
        c.notes['pinchZoom.undo'] = c.undo.undoCount;
        // Where nothing (the selection's window) lies over the canvas.
        var center = toScreen(c, const Offset(160, 90));
        for (final p in const [
          Offset(160, 90),
          Offset(160, 40),
          Offset(240, 40),
          Offset(80, 40),
          Offset(160, 150),
        ]) {
          final s = toScreen(c, p);
          if (hitsCanvas(c, s - const Offset(60, 0)) &&
              hitsCanvas(c, s + const Offset(60, 0)) &&
              hitsCanvas(c, s - const Offset(50, 14)) &&
              hitsCanvas(c, s + const Offset(50, 14))) {
            center = s;
            break;
          }
        }
        final f1 = await c.tester.startGesture(
          center - const Offset(60, 0),
          kind: PointerDeviceKind.touch,
        );
        await c.tester.pump(const Duration(milliseconds: 20));
        final f2 = await c.tester.startGesture(
          center + const Offset(60, 0),
          kind: PointerDeviceKind.touch,
        );
        await c.tester.pump(const Duration(milliseconds: 20));
        for (var i = 1; i <= 10; i++) {
          final t = i / 10;
          // A little smaller and turned (about 0.87× and 16°), so every
          // operation's place stays on the screen afterwards.
          await f1.moveTo(center - Offset(60 - 10 * t, 14 * t));
          await f2.moveTo(center + Offset(60 - 10 * t, 14 * t));
          await c.tester.pump(const Duration(milliseconds: 16));
        }
        await f1.up();
        await f2.up();
        await settle(c, 4);
      },
      check: (c, b, a) {
        if (viewTransform(c) == c.notes['pinchZoom.view']) {
          c.problem('a pinch did not change the view');
        }
        if (a.differences(b).isNotEmpty) {
          c.problem('a pinch changed the work: ${a.differences(b)}');
        }
        if (c.undo.undoCount != c.notes['pinchZoom.undo']) {
          c.problem('a pinch added a step to the history');
        }
      },
      undoable: false,
    ),
    // 表示だけの左右・上下の反転。作品は変えない。左右は上部バーの切り替え、
    // 上下は設定/編集メニューの「表示」のスイッチ（所有者の判断、2026-12-06）。
    for (final horizontal in const [true, false])
      _Op(
        horizontal ? 'viewFlipH' : 'viewFlipV',
        (c) async {
          final name = horizontal ? 'viewFlipH' : 'viewFlipV';
          c.notes['$name.was'] = horizontal
              ? c.area.viewFlipHorizontal
              : c.area.viewFlipVertical;
          c.notes['$name.undo'] = c.undo.undoCount;
          if (!horizontal) {
            await c.tester.tap(find.byIcon(Icons.settings).first);
            await settle(c, 3);
            final row = find.byKey(
              const ValueKey('canvasEditMenuViewFlipVertical'),
            );
            if (row.evaluate().isEmpty) {
              c.problem('no upside-down switch in the edit menu');
              return;
            }
            await c.tester.ensureVisible(row);
            await c.tester.pump();
            await c.tester.tap(row);
            await c.tester.pump();
            await c.tester.tap(find.byKey(TallSheet.closeKey));
            await settle(c, 4);
            return;
          }
          final button = find.byKey(
            ValueKey(
              c.desktop
                  ? 'pcCanvasViewFlipHorizontal'
                  : 'canvasViewFlipHorizontal',
            ),
          );
          if (button.evaluate().isEmpty) {
            c.problem('no view flip button on the top bar');
            return;
          }
          await waitHittable(c, button.first);
          await c.tester.tap(button.first);
          await settle(c, 4);
        },
        check: (c, b, a) {
          final name = horizontal ? 'viewFlipH' : 'viewFlipV';
          final now = horizontal
              ? c.area.viewFlipHorizontal
              : c.area.viewFlipVertical;
          if (now == c.notes['$name.was']) {
            c.problem('the view flip button did nothing');
          }
          if (a.differences(b).isNotEmpty) {
            c.problem(
              'flipping the view changed the work: ${a.differences(b)}',
            );
          }
          if (c.undo.undoCount != c.notes['$name.undo']) {
            c.problem('flipping the view added a step to the history');
          }
          // The shown view is a mirror image exactly when one flip is on.
          final m = viewTransform(c);
          final det =
              m.entry(0, 0) * m.entry(1, 1) - m.entry(0, 1) * m.entry(1, 0);
          final mirrored = c.area.viewFlipHorizontal != c.area.viewFlipVertical;
          if ((det < 0) != mirrored) {
            c.problem('the canvas is not shown as the flips say (det $det)');
          }
        },
        lastingCheck: (c, b, a) {
          final name = horizontal ? 'viewFlipH' : 'viewFlipV';
          final now = horizontal
              ? c.area.viewFlipHorizontal
              : c.area.viewFlipVertical;
          if (now == c.notes['$name.was']) {
            c.problem('the view flip is undone by the next operation');
          }
        },
        // Leaving the canvas for the timeline starts it unflipped again (a
        // view setting of the open canvas, like the zoom).
        lostBy: {horizontal ? 'viewFlipH' : 'viewFlipV', 'timeline'},
        undoable: false,
      ),
    // レイヤーの⋮の「左右反転」「上下反転」：今のレイヤーの絵を反転する。
    for (final horizontal in const [true, false])
      _Op(
        horizontal ? 'layerFlipH' : 'layerFlipV',
        (c) async {
          final name = horizontal ? 'layerFlipH' : 'layerFlipV';
          final id = c.area.currentLayerId!;
          c.notes['$name.key'] = c.currentKey;
          c.notes['$name.layer'] = c.currentLayer;
          c.notes['$name.absent'] = false;
          await openLayerPanel(c);
          final menu = find.byKey(ValueKey('canvasLayerMenu_$id'));
          if (menu.evaluate().isEmpty) {
            c.problem('no ⋮ on the current layer row');
            await closePanel(c, LayerPanel);
            return;
          }
          await c.tester.ensureVisible(menu.first);
          await c.tester.pump();
          await c.tester.tap(menu.first);
          await settle(c, 3);
          final item = find.byKey(
            ValueKey(
              horizontal
                  ? 'layerOptionsFlipHorizontal'
                  : 'layerOptionsFlipVertical',
            ),
          );
          if (item.evaluate().isEmpty) {
            c.notes['$name.absent'] = true;
            c.log.add('$name: no flip in the menu of this layer');
            await c.tester.tapAt(const Offset(195, 60));
            await settle(c, 3);
          } else {
            await c.tester.ensureVisible(item.first);
            await c.tester.pump();
            await c.tester.tap(item.first);
            await settle(c, 4);
          }
          await closePanel(c, LayerPanel);
        },
        check: (c, b, a) {
          final name = horizontal ? 'layerFlipH' : 'layerFlipV';
          final layer = c.notes['$name.layer'] as model.Layer?;
          final key = c.notes['$name.key'] as String?;
          if (layer == null || key == null) return;
          final absent = c.notes['$name.absent'] == true;
          final flippable = ProjectService.canFlipLayerPixels(layer.type);
          if (flippable == absent) {
            c.problem(
              'the flips are ${absent ? 'missing from' : 'in'} the menu of '
              'a ${layer.type.name} layer',
            );
          }
          final changed = a.changedKeys(b);
          if (absent || layer.isLocked) {
            if (changed.isNotEmpty) {
              c.problem('$name on a layer it may not flip changed $changed');
            }
            return;
          }
          if (changed.difference({key}).isNotEmpty) {
            c.problem('$name changed other layers: $changed');
          }
          var wrong = 0;
          for (var y = 0; y < _h; y++) {
            for (var x = 0; x < _w; x++) {
              final was = horizontal
                  ? b._px(key, _w - 1 - x, y)
                  : b._px(key, x, _h - 1 - y);
              final now = a._px(key, x, y);
              if (!listEquals(
                was ?? const [0, 0, 0, 0],
                now ?? const [0, 0, 0, 0],
              )) {
                wrong++;
              }
            }
          }
          if (wrong > 0) {
            c.problem('$name: $wrong pixels are not the mirrored ones');
          }
        },
      ),
    _Op(
      'onionToggle',
      (c) async {
        c.notes['onionToggle.was'] = c.area.onionSkinSettings.enabled;
        await openEditMenuItem(c, 'onion');
        final panel = find.byType(OnionSkinPanel);
        if (panel.evaluate().isEmpty) {
          c.problem('the onion skin panel did not open');
          return;
        }
        await c.tester.tap(
          find.descendant(of: panel, matching: find.byType(Switch)).first,
        );
        await settle(c, 3);
        await closePanel(c, OnionSkinPanel);
      },
      check: (c, b, a) {
        if (c.area.onionSkinSettings.enabled == c.notes['onionToggle.was']) {
          c.problem('the onion skin switch did nothing');
        }
      },
      lastingCheck: (c, b, a) {
        if (c.area.onionSkinSettings.enabled == c.notes['onionToggle.was']) {
          c.problem('the onion skin is switched back');
        }
      },
      undoable: false,
      lostBy: {'onionToggle'},
    ),
    _Op(
      'timeline',
      (c) async {
        c.notes['timeline.frame'] = c.area.currentFrame;
        final backTooltip = c.l10n.timelineBackToCanvasTooltip;
        await c.tester.tap(find.byKey(const Key('canvasTimelineModeButton')));
        await settle(c, 10);
        if (find.byType(TimelineScreen).evaluate().isEmpty) {
          c.problem('the timeline did not open');
          return;
        }
        await c.tester.tap(find.byTooltip(backTooltip).first);
        await settle(c, 10);
      },
      check: (c, b, a) {
        if (find.byType(CanvasScreen).evaluate().isEmpty) {
          c.problem('back from the timeline is not on the canvas');
          return;
        }
        if (c.area.currentFrame != c.notes['timeline.frame']) {
          c.problem(
            'back from the timeline on frame '
            '${c.area.currentFrame + 1}, not ${(c.notes['timeline.frame']! as int) + 1}',
          );
        }
        if (a.differences(b).isNotEmpty) {
          c.problem(
            'the timeline round trip changed the work: '
            '${a.differences(b)}',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'panels',
      (c) async {
        await openLayerPanel(c);
        await closePanel(c, LayerPanel);
        await tapToolbar(c, find.byIcon(Icons.brush), long: true);
        await closePanel(c, PenSubToolPanel);
      },
      check: (c, b, a) {
        if (a.differences(b).isNotEmpty) {
          c.problem('opening and closing panels changed the work');
        }
      },
      undoable: false,
    ),
  ];

  // ─── The checks after each step ───────────────────────────────────────

  /// An exception with the diagnostics that name the widget (an overflow
  /// alone does not say which row overflowed).
  String exceptionText(Object e) {
    if (e is! FlutterError) return '$e';
    final detail = e.diagnostics
        .map((d) => d.toStringDeep().trim().replaceAll('\n', ' '))
        .join(' | ');
    final deep = e.toStringDeep().trim().replaceAll('\n', ' ');
    return '$e [$detail] {$deep}';
  }

  /// Nothing left open by an operation, nothing stuck.
  void expectClean(_Ctx c, String after) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception after $after: ${exceptionText(e)}');
    if (!c.onCanvas) {
      c.problem('not on the canvas after $after');
      return;
    }
    if (find.byType(AlertDialog).evaluate().isNotEmpty ||
        find.byType(Dialog).evaluate().isNotEmpty) {
      c.problem('a dialog is still open after $after');
    }
    if (find.byType(BottomSheet).evaluate().isNotEmpty) {
      c.problem('a bottom sheet is still open after $after');
    }
    // Dock windows stay open in the wide layout; only floating panels
    // left open on a phone are a problem.
    for (final panel
        in c.desktop
            ? const <Type>[]
            : [
                LayerPanel,
                PenSubToolPanel,
                ColorPickerPanel,
                FilterPanel,
                OnionSkinPanel,
              ]) {
      if (find.byType(panel).evaluate().isNotEmpty) {
        c.problem('$panel is still open after $after');
      }
    }
    if (c.area.lockToolInput) {
      c.problem('the canvas still refuses input after $after');
    }
  }

  /// The canvas shows what the layers hold (sampled where the work is flat).
  Future<void> expectShownAsStored(_Ctx c, String when) async {
    final area = c.area;
    if (area.onionSkinSettings.enabled || area.currentLayerPreview != null) {
      return;
    }
    if (_invertEnabled(skipOffstage: false) ||
        (c.onCanvas && _selectionShown(c)) ||
        c.notes['selectionKept'] == true) {
      return; // the selection is tinted on the canvas
    }
    final frame = area.currentFrame;
    final layers = c.service.displayLayersOf(c.id, c.sceneId, frame);
    final tiles = c.service.tileManagerOf(c.id);
    // The canvas picture is split over three repaint boundaries (below
    // the current layer, the live stroke slice, and the layers above it
    // with the overlays), so the shown picture is those boundaries
    // composited in paint order. Capturing only the first boundary
    // misses every layer above the current one (the fixture's text).
    final boundaries = c.tester.renderObjectList<RenderRepaintBoundary>(
      find.descendant(
        of: find.byType(CanvasArea),
        matching: find.byType(RepaintBoundary),
      ),
    );
    if (boundaries.isEmpty) return;
    final size = boundaries.first.size;
    final drawing = canvasDrawingRectFor(
      size,
      c.project,
      lift: canvasPaperLift(c.tester),
    );
    final result = await c.tester.runAsync(() async {
      final expected = await LayerCompositor.composite(
        tiles,
        layers,
        (l) => c.keyOf(frame, l.id),
        _w,
        _h,
        paperColor: 0xFFFFFFFF,
      );
      final e = await expected.toByteData(format: ui.ImageByteFormat.rawRgba);
      expected.dispose();
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (final boundary in boundaries) {
        final part = await boundary.toImage();
        // Each boundary is a direct child of the canvas stack (the live
        // slice through a Positioned), so its stack offset places it.
        final parentData = boundary.parentData;
        final offset = parentData is BoxParentData
            ? parentData.offset
            : Offset.zero;
        canvas.drawImage(part, offset, ui.Paint());
        part.dispose();
      }
      final picture = recorder.endRecording();
      final shown = await picture.toImage(
        size.width.ceil(),
        size.height.ceil(),
      );
      picture.dispose();
      final s = await shown.toByteData(format: ui.ImageByteFormat.rawRgba);
      final sw = shown.width;
      shown.dispose();
      return (e!.buffer.asUint8List(), s!.buffer.asUint8List(), sw);
    });
    if (result == null) return;
    final (exp, shown, sw) = result;
    int at(Uint8List d, int x, int y, int ch) => d[(y * _w + x) * 4 + ch];
    bool flat(int x, int y) {
      for (var dy = -3; dy <= 3; dy++) {
        for (var dx = -3; dx <= 3; dx++) {
          for (var ch = 0; ch < 3; ch++) {
            if ((at(exp, x + dx, y + dy, ch) - at(exp, x, y, ch)).abs() > 6) {
              return false;
            }
          }
        }
      }
      return true;
    }

    final bad = <String>[];
    final scale = drawing.width / _w;
    for (var y = 6; y < _h - 6; y += 6) {
      for (var x = 6; x < _w - 6; x += 6) {
        if (!flat(x, y)) continue;
        final sx = (drawing.left + (x + 0.5) * scale).floor();
        final sy = (drawing.top + (y + 0.5) * scale).floor();
        final i = (sy * sw + sx) * 4;
        if (i < 0 || i + 3 >= shown.length) continue;
        var worst = 0;
        for (var ch = 0; ch < 3; ch++) {
          worst = math.max(worst, (shown[i + ch] - at(exp, x, y, ch)).abs());
        }
        if (worst > 40) {
          bad.add(
            '($x,$y) shown ${shown.sublist(i, i + 3)} stored '
            '${[for (var ch = 0; ch < 3; ch++) at(exp, x, y, ch)]}',
          );
        }
      }
    }
    if (bad.length > 2) {
      c.problem(
        '$when the canvas does not show the layers '
        '(${bad.length} places, e.g. ${bad.take(3).join('; ')})',
      );
    }
  }

  /// The colour the canvas shows at the work's [p] (the layers over the
  /// white paper), for the eyedropper's check.
  Future<int?> shownColour(_Ctx c, Offset p) async {
    final frame = c.area.currentFrame;
    final layers = c.service.displayLayersOf(c.id, c.sceneId, frame);
    final tiles = c.service.tileManagerOf(c.id);
    return c.tester.runAsync(() async {
      final image = await LayerCompositor.composite(
        tiles,
        layers,
        (l) => c.keyOf(frame, l.id),
        _w,
        _h,
        paperColor: 0xFFFFFFFF,
      );
      final d = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final i = (p.dy.round() * _w + p.dx.round()) * 4;
      final b = d!.buffer.asUint8List();
      return (0xFF << 24) | (b[i] << 16) | (b[i + 1] << 8) | b[i + 2];
    });
  }

  /// Every text layer shows its text: its pixels are what its text draws.
  /// (A text layer is drawn again from its text whenever it is edited, so
  /// pixels that differ are lost the next time.)
  Future<void> expectTextsAsWritten(_Ctx c, String when) async {
    final scene = c.service.scenesOf(c.id).firstWhere((s) => s.id == c.sceneId);
    final tiles = c.service.tileManagerOf(c.id);
    for (var f = 0; f < scene.frames.length; f++) {
      for (final l in scene.frames[f].layers) {
        final text = l.textObject;
        if (text == null) continue;
        final key = c.keyOf(f, l.id);
        final drawn = await c.tester.runAsync(
          () => rasterizeTextObject(text, _w, _h),
        );
        if (drawn == null) continue;
        final stored = tiles.exportAll()[key] ?? const {};
        var differ = 0;
        for (var y = 0; y < _h; y++) {
          for (var x = 0; x < _w; x++) {
            final tile = stored['${x ~/ 256},${y ~/ 256}'];
            final a = tile == null
                ? 0
                : tile[((y % 256) * 256 + x % 256) * 4 + 3];
            if ((a - drawn[(y * _w + x) * 4 + 3]).abs() > 8) differ++;
          }
        }
        if (differ > 0) {
          c.problem(
            '$when the text layer ${l.name} ("${text.text}" at '
            '${text.position}) on frame ${f + 1} does not show its text '
            '($differ pixels differ)',
          );
        }
      }
    }
  }

  /// The probe: a pen line, drawn as a user would, lands in the layer the
  /// screen shows as current and is taken back by one 取り消し.
  Future<(_Snap, _Snap)?> probe(_Ctx c) async {
    await choosePen(c);
    if (!c.onCanvas) return null;
    final area = c.area;
    if (area.currentTool != DrawingTool.pen) {
      c.problem('the pen button left the tool at ${area.currentTool}');
    }
    final key = c.currentKey;
    final refused = c.currentRefuses;
    final penSize = area.toolBrushSize ?? c.brushes.currentBrush?.size ?? 5;
    final reach = penSize / 2 + 6;
    final before = c.snap();
    final undoBefore = c.undo.undoCount;
    await dragCanvas(c, _probeLine, steps: 10);
    final e = c.tester.takeException();
    if (e != null) c.problem('exception while drawing the probe: $e');
    final after = c.snap();
    final changed = after.changedKeys(before);
    if (refused) {
      if (changed.isNotEmpty) {
        c.problem('the probe drew on a layer that refuses drawing: $changed');
      }
      if (find.byType(SnackBar).evaluate().isEmpty) {
        c.problem('the probe was refused without a notice');
      }
      if (c.undo.undoCount != undoBefore) {
        c.problem('a refused probe added a step to the history');
      }
      return (before, after);
    }
    final sameColour =
        changed.isEmpty &&
        [for (var x = 115; x <= 205; x += 10) before._px(key, x, 150)].every(
          (p) =>
              p != null &&
              p[3] == 255 &&
              (0xFF000000 | (p[0] << 16) | (p[1] << 8) | p[2]) ==
                  c.brushes.currentColor.toARGB32(),
        );
    if (sameColour) {
      c.log.add('(the probe drew the colour already there)');
    } else if (!setEquals(changed, {key})) {
      c.problem(
        'the probe changed $changed, not just the current layer $key '
        '(${c.currentLayer?.name})',
      );
    }
    // Where the ink went: along the line that was drawn.
    var inkOnLine = 0;
    var inkOff = 0;
    final tiles = after.tiles[key] ?? const {};
    for (final t in tiles.entries) {
      final parts = t.key.split(',');
      final ox = int.parse(parts[0]) * 256;
      final oy = int.parse(parts[1]) * 256;
      final was = before.tiles[key]?[t.key];
      for (var y = 0; y < 256; y++) {
        for (var x = 0; x < 256; x++) {
          // Any channel: over paint already opaque (a bucket fill) a new
          // colour changes the colour, not the opacity.
          final i = (y * 256 + x) * 4;
          var same = true;
          for (var k = 0; k < 4 && same; k++) {
            same = t.value[i + k] == (was == null ? 0 : was[i + k]);
          }
          if (same) continue;
          final cx = ox + x;
          final cy = oy + y;
          if ((cy - 150).abs() <= reach &&
              cx >= 110 - reach &&
              cx <= 210 + reach) {
            inkOnLine++;
          } else {
            inkOff++;
          }
        }
      }
    }
    if (inkOnLine == 0 && !sameColour) {
      c.problem('the probe left no ink along the line it was drawn on');
    }
    if (inkOff > 0) {
      c.problem('the probe changed $inkOff pixels away from its line');
    }
    if (c.undo.undoCount != undoBefore + 1) {
      c.problem('the probe added ${c.undo.undoCount - undoBefore} steps');
    }
    await expectShownAsStored(c, 'after the probe');
    return (before, after);
  }

  Future<void> undoAll(_Ctx c, _Snap start, _Snap afterProbe) async {
    final undoButton = canvasTopBarButton(Icons.undo);
    final redoButton = canvasTopBarButton(Icons.redo);
    var steps = 0;
    while (c.undo.canUndo && steps < 30) {
      await c.tester.tap(undoButton);
      await settle(c, 3);
      steps++;
      final e = c.tester.takeException();
      if (e != null) c.problem('exception on 取り消し #$steps: $e');
      if (!c.onCanvas) return;
    }
    final undone = c.snap();
    final diff = undone.differences(start);
    if (diff.isNotEmpty) {
      c.problem('after $steps 取り消し the work is not as it began: $diff');
    }
    await expectShownAsStored(c, 'after undoing everything');
    await expectTextsAsWritten(c, 'after undoing everything');
    var redone = 0;
    // Only the steps taken back here: an undo done before (left to redo
    // when the probe was refused on a locked layer) stays undone.
    while (c.undo.canRedo && redone < steps) {
      await c.tester.tap(redoButton);
      await settle(c, 3);
      redone++;
      final e = c.tester.takeException();
      if (e != null) c.problem('exception on やり直し #$redone: $e');
      if (!c.onCanvas) return;
    }
    if (redone != steps) {
      c.problem('$steps 取り消し but $redone やり直し');
    }
    final redoneSnap = c.snap();
    final rdiff = redoneSnap.differences(afterProbe);
    if (rdiff.isNotEmpty) {
      c.problem('after redoing everything the work differs: $rdiff');
    }
    await expectShownAsStored(c, 'after redoing everything');
    await expectTextsAsWritten(c, 'after redoing everything');
  }

  // ─── The fixture ──────────────────────────────────────────────────────

  Future<_Ctx> open(WidgetTester tester, {bool desktop = false}) async {
    final width = desktop ? 1280.0 : (_variantWidth ?? 390);
    final height = desktop ? 800.0 : (_variantHeight ?? 844);
    // The wide (dock) layout the app itself chooses for this size:
    // tablet portrait, or a landscape window. Pin it through the
    // workspace setting so a mouse drag halfway through a pair does
    // not switch the whole layout under the operation (the automatic
    // choice waits for a non-touch pointer, which the first canvas
    // drag supplies).
    final wide =
        desktop ||
        (width >= 720 && height >= 900 && width <= height) ||
        (width > height && width >= 600 && height >= 520);
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': _variantLanguage,
      'force_pc_mode': wide ? 1 : 0,
    });
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (_variantTextScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = _variantTextScale!;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    final c = _Ctx(tester)..desktop = wide;
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(c, 4);
    final home = tester.element(find.byType(HomeScreen));
    c.service = home.read<ProjectService>();
    c.undo = home.read<app_undo.UndoManager>();
    c.brushes = home.read<BrushService>();
    await tester.runAsync(() async {
      final project = await c.service.createProject(
        name: '組',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      );
      c.id = project.id;
    });
    final scene = c.service.scenesOf(c.id).first;
    c.sceneId = scene.id;
    final content = c.service.layersOf(c.id, c.sceneId, 0).first;
    c.contentLayerId = content.id;
    final lower = c.service.addLayer(
      projectId: c.id,
      sceneId: c.sceneId,
      frameIndex: 0,
      type: model.LayerType.normal,
      name: '下塗り',
      insertIndex: 1,
    );
    c.lowerLayerId = lower.id;
    final text = c.service.addTextLayer(
      projectId: c.id,
      sceneId: c.sceneId,
      frameIndex: 0,
      text: 'NIA',
      position: _textPosition,
      nameFor: (n) => 'Text $n',
    );
    c.textLayerId = text.id;
    final object = text.textObject!.copyWith(fontSize: 24);
    final textPixels = await tester.runAsync(
      () => rasterizeTextObject(object, _w, _h),
    );
    final tiles = c.service.tileManagerOf(c.id);
    tiles.replaceLayerPixels(c.keyOf(0, text.id), textPixels!);
    c.service.updateLayer(
      projectId: c.id,
      sceneId: c.sceneId,
      frameIndex: 0,
      layer: text.copyWith(textObject: object),
    );
    // The drawing: a red bar, a closed black outline, a green blob.
    final pixels = Uint8List(_w * _h * 4);
    void put(int x, int y, int argb) {
      final i = (y * _w + x) * 4;
      pixels[i] = (argb >> 16) & 0xFF;
      pixels[i + 1] = (argb >> 8) & 0xFF;
      pixels[i + 2] = argb & 0xFF;
      pixels[i + 3] = 0xFF;
    }

    void fill(Rect r, int argb) {
      for (var y = r.top.toInt(); y < r.bottom.toInt(); y++) {
        for (var x = r.left.toInt(); x < r.right.toInt(); x++) {
          put(x, y, argb);
        }
      }
    }

    fill(_barRect, _red);
    fill(_blobRect, _green);
    for (var x = _outlineRect.left.toInt(); x < _outlineRect.right; x++) {
      for (final y in [10, 11, 48, 49]) {
        put(x, y, 0xFF000000);
      }
    }
    for (var y = _outlineRect.top.toInt(); y < _outlineRect.bottom; y++) {
      for (final x in [140, 141, 178, 179]) {
        put(x, y, 0xFF000000);
      }
    }
    tiles.replaceLayerPixels(c.keyOf(0, content.id), pixels);
    expect(
      [for (final l in c.service.layersOf(c.id, c.sceneId, 0)) l.id],
      [text.id, content.id, lower.id],
    );
    c.undo.clear();
    appRouter.push('/canvas/${c.id}');
    await settle(c, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(c.area.currentLayerId, content.id);
    return c;
  }

  // ─── The pairs ────────────────────────────────────────────────────────

  List<String>? listFrom(String name) {
    final v = Platform.environment[name];
    if (v == null || v.trim().isEmpty) return null;
    return v
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  final onlyA = listFrom('PAIRS_A');
  final onlyB = listFrom('PAIRS_B');
  final only = listFrom('PAIRS_ONLY');
  final byName = {for (final op in ops) op.name: op};
  assert(byName.length == ops.length);

  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final pcEnv = Platform.environment['PAIRS_PC'];
  final extraEnv = Platform.environment['PAIRS_EXTRA'];
  // Nothing chosen: the guard pairs and the two other checks.
  final guard =
      !runAll &&
      onlyA == null &&
      onlyB == null &&
      only == null &&
      pcEnv == null &&
      extraEnv == null;
  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      if (!guard && !runAll && onlyA == null && onlyB == null && only == null) {
        continue;
      }
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        final start = c.snap();
        c.notes['shown.${_barRect.center}'] = await shownColour(
          c,
          _barRect.center,
        );

        c.log.add('A: ${a.name}');
        await a.run(c);
        await settle(c, 2);
        expectClean(c, a.name);
        if (!c.onCanvas) {
          fail(c.log.join('\n'));
        }
        final afterA = c.snap();
        a.check?.call(c, start, afterA);
        await expectShownAsStored(c, 'after ${a.name}');
        await expectTextsAsWritten(c, 'after ${a.name}');

        c.notes['shown.${_barRect.center}'] = await shownColour(
          c,
          _barRect.center,
        );
        c.log.add('B: ${b.name}');
        await b.run(c);
        await settle(c, 2);
        expectClean(c, b.name);
        if (!c.onCanvas) {
          fail(c.log.join('\n'));
        }
        final afterB = c.snap();
        b.check?.call(c, afterA, afterB);
        final aLost =
            a.lostBy.contains(b.name) ||
            (b.name.startsWith('layerFlip') &&
                _movedByLayerFlip.contains(a.name)) ||
            ((b.name == 'undo' || b.name == 'twoFingerUndo') && a.undoable) ||
            (b.name == 'redo' &&
                (a.name == 'undo' || a.name == 'twoFingerUndo'));
        if (!aLost) a.lastingCheck?.call(c, start, afterB);
        await expectShownAsStored(c, 'after ${a.name} > ${b.name}');
        await expectTextsAsWritten(c, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        final probed = await probe(c);
        if (probed != null) {
          final (beforeProbe, afterProbe) = probed;
          if (!c.currentRefuses) {
            await c.tester.tap(canvasTopBarButton(Icons.undo));
            await settle(c, 3);
            final once = c.snap();
            final d = once.differences(beforeProbe);
            if (d.isNotEmpty) {
              c.problem('one 取り消し after the probe left: $d');
            }
            await c.tester.tap(canvasTopBarButton(Icons.redo));
            await settle(c, 3);
            final again = c.snap().differences(afterProbe);
            if (again.isNotEmpty) {
              c.problem('one やり直し of the probe left: $again');
            }
          }
          await undoAll(c, start, afterProbe);
        }
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        // Let notices fade and timers end before the tree goes.
        await tester.pumpWidget(const SizedBox());
        await settle(c, 2);
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }

  // ─── Longer chains ────────────────────────────────────────────────────
  // PAIRS_SEQ=<count>: <count> chains of PAIRS_SEQ_LEN (default 6)
  // operations drawn at random (seeded by PAIRS_SEED, default 1). The test
  // name lists the chain, so a failing one runs again with
  // PAIRS_CHAIN=a,b,c. After each operation the same checks as the pairs
  // (and the previous one's lasting check); at the end everything is undone
  // and redone.
  final seqCount = int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '');
  final chainEnv = listFrom('PAIRS_CHAIN');
  if (seqCount != null || chainEnv != null) {
    final seqLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 6;
    final seed = int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1;
    final random = math.Random(seed);
    final chains = <List<_Op>>[
      if (chainEnv != null) [for (final name in chainEnv) byName[name]!],
      for (var i = 0; i < (seqCount ?? 0); i++)
        [for (var j = 0; j < seqLength; j++) ops[random.nextInt(ops.length)]],
    ];
    for (final chain in chains) {
      final name = chain.map((op) => op.name).join(' > ');
      testWidgets('chain: $name', (tester) async {
        final c = await open(tester);
        final start = c.snap();
        var before = start;
        _Op? previous;
        _Snap? beforePrevious;
        List<Object> frameIds() => [
          for (final f
              in c.service
                  .scenesOf(c.id)
                  .firstWhere((s) => s.id == c.sceneId)
                  .frames)
            f.identity,
        ];
        for (final op in chain) {
          c.notes['shown.${_barRect.center}'] = await shownColour(
            c,
            _barRect.center,
          );
          // The frames earlier steps wrote down move when a frame is added
          // or held before them: follow each by its identity.
          final framesBefore = frameIds();
          final noted = <String, Object>{
            for (final e in c.notes.entries)
              if (e.key.endsWith('.frame') &&
                  e.value is int &&
                  (e.value as int) < framesBefore.length)
                e.key: framesBefore[e.value as int],
          };
          // Tile keys written down ('<scene>#<frame>#<layer>') too.
          final keyPattern = RegExp(r'^(.+)#(\d+)#(.+)$');
          final notedKeys = <String, (Object, String, String)>{
            for (final e in c.notes.entries)
              if (e.key.endsWith('.key') && e.value is String)
                if (keyPattern.firstMatch(e.value as String) case final m?)
                  if (m.group(1) == c.sceneId &&
                      int.parse(m.group(2)!) < framesBefore.length)
                    e.key: (
                      framesBefore[int.parse(m.group(2)!)],
                      m.group(1)!,
                      m.group(3)!,
                    ),
          };
          c.log.add('step: ${op.name}');
          await op.run(c);
          await settle(c, 2);
          final framesAfter = frameIds();
          for (final e in noted.entries) {
            if (c.notes[e.key] is! int) continue;
            final moved = framesAfter.indexOf(e.value);
            if (moved >= 0) c.notes[e.key] = moved;
          }
          for (final e in notedKeys.entries) {
            if (c.notes[e.key] is! String) continue;
            final moved = framesAfter.indexOf(e.value.$1);
            if (moved >= 0) {
              c.notes[e.key] = '${e.value.$2}#$moved#${e.value.$3}';
            }
          }
          expectClean(c, op.name);
          if (!c.onCanvas) fail(c.log.join('\n'));
          final after = c.snap();
          op.check?.call(c, before, after);
          if (previous != null) {
            final lost =
                previous.lostBy.contains(op.name) ||
                (op.name.startsWith('layerFlip') &&
                    _movedByLayerFlip.contains(previous.name)) ||
                ((op.name == 'undo' || op.name == 'twoFingerUndo') &&
                    previous.undoable) ||
                (op.name == 'redo' &&
                    (previous.name == 'undo' ||
                        previous.name == 'twoFingerUndo'));
            if (!lost) previous.lastingCheck?.call(c, beforePrevious!, after);
          }
          await expectShownAsStored(c, 'after ${op.name}');
          await expectTextsAsWritten(c, 'after ${op.name}');
          previous = op;
          beforePrevious = before;
          before = after;
        }
        // As the pairs: a fresh operation (which also clears what the last
        // steps left to redo), one 取り消し and やり直し of it, then all.
        c.log.add('probe');
        final probed = await probe(c);
        if (probed != null) {
          final (beforeProbe, afterProbe) = probed;
          if (!c.currentRefuses) {
            await c.tester.tap(canvasTopBarButton(Icons.undo));
            await settle(c, 3);
            final d = c.snap().differences(beforeProbe);
            if (d.isNotEmpty) {
              c.problem('one 取り消し after the probe left: $d');
            }
            await c.tester.tap(canvasTopBarButton(Icons.redo));
            await settle(c, 3);
            final again = c.snap().differences(afterProbe);
            if (again.isNotEmpty) {
              c.problem('one やり直し of the probe left: $again');
            }
          }
          await undoAll(c, start, afterProbe);
        }
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox());
        await settle(c, 2);
        if (c.problems.isNotEmpty) {
          fail('chain $name:\n${c.log.join('\n')}');
        }
      });
    }
  }

  // ─── Two texts on top of each other ───────────────────────────────────
  // Placing a text next to another one, then pressing where the two
  // overlap: the text on top (the one the canvas shows there) is edited.
  if (extraEnv != null || guard) {
    testWidgets('extra: textPlace > textMove onto another > textEdit on top', (
      tester,
    ) async {
      final c = await open(tester);
      await tapToolbar(c, find.byIcon(Icons.text_fields));
      // Just outside the reach of the fixture's text, so it is a new one.
      await tapCanvas(c, const Offset(52, 50));
      await submitTextDialog(c, 'AB', c.l10n.canvasTextInputTitle);
      var layers = c.service.layersOf(c.id, c.sceneId, 0);
      final placed = layers.firstWhere((l) => l.textObject?.text == 'AB');
      final tiles = c.service.tileManagerOf(c.id);
      // Drag it onto the other text with the text tool.
      final small = tiles.contentBounds(c.keyOf(0, placed.id))!;
      final target = tiles.contentBounds(c.keyOf(0, c.textLayerId))!.center;
      await dragCanvas(c, [small.center, target], steps: 8);
      layers = c.service.layersOf(c.id, c.sceneId, 0);
      final top = tiles.contentBounds(c.keyOf(0, placed.id))!;
      final under = tiles.contentBounds(c.keyOf(0, c.textLayerId))!;
      final overlap = top.intersect(under);
      c.log.add(
        'AB $top over NIA $under, overlap $overlap; order '
        '${[for (final l in layers) l.name]}',
      );
      if (overlap.isEmpty) {
        c.problem('the texts do not overlap; move the placement');
      } else {
        await tapCanvas(c, overlap.center);
        final dialog = find.byType(AlertDialog);
        final field = find.descendant(
          of: dialog,
          matching: find.byType(TextField),
        );
        final editing = field.evaluate().isEmpty
            ? null
            : tester.widget<TextField>(field.first).controller?.text;
        c.log.add('pressing the overlap opened the edit of "$editing"');
        if (editing != 'AB') {
          c.problem(
            'pressing where "AB" lies on top of "NIA" edits '
            '"$editing", not the text on top',
          );
        }
        if (dialog.evaluate().isNotEmpty) {
          await tester.tap(find.text(c.l10n.commonCancel).last);
          await settle(c, 3);
        }
      }
      await tester.pumpWidget(const SizedBox());
      await settle(c, 2);
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });
  }

  // ─── The PC layout ────────────────────────────────────────────────────
  // On a wide window the tool bar stays while a selection is made, so the
  // selection is still there when another tool is chosen (DISC284: the
  // edits stay inside it).
  final pcOnly = pcEnv ?? (guard ? 'textPlace,textMove' : null);
  if (pcOnly != null) {
    final pcB = ['textMove', 'textEdit', 'textPlace', 'copyPaste', 'undo'];
    for (final bName in pcB) {
      if (pcOnly.isNotEmpty &&
          pcOnly != 'all' &&
          !pcOnly.split(',').contains(bName)) {
        continue;
      }
      final b = byName[bName]!;
      testWidgets('pc: selectRect > $bName', (tester) async {
        final c = await open(tester, desktop: true);
        final start = c.snap();
        c.log.add('A: rectangle selection around the text');
        await chooseSelectTool(
          c,
          DrawingTool.selectRect,
          c.l10n.toolbarSelectRect,
        );
        // Around the left half of the text, the blob and the probe's start.
        await dragCanvas(c, const [Offset(60, 60), Offset(130, 170)]);
        final e = tester.takeException();
        if (e != null) c.problem('exception after the selection: $e');
        c.notes['selectionKept'] = true;
        final afterA = c.snap();
        c.log.add('B: $bName');
        await b.run(c);
        await settle(c, 2);
        final e2 = tester.takeException();
        if (e2 != null) c.problem('exception after $bName: $e2');
        final afterB = c.snap();
        b.check?.call(c, afterA, afterB);
        await expectTextsAsWritten(c, 'after selectRect > $bName');
        await undoAll(c, start, c.snap());
        await tester.pumpWidget(const SizedBox());
        await settle(c, 2);
        if (c.problems.isNotEmpty) {
          fail('pc: selectRect > $bName:\n${c.log.join('\n')}');
        }
      });
    }
  }
}
