// タイムラインの操作を2つ続けたときにだけ出る不具合を探す。
//
// 1つの画面・1つの操作ずつの確かめでは、「フレームをコピーしてから
// フレームを消し、貼り付けると古いフレームが入った」（37379fa5）のような、
// 前の操作が残した状態で次の操作が壊れる不具合は見つからない。ここでは
// 本物のタイムラインの画面を開き、利用者と同じようにボタン・フレーム・
// シーン・素材を押して、操作A→操作B→確かめの順に動かし、毎回同じ決まりを
// 確かめる：
//   - 例外が出ない・開いたままのダイアログ・シート・パネル・モードが無い
//   - プレビューが示すシーン・フレームが作品にあり、フレーム数の表示・
//     シーンの選択・素材のクリップの位置がデータと同じ
//   - キーボードの→←で今のフレームが動く（フォーカスが画面に戻っている）
//   - 再生していない見た目のときは、今のフレームが勝手に進まない
//   - クリップボードに残ったものを貼り付けると、コピーしたフレームが入る
//     （変わっていれば貼り付けずに知らせる）
//   - 「キャンバスへ」で、タイムラインが示すシーン・フレームが開き、戻ると
//     同じ所に戻る
//   - 全部取り消すと最初の作品に、全部やり直すとBの後に戻る
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）
//
// 何も指定しないと、見張りの組（[_guardPairs]：見つかった不具合の組と、
// 代表の組）と、見つけた不具合を3手で確かめる追加のtestだけを流す（数分）。
// 全部の組（38×38）は環境変数で流す：
//   PAIRS_ALL=1                  … 全部の組
//   PAIRS_A=addFrame,deleteFrame … 最初の操作を絞る（全部の組から）
//   PAIRS_B=undo                 … 2つ目の操作を絞る（全部の組から）
//   PAIRS_ONLY=play>editText     … その組だけ
//   PAIRS_EXTRA=1                … 追加のtestだけ
//   PAIRS_HELD=1                 … シーン1の2コマ目を2セル保持した作品で流す
//   PAIRS_LANG=en・PAIRS_WIDTH=320・PAIRS_SCALE=2 … 表示の言語・画面の幅・文字の倍率
//   PAIRS_SEQ=20                 … ランダムな操作の並び（既定6手、PAIRS_SEQ_LEN・
//                                  PAIRS_SEEDで変える。落ちた並びはPAIRS_CHAIN=a,b,cで）
// 全部の組は1つの処理で流すとメモリが増え続けるので、PAIRS_AでAを3つ
// ずつに分けて流す（1つの束で約12分、-j 1）。
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/fast_crc32.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/timeline_material.dart';
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/screens/timeline/widgets/material_edit_panel.dart';
import 'package:niarim/screens/timeline/widgets/material_gizmo.dart';
import 'package:niarim/screens/timeline/widgets/stack_order_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/utils/scene_label.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/fake_path_provider.dart';

const int _w = 160;
const int _h = 90;

// ─── Snapshots of the work ──────────────────────────────────────────────

/// The pairs run when nothing is chosen: those that found a bug (fixed on
/// 2026-12-01; they failed before) and a few that show the ordinary flow
/// still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // After frames were deleted or lengths changed, the screen kept the clip
  // rows of the old frames: the split did nothing, a ghost bar stayed.
  'deleteFrame>splitText',
  'changeLength>changeLength',
  // Opening a material while playing left the timer running.
  'play>addText',
  'play>editText',
  // Deleting the scene shown kept the frame and selection of the gone scene.
  'stepEnd>deleteScene',
  'copyPasteFrame>deleteScene',
  // The frame clipboard was refused after edits that did not touch it.
  'copyFrame>addText',
  'copyFrame>addFrame',
  // Emptying row 1 while row 2 holds a text reused a row's scroll controller.
  'addText>deleteText',
  // Pasting a scene that was deleted after copying did nothing, silently.
  'copyScene>deleteScene',
  // The ordinary flow.
  'addFrame>undo',
  'duplicateFrame>copyPasteFrame',
  'editText>canvasTrip',
  'duplicateScene>switchScene',
  'moveText>redo',
  'addEffect>cameraKf',
};

class _TSnap {
  _TSnap(this.content, this.frames, this.tiles, this.sceneIds);

  /// The work's settings and scenes (everything but the pictures).
  final String content;

  /// Scene id → each frame's drawing (its normal layers' pixels).
  final Map<String, List<String>> frames;

  /// Tile key → crc of its pixels (transparent tiles left out).
  final Map<String, String> tiles;
  final List<String> sceneIds;

  List<String> differences(_TSnap other) {
    final out = <String>[];
    if (!_listEq(sceneIds, other.sceneIds)) {
      out.add('scenes ${other.sceneIds} → $sceneIds');
    }
    for (final s in {...frames.keys, ...other.frames.keys}) {
      final a = frames[s] ?? const [];
      final b = other.frames[s] ?? const [];
      if (!_listEq(a, b)) out.add('frames of $s: $b → $a');
    }
    if (content != other.content) {
      out.add('content: ${_contentDiff(other.content, content)}');
    }
    final changed = <String>{
      for (final k in {...tiles.keys, ...other.tiles.keys})
        if (tiles[k] != other.tiles[k]) k,
    };
    if (changed.isNotEmpty) out.add('pixels of $changed');
    return out;
  }
}

bool _listEq(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A short account of where two content signatures differ.
String _contentDiff(String before, String after) {
  Object? a;
  Object? b;
  try {
    a = jsonDecode(before);
    b = jsonDecode(after);
  } catch (_) {
    return 'differs';
  }
  final out = <String>[];
  void walk(Object? x, Object? y, String path) {
    if (out.length > 6) return;
    if (x is Map && y is Map) {
      for (final k in {...x.keys, ...y.keys}) {
        walk(x[k], y[k], '$path.$k');
      }
    } else if (x is List && y is List) {
      if (x.length != y.length) {
        out.add('$path length ${x.length} → ${y.length}');
        return;
      }
      for (var i = 0; i < x.length; i++) {
        walk(x[i], y[i], '$path[$i]');
      }
    } else if (x != y) {
      final xs = '$x';
      final ys = '$y';
      out.add(
        '$path: ${xs.length > 60 ? '${xs.substring(0, 60)}…' : xs} → '
        '${ys.length > 60 ? '${ys.substring(0, 60)}…' : ys}',
      );
    }
  }

  walk(a, b, '');
  return out.join('; ');
}

// ─── One run of a pair ──────────────────────────────────────────────────

class _TCtx {
  _TCtx(this.tester);

  final WidgetTester tester;
  late ProjectService service;
  late app_undo.UndoManager undo;
  late String id;
  late String scene1;
  late String scene2;
  late String textId;
  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(TimelineScreen)))!;

  bool get onTimeline => find.byType(TimelineScreen).evaluate().isNotEmpty;

  List<Scene> get scenes => service.scenesOf(id);

  Scene? sceneOf(String sceneId) =>
      scenes.where((s) => s.id == sceneId).firstOrNull;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  // What the preview shows.
  Widget? get _preview {
    final f = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_TimelinePreview',
    );
    final e = f.evaluate();
    return e.isEmpty ? null : e.first.widget;
  }

  int? get shownFrame => (_preview as dynamic)?.frameIndex as int?;
  String? get shownScene => (_preview as dynamic)?.sceneId as String?;

  String? get badge {
    final f = find.byKey(const Key('timelinePreviewFrameCount'));
    if (f.evaluate().isEmpty) return null;
    return tester.widget<Text>(f).data;
  }

  /// Whether the play button shows the pause symbol (playing).
  bool get shownPlaying =>
      find.byTooltip(l10n.commonPause).evaluate().isNotEmpty;

  _TSnap snap() {
    final project = service.projects.firstWhere((p) => p.id == id);
    final all = service.tileManagerOf(id).exportAll();
    final tiles = <String, String>{};
    final inWork = <String>{};
    final frames = <String, List<String>>{};
    for (final scene in scenes) {
      final list = <String>[];
      for (var f = 0; f < scene.frames.length; f++) {
        final parts = <String>[];
        // What the frame shows: a held cell (保持セル) shows the drawing it
        // holds.
        for (final l in service.layersOf(id, scene.id, f)) {
          final key = service.tileKeyFor(id, scene.id, f, l.id);
          inWork.add(key);
          if (l.type == LayerType.normal) {
            final t = all[key];
            if (t == null) {
              parts.add('-');
              continue;
            }
            final keys = t.keys.toList()..sort();
            final crcs = <String>[];
            for (final k in keys) {
              final bytes = Uint8List.fromList(t[k]!);
              if (_transparent(bytes)) continue;
              crcs.add(crc32Of(bytes).toRadixString(16));
            }
            parts.add(crcs.isEmpty ? '-' : crcs.join('.'));
          }
        }
        list.add(parts.join('+'));
      }
      frames[scene.id] = list;
    }
    for (final e in all.entries) {
      if (!inWork.contains(e.key)) continue;
      final keys = e.value.keys.toList()..sort();
      for (final k in keys) {
        final bytes = Uint8List.fromList(e.value[k]!);
        if (_transparent(bytes)) continue;
        tiles['${e.key}@$k'] = crc32Of(bytes).toRadixString(16);
      }
    }
    return _TSnap(
      // The saved length in seconds is derived from the frames and some scene
      // edits leave it stale (reported separately): not compared here.
      NiaproSerializer.contentSignature(
        project,
        scenes,
      ).replaceFirst(RegExp(r'"durationSeconds":\d+,'), ''),
      frames,
      tiles,
      [for (final s in scenes) s.id],
    );
  }

  /// The timeline materials of [sceneId]: id → (first frame, length).
  Map<String, (int, int)> materialsOf(String sceneId) {
    final out = <String, (int, int)>{};
    final scene = sceneOf(sceneId);
    if (scene == null) return out;
    for (final frame in scene.frames) {
      for (final l in frame.layers) {
        if (l.type != LayerType.timelineText &&
            l.type != LayerType.timelineImage &&
            l.type != LayerType.timelineVideo) {
          continue;
        }
        final start = (l.rangeStart ?? 1) - 1;
        final end = l.rangeEnd ?? (start + 1);
        out[l.id] = (start, (end - start).clamp(1, 1 << 30));
      }
    }
    for (final a in scene.audioClips) {
      out[a.id] = (a.startFrame, a.lengthFrames);
    }
    return out;
  }

  Layer? layer(String layerId) {
    for (final scene in scenes) {
      for (final frame in scene.frames) {
        for (final l in frame.layers) {
          if (l.id == layerId) return l;
        }
      }
    }
    return null;
  }
}

bool _transparent(Uint8List tile) {
  for (var i = 3; i < tile.length; i += 4) {
    if (tile[i] != 0) return false;
  }
  return true;
}

typedef _Check = void Function(_TCtx c, _TSnap before, _TSnap after);

class _Op {
  const _Op(
    this.name,
    this.run, {
    this.check,
    this.lastingCheck,
    this.undoable = true,
    this.lostBy = const {},
    this.leavesOpen = false,
  });

  final String name;
  final Future<void> Function(_TCtx c) run;
  final _Check? check;

  /// What the operation did is still there after the next one.
  final _Check? lastingCheck;

  /// Whether what it does is one step of the work's history.
  final bool undoable;

  /// Operations after which what this one did may rightly be gone.
  final Set<String> lostBy;

  /// Leaves the frame selection (or the move cursor) open on purpose.
  final bool leavesOpen;
}

/// Operations that take back or change what the one before did.
const _structural = {
  'undo',
  'deleteScene',
  'changeLength',
  'deleteFrame',
  'cutPasteFrame',
  'moveFrame',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_tl_pairs_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    installFakePathProvider(() => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': Platform.environment['PAIRS_LANG'] ?? 'ja',
      'timeline_preview_height_fraction': 0.28,
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    for (var i = 0; i < 5; i++) {
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        break;
      } on FileSystemException {
        sleep(const Duration(milliseconds: 20));
      }
    }
  });

  // ─── Driving the screen ───────────────────────────────────────────────

  Future<void> settle(_TCtx c, [int rounds = 4]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapF(_TCtx c, Finder f, {int rounds = 4}) async {
    await Scrollable.ensureVisible(c.tester.element(f.first), alignment: 0.5);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Future<void> tapTooltip(_TCtx c, String tooltip, {int rounds = 4}) =>
      tapF(c, find.byTooltip(tooltip), rounds: rounds);

  Finder cell(int i) => find.byKey(ValueKey('timelineFrameCell$i'));

  /// Any open popup menu (some menus hold private value types).
  final anyMenu = find.byWidgetPredicate((w) => w is PopupMenuItem);

  int currentFrame(_TCtx c) => c.shownFrame ?? 0;

  String currentScene(_TCtx c) => c.shownScene ?? c.scene1;

  Future<void> sendKey(
    _TCtx c,
    LogicalKeyboardKey key, {
    bool ctrl = false,
  }) async {
    if (ctrl) await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await c.tester.sendKeyEvent(key);
    if (ctrl) await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(c, 2);
  }

  /// Long-presses the cell of the current frame (starts selecting frames).
  Future<bool> longPressCurrentCell(_TCtx c) async {
    final f = cell(currentFrame(c));
    if (f.hitTestable().evaluate().isEmpty && f.evaluate().isNotEmpty) {
      // The current cell is centred horizontally by the timeline; only
      // the vertical scroll can have left it off screen.
      await Scrollable.ensureVisible(c.tester.element(f.first), alignment: 0.5);
      await c.tester.pump();
    }
    if (f.hitTestable().evaluate().isEmpty) {
      c.log.add('(the current frame cell is not on screen)');
      return false;
    }
    await c.tester.longPress(f);
    await settle(c, 3);
    if (find.byKey(const Key('timelineContextToolbar')).evaluate().isEmpty) {
      c.log.add('(no selection bar after the long press)');
      return false;
    }
    return true;
  }

  Future<void> chooseSelectionAction(_TCtx c, String label) async {
    await tapF(c, find.byKey(const Key('timelineSelectionActions')));
    final item = find.text(label).last;
    await c.tester.tap(item);
    await settle(c, 4);
  }

  Future<void> endSelection(_TCtx c) async {
    final done = find.byKey(const Key('timelineSelectionDone'));
    if (done.evaluate().isNotEmpty) await tapF(c, done);
  }

  Future<void> confirmPlacement(_TCtx c) async {
    final confirm = find.widgetWithText(
      FilledButton,
      c.l10n.timelineConfirmButton,
    );
    if (confirm.evaluate().isEmpty) {
      c.log.add('(no 決定 on the placement bar)');
      return;
    }
    await tapF(c, confirm, rounds: 6);
  }

  Future<void> openSceneMenu(_TCtx c, String sceneId) async {
    await tapF(c, find.byKey(ValueKey('timelineSceneMenu_$sceneId')));
  }

  Finder textClip(String id) => find.byKey(ValueKey('timelineClip-$id'));

  /// Steps the playhead to [target] one frame at a time, checking the
  /// frame shown after every step: the arrow keys first, and the step
  /// buttons when a key does not move it (the focus is elsewhere). The
  /// timeline keeps the current frame centred in the track area, so
  /// stepping to a frame is also how a user brings its cell — and the
  /// clips over it — on screen at a narrow width with a wide track-label
  /// column (320px, Spanish, 1.25x text: the label column takes over
  /// half the width and a cell two frames ahead is off the right edge).
  /// Dragging the strip instead would stop playback (the scroll sync
  /// halts it) and snap the playhead to wherever the drag ended.
  Future<bool> goToFrame(_TCtx c, int target) async {
    var guard = 0;
    while (currentFrame(c) != target && guard++ < 40) {
      final before = currentFrame(c);
      final forward = before < target;
      await sendKey(
        c,
        forward ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft,
      );
      if (currentFrame(c) == before) {
        final step = find.byTooltip(
          forward ? c.l10n.timelineStepForward : c.l10n.timelineStepBack,
        );
        if (step.evaluate().isEmpty) break;
        await tapF(c, step, rounds: 1);
        if (currentFrame(c) == before) break;
      }
    }
    if (currentFrame(c) != target) {
      c.log.add(
        'goToFrame: frame ${target + 1} not reached '
        '(at ${currentFrame(c) + 1}, playing ${c.shownPlaying})',
      );
      return false;
    }
    return true;
  }

  /// Brings the clip [id] into tappable view and says whether it is.
  ///
  /// Not playing: step the playhead to the clip's middle frame (the
  /// timeline centres it, so the bar's centre comes on screen however
  /// wide the label column is), then scroll the tracks vertically until
  /// the row is centred. `ensureVisible` alone cannot do the horizontal
  /// part: the bar is positioned over the track grid, not inside the
  /// horizontal scrollable.
  ///
  /// Playing ([whilePlaying]): scrolling the strip would stop playback,
  /// so only the row is scrolled into view vertically and the playhead
  /// itself is waited for to carry the bar on screen, checking that it
  /// is still playing throughout.
  Future<bool> revealClip(
    _TCtx c,
    String id, {
    bool whilePlaying = false,
  }) async {
    if (textClip(id).hitTestable().evaluate().isNotEmpty) return true;
    final range = c.materialsOf(currentScene(c))[id];
    if (range == null) {
      c.log.add('revealClip: $id is not a material of the scene shown');
      return false;
    }
    Future<void> centreRow() async {
      if (textClip(id).evaluate().isEmpty) return;
      await Scrollable.ensureVisible(
        c.tester.element(textClip(id).first),
        alignment: 0.5,
      );
      await c.tester.pump();
    }

    if (whilePlaying) {
      await centreRow();
      // A whole loop of both scenes at the fixture's 3fps is 3s; wait
      // a little longer than that for the bar to come round.
      for (var i = 0; i < 80; i++) {
        if (textClip(id).hitTestable().evaluate().isNotEmpty) return true;
        if (!c.shownPlaying) break;
        await c.tester.pump(const Duration(milliseconds: 50));
        if (i % 20 == 19) await centreRow();
      }
    } else {
      final count = c.sceneOf(currentScene(c))?.frames.length ?? 0;
      final target = (range.$1 + range.$2 ~/ 2).clamp(0, count - 1);
      await goToFrame(c, target);
      for (var i = 0; i < 12; i++) {
        if (textClip(id).hitTestable().evaluate().isNotEmpty) return true;
        await centreRow();
        if (textClip(id).hitTestable().evaluate().isNotEmpty) return true;
        // A notice may be covering the tracks: wait it out.
        await c.tester.pump(const Duration(milliseconds: 500));
      }
    }
    c.log.add(
      'clip $id still not tappable (rect '
      '${textClip(id).evaluate().isEmpty ? 'not built' : c.tester.getRect(textClip(id).first)}, '
      'frame ${currentFrame(c) + 1}, playing ${c.shownPlaying}, '
      'view ${c.tester.view.physicalSize / c.tester.view.devicePixelRatio})',
    );
    return false;
  }

  Future<bool> openTextEditor(_TCtx c, String layerId) async {
    final bar = textClip(layerId);
    if (!await revealClip(c, layerId, whilePlaying: c.shownPlaying)) {
      c.log.add('(the clip $layerId cannot be pressed)');
      return false;
    }
    await c.tester.tap(bar.hitTestable().first);
    await settle(c, 5);
    if (find.byType(TimelineMaterialEditPanel).evaluate().isEmpty) {
      c.log.add('(tapping the clip did not open its panel)');
      return false;
    }
    return true;
  }

  Future<void> closeEditPanel(_TCtx c) async {
    final close = find.descendant(
      of: find.byType(TimelineMaterialEditPanel),
      matching: find.byTooltip(c.l10n.commonClose),
    );
    if (close.evaluate().isNotEmpty) {
      await tapF(c, close);
    }
  }

  // ─── Checks used everywhere ───────────────────────────────────────────

  /// An exception with the diagnostics that name the widget (an overflow
  /// alone does not say which row overflowed).
  String exceptionText(Object e) {
    if (e is! FlutterError) return '$e';
    final detail = e.diagnostics
        .map((d) => d.toStringDeep().trim().replaceAll('\n', ' '))
        .join(' | ');
    return '$e [$detail]';
  }

  /// Nothing left open: dialogs, sheets, menus, panels, modes.
  void expectClean(_TCtx c, String when, {bool barMayStay = false}) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: ${exceptionText(e)}');
    final left = <String>[
      if (find.byType(Dialog).evaluate().isNotEmpty) 'a dialog',
      if (find.byType(BottomSheet).evaluate().isNotEmpty) 'a sheet',
      if (anyMenu.evaluate().isNotEmpty) 'a menu',
      if (find.byType(TimelineMaterialEditPanel).evaluate().isNotEmpty)
        'the material panel',
      if (find.byType(TimelineStackOrderPanel).evaluate().isNotEmpty)
        'the stack order panel',
      if (!barMayStay &&
          find.byKey(const Key('timelineContextToolbar')).evaluate().isNotEmpty)
        'a selection / placement bar',
      if (find
          .byKey(const Key('timelineSplitApplyButton'))
          .evaluate()
          .isNotEmpty)
        'the split bar',
      if (find
          .byTooltip(c.l10n.timelineFullscreenPreviewCloseTooltip)
          .evaluate()
          .isNotEmpty)
        'the full-screen preview',
    ];
    if (left.isNotEmpty) c.problem('$when left open: ${left.join(', ')}');
  }

  /// The preview, the frame count, the scene chips and the clip bars show
  /// what the work holds.
  void expectShownAsData(_TCtx c, String when) {
    if (!c.onTimeline) return;
    final sceneId = c.shownScene;
    final frame = c.shownFrame;
    if (sceneId == null || frame == null) {
      c.problem('$when: no preview');
      return;
    }
    final scene = c.sceneOf(sceneId);
    if (scene == null) {
      c.problem('$when: the preview shows a scene that is gone ($sceneId)');
      return;
    }
    final count = scene.frames.length;
    if (frame < 0 || frame >= count) {
      c.problem(
        '$when: the preview shows frame ${frame + 1} of '
        '"${sceneLabel(c.l10n, scene)}", which has $count frames',
      );
    }
    final badge = c.badge;
    if (badge != null && badge != '${frame + 1}/$count') {
      c.problem(
        '$when: the frame count shows $badge, the preview frame '
        '${frame + 1} of $count',
      );
    }
    // The active scene chip must itself be visible and selected.
    final label = sceneLabel(c.l10n, scene);
    final sceneChips = find.descendant(
      of: find.byKey(const ValueKey('timelineSceneTabsList')),
      matching: find.byType(ChoiceChip),
    );
    final activeChip = find.byKey(ValueKey('timelineSceneChip-$sceneId'));
    if (sceneChips.evaluate().isNotEmpty &&
        find.byType(TimelineMaterialEditPanel).evaluate().isEmpty) {
      final visible = activeChip.hitTestable();
      if (visible.evaluate().isEmpty) {
        final chipRect = activeChip.evaluate().isEmpty
            ? 'not built'
            : '${c.tester.getRect(activeChip)}';
        final listRect = c.tester.getRect(
          find.byKey(const ValueKey('timelineSceneTabsList')),
        );
        c.problem(
          '$when: the preview shows "$label", but its scene chip is not '
          'visible (chip $chipRect, strip $listRect, '
          'view ${c.tester.view.physicalSize / c.tester.view.devicePixelRatio})',
        );
      } else if (!c.tester.widget<ChoiceChip>(activeChip).selected) {
        c.problem(
          '$when: the scene chip for "$label" is visible but not selected',
        );
      }
    }
    // Frame cells: none past the end.
    for (var i = count; i < count + 4; i++) {
      if (cell(i).evaluate().isNotEmpty) {
        c.problem('$when: a frame cell ${i + 1} is shown for $count frames');
        break;
      }
    }
    // Clip bars at the frames their material shows at.
    final data = c.materialsOf(sceneId);
    final bars = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('timelineClip-'),
    );
    final cells = <int, Rect>{
      for (var i = 0; i < count; i++)
        if (cell(i).evaluate().isNotEmpty) i: c.tester.getRect(cell(i)),
    };
    double? cellW;
    if (cells.length >= 2) {
      final ks = cells.keys.toList()..sort();
      cellW =
          (cells[ks.last]!.left - cells[ks.first]!.left) / (ks.last - ks.first);
    }
    for (final e in bars.evaluate()) {
      final clipId = (e.widget.key! as ValueKey<String>).value.substring(
        'timelineClip-'.length,
      );
      final range = data[clipId];
      if (range == null) {
        c.problem(
          '$when: the clip bar $clipId is shown, but the scene has '
          'no such material',
        );
        continue;
      }
      if (cellW == null || cells.isEmpty) continue;
      final rect = c.tester.getRect(find.byWidget(e.widget));
      final anyIndex = cells.keys.first;
      final expectedLeft =
          cells[anyIndex]!.left + (range.$1 - anyIndex) * cellW;
      if ((rect.left - expectedLeft).abs() > cellW / 2) {
        final shownStart =
            anyIndex + ((rect.left - cells[anyIndex]!.left) / cellW).round();
        c.problem(
          '$when: the clip bar of $clipId starts at frame '
          '${shownStart + 1}, its material at frame ${range.$1 + 1}',
        );
      }
      final expectedWidth = range.$2 * cellW;
      if ((rect.width - expectedWidth).abs() > cellW / 2 && rect.width > 30) {
        c.problem(
          '$when: the clip bar of $clipId is '
          '${(rect.width / cellW).round()} frames long, its material '
          '${range.$2}',
        );
      }
    }
  }

  /// When the play button shows that nothing plays, the frame stays put.
  Future<void> expectStillWhenPaused(_TCtx c, String when) async {
    if (!c.onTimeline || c.shownPlaying) return;
    final before = c.shownFrame;
    await settle(c, 8);
    final after = c.shownFrame;
    if (before != after) {
      c.problem(
        '$when: the play button shows "paused", but the frame moved '
        '${before == null ? '-' : before + 1} → '
        '${after == null ? '-' : after + 1} by itself',
      );
    }
  }

  /// → and ← move the current frame (the keys reach the screen).
  Future<void> expectKeysWork(_TCtx c, String when) async {
    if (!c.onTimeline || c.shownPlaying) return;
    final scene = c.sceneOf(currentScene(c));
    if (scene == null || scene.frames.length < 2) return;
    final start = currentFrame(c);
    final forward = start < scene.frames.length - 1;
    await sendKey(
      c,
      forward ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft,
    );
    final moved = currentFrame(c);
    if (moved != start + (forward ? 1 : -1)) {
      c.problem(
        '$when: ${forward ? '→' : '←'} did not move the frame '
        '(${start + 1} → ${moved + 1})',
      );
      return;
    }
    await sendKey(
      c,
      forward ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight,
    );
  }

  // ─── The operations ───────────────────────────────────────────────────

  Future<void> addTextFlow(_TCtx c, String text) async {
    await tapF(c, find.byKey(const Key('timelineAddMaterialMenu')));
    await c.tester.tap(find.text(c.l10n.timelineAddTextTooltip).last);
    await settle(c, 3);
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    if (field.evaluate().isEmpty) {
      c.problem('the add-text dialog did not open');
      return;
    }
    await c.tester.enterText(field.first, text);
    await c.tester.pump();
    await c.tester.tap(
      find.widgetWithText(FilledButton, c.l10n.commonAdd).last,
    );
    await settle(c, 10);
    await closeEditPanel(c);
  }

  final ops = <_Op>[
    _Op(
      'selectFrame',
      (c) async {
        final from = currentFrame(c);
        final count = c.sceneOf(currentScene(c))!.frames.length;
        final target = from + 2 < count
            ? from + 2
            : (from - 2).clamp(0, count - 1);
        c.notes['selectFrame.target'] = target;
        final f = cell(target);
        if (f.hitTestable().evaluate().isEmpty) {
          // At a narrow width the cell two frames ahead can be off the
          // right edge (the label column is wide): step the playhead to
          // it, which centres it, as a user would before tapping it.
          if (!await goToFrame(c, target)) {
            c.log.add('selectFrame: cell ${target + 1} not on screen');
            c.notes.remove('selectFrame.target');
            return;
          }
          if (f.evaluate().isNotEmpty) {
            await Scrollable.ensureVisible(
              c.tester.element(f.first),
              alignment: 0.5,
            );
            await c.tester.pump();
          }
        }
        if (f.hitTestable().evaluate().isEmpty) {
          c.log.add(
            'selectFrame: cell ${target + 1} still not tappable at frame '
            '${currentFrame(c) + 1} (rect '
            '${f.evaluate().isEmpty ? 'not built' : c.tester.getRect(f.first)})',
          );
          c.notes.remove('selectFrame.target');
          return;
        }
        await c.tester.tap(f.hitTestable().first);
        await settle(c, 3);
      },
      check: (c, b, a) {
        final t = c.notes['selectFrame.target'] as int?;
        if (t != null && c.shownFrame != t) {
          c.problem(
            'tapping frame ${t + 1} shows frame ${(c.shownFrame ?? -1) + 1}',
          );
        }
      },
      undoable: false,
    ),
    _Op(
      'keyNext',
      (c) async {
        c.notes['keyNext.from'] = currentFrame(c);
        await sendKey(c, LogicalKeyboardKey.arrowRight);
      },
      check: (c, b, a) {
        if (c.shownPlaying) return; // → steps while it plays on
        final from = c.notes['keyNext.from']! as int;
        final count = c.sceneOf(currentScene(c))!.frames.length;
        final want = (from + 1).clamp(0, count - 1);
        if (currentFrame(c) != want) {
          c.problem('→ moved the frame ${from + 1} → ${currentFrame(c) + 1}');
        }
      },
      undoable: false,
    ),
    _Op(
      'stepEnd',
      (c) async {
        await tapTooltip(c, c.l10n.timelineSkipToEnd);
      },
      check: (c, b, a) {
        final count = c.sceneOf(currentScene(c))!.frames.length;
        if (currentFrame(c) != count - 1) {
          c.problem('最終フレームへ shows frame ${currentFrame(c) + 1} of $count');
        }
      },
      undoable: false,
    ),
    _Op(
      'play',
      // Starts playing and leaves it playing.
      (c) async {
        await tapTooltip(c, c.l10n.commonPlay, rounds: 2);
        await c.tester.pump(const Duration(milliseconds: 700));
        await settle(c, 1);
      },
      check: (c, b, a) {
        if (!c.shownPlaying) c.problem('再生 did not start playing');
      },
      undoable: false,
    ),
    _Op('playPause', (c) async {
      await tapTooltip(c, c.l10n.commonPlay, rounds: 2);
      await c.tester.pump(const Duration(milliseconds: 900));
      if (find.byTooltip(c.l10n.commonPause).evaluate().isEmpty) {
        c.problem('再生 did not start playing');
        return;
      }
      await tapTooltip(c, c.l10n.commonPause, rounds: 2);
    }, undoable: false),
    _Op(
      'addFrame',
      (c) async {
        c.notes['addFrame.scene'] = currentScene(c);
        c.notes['addFrame.count'] = c.sceneOf(currentScene(c))!.frames.length;
        await tapTooltip(c, c.l10n.timelineSkipToEnd);
        final add = find.byTooltip(c.l10n.customAutomationStepAddFrame);
        if (add.hitTestable().evaluate().isEmpty) {
          if (c.shownPlaying) {
            c.log.add('addFrame: the list moves on while playing');
            c.notes.remove('addFrame.count');
          } else {
            c.problem(
              'the frame add button is not on screen at the last frame',
            );
          }
          return;
        }
        await c.tester.tap(add.hitTestable().first);
        await settle(c, 4);
      },
      check: (c, b, a) {
        final s = c.notes['addFrame.scene']! as String;
        final n = c.notes['addFrame.count'] as int?;
        if (n == null) return;
        if ((a.frames[s]?.length ?? 0) != n + 1) {
          c.problem(
            'adding a frame made ${a.frames[s]?.length} frames, not ${n + 1}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'duplicateFrame',
      (c) async {
        final f = currentFrame(c);
        c.notes['dup.scene'] = currentScene(c);
        c.notes['dup.frame'] = f;
        if (!await longPressCurrentCell(c)) {
          c.notes.remove('dup.frame');
          return;
        }
        await chooseSelectionAction(c, c.l10n.themeDuplicateAction);
        await endSelection(c);
      },
      check: (c, b, a) {
        final f = c.notes['dup.frame'] as int?;
        if (f == null) return;
        final s = c.notes['dup.scene']! as String;
        final before = b.frames[s]!;
        final after = a.frames[s]!;
        final want = [...before]..insert(f + 1, before[f]);
        if (!_listEq(after, want)) {
          c.problem('duplicating frame ${f + 1}: $before → $after');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'deleteFrame',
      (c) async {
        final f = currentFrame(c);
        c.notes['del.scene'] = currentScene(c);
        c.notes['del.frame'] = f;
        if (!await longPressCurrentCell(c)) {
          c.notes.remove('del.frame');
          return;
        }
        await chooseSelectionAction(c, c.l10n.commonDelete);
        await endSelection(c);
      },
      check: (c, b, a) {
        final f = c.notes['del.frame'] as int?;
        if (f == null) return;
        final s = c.notes['del.scene']! as String;
        final before = b.frames[s]!;
        final after = a.frames[s]!;
        if (before.length <= 1) return;
        final want = [...before]..removeAt(f);
        if (!_listEq(after, want)) {
          c.problem('deleting frame ${f + 1}: $before → $after');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'moveFrame',
      // The current frame moves two places later.
      (c) async {
        final f = currentFrame(c);
        final count = c.sceneOf(currentScene(c))!.frames.length;
        if (f + 3 > count) {
          c.log.add('moveFrame: not enough frames after ${f + 1}');
          return;
        }
        c.notes['move.scene'] = currentScene(c);
        c.notes['move.frame'] = f;
        if (!await longPressCurrentCell(c)) {
          c.notes.remove('move.frame');
          return;
        }
        await chooseSelectionAction(c, c.l10n.commonMove);
        // The cursor starts after the frame; put it before frame f+3.
        final target = cell(f + 2);
        if (target.hitTestable().evaluate().isEmpty) {
          c.log.add('moveFrame: cell ${f + 3} not on screen');
        } else {
          await c.tester.tap(target.hitTestable().first);
          await settle(c, 3);
        }
        c.notes['move.to'] = f + 2;
        await confirmPlacement(c);
      },
      check: (c, b, a) {
        final f = c.notes['move.frame'] as int?;
        if (f == null) return;
        final s = c.notes['move.scene']! as String;
        final before = b.frames[s]!;
        final after = a.frames[s]!;
        final want = [...before];
        final moving = want.removeAt(f);
        want.insert(f + 1, moving);
        if (!_listEq(after, want)) {
          c.problem('moving frame ${f + 1} two places: $before → $after');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'copyFrame',
      // Copies the current frame and leaves it on the clipboard.
      (c) async {
        final f = currentFrame(c);
        final s = currentScene(c);
        if (!await longPressCurrentCell(c)) return;
        c.notes['clip.frames'] = [c.snap().frames[s]![f]];
        c.notes['clipKind'] = 'frames';
        c.notes['clip.cut'] = false;
        c.notes['clip.scene'] = s;
        c.notes['clip.sceneFrames'] = c.snap().frames[s];
        await tapTooltip(c, c.l10n.commonCopy);
        await endSelection(c);
        if (find.byKey(const Key('timelinePasteButton')).evaluate().isEmpty) {
          c.problem('after コピー there is no 貼り付け');
        }
      },
      undoable: false,
    ),
    _Op(
      'copyPasteFrame',
      (c) async {
        final f = currentFrame(c);
        final s = currentScene(c);
        c.notes['cp.scene'] = s;
        if (!await longPressCurrentCell(c)) return;
        c.notes['cp.frame'] = f;
        await tapTooltip(c, c.l10n.commonCopy);
        await tapF(c, find.byKey(const Key('timelinePasteButton')));
        await confirmPlacement(c);
        await endSelection(c);
      },
      check: (c, b, a) {
        final f = c.notes['cp.frame'] as int?;
        if (f == null) return;
        final s = c.notes['cp.scene']! as String;
        final before = b.frames[s]!;
        final after = a.frames[s]!;
        final want = [...before, before[f]];
        if (!_listEq(after, want)) {
          c.problem(
            'copy + paste of frame ${f + 1} at the end: $before → $after',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'cutPasteFrame',
      (c) async {
        final f = currentFrame(c);
        final s = currentScene(c);
        c.notes['cut.scene'] = s;
        if (!await longPressCurrentCell(c)) return;
        c.notes['cut.frame'] = f;
        await tapTooltip(c, c.l10n.commonCut);
        await tapF(c, find.byKey(const Key('timelinePasteButton')));
        await confirmPlacement(c);
        await endSelection(c);
      },
      check: (c, b, a) {
        final f = c.notes['cut.frame'] as int?;
        if (f == null) return;
        final s = c.notes['cut.scene']! as String;
        final before = b.frames[s]!;
        final after = a.frames[s]!;
        if (before.length <= 1) return;
        final want = [...before];
        final moving = want.removeAt(f);
        want.add(moving);
        if (!_listEq(after, want)) {
          c.problem(
            'cut + paste of frame ${f + 1} at the end: $before → $after',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'changeLength',
      // Two frames shorter.
      (c) async {
        final s = currentScene(c);
        final n = c.sceneOf(s)!.frames.length;
        if (n <= 2) {
          c.log.add('changeLength: scene too short');
          return;
        }
        c.notes['len.scene'] = s;
        c.notes['len.to'] = n - 2;
        await tapF(c, find.byKey(const Key('timelineMoreMenu')));
        await c.tester.tap(
          find.text(c.l10n.timelineDurationChangeMenuItem).last,
        );
        await settle(c, 3);
        final field = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await c.tester.enterText(field.first, '${n - 2}');
        await c.tester.pump();
        await c.tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, c.l10n.commonOk),
          ),
        );
        await settle(c, 3);
        // Shrinking a drawn scene asks first.
        final delete = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, c.l10n.commonDelete),
        );
        if (delete.evaluate().isNotEmpty) {
          await c.tester.tap(delete.last);
          await settle(c, 4);
        }
      },
      check: (c, b, a) {
        final s = c.notes['len.scene'] as String?;
        if (s == null) return;
        final to = c.notes['len.to']! as int;
        if ((a.frames[s]?.length ?? 0) != to) {
          c.problem('長さ変更 to $to frames made ${a.frames[s]?.length}');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'addScene',
      (c) async {
        c.notes['addScene.count'] = c.scenes.length;
        await tapF(c, find.byKey(const ValueKey('timelineAddScene')));
      },
      check: (c, b, a) {
        final n = c.notes['addScene.count']! as int;
        if (a.sceneIds.length != n + 1) {
          c.problem('シーンを追加 made ${a.sceneIds.length} scenes, not ${n + 1}');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'switchScene',
      (c) async {
        final ids = c.scenes.map((s) => s.id).toList();
        final at = ids.indexOf(currentScene(c));
        final target = ids[(at + 1) % ids.length];
        c.notes['switch.to'] = target;
        final chip = find.widgetWithText(
          ChoiceChip,
          sceneLabel(c.l10n, c.sceneOf(target)!),
        );
        if (chip.evaluate().isEmpty) {
          c.log.add('switchScene: no chip for $target');
          c.notes.remove('switch.to');
          return;
        }
        await tapF(c, chip);
      },
      check: (c, b, a) {
        final t = c.notes['switch.to'] as String?;
        if (t != null && c.shownScene != t) {
          c.problem('tapping the scene $t shows ${c.shownScene}');
        }
      },
      undoable: false,
    ),
    _Op(
      'renameScene',
      (c) async {
        final s = currentScene(c);
        c.notes['rename.scene'] = s;
        await openSceneMenu(c, s);
        await c.tester.tap(find.text(c.l10n.timelineSceneRenameTitle).last);
        await settle(c, 3);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await c.tester.enterText(field.first, 'リネーム');
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonChange),
              )
              .last,
        );
        await settle(c, 4);
      },
      check: (c, b, a) {
        final s = c.notes['rename.scene']! as String;
        if (c.sceneOf(s)?.name != 'リネーム') {
          c.problem('renaming the scene left the name ${c.sceneOf(s)?.name}');
        }
      },
      lastingCheck: (c, b, a) {
        final s = c.notes['rename.scene']! as String;
        if (c.sceneOf(s) != null && c.sceneOf(s)!.name != 'リネーム') {
          c.problem('the renamed scene is now "${c.sceneOf(s)!.name}"');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'duplicateScene',
      (c) async {
        final s = currentScene(c);
        c.notes['dupScene.count'] = c.scenes.length;
        c.notes['dupScene.frames'] = c.snap().frames[s];
        await openSceneMenu(c, s);
        final sheet = find.byType(BottomSheet);
        await tapF(
          c,
          find
              .descendant(
                of: sheet,
                matching: find.text(c.l10n.themeDuplicateAction),
              )
              .last,
        );
        await settle(c, 4);
      },
      check: (c, b, a) {
        final n = c.notes['dupScene.count']! as int;
        if (a.sceneIds.length != n + 1) {
          c.problem('duplicating a scene made ${a.sceneIds.length} scenes');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'deleteScene',
      // Deletes the scene shown.
      (c) async {
        if (c.scenes.length < 2) {
          c.log.add('deleteScene: only one scene');
          return;
        }
        final s = currentScene(c);
        c.notes['delScene'] = s;
        await openSceneMenu(c, s);
        await tapF(c, find.text(c.l10n.timelineSceneDeleteMenuItem).last);
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, c.l10n.commonDelete),
          ),
        );
        await settle(c, 4);
      },
      check: (c, b, a) {
        final s = c.notes['delScene'] as String?;
        if (s != null && a.sceneIds.contains(s)) {
          c.problem('シーン削除 left the scene $s');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'addText',
      (c) async {
        c.notes['addText.scene'] = currentScene(c);
        c.notes['addText.frame'] = currentFrame(c);
        await addTextFlow(c, 'ADD');
      },
      check: (c, b, a) {
        final s = c.notes['addText.scene']! as String;
        final texts = [
          for (final f in c.sceneOf(s)?.frames ?? const <dynamic>[])
            for (final l in (f.layers as List<Layer>))
              if (l.type == LayerType.timelineText &&
                  l.textObject?.text == 'ADD' &&
                  !b.content.contains('"${l.id}"'))
                l,
        ];
        if (texts.length != 1) {
          c.problem('adding a text made ${texts.length} texts "ADD" in $s');
          return;
        }
        final start = (texts.single.rangeStart ?? 1) - 1;
        final want = c.notes['addText.frame']! as int;
        if (start != want) {
          c.problem(
            'the added text starts at frame ${start + 1}, the current '
            'frame was ${want + 1}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'editText',
      (c) async {
        c.notes['editText.was'] = c.layer(c.textId)?.textObject?.text;
        if (!await openTextEditor(c, c.textId)) return;
        final field = find.descendant(
          of: find.byType(TimelineMaterialEditPanel),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the text panel has no text field');
          await closeEditPanel(c);
          return;
        }
        final next = c.notes['editText.was'] == 'NIXX' ? 'NIXXX' : 'NIXX';
        c.notes['editText.new'] = next;
        await c.tester.enterText(field.first, next);
        await settle(c, 8);
        await closeEditPanel(c);
      },
      check: (c, b, a) {
        final next = c.notes['editText.new'] as String?;
        if (next == null) return;
        if (c.layer(c.textId)?.textObject?.text != next) {
          c.problem(
            'editing the text left "${c.layer(c.textId)?.textObject?.text}"',
          );
        }
      },
      lastingCheck: (c, b, a) {
        final next = c.notes['editText.new'] as String?;
        final now = c.layer(c.textId)?.textObject?.text;
        if (next != null && now != null && now != next) {
          c.problem('the edited text is back to "$now"');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'moveText',
      (c) async {
        c.notes['moveText.done'] = null;
        if (!await openTextEditor(c, c.textId)) return;
        await c.tester.tap(
          find.widgetWithText(ChoiceChip, c.l10n.timelineEditSectionTransform),
        );
        await settle(c, 2);
        final gizmo = find.byType(MaterialTransformGizmo);
        if (gizmo.evaluate().isEmpty) {
          c.log.add('moveText: no gizmo');
          await closeEditPanel(c);
          return;
        }
        c.notes['moveText.keys'] = c.layer(c.textId)?.keyframes.length;
        // Dragging anywhere on the gizmo moves the text, except on its
        // handles: within 24px of a corner of the text's bounds it
        // resizes, and within 24px of the dot above it it turns. At a
        // narrow width the fixture text (12px type, bounds about
        // 22x14 canvas px, preview fit under 2) puts those corners
        // within 24px of the preview centre, so a drag starting at the
        // centre can grab a resize handle and leave x/y at 0 (Linux
        // e2e #361, moveText > redo at 320px). The preview can also be
        // scrolled partly under the header by then (revealing the clip
        // centres its row), and in the real engine the scale
        // recogniser can lose the arena to the body scroll. So: start
        // well away from the handles, check after every drag whether
        // the position actually changed, and retry with a different
        // starting point, pointer kind and drag shape, logging each
        // attempt. `done` is set either way, so the check below still
        // fails the pair if no attempt moved the text.
        String keySig() => [
          for (final k in c.layer(c.textId)?.keyframes ?? const [])
            '${k.frameIndex}:${k.x},${k.y},s${k.scale},r${k.rotation}',
        ].join(' ');
        String posSig() => [
          for (final k in c.layer(c.textId)?.keyframes ?? const [])
            '${k.frameIndex}:${k.x},${k.y}',
        ].join(' ');
        Future<void> bringGizmoIntoView() async {
          if (gizmo.evaluate().isEmpty) return;
          await Scrollable.ensureVisible(
            c.tester.element(gizmo.first),
            alignment: 0.5,
          );
          await settle(c, 2);
        }

        // Starting points as fractions of the gizmo's size from its
        // centre, all far from the text's corners and the turn dot.
        final attempts =
            <
              ({
                String label,
                Offset at,
                Offset drag,
                PointerDeviceKind kind,
                String style,
              })
            >[
              (
                label: 'lower-left touch, stepped',
                at: const Offset(-0.32, 0.28),
                drag: const Offset(48, 16),
                kind: PointerDeviceKind.touch,
                style: 'stepped',
              ),
              (
                label: 'upper-right mouse, stepped',
                at: const Offset(0.32, -0.28),
                drag: const Offset(-56, 20),
                kind: PointerDeviceKind.mouse,
                style: 'stepped',
              ),
              (
                label: 'below-centre touch, timed',
                at: const Offset(0, 0.32),
                drag: const Offset(64, 20),
                kind: PointerDeviceKind.touch,
                style: 'timed',
              ),
              (
                label: 'lower-right mouse, dragFrom',
                at: const Offset(0.32, 0.28),
                drag: const Offset(-72, -24),
                kind: PointerDeviceKind.mouse,
                style: 'dragFrom',
              ),
            ];
        var moved = false;
        for (var i = 0; i < attempts.length && !moved; i++) {
          final a = attempts[i];
          if (i == 2) {
            // The preview sits at the top of the body scroll: bring it
            // back there so no part of it is under the header.
            final body = find.descendant(
              of: find.byKey(const Key('timelineBodyScroll')),
              matching: find.byType(Scrollable),
            );
            if (body.evaluate().isNotEmpty) {
              c.tester.state<ScrollableState>(body.first).position.jumpTo(0);
              await settle(c, 2);
            }
          }
          await bringGizmoIntoView();
          if (gizmo.evaluate().isEmpty) {
            c.log.add('moveText attempt ${i + 1}: the gizmo is gone');
            break;
          }
          final rect = c.tester.getRect(gizmo.first);
          final view =
              c.tester.view.physicalSize / c.tester.view.devicePixelRatio;
          final wanted =
              rect.center + Offset(rect.width * a.at.dx, rect.height * a.at.dy);
          final start = Offset(
            math.min(math.max(wanted.dx, 8.0), view.width - 8),
            math.min(math.max(wanted.dy, 8.0), view.height - 8),
          );
          final beforePos = posSig();
          c.log.add(
            'moveText attempt ${i + 1} (${a.label}): start $start, '
            'gizmo $rect, view $view, '
            'hitTestable ${gizmo.hitTestable().evaluate().isNotEmpty}, '
            'keys [${keySig()}]',
          );
          switch (a.style) {
            case 'timed':
              await c.tester.timedDragFrom(
                start,
                a.drag,
                const Duration(milliseconds: 700),
                kind: a.kind,
              );
            case 'dragFrom':
              await c.tester.dragFrom(
                start,
                a.drag,
                kind: a.kind,
                warnIfMissed: false,
              );
            default:
              final drag = await c.tester.startGesture(start, kind: a.kind);
              // Hold briefly so the recogniser wins the arena before
              // the movement starts, then move in steps with real
              // frames between them.
              await c.tester.pump(const Duration(milliseconds: 200));
              for (var step = 0; step < 4; step++) {
                await drag.moveBy(a.drag / 4);
                await c.tester.pump(const Duration(milliseconds: 60));
              }
              await drag.up();
          }
          await settle(c, 3);
          moved = posSig() != beforePos;
          c.log.add(
            'moveText attempt ${i + 1}: moved $moved, keys [${keySig()}]',
          );
        }
        c.notes['moveText.moved'] = moved;
        c.notes['moveText.done'] = true;
        await closeEditPanel(c);
      },
      check: (c, b, a) {
        if (c.notes['moveText.done'] != true) return;
        final keys = c.layer(c.textId)?.keyframes ?? const [];
        if (keys.isEmpty || keys.every((k) => k.x == 0 && k.y == 0)) {
          c.problem(
            'dragging the text in the preview did not move it '
            '(keys [${keys.map((k) => '${k.frameIndex}:${k.x},${k.y},s${k.scale},r${k.rotation}').join(' ')}])',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'deleteText',
      (c) async {
        c.notes['deleteText.done'] = null;
        if (!await openTextEditor(c, c.textId)) return;
        final delete = find.descendant(
          of: find.byType(TimelineMaterialEditPanel),
          matching: find.byTooltip(c.l10n.commonDelete),
        );
        if (delete.evaluate().isNotEmpty) {
          await c.tester.tap(delete);
        } else {
          // A narrow panel folds its header actions into a menu.
          await tapF(c, find.byKey(const ValueKey('materialPanelMoreActions')));
          await tapF(c, find.text(c.l10n.commonDelete).last);
        }
        await settle(c, 3);
        final confirm = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        );
        if (confirm.evaluate().isNotEmpty) {
          await c.tester.tap(confirm.last);
          await settle(c, 4);
        }
        c.notes['deleteText.done'] = true;
      },
      check: (c, b, a) {
        if (c.notes['deleteText.done'] == true && c.layer(c.textId) != null) {
          c.problem('deleting the text left it in the work');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'stackOrder',
      (c) async {
        c.notes['stack.moved'] = null;
        await tapTooltip(c, c.l10n.timelineStackOrderTitle);
        final panel = find.byType(TimelineStackOrderPanel);
        if (panel.evaluate().isEmpty) {
          c.problem('重なり順 did not open its panel');
          return;
        }
        // Any row that can move (up first, else down).
        Finder movable(String tip) => find.descendant(
          of: panel,
          matching: find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == tip && w.onPressed != null,
          ),
        );
        final up = movable(c.l10n.timelineStackMoveUp);
        final down = movable(c.l10n.timelineStackMoveDown);
        final target = up.evaluate().isNotEmpty ? up : down;
        if (target.evaluate().isNotEmpty) {
          c.notes['stack.scene'] = currentScene(c);
          c.notes['stack.before'] = jsonEncode(
            c.sceneOf(currentScene(c))!.stack.toJson(),
          );
          await tapF(c, target);
          c.notes['stack.moved'] = true;
        } else {
          c.log.add('stackOrder: nothing can move');
        }
        await tapF(
          c,
          find.descendant(
            of: panel,
            matching: find.byTooltip(c.l10n.commonClose),
          ),
        );
      },
      check: (c, b, a) {
        if (c.notes['stack.moved'] != true) return;
        final scene = c.sceneOf(c.notes['stack.scene']! as String);
        if (scene != null &&
            jsonEncode(scene.stack.toJson()) == c.notes['stack.before']) {
          c.problem('手前へ/奥へ in 重なり順 did not change the order');
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'addEffect',
      (c) async {
        c.notes['effect.scene'] = currentScene(c);
        c.notes['effect.count'] = c
            .sceneOf(currentScene(c))!
            .effectFilters
            .length;
        await tapTooltip(c, c.l10n.timelineEffectFilterLabel);
        await tapF(c, find.byKey(const ValueKey('timelineEffectFilterAdd')));
        final tiles = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ListTile),
        );
        if (tiles.evaluate().isEmpty) {
          c.problem('the add-effect list did not open');
          return;
        }
        await c.tester.tap(tiles.first);
        await settle(c, 3);
        // Close the sheet.
        await c.tester.tapAt(const Offset(195, 60));
        await settle(c, 4);
      },
      check: (c, b, a) {
        final s = c.notes['effect.scene']! as String;
        final n = c.notes['effect.count']! as int;
        if ((c.sceneOf(s)?.effectFilters.length ?? 0) != n + 1) {
          c.problem(
            'adding an effect filter made '
            '${c.sceneOf(s)?.effectFilters.length} filters, not ${n + 1}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'cameraKf',
      (c) async {
        c.notes['cam.scene'] = currentScene(c);
        c.notes['cam.frame'] = currentFrame(c);
        await tapTooltip(c, c.l10n.timelineAddCameraKfTooltip);
        // A sheet or a dialog to set it: keep the values.
        final save = find.widgetWithText(FilledButton, c.l10n.commonAdd);
        final ok = find.widgetWithText(FilledButton, c.l10n.commonOk);
        final saveAlt = find.widgetWithText(FilledButton, c.l10n.commonSave);
        for (final f in [save, ok, saveAlt]) {
          if (f.evaluate().isNotEmpty) {
            await tapF(c, f.last);
            break;
          }
        }
        if (find.byType(BottomSheet).evaluate().isNotEmpty) {
          // A key is already there: its sheet saves only a change.
          c.log.add('cameraKf: a key was already at this frame');
          await c.tester.binding.handlePopRoute();
          await settle(c, 4);
        }
      },
      check: (c, b, a) {
        final s = c.notes['cam.scene']! as String;
        final f = c.notes['cam.frame']! as int;
        final keys = c.sceneOf(s)?.cameraKeyframes ?? const [];
        if (!keys.any((k) => k.frameIndex == f)) {
          c.problem(
            'カメラキーフレーム追加 left no key at frame ${f + 1}: '
            '${keys.map((k) => k.frameIndex + 1).toList()}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'timestamp',
      (c) async {
        c.notes['ts.scene'] = currentScene(c);
        c.notes['ts.frame'] = currentFrame(c);
        await tapTooltip(c, c.l10n.timelineMarkerTrackLabel);
        final field = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the timestamp dialog did not open');
          return;
        }
        await c.tester.enterText(field.first, 'mark');
        await c.tester.pump();
        await tapF(
          c,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, c.l10n.commonAdd),
          ),
        );
      },
      check: (c, b, a) {
        final s = c.notes['ts.scene']! as String;
        final f = c.notes['ts.frame']! as int;
        final marks = c.sceneOf(s)?.markers ?? const [];
        if (!marks.any((m) => m.frameIndex == f && m.comment == 'mark')) {
          c.problem(
            'the timestamp is not at frame ${f + 1}: '
            '${marks.map((m) => '${m.frameIndex + 1}:${m.comment}').toList()}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op('undo', (c) async {
      c.notes['undo.could'] = c.undo.canUndoFor(c.id);
      await tapTooltip(c, c.l10n.commonUndo);
    }, undoable: false),
    _Op('redo', (c) async {
      await tapTooltip(c, c.l10n.commonRedo);
    }, undoable: false),
    _Op('canvasTrip', (c) async {
      final s = currentScene(c);
      final f = currentFrame(c);
      c.notes['trip.at'] = (s, f);
      await tapTooltip(c, c.l10n.timelineBackToCanvasTooltip, rounds: 10);
      if (find.byType(CanvasScreen).evaluate().isEmpty) {
        c.problem('キャンバスへ did not open the canvas');
        return;
      }
      final area = c.tester.widget<CanvasArea>(find.byType(CanvasArea));
      // A held cell (保持セル): the canvas edits the drawing it holds.
      if (area.sceneId != s ||
          area.currentFrame != c.service.drawnFrameIndex(c.id, s, f)) {
        c.problem(
          'the canvas opened on ${area.sceneId} frame '
          '${area.currentFrame + 1}, the timeline showed $s frame ${f + 1}',
        );
      }
      await c.tester.tap(find.byKey(const Key('canvasTimelineModeButton')));
      await settle(c, 10);
      if (!c.onTimeline) {
        c.problem('the canvas did not go back to the timeline');
        return;
      }
      if (c.shownScene != s || c.shownFrame != f) {
        c.problem(
          'back on the timeline at ${c.shownScene} frame '
          '${(c.shownFrame ?? -1) + 1}, it was $s frame ${f + 1}',
        );
      }
    }, undoable: false),
    _Op('moreMenu', (c) async {
      await tapF(c, find.byKey(const Key('timelineMoreMenu')));
      if (find.text(c.l10n.timelineDurationChangeMenuItem).evaluate().isEmpty) {
        c.problem('⋮ did not open its menu');
      }
      await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(c, 3);
    }, undoable: false),
    _Op('exportTrip', (c) async {
      await tapF(c, find.byKey(const Key('timelineExportButton')), rounds: 6);
      if (c.onTimeline &&
          find.byType(TimelineScreen).hitTestable().evaluate().isNotEmpty) {
        c.problem('書き出し did not open the export screen');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }, undoable: false),
    _Op('zoom', (c) async {
      final at = c.tester.getCenter(cell(currentFrame(c)));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await c.tester.sendEventToBinding(pointer.hover(at));
      await c.tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
      await c.tester.pump();
      await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(c, 3);
    }, undoable: false),
    _Op('fullscreen', (c) async {
      await tapF(c, find.byKey(const Key('timelinePreviewFullscreenButton')));
      final close = find.byTooltip(
        c.l10n.timelineFullscreenPreviewCloseTooltip,
      );
      if (close.evaluate().isEmpty) {
        c.problem('the full-screen button did not show the full preview');
        return;
      }
      await tapF(c, close);
    }, undoable: false),
    _Op(
      'splitText',
      // Splits the fixture's text at a frame inside it.
      (c) async {
        final range = c.materialsOf(currentScene(c))[c.textId];
        if (range == null || range.$2 < 2) {
          c.log.add('splitText: no text to split here');
          return;
        }
        Finder splitButton() =>
            find
                .byKey(const Key('timelineSplitModeButton'))
                .evaluate()
                .isNotEmpty
            ? find.byKey(const Key('timelineSplitModeButton'))
            : find.byKey(const ValueKey('pcCommandSplit'));
        if (splitButton().evaluate().isEmpty) {
          await endSelection(c);
          await closeEditPanel(c);
          await settle(c, 2);
        }
        if (splitButton().evaluate().isEmpty) {
          c.log.add(
            'splitText: no split button (selection bar '
            '${find.byKey(const Key('timelineContextToolbar')).evaluate().length}, '
            'panel ${find.byType(TimelineMaterialEditPanel).evaluate().length})',
          );
          return;
        }
        await tapF(c, splitButton());
        // Go to the text's second frame.
        final target = range.$1 + (c.notes['split.offset'] as int? ?? 1);
        var guard = 0;
        while (currentFrame(c) != target && guard++ < 12) {
          await sendKey(
            c,
            currentFrame(c) < target
                ? LogicalKeyboardKey.arrowRight
                : LogicalKeyboardKey.arrowLeft,
          );
        }
        if (currentFrame(c) != target) {
          // Keys may not reach: use the step buttons.
          while (currentFrame(c) != target && guard++ < 24) {
            await tapTooltip(
              c,
              currentFrame(c) < target
                  ? c.l10n.timelineStepForward
                  : c.l10n.timelineStepBack,
              rounds: 1,
            );
          }
        }
        c.notes['split.frame'] = currentFrame(c);
        await tapF(c, find.byKey(const Key('timelineSplitApplyButton')));
        final cancel = find.byKey(const Key('timelineSplitCancelButton'));
        if (cancel.evaluate().isNotEmpty) await tapF(c, cancel);
      },
      check: (c, b, a) {
        final f = c.notes['split.frame'] as int?;
        if (f == null) return;
        final texts = c
            .materialsOf(currentScene(c))
            .entries
            .where((e) => c.layer(e.key)?.type == LayerType.timelineText)
            .toList();
        if (!texts.any((e) => e.value.$1 == f)) {
          c.problem(
            'splitting at frame ${f + 1} left texts '
            '${texts.map((e) => '${e.value.$1 + 1}+${e.value.$2}').toList()}',
          );
        }
      },
      lostBy: _structural,
    ),
    _Op(
      'selectFramesOpen',
      // Long-presses the current frame and leaves it selected.
      (c) async {
        final f = currentFrame(c);
        final s = currentScene(c);
        if (!await longPressCurrentCell(c)) return;
        c.notes['sel.frame'] = c.snap().frames[s]![f];
      },
      undoable: false,
      leavesOpen: true,
    ),
    _Op(
      'moveModeOpen',
      // Chooses 移動 for the current frame and leaves the cursor open.
      (c) async {
        final f = currentFrame(c);
        final s = currentScene(c);
        if (!await longPressCurrentCell(c)) return;
        c.notes['sel.frame'] = c.snap().frames[s]![f];
        await chooseSelectionAction(c, c.l10n.commonMove);
      },
      undoable: false,
      leavesOpen: true,
    ),
    _Op(
      'copyScene',
      // Copies the scene shown from its ︙ menu (left on the clipboard).
      (c) async {
        final s = currentScene(c);
        await openSceneMenu(c, s);
        await tapF(
          c,
          find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.text(c.l10n.commonCopy),
              )
              .last,
        );
        await settle(c, 3);
        c.notes['sceneClip.id'] = s;
        c.notes['sceneClip.frames'] = c.snap().frames[s];
        c.notes['clipKind'] = 'scene';
      },
      undoable: false,
    ),
    _Op(
      'copyClip',
      // Selects the text clip and copies it (left on the clipboard).
      (c) async {
        await tapF(c, find.byKey(const Key('timelineSelectionMenu')));
        await c.tester.tap(find.text(c.l10n.timelineSelectionClips).last);
        await settle(c, 3);
        await c.tester.pump(const Duration(milliseconds: 400));
        if (find
            .byKey(const Key('timelineContextToolbar'))
            .evaluate()
            .isEmpty) {
          // No clips in this scene: the item is disabled.
          c.log.add('copyClip: no clips to select here');
          if (anyMenu.evaluate().isNotEmpty) {
            await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await settle(c, 3);
          }
          return;
        }
        final bar = textClip(c.textId);
        if (!await revealClip(c, c.textId)) {
          c.log.add('copyClip: the text clip is not on screen');
          await endSelection(c);
          return;
        }
        await c.tester.tap(bar.hitTestable().first);
        await settle(c, 2);
        if (find
            .descendant(of: bar, matching: find.byIcon(Icons.check_circle))
            .evaluate()
            .isEmpty) {
          c.log.add('copyClip: tapping the clip did not select it');
          await endSelection(c);
          return;
        }
        await tapTooltip(c, c.l10n.commonCopy);
        c.notes['clipClip.text'] = c.layer(c.textId)?.textObject?.text;
        c.notes['clipClip.lengthFrames'] = c
            .materialsOf(currentScene(c))[c.textId]
            ?.$2;
        c.notes['clipKind'] = 'clip';
        await endSelection(c);
      },
      undoable: false,
    ),
  ];

  /// Runs [op]; an operation that cannot be driven in the state the one
  /// before left (its button is not there) is logged, not a problem.
  Future<void> drive(_TCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e) {
      if (e is! StateError && e is! FlutterError) rethrow;
      final text = '$e'.split('\n').first;
      c.log.add('(could not drive ${op.name} here: $text)');
      c.notes['undriven.${op.name}'] = true;
      // Close what it may have opened.
      for (var i = 0; i < 3; i++) {
        if (find.byType(Dialog).evaluate().isEmpty &&
            find.byType(BottomSheet).evaluate().isEmpty &&
            anyMenu.evaluate().isEmpty) {
          break;
        }
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 3);
      }
    }
  }

  /// The frames whose cells show the check mark.
  Set<int> checkedCells(_TCtx c) => {
    for (var i = 0; i < 40; i++)
      if (cell(i).evaluate().isNotEmpty &&
          find
              .descendant(
                of: cell(i),
                matching: find.byIcon(Icons.check_circle),
              )
              .evaluate()
              .isNotEmpty)
        i,
  };

  /// A selection or move cursor left open: finish it as a user would and
  /// check it acts on the frames it shows (and that were chosen).
  Future<void> finishOpenSelection(_TCtx c, String when) async {
    final bar = find.byKey(const Key('timelineContextToolbar'));
    if (bar.evaluate().isEmpty) return;
    final chosen = c.notes['sel.frame'] as String?;
    final scene = currentScene(c);
    final before = c.snap();
    final confirm = find.widgetWithText(
      FilledButton,
      c.l10n.timelineConfirmButton,
    );
    if (confirm.evaluate().isNotEmpty) {
      // The move cursor: place the frame at the end.
      c.log.add('(finishing the move left open)');
      final count = c.sceneOf(scene)!.frames.length;
      final end = find.byTooltip(c.l10n.commonMove);
      final toEnd = end.hitTestable().evaluate().isNotEmpty;
      if (toEnd) {
        await c.tester.tap(end.hitTestable().first);
        await settle(c, 3);
      }
      await tapF(c, confirm, rounds: 6);
      final after = c.snap().frames[scene]!;
      if (toEnd &&
          chosen != null &&
          before.frames[scene]!.contains(chosen) &&
          after.length == count &&
          after.last != chosen) {
        c.problem(
          '$when: the move left open moved ${after.last} to the end, '
          'the frame chosen was $chosen',
        );
      }
      return;
    }
    final checked = checkedCells(c);
    c.log.add('(finishing the selection left open: cells $checked checked)');
    if (checked.isEmpty) {
      await endSelection(c);
      return;
    }
    final was = before.frames[scene]!;
    if (chosen != null &&
        checked.length == 1 &&
        checked.single < was.length &&
        was[checked.single] != chosen &&
        was.contains(chosen)) {
      c.problem(
        '$when: the check mark is on frame ${checked.single + 1} '
        '(${was[checked.single]}), the frame chosen was $chosen '
        '(now frame ${was.indexOf(chosen) + 1})',
      );
    }
    await chooseSelectionAction(c, c.l10n.commonDelete);
    await endSelection(c);
    final now = c.snap().frames[scene]!;
    final want = [
      for (var i = 0; i < was.length; i++)
        if (!checked.contains(i)) was[i],
    ];
    if (checked.length < was.length && !_listEq(now, want)) {
      c.problem(
        '$when: deleting the frames checked $checked made '
        '$was → $now',
      );
    }
  }

  // ─── The probe ────────────────────────────────────────────────────────

  /// Pastes what is on the clipboard (if anything) and checks that it is
  /// what was copied, or that the paste is refused with a notice.
  Future<void> pasteLeftover(_TCtx c, String when) async {
    final paste = find.byKey(const Key('timelinePasteButton'));
    if (paste.evaluate().isEmpty) return;
    final kind = c.notes['clipKind'] as String?;
    final copied = kind == 'frames'
        ? c.notes['clip.frames'] as List<Object?>?
        : null;
    final scene = currentScene(c);
    final before = c.snap();
    final undoBefore = c.undo.undoCount;
    final clipCopy = kind == 'clip'
        ? c.notes['clipClip.text'] as String?
        : null;
    await tapF(c, paste);
    if (kind == 'scene') {
      final source = c.notes['sceneClip.id'] as String;
      // The scene clipboard holds the scene by identity (like the frame
      // clipboard on dev_branch ef55aa9c): pasting copies what the scene
      // holds now, so edits made after copying are carried over.
      final frames =
          before.frames[source] ?? c.notes['sceneClip.frames'] as List<String>;
      if (find.text(c.l10n.timelineSceneClipboardGone).evaluate().isNotEmpty) {
        if (c.sceneOf(source) != null) {
          c.problem('$when: 貼り付け refused the copied scene, which still exists');
        } else {
          c.log.add('$when: the copied scene was deleted (refused, noticed)');
        }
        return;
      }
      final placing = find.byKey(const Key('timelineContextToolbar'));
      if (placing.evaluate().isEmpty) {
        c.problem(
          '$when: 貼り付け of the copied scene did nothing'
          '${c.sceneOf(source) == null ? ' (the scene was deleted; no notice)' : ''}',
        );
        return;
      }
      await confirmPlacement(c);
      final after = c.snap();
      final added = after.sceneIds.where((id) => !before.sceneIds.contains(id));
      if (added.length != 1) {
        c.problem(
          '$when: pasting the copied scene added ${added.length} scenes'
          '${c.sceneOf(source) == null ? ' (it had been deleted)' : ''}',
        );
      } else if (!_listEq(after.frames[added.single]!, frames)) {
        c.problem(
          '$when: the pasted scene holds ${after.frames[added.single]}, '
          'the copied one held $frames',
        );
      }
      return;
    }
    final stale = find.text(c.l10n.timelineFrameClipboardStale);
    if (stale.evaluate().isNotEmpty) {
      c.log.add('$when: the clipboard was stale (refused with a notice)');
      return;
    }
    if (clipCopy != null && copied == null) {
      // The app anchors a paste at the playhead, then shifts it left only
      // when needed to keep the whole clip inside the scene. This follows
      // _pasteClipsAtCurrentFrame's maxStart = totalFrames - clipLength rule.
      final clipLength = c.notes['clipClip.lengthFrames'] as int?;
      final sceneLength = c.sceneOf(scene)?.frames.length;
      final frame = clipLength == null || sceneLength == null
          ? currentFrame(c)
          : currentFrame(
              c,
            ).clamp(0, math.max(0, sceneLength - clipLength)).toInt();
      final newRow = find.widgetWithText(
        FilledButton,
        c.l10n.timelineClipOverlapPlaceNewRow,
      );
      if (newRow.evaluate().isNotEmpty) {
        await tapF(c, newRow, rounds: 6);
      }
      await settle(c, 6);
      final texts = [
        for (final e in c.materialsOf(scene).entries)
          if (c.layer(e.key)?.textObject?.text == clipCopy &&
              before.content.contains('"${e.key}"') == false)
            e,
      ];
      if (texts.isEmpty) {
        c.problem('$when: pasting the copied clip "$clipCopy" made no clip');
      } else if (!texts.any((e) => e.value.$1 == frame)) {
        c.problem(
          '$when: the pasted clip starts at frame '
          '${texts.map((e) => e.value.$1 + 1).toList()}, the current frame '
          'was ${frame + 1}',
        );
      }
      return;
    }
    await confirmPlacement(c);
    await endSelection(c);
    final after = c.snap();
    if (copied == null) {
      c.log.add('$when: pasted ${c.undo.undoCount - undoBefore} steps');
      return;
    }
    final was = before.frames[scene]!;
    final now = after.frames[scene]!;
    final want = [...was, ...copied.cast<String>()];
    if (!_listEq(now, want)) {
      c.problem(
        '$when: pasting the copied frame ${copied.first} made $was → $now',
      );
    }
  }

  Future<void> undoAll(_TCtx c, _TSnap start, _TSnap end) async {
    final undoButton = find.byTooltip(c.l10n.commonUndo).first;
    final redoButton = find.byTooltip(c.l10n.commonRedo).first;
    var steps = 0;
    while (c.undo.canUndoFor(c.id) && steps < 30) {
      await c.tester.tap(undoButton);
      await settle(c, 3);
      steps++;
      final e = c.tester.takeException();
      if (e != null) c.problem('exception on 取り消し #$steps: $e');
      if (!c.onTimeline) return;
      expectShownAsData(c, 'after 取り消し #$steps');
    }
    final undone = c.snap();
    final diff = undone.differences(start);
    if (diff.isNotEmpty) {
      c.problem('after $steps 取り消し the work is not as it began: $diff');
    }
    var redone = 0;
    // Only the steps taken back here (an undo done by B stays undone).
    while (c.undo.canRedoFor(c.id) && redone < steps) {
      await c.tester.tap(redoButton);
      await settle(c, 3);
      redone++;
      final e = c.tester.takeException();
      if (e != null) c.problem('exception on やり直し #$redone: $e');
      if (!c.onTimeline) return;
      expectShownAsData(c, 'after やり直し #$redone');
    }
    if (redone != steps) c.problem('$steps 取り消し but $redone やり直し');
    final rdiff = c.snap().differences(end);
    if (rdiff.isNotEmpty) {
      c.problem('after redoing everything the work differs: $rdiff');
    }
  }

  // ─── The fixture ──────────────────────────────────────────────────────

  Future<_TCtx> open(WidgetTester tester, {bool held = false}) async {
    tester.view.physicalSize = Size(
      double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 390,
      double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 844,
    );
    final textScale = double.tryParse(
      Platform.environment['PAIRS_SCALE'] ?? '',
    );
    if (textScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = _TCtx(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(c, 4);
    final home = tester.element(find.byType(HomeScreen));
    c.service = home.read<ProjectService>();
    c.undo = home.read<app_undo.UndoManager>();
    await tester.runAsync(() async {
      final project = await c.service.createProject(
        name: '組T',
        fps: 3,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: _w,
        exportHeight: _h,
      );
      c.id = project.id;
    });
    final ps = c.service;
    c.scene1 = ps.scenesOf(c.id).first.id;
    final tiles = ps.tileManagerOf(c.id);
    Uint8List block(int x0, int y0, int argb) {
      final pixels = Uint8List(_w * _h * 4);
      for (var y = y0; y < y0 + 12; y++) {
        for (var x = x0; x < x0 + 12; x++) {
          final i = (y * _w + x) * 4;
          pixels[i] = (argb >> 16) & 0xFF;
          pixels[i + 1] = (argb >> 8) & 0xFF;
          pixels[i + 2] = argb & 0xFF;
          pixels[i + 3] = 0xFF;
        }
      }
      return pixels;
    }

    // Scene 1: 6 frames, each with its own mark.
    while (ps.frameCount(c.id, c.scene1) < 6) {
      ps.addFrame(c.id, c.scene1);
    }
    while (ps.frameCount(c.id, c.scene1) > 6) {
      ps.removeFrame(c.id, c.scene1, ps.frameCount(c.id, c.scene1) - 1);
    }
    for (var f = 0; f < 6; f++) {
      final layer = ps.layersOf(c.id, c.scene1, f).first;
      tiles.replaceLayerPixels(
        ps.tileKeyFor(c.id, c.scene1, f, layer.id),
        block(8 + 22 * f, 10, 0xFF000000 | (0x30 * f + 0x20) << 16 | 0x40),
      );
    }
    // PAIRS_HELD=1: frame 2 of scene 1 is held for 2 cells (a held cell at
    // frame 3, which also keeps the text material below), so every pair also
    // runs over a held cell (保持セル).
    if (held || Platform.environment['PAIRS_HELD'] != null) {
      ps.setFrameHold(c.id, c.scene1, 1, 2);
      // It saves at once; that save runs on in the test's clock, so let it
      // end before the fixture's own save (which waits for it) starts.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    }
    // Scene 2: 3 frames.
    final s2 = ps.addScene(c.id);
    c.scene2 = s2.id;
    ps.addFrame(c.id, c.scene2);
    ps.addFrame(c.id, c.scene2);
    for (var f = 0; f < 3; f++) {
      final layer = ps.layersOf(c.id, c.scene2, f).first;
      tiles.replaceLayerPixels(
        ps.tileKeyFor(c.id, c.scene2, f, layer.id),
        block(8 + 30 * f, 60, 0xFF0000FF | (0x40 * f) << 8),
      );
    }
    // A text material on frames 3–5 of scene 1 (home: frame 3).
    final textObject = newTimelineText(
      id: '',
      text: 'NIA',
      canvasWidth: _w,
      canvasHeight: _h,
    );
    final bytes = await tester.runAsync(
      () => rasterizeTimelineText(textObject, _w, _h),
    );
    final text = ps.addLayer(
      projectId: c.id,
      sceneId: c.scene1,
      frameIndex: 2,
      type: LayerType.timelineText,
      name: 'NIA',
    );
    if (bytes != null) {
      tiles.replaceLayerPixels(
        ps.tileKeyFor(c.id, c.scene1, 2, text.id),
        bytes,
      );
    }
    ps.updateLayer(
      projectId: c.id,
      sceneId: c.scene1,
      frameIndex: 2,
      layer: text.copyWith(
        rangeMode: LayerRangeMode.frameRange,
        rangeStart: 3,
        rangeEnd: 5,
        textObject: textObject.copyWith(id: text.id),
        trackRow: 0,
      ),
    );
    c.textId = text.id;
    await tester.runAsync(() => ps.saveProject(c.id));
    c.undo.clear();
    appRouter.go('/timeline/${c.id}');
    await settle(c, 10);
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(c.shownScene, c.scene1);
    expect(c.shownFrame, 0);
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
  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final extraOnly = Platform.environment['PAIRS_EXTRA'] != null;
  // Nothing chosen: the guard pairs and the follow-ups.
  final guard =
      !runAll && onlyA == null && onlyB == null && only == null && !extraOnly;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      final onlyFollowUps =
          extraOnly && !runAll && onlyA == null && onlyB == null;
      if (onlyFollowUps && only == null) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        final start = c.snap();

        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        if (!c.onTimeline) {
          fail('${c.log.join('\n')}\n(not on the timeline after A)');
        }
        expectClean(c, 'after ${a.name}', barMayStay: a.leavesOpen);
        final afterA = c.snap();
        if (c.notes['undriven.${a.name}'] != true) {
          a.check?.call(c, start, afterA);
        }
        expectShownAsData(c, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        final bWhilePlaying = c.shownPlaying;
        // A selection or move cursor left open by A replaces the tool bar:
        // B's buttons are not there and a tap on a frame toggles it.
        final bWithModeOpen =
            a.leavesOpen &&
            find
                .byKey(const Key('timelineContextToolbar'))
                .evaluate()
                .isNotEmpty;
        final problemsBeforeB = c.problems.length;
        await drive(c, b);
        await settle(c, 2);
        if (!c.onTimeline) {
          fail('${c.log.join('\n')}\n(not on the timeline after B)');
        }
        if (bWithModeOpen) {
          // B's own steps assume the tool bar; what they could not do in the
          // open selection is not a finding.
          while (c.problems.length > problemsBeforeB) {
            final p = c.problems.removeLast();
            c.log.add('(in the open selection: $p)');
          }
          if (anyMenu.evaluate().isNotEmpty) {
            // A menu whose item was disabled there stays open: close it.
            await c.tester.binding.handlePopRoute();
            await settle(c, 3);
            await c.tester.pump(const Duration(milliseconds: 400));
          }
        }
        expectClean(
          c,
          'after ${a.name} > ${b.name}',
          barMayStay: a.leavesOpen || b.leavesOpen,
        );
        final afterB = c.snap();
        if (bWhilePlaying) {
          // The frame moves on while it plays: B's own check of the frame it
          // acted on does not hold (the invariants below still do).
          c.log.add('(B ran while playing: its own check skipped)');
        } else if (bWithModeOpen || c.notes['undriven.${b.name}'] == true) {
          c.log.add(
            '(B ran with the selection open or could not be '
            'driven: its own check skipped)',
          );
          if (anyMenu.evaluate().isNotEmpty) {
            await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await settle(c, 3);
          }
        } else {
          b.check?.call(c, afterA, afterB);
        }
        final aLost =
            a.lostBy.contains(b.name) ||
            (b.name == 'undo' && a.undoable) ||
            (b.name == 'deleteScene');
        if (!aLost) a.lastingCheck?.call(c, start, afterB);
        expectShownAsData(c, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        // Stop playing first (as a user would before checking).
        if (c.shownPlaying) {
          await tapTooltip(c, c.l10n.commonPause, rounds: 2);
        }
        await finishOpenSelection(c, 'after ${a.name} > ${b.name}');
        await expectStillWhenPaused(c, 'after ${a.name} > ${b.name}');
        await expectKeysWork(c, 'after ${a.name} > ${b.name}');
        await pasteLeftover(c, 'after ${a.name} > ${b.name}');
        expectClean(c, 'after pasting what was left');
        final beforeTrip = c.snap();
        await ops.firstWhere((o) => o.name == 'canvasTrip').run(c);
        if (c.onTimeline) {
          final tripDiff = c.snap().differences(beforeTrip);
          if (tripDiff.isNotEmpty) {
            c.problem('the canvas round trip changed the work: $tripDiff');
          }
          expectShownAsData(c, 'after the canvas round trip');
          await undoAll(c, start, c.snap());
        }
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox());
        await settle(c, 2);
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }

  // ─── Longer chains ────────────────────────────────────────────────────
  // PAIRS_SEQ=<count>: <count> chains of PAIRS_SEQ_LEN (default 6) random
  // operations (seed PAIRS_SEED, default 1); PAIRS_CHAIN=a,b,c runs one
  // chain. Each step is checked as the B of a pair whose A is the step
  // before, then the probe of the pairs runs at the end.
  final seqCount = int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '');
  final chainEnv = listFrom('PAIRS_CHAIN');
  if (seqCount != null || chainEnv != null) {
    final byName = {for (final op in ops) op.name: op};
    final seqLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 6;
    final random = math.Random(
      int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1,
    );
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
        _TSnap? beforePrevious;
        for (final op in chain) {
          c.log.add('step: ${op.name}');
          final whilePlaying = c.shownPlaying;
          // A selection or placement left open by any earlier step (one
          // that could not be driven in it does not close it).
          final withModeOpen = find
              .byKey(const Key('timelineContextToolbar'))
              .evaluate()
              .isNotEmpty;
          final clipBefore = c.notes['clip.frames'];
          final problemsBefore = c.problems.length;
          await drive(c, op);
          await settle(c, 2);
          if (withModeOpen && !identical(c.notes['clip.frames'], clipBefore)) {
            // Copied in an open selection: the clipboard holds the frames
            // chosen there too, not just the one the step noted.
            c.notes.remove('clip.frames');
          }
          if (!c.onTimeline) {
            fail('${c.log.join('\n')}\n(not on the timeline after $name)');
          }
          if (withModeOpen) {
            while (c.problems.length > problemsBefore) {
              final p = c.problems.removeLast();
              c.log.add('(in the open selection: $p)');
            }
            if (anyMenu.evaluate().isNotEmpty) {
              await c.tester.binding.handlePopRoute();
              await settle(c, 3);
              await c.tester.pump(const Duration(milliseconds: 400));
            }
          }
          expectClean(
            c,
            'after ${op.name}',
            barMayStay: op.leavesOpen || withModeOpen,
          );
          final after = c.snap();
          if (whilePlaying) {
            c.log.add('(ran while playing: its own check skipped)');
          } else if (withModeOpen || c.notes['undriven.${op.name}'] == true) {
            c.log.add('(selection open or not driven: own check skipped)');
            if (anyMenu.evaluate().isNotEmpty) {
              await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await settle(c, 3);
            }
          } else {
            op.check?.call(c, before, after);
          }
          if (previous != null) {
            final lost =
                previous.lostBy.contains(op.name) ||
                (op.name == 'undo' && previous.undoable) ||
                op.name == 'deleteScene';
            if (!lost) previous.lastingCheck?.call(c, beforePrevious!, after);
          }
          expectShownAsData(c, 'after ${op.name}');
          previous = op;
          beforePrevious = before;
          before = after;
        }
        c.log.add('probe');
        if (c.shownPlaying) {
          await tapTooltip(c, c.l10n.commonPause, rounds: 2);
        }
        await finishOpenSelection(c, 'after $name');
        await expectStillWhenPaused(c, 'after $name');
        await expectKeysWork(c, 'after $name');
        await pasteLeftover(c, 'after $name');
        expectClean(c, 'after pasting what was left');
        final beforeTrip = c.snap();
        await byName['canvasTrip']!.run(c);
        if (c.onTimeline) {
          final tripDiff = c.snap().differences(beforeTrip);
          if (tripDiff.isNotEmpty) {
            c.problem('the canvas round trip changed the work: $tripDiff');
          }
          expectShownAsData(c, 'after the canvas round trip');
          await undoAll(c, start, c.snap());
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

  // ─── Follow-ups of pairs that failed (by default and PAIRS_EXTRA=1) ────
  if (guard || extraOnly) {
    testWidgets('extra: play > open a clip > play > pause: it stops', (
      tester,
    ) async {
      final c = await open(tester);
      await tapTooltip(c, c.l10n.commonPlay, rounds: 2);
      await tester.pump(const Duration(milliseconds: 400));
      if (!c.shownPlaying) {
        c.problem('再生 did not start playing');
      }
      // Open the text's panel while it plays. At a narrow width the bar
      // (frames 3–5) starts off the right edge, so wait for the
      // playhead to carry it on screen instead of scrolling the strip,
      // which would stop the playback this test is about.
      final revealed = await revealClip(c, c.textId, whilePlaying: true);
      final bar = textClip(c.textId).hitTestable();
      if (!revealed || bar.evaluate().isEmpty) {
        c.problem('the text clip never became tappable while playing');
      } else {
        if (!c.shownPlaying) {
          c.problem('playback stopped before the clip was opened');
        }
        c.log.add(
          'opening the clip at frame ${currentFrame(c) + 1} while playing',
        );
        await tester.tap(bar.first);
        await settle(c, 3);
      }
      if (find.byType(TimelineMaterialEditPanel).evaluate().isEmpty) {
        c.problem('tapping the clip while playing did not open its panel');
      }
      final shownPaused = !c.shownPlaying;
      c.log.add(
        'after opening the panel the button shows '
        '${shownPaused ? 'paused' : 'playing'}',
      );
      if (!shownPaused) {
        c.problem('opening the panel did not stop the playback');
      }
      // Play and pause again from the transport bar above the panel,
      // checking the button's state at each step. (If opening the panel
      // failed to stop it, that is already recorded above; pause the
      // playback that is still running instead of looking for 再生.)
      if (!c.shownPlaying) {
        await tapTooltip(c, c.l10n.commonPlay, rounds: 2);
      }
      await tester.pump(const Duration(milliseconds: 700));
      if (!c.shownPlaying) {
        c.problem('再生 above the panel did not start playing');
      } else {
        await tapTooltip(c, c.l10n.commonPause, rounds: 2);
        if (c.shownPlaying) {
          c.problem('一時停止 above the panel did not stop the playback');
        }
      }
      final f0 = c.shownFrame;
      await settle(c, 10);
      final f1 = c.shownFrame;
      if (f0 != f1) {
        c.problem(
          'after 再生 and 一時停止 the frame still moves '
          '${(f0 ?? -1) + 1} → ${(f1 ?? -1) + 1}: a second timer was started '
          'and the first one cannot be stopped',
        );
      }
      await closeEditPanel(c);
      // Leave the timeline: nothing may keep running for the gone screen.
      await tapF(
        c,
        find.byTooltip(c.l10n.timelineBackToCanvasTooltip),
        rounds: 10,
      );
      if (find.byType(CanvasScreen).evaluate().isEmpty) {
        c.problem('キャンバスへ did not open the canvas');
      }
      await tester.pump(const Duration(seconds: 2));
      final e = tester.takeException();
      if (e != null) c.problem('after leaving the timeline: $e');
      await tester.pumpWidget(const SizedBox());
      await settle(c, 2);
      debugPrint('NOTES extra play: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });

    for (final third in ['addText', 'cameraKf', 'timestamp', 'addEffect']) {
      testWidgets('extra: stepEnd > deleteScene > $third', (tester) async {
        final c = await open(tester);
        await drive(c, ops.firstWhere((o) => o.name == 'stepEnd'));
        await drive(c, ops.firstWhere((o) => o.name == 'deleteScene'));
        final scene = currentScene(c);
        final count = c.sceneOf(scene)!.frames.length;
        c.log.add(
          'now on $scene ($count frames), the preview at frame '
          '${(c.shownFrame ?? -1) + 1}, the counter ${c.badge}',
        );
        final before = c.snap();
        await drive(c, ops.firstWhere((o) => o.name == third));
        await settle(c, 4);
        final sc = c.sceneOf(scene)!;
        switch (third) {
          case 'addText':
            final added = c
                .materialsOf(scene)
                .keys
                .where((id) => !before.content.contains('"$id"'));
            if (added.isEmpty) {
              c.problem('+ テキスト on the counter ${c.badge} added no text');
            }
          case 'cameraKf':
            final bad = sc.cameraKeyframes.where((k) => k.frameIndex >= count);
            if (bad.isNotEmpty) {
              c.problem(
                'the camera key was made at frame '
                '${bad.first.frameIndex + 1} of a $count-frame scene',
              );
            }
          case 'timestamp':
            final bad = sc.markers.where((m) => m.frameIndex >= count);
            if (bad.isNotEmpty) {
              c.problem(
                'the timestamp was made at frame '
                '${bad.first.frameIndex + 1} of a $count-frame scene',
              );
            }
          case 'addEffect':
            final bad = sc.effectFilters.where(
              (e) => e.startFrame >= count || e.startFrame > e.endFrame,
            );
            if (bad.isNotEmpty) {
              c.problem(
                'the effect filter covers frames '
                '${bad.first.startFrame + 1}–${bad.first.endFrame + 1} of a '
                '$count-frame scene',
              );
            }
        }
        await tester.pumpWidget(const SizedBox());
        await settle(c, 2);
        debugPrint('NOTES extra deleteScene $third: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) fail(c.log.join('\n'));
      });
    }

    testWidgets('extra: addText (row 2) > delete the row-1 text from the '
        'clip selection', (tester) async {
      final c = await open(tester);
      await drive(c, ops.firstWhere((o) => o.name == 'addText'));
      final added = c
          .materialsOf(c.scene1)
          .keys
          .firstWhere((id) => id != c.textId);
      c.log.add(
        'rows: fixture ${c.layer(c.textId)?.trackRow}, added '
        '${c.layer(added)?.trackRow}',
      );
      if (c.layer(c.textId)?.trackRow != 0 || c.layer(added)?.trackRow != 1) {
        c.problem(
          'the texts are not on rows 1 and 2: fixture '
          '${c.layer(c.textId)?.trackRow}, added ${c.layer(added)?.trackRow}',
        );
      }
      await tapF(c, find.byKey(const Key('timelineSelectionMenu')));
      await c.tester.tap(find.text(c.l10n.timelineSelectionClips).last);
      await settle(c, 3);
      await tester.pump(const Duration(milliseconds: 400));
      if (find.byKey(const Key('timelineContextToolbar')).evaluate().isEmpty) {
        c.problem('choosing clip selection did not open its bar');
      }
      // Step the playhead to the row-1 clip's middle frame so its bar
      // is on screen, then select it and check the check mark.
      if (!await revealClip(c, c.textId)) {
        c.problem('the row-1 text clip never became tappable');
      } else {
        await c.tester.tap(textClip(c.textId).hitTestable().first);
        await settle(c, 2);
        if (find
            .descendant(
              of: textClip(c.textId),
              matching: find.byIcon(Icons.check_circle),
            )
            .evaluate()
            .isEmpty) {
          c.problem('tapping the row-1 clip did not select it');
        }
      }
      if (find
          .byKey(const Key('timelineContextToolbar'))
          .evaluate()
          .isNotEmpty) {
        await chooseSelectionAction(c, c.l10n.commonDelete);
      }
      final e = tester.takeException();
      if (e != null) {
        c.problem(
          'deleting the text on row 1 while row 2 holds a text: '
          '${'$e'.split('\n').first}',
        );
      }
      await settle(c, 4);
      final e2 = tester.takeException();
      if (e2 != null) c.problem('then: ${'$e2'.split('\n').first}');
      if (c.layer(c.textId) != null) {
        c.problem('deleting the selected row-1 text left it in the work');
      }
      if (c.layer(added) == null) {
        c.problem('deleting the row-1 text also removed the row-2 text');
      }
      await tester.pumpWidget(const SizedBox());
      await settle(c, 2);
      debugPrint('NOTES extra rows: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });

    testWidgets('extra: a held cell > canvasTrip: the canvas edits the '
        'drawing it holds, and the timeline comes back to the held cell', (
      tester,
    ) async {
      final c = await open(tester, held: true);
      final scene = c.sceneOf(c.scene1)!;
      final heldCell = scene.frames.indexWhere((f) => f.held);
      expect(heldCell, 2);
      // From frame 1, selectFrame chooses frame 3: the held cell. At a
      // narrow width its cell starts off the right edge, so the
      // operation steps the playhead to it (centring the cell) before
      // tapping it.
      await drive(c, ops.firstWhere((o) => o.name == 'selectFrame'));
      await settle(c, 2);
      c.log.add(
        'at frame ${(c.shownFrame ?? -1) + 1}, cell ${heldCell + 1} '
        'tappable ${cell(heldCell).hitTestable().evaluate().isNotEmpty}',
      );
      if (c.shownFrame != heldCell) {
        c.problem('frame ${heldCell + 1} was not chosen: ${c.shownFrame}');
      }
      await ops.firstWhere((o) => o.name == 'canvasTrip').run(c);
      await tester.pumpWidget(const SizedBox());
      await settle(c, 2);
      debugPrint('NOTES extra held canvasTrip: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });

    testWidgets('extra: delete frame 1 > split the text', (tester) async {
      final c = await open(tester);
      await ops.firstWhere((o) => o.name == 'deleteFrame').run(c);
      final before = c.materialsOf(c.scene1)[c.textId]!;
      c.log.add(
        'the text is at F${before.$1 + 1}+${before.$2} after deleting F1',
      );
      // At its third frame (its second on the bar the timeline still shows).
      c.notes['split.offset'] = 2;
      await ops.firstWhere((o) => o.name == 'splitText').run(c);
      final split = c.notes['split.frame'] as int?;
      final texts = [
        for (final e in c.materialsOf(c.scene1).entries)
          if (c.layer(e.key)?.type == LayerType.timelineText)
            (e.value.$1, e.value.$1 + e.value.$2 - 1),
      ]..sort((x, y) => x.$1.compareTo(y.$1));
      c.log.add(
        'split at F${(split ?? -1) + 1}: texts '
        '${texts.map((t) => 'F${t.$1 + 1}–F${t.$2 + 1}').toList()}',
      );
      final want = split == null
          ? null
          : [(before.$1, split - 1), (split, before.$1 + before.$2 - 1)];
      if (want == null || texts.toString() != want.toString()) {
        c.problem(
          'splitting the text F${before.$1 + 1}–'
          'F${before.$1 + before.$2} at F${(split ?? -1) + 1} made '
          '${texts.map((t) => 'F${t.$1 + 1}–F${t.$2 + 1}').toList()}',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await settle(c, 2);
      debugPrint('NOTES extra split: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });
  }
}
