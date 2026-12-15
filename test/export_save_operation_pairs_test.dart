// 書き出し・保存（スロット・ツリー・自動保存）・メイキングの操作を2つ続けた
// ときにだけ出る不具合を探す。
//
// 1つの画面・1つの操作ずつの確かめでは、前の操作が残した状態（選んだ形式・
// 範囲、保存の方式、読み込んだ保存、メイキングの記録）で次の操作が壊れる
// 不具合は見つからない。ここでは本物のアプリ（起動処理とNiarimApp）で、
// ホーム→作品詳細→タイムラインと開いた作品を使い、利用者と同じように
// タイムラインの書き出し・⋮の保存・作品詳細のメイキング再生を開いて押し、
// 操作A→操作B→確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない・開いたままのダイアログが無い
//   - 書き出し・保存・メイキングの操作は作品（シーン・絵）を変えない
//     （保存の読み込みとタイムラインの操作を除く）
//   - 保存の画面のスロット・ツリーの行が、保存の一覧（サービス）と同じ。
//     保存した中身はそのときの作品、読み込むと作品はその中身になる
//   - 書き出した動画・GIF・連番の画像のコマの数・大きさが、画面で選んだ
//     形式・FPS・範囲・大きさのとおり
//   - メイキングの画面の「何枚目／全部」が記録の範囲の中
//   - タイムラインで全部取り消すと最初の作品に、全部やり直すとBの後に戻る
//   - 確かめとして、今の作品を新しく保存してすぐ読み込むと、作品が変わらない
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）
//
// 何も指定しないと、見張りの組（[_guardPairs]）だけを流す（数分）。
// 全部の組はPAIRS_ALL=1。PAIRS_A・PAIRS_B・PAIRS_ONLY（a>b,…）で絞れる。
// 全部の組は1つの処理で流すとメモリが増え続けるので、PAIRS_AでAを分けて
// 流す（-j 1）。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide MaterialType;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/fast_crc32.dart';
import 'package:niarim/engine/making_video.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/tile_manager.dart' show frameLayerKey;
import 'package:niarim/engine/undo_manager.dart' as app_undo;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/export/widgets/export_complete_dialog.dart';
import 'package:niarim/screens/export/widgets/export_preset_selector.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/project/making_screen.dart';
import 'package:niarim/screens/project/project_detail_screen.dart';
import 'package:niarim/screens/save_tree/save_management_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/labeled_slider.dart';
import 'package:niarim/widgets/pc_workspace.dart';
import 'package:niarim/widgets/progress_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/system_video_tools.dart';

const int _w = 96;
const int _h = 54;

/// The pairs run when nothing is chosen: those that found a bug and a few
/// that show the ordinary flow still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // Loading a slot did not make it the save the work continues from: after
  // switching to the tree, the next save hung under the last saved slot.
  'saveLoad>saveMode',
  // Loading a save turned the making recording back to what the save had
  // (switched off, it came back on).
  'makingToggle>saveLoad',
  // The ordinary flow.
  'expFormat>expRun',
  'expRange>expRun',
  'expFps>expSequence',
  'saveNew>saveLoad',
  'saveMode>saveNew',
  'tlAddFrame>saveNew',
  'makingExport>makingDelete',
  'tlDeleteScene>expRun',
};

const _hwEncoderChannel = MethodChannel('com.niarim.niarim/hw_video_encoder');
const _ffmpegChannel = MethodChannel('flutter.arthenica.com/ffmpeg_kit');
const _ffmpegEventChannel = EventChannel(
  'flutter.arthenica.com/ffmpeg_kit_event',
);
const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

enum _Screen { home, detail, timeline, export, save, making, other }

/// The work's settings, scenes and pictures, without what only says how the
/// work is kept (its time, its recording switch).
class _WSnap {
  _WSnap(this.content, this.tiles);
  final String content;
  final Map<String, String> tiles;

  bool same(_WSnap o) =>
      content == o.content &&
      tiles.length == o.tiles.length &&
      tiles.entries.every((e) => o.tiles[e.key] == e.value);

  String diff(_WSnap o) {
    final out = <String>[];
    if (content != o.content) out.add('settings/scenes differ');
    final keys = {...tiles.keys, ...o.tiles.keys};
    final changed = [
      for (final k in keys)
        if (tiles[k] != o.tiles[k]) k,
    ];
    if (changed.isNotEmpty) {
      out.add(
        'pixels of ${changed.length} tiles '
        '(${changed.take(3).join(', ')}${changed.length > 3 ? '…' : ''})',
      );
    }
    return out.join('; ');
  }
}

bool _transparent(List<int> tile) {
  for (var i = 3; i < tile.length; i += 4) {
    if (tile[i] != 0) return false;
  }
  return true;
}

_WSnap _snapOf(
  String content,
  Map<String, Map<String, List<int>>> all,
  Set<String> inWork,
) {
  final tiles = <String, String>{};
  for (final e in all.entries) {
    if (!inWork.contains(e.key)) continue;
    for (final t in e.value.entries) {
      if (_transparent(t.value)) continue;
      tiles['${e.key}@${t.key}'] = crc32Of(
        Uint8List.fromList(t.value),
      ).toRadixString(16);
    }
  }
  return _WSnap(
    content
        .replaceFirst(RegExp(r'"durationSeconds":\d+,'), '')
        .replaceFirst(RegExp(r'"makingEnabled":(true|false),'), ''),
    tiles,
  );
}

class _WCtx {
  _WCtx(this.tester, this.root);

  final WidgetTester tester;
  final Directory root;
  late ProjectService service;
  late SaveTreeService saves;
  late SettingsService settings;
  late app_undo.UndoManager undo;
  late String id;
  late String scene1;
  late String scene2;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  /// What each save held when it was made (by save id).
  final Map<String, _WSnap> saved = {};

  /// The work the history starts from (moves when the history is cleared).
  late _WSnap floor;

  /// The encoder calls: frame paths given to the device's MP4 encoder.
  final List<List<String>> mp4Frames = [];

  /// FFmpeg runs (arguments).
  final List<List<String>> ffmpegRuns = [];

  /// Files given to the share sheet.
  final List<List<String>> shared = [];

  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(Navigator).first))!;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  List<Scene> get scenes => service.scenesOf(id);

  _WSnap snap() {
    final project = service.projects.firstWhere((p) => p.id == id);
    final inWork = <String>{};
    for (final scene in scenes) {
      for (var f = 0; f < scene.frames.length; f++) {
        for (final l in scene.frames[f].layers) {
          inWork.add(service.tileKeyFor(id, scene.id, f, l.id));
        }
      }
    }
    return _snapOf(
      NiaproSerializer.contentSignature(project, scenes),
      service.tileManagerOf(id).exportAll(),
      inWork,
    );
  }

  Directory get exportsDir => Directory('${root.path}/niarim/exports');

  Set<String> exportedFiles() => exportsDir.existsSync()
      ? {
          for (final f in exportsDir.listSync(recursive: true))
            if (f is File) f.path,
        }
      : <String>{};

  bool isCurrent(Type t) {
    final f = find.byType(t);
    if (f.evaluate().isEmpty) return false;
    for (final e in f.evaluate()) {
      if (ModalRoute.of(e)?.isCurrent ?? false) return true;
    }
    return false;
  }

  bool get dialogOpen =>
      find.byType(Dialog).evaluate().isNotEmpty ||
      find.byType(BottomSheet).evaluate().isNotEmpty ||
      find.byWidgetPredicate((w) => w is PopupMenuItem).evaluate().isNotEmpty;

  _Screen get screen {
    if (isCurrent(ExportScreen)) return _Screen.export;
    if (isCurrent(SaveManagementScreen)) return _Screen.save;
    if (isCurrent(MakingScreen)) return _Screen.making;
    if (isCurrent(TimelineScreen)) return _Screen.timeline;
    if (isCurrent(ProjectDetailScreen)) return _Screen.detail;
    if (isCurrent(HomeScreen)) return _Screen.home;
    return _Screen.other;
  }

  bool get makingOn =>
      service.projects.firstWhere((p) => p.id == id).makingEnabled;
}

typedef _Check = void Function(_WCtx c, _WSnap before, _WSnap after);

class _Op {
  const _Op(
    this.name,
    this.run, {
    this.check,
    this.lastingCheck,
    this.changesWork = false,
    this.lostBy = const {},
  });
  final String name;
  final Future<void> Function(_WCtx c) run;
  final _Check? check;
  final _Check? lastingCheck;

  /// Whether it may change the work (its scenes or pictures).
  final bool changesWork;

  final Set<String> lostBy;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  _WCtx? current;

  setUp(() {
    root = Directory.systemTemp.createTempSync('niarim_es_pairs_');
    messenger.setMockMethodCallHandler(_pathChannel, (_) async => root.path);
    messenger.setMockMethodCallHandler(_hwEncoderChannel, (call) async {
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      current?.mp4Frames.add(
        List<String>.from(args['framePaths']! as List<Object?>),
      );
      File(args['outputPath']! as String).writeAsBytesSync([0, 0, 0, 1]);
      return false;
    });
    var arguments = const <String>[];
    var exitCode = 1;
    var output = '';
    messenger.setMockMethodCallHandler(_ffmpegChannel, (call) async {
      switch (call.method) {
        case 'ffmpegSession':
          arguments = List<String>.from(
            (call.arguments as Map<Object?, Object?>)['arguments']! as List,
          );
          current?.ffmpegRuns.add(arguments);
          return <String, Object?>{
            'sessionId': current?.ffmpegRuns.length ?? 1,
            'createTime': DateTime.now().millisecondsSinceEpoch,
            'startTime': DateTime.now().millisecondsSinceEpoch,
            'command': arguments.join(' '),
          };
        case 'ffmpegSessionExecute':
          final run = Process.runSync('ffmpeg', [
            '-hide_banner',
            '-loglevel',
            'error',
            ...arguments,
          ]);
          exitCode = run.exitCode;
          output = '${run.stdout}${run.stderr}';
          return null;
        case 'abstractSessionGetReturnCode':
          return exitCode;
        case 'abstractSessionGetOutput':
        case 'abstractSessionGetAllLogsAsString':
          return output;
        case 'getArch':
          return 'arm64-v8a';
        case 'getPlatform':
          return 'android';
        case 'getPackageName':
          return 'video';
        case 'isLTSBuild':
          return false;
      }
      return null;
    });
    messenger.setMockStreamHandler(
      _ffmpegEventChannel,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    messenger.setMockMethodCallHandler(_shareChannel, (call) async {
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      current?.shared.add(
        List<String>.from((args['paths'] as List?) ?? const []),
      );
      return 'dev.fluttercommunity.plus/share/success';
    });
    MakingVideoTools.instance = SystemVideoTools();
    ExportStorage.invalidate();
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': Platform.environment['PAIRS_LANG'] ?? 'ja',
      'timeline_preview_height_fraction': 0.28,
    });
  });

  tearDown(() {
    current = null;
    MakingVideoTools.instance = MakingVideoTools.device;
    for (final ch in [
      _pathChannel,
      _hwEncoderChannel,
      _ffmpegChannel,
      _shareChannel,
    ]) {
      messenger.setMockMethodCallHandler(ch, null);
    }
    messenger.setMockStreamHandler(_ffmpegEventChannel, null);
    for (var i = 0; i < 5; i++) {
      try {
        if (root.existsSync()) root.deleteSync(recursive: true);
        break;
      } on FileSystemException {
        sleep(const Duration(milliseconds: 20));
      }
    }
  });

  // ─── Driving the screens ──────────────────────────────────────────────

  Future<void> settle(_WCtx c, [int rounds = 4]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<bool> waitUntil(
    _WCtx c,
    bool Function() done, {
    int rounds = 60,
  }) async {
    for (var i = 0; i < rounds && !done(); i++) {
      await settle(c, 1);
    }
    return done();
  }

  Future<void> tapF(_WCtx c, Finder f, {int rounds = 4}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Finder inDialog(Finder f) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog),
    matching: f,
  );

  /// Closes what is open over the screen (dialogs, sheets, menus).
  Future<void> closeOverlays(_WCtx c) async {
    for (var i = 0; i < 4 && c.dialogOpen; i++) {
      if (find.byType(ProgressDialog).evaluate().isNotEmpty) {
        await settle(c, 4);
        continue;
      }
      await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(c, 3);
    }
  }

  Future<void> back(_WCtx c) async {
    await c.tester.binding.handlePopRoute();
    await settle(c, 5);
  }

  /// Goes to [target] the way a user would from where the screen is.
  Future<bool> goTo(_WCtx c, _Screen target) async {
    for (var step = 0; step < 8; step++) {
      await closeOverlays(c);
      final at = c.screen;
      if (at == target) return true;
      switch (target) {
        case _Screen.home:
          if (at == _Screen.home) return true;
          await back(c);
        case _Screen.detail:
          if (at == _Screen.home) {
            appRouter.push('/project/${c.id}');
            await settle(c, 6);
          } else {
            await back(c);
          }
        case _Screen.timeline:
          if (at == _Screen.detail) {
            appRouter.push('/timeline/${c.id}');
            await settle(c, 8);
          } else if (at == _Screen.home) {
            appRouter.push('/project/${c.id}');
            await settle(c, 6);
          } else {
            await back(c);
          }
        case _Screen.export:
          if (at == _Screen.timeline) {
            final exportButton =
                find
                    .byKey(const Key('timelineExportButton'))
                    .evaluate()
                    .isNotEmpty
                ? find.byKey(const Key('timelineExportButton'))
                : find.byKey(const ValueKey('pcCommandExport'));
            await tapF(c, exportButton, rounds: 6);
          } else if (!await goTo(c, _Screen.timeline)) {
            return false;
          }
        case _Screen.save:
          if (at == _Screen.timeline) {
            await tapF(c, find.byKey(const ValueKey('timelineMoreMenu')));
            final label = c.saves.isTreeMode
                ? c.l10n.saveTreeScreenTitleTree
                : c.l10n.saveTreeScreenTitleSlot;
            await c.tester.tap(find.text(label).last);
            await settle(c, 6);
          } else if (!await goTo(c, _Screen.timeline)) {
            return false;
          }
        case _Screen.making:
          if (at == _Screen.detail) {
            if (!c.makingOn) {
              c.log.add('(the making is not recorded: メイキング再生 is off)');
              return false;
            }
            await tapF(
              c,
              find.byKey(const Key('projectDetailPlayMaking')),
              rounds: 4,
            );
            // The recording is read from its files.
            await waitUntil(
              c,
              () => find
                  .descendant(
                    of: find.byType(MakingScreen),
                    matching: find.byType(CircularProgressIndicator),
                  )
                  .evaluate()
                  .isEmpty,
              rounds: 40,
            );
            await settle(c, 3);
          } else if (!await goTo(c, _Screen.detail)) {
            return false;
          }
        case _Screen.other:
          return false;
      }
    }
    c.log.add('(could not reach $target from ${c.screen})');
    return c.screen == target;
  }

  // ─── The export screen ────────────────────────────────────────────────

  ExportFormat? shownFormat(_WCtx c) {
    final f = find.byType(RadioGroup<ExportFormat>);
    if (f.evaluate().isEmpty) return null;
    return c.tester.widget<RadioGroup<ExportFormat>>(f).groupValue;
  }

  String formatTitle(_WCtx c, ExportFormat f) => switch (f) {
    ExportFormat.mp4 => c.l10n.exportFormatMp4,
    ExportFormat.gif => c.l10n.exportFormatGif,
    ExportFormat.webm => c.l10n.helpTransparentWebmTitle,
    ExportFormat.avi => c.l10n.exportFormatAvi,
  };

  bool chipSelected(_WCtx c, Key key) {
    final f = find.byKey(key);
    if (f.evaluate().isEmpty) return false;
    return c.tester.widget<ChoiceChip>(f).selected;
  }

  /// The export the screen shows: (format, fps, window, width, height).
  ({ExportFormat format, int fps, ExportWindow? window, int width, int height})?
  shownExport(_WCtx c, {bool forSequence = false}) {
    final format = shownFormat(c);
    if (format == null) return null;
    final preset = c.tester
        .widget<ExportPresetSelector>(find.byType(ExportPresetSelector))
        .value;
    final int fps;
    switch (preset) {
      case ExportPreset.standard:
        fps = 30;
      case ExportPreset.highQuality:
        fps = 60;
      case ExportPreset.custom:
        final slider = find.byWidgetPredicate(
          (w) => w is LabeledSlider && w.label == c.l10n.exportFpsLabel,
        );
        fps = c.tester.widget<LabeledSlider>(slider).value.round();
    }
    ExportWindow? window;
    for (final s in c.scenes) {
      if (chipSelected(c, ValueKey('exportRangeScene-${s.id}'))) {
        final slider = find.byKey(const ValueKey('exportRangeFrames'));
        var start = 0;
        var end = s.frames.length - 1;
        if (slider.evaluate().isNotEmpty) {
          final v = c.tester.widget<RangeSlider>(slider).values;
          start = v.start.round();
          end = v.end.round();
        }
        window = ExportWindow(sceneId: s.id, start: start, end: end);
      }
    }
    final project = c.service.projects.firstWhere((p) => p.id == c.id);
    var width = project.exportWidth;
    var height = project.exportHeight;
    int even(double v) => (v / 2).round() * 2 < 2 ? 2 : (v / 2).round() * 2;
    // Only MP4 needs even sides; a GIF and the frame sequence keep the
    // exact share (96x54 at half is 48x27, not 48x28).
    int side(double v) => !forSequence && format == ExportFormat.mp4
        ? even(v)
        : math.max(1, v.round());
    for (final share in [2 / 3, 1 / 2]) {
      if (chipSelected(c, ValueKey('exportSize-${share.toStringAsFixed(2)}'))) {
        width = side(project.exportWidth * share);
        height = side(project.exportHeight * share);
      }
    }
    return (
      format: format,
      fps: fps,
      window: window,
      width: width,
      height: height,
    );
  }

  void expectExportShown(_WCtx c, String when) {
    if (c.screen != _Screen.export) return;
    final range = [
      const ValueKey('exportRangeAll'),
      for (final s in c.scenes) ValueKey('exportRangeScene-${s.id}'),
    ].where((k) => chipSelected(c, k)).toList();
    if (range.length != 1) {
      c.problem('$when: the export range shows ${range.length} chosen chips');
    }
    final frames = find.byKey(const ValueKey('exportRangeFramesText'));
    final slider = find.byKey(const ValueKey('exportRangeFrames'));
    if (frames.evaluate().isNotEmpty && slider.evaluate().isNotEmpty) {
      final v = c.tester.widget<RangeSlider>(slider).values;
      final text = c.tester.widget<Text>(frames).data ?? '';
      final expect = c.l10n.layerPanelRangeFrameSpan(
        v.start.round() + 1,
        v.end.round() + 1,
      );
      if (text != expect) {
        c.problem('$when: the range says "$text", the slider is at $v');
      }
    }
    final summary = find.byKey(const ValueKey('exportOutputSummary'));
    if (summary.evaluate().isEmpty) {
      c.problem('$when: the export screen shows no output summary');
    }
  }

  /// Waits for an export to end: the done dialog, a notice, or an error.
  Future<String> waitExportEnd(_WCtx c) async {
    for (var i = 0; i < 300; i++) {
      await settle(c, 1);
      if (find.byType(ExportCompleteDialog).evaluate().isNotEmpty) {
        return 'done';
      }
      if (find.byType(ProgressDialog).evaluate().isNotEmpty) continue;
      final snack = find.byType(SnackBar);
      if (snack.evaluate().isNotEmpty) return 'snack';
      if (find.byType(Dialog).evaluate().isNotEmpty) return 'dialog';
      if (i > 4) return 'ended';
    }
    return 'timeout';
  }

  int frameCountOf(String path) {
    final run = Process.runSync('ffprobe', [
      '-v',
      'error',
      '-count_frames',
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=nb_read_frames,width,height',
      '-of',
      'csv=p=0',
      path,
    ]);
    final parts = '${run.stdout}'.trim().split(',');
    return parts.length == 3 ? int.tryParse(parts[2]) ?? -1 : -1;
  }

  // ─── The save screen ──────────────────────────────────────────────────

  Finder slotButton(int slot, String tooltip) => find.descendant(
    of: find.byKey(ValueKey('manual-save-slot-$slot')),
    matching: find.byTooltip(tooltip),
  );

  /// Shows the manual saves (the user's way back from the automatic ones).
  Future<void> showManual(_WCtx c) async {
    final chip = find.widgetWithText(ChoiceChip, c.l10n.saveDataManualTab);
    if (chip.evaluate().isNotEmpty &&
        !c.tester.widget<ChoiceChip>(chip.first).selected) {
      await tapF(c, chip);
    }
  }

  int? firstEmptySlot(_WCtx c) {
    final used = c.saves.getUsedSlots(c.id).toSet();
    for (var i = 0; i < c.saves.slotMax; i++) {
      if (!used.contains(i)) return i;
    }
    return null;
  }

  /// Saves a new save the way the screen offers (a free slot, or the tree's
  /// 保存); returns its id. [andReturn]: 「保存して戻る」.
  Future<String?> saveNewHere(
    _WCtx c,
    String comment, {
    bool andReturn = false,
  }) async {
    await showManual(c);
    final before = {for (final n in c.saves.getNodes(c.id)) n.id};
    final work = c.snap();
    if (c.saves.isTreeMode) {
      final bar = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'SaveTreeBarSaveButton',
      );
      if (bar.evaluate().isEmpty) {
        c.problem('the tree has no 保存 button');
        return null;
      }
      await tapF(c, bar);
    } else {
      final slot = firstEmptySlot(c);
      if (slot == null) {
        c.log.add('(no free slot)');
        return null;
      }
      final write = slotButton(slot, c.l10n.saveTreeSlotWriteTooltip);
      await c.tester.scrollUntilVisible(
        write,
        80,
        scrollable: find.byType(Scrollable).last,
      );
      await tapF(c, write);
    }
    final field = inDialog(find.byType(TextField));
    if (field.evaluate().isEmpty) {
      c.problem('the save dialog did not open');
      return null;
    }
    await c.tester.enterText(field.first, comment);
    await c.tester.pump();
    if (andReturn) {
      final ret = find.byKey(const Key('saveDialogSaveAndReturn'));
      if (ret.evaluate().isEmpty) {
        c.problem('the save dialog offers no 保存して戻る');
        return null;
      }
      await c.tester.tap(ret.last);
    } else {
      await c.tester.tap(inDialog(find.text(c.l10n.commonSave)).last);
    }
    String? made;
    await waitUntil(c, () {
      made = c.saves
          .getNodes(c.id)
          .where((n) => !before.contains(n.id))
          .firstOrNull
          ?.id;
      return made != null && !c.dialogOpen;
    });
    await settle(c, 2);
    if (made == null) {
      c.problem('保存 made no save (dialogs open: ${c.dialogOpen})');
      return null;
    }
    c.saved[made!] = work;
    return made;
  }

  /// The save the screen shows first (slot order, or the tree's first row).
  String? firstSave(_WCtx c) {
    final nodes = c.saves.getNodes(c.id);
    if (nodes.isEmpty) return null;
    if (!c.saves.isTreeMode) {
      final slotted = nodes.where((n) => n.slotIndex >= 0).toList()
        ..sort((a, b) => a.slotIndex.compareTo(b.slotIndex));
      return slotted.firstOrNull?.id;
    }
    return nodes.first.id;
  }

  Future<bool> openTreeMenu(_WCtx c, String nodeId) async {
    final rename = find.byKey(Key('saveRename_$nodeId'));
    if (rename.evaluate().isEmpty) {
      c.log.add('(the save $nodeId has no row)');
      return false;
    }
    final row = find.ancestor(of: rename, matching: find.byType(ListTile));
    final menu = find.descendant(
      of: row.first,
      matching: find.byType(PopupMenuButton<String>),
    );
    await tapF(c, menu);
    return true;
  }

  /// Checks the save screen shows the saves of the service.
  void expectSavesShown(_WCtx c, String when) {
    if (c.screen != _Screen.save) return;
    final autos = find.widgetWithText(ChoiceChip, c.l10n.helpAutoSaveTitle);
    if (autos.evaluate().isNotEmpty &&
        c.tester.widget<ChoiceChip>(autos.first).selected) {
      return;
    }
    final nodes = c.saves.getNodes(c.id);
    if (c.saves.isTreeMode) {
      for (final n in nodes) {
        if (find.byKey(Key('saveRename_${n.id}')).evaluate().isEmpty) {
          // Rows are made as they are shown: only check the short list.
          if (nodes.length <= 4) {
            c.problem('$when: the save ${n.id} has no row in the tree');
          }
        }
      }
      if (find.byType(SaveManagementScreen).evaluate().isNotEmpty &&
          find
              .text(c.l10n.saveTreeScreenTitleSlot)
              .hitTestable()
              .evaluate()
              .isNotEmpty &&
          find
              .text(c.l10n.saveTreeScreenTitleTree)
              .hitTestable()
              .evaluate()
              .isEmpty) {
        c.problem('$when: tree mode, but the screen is titled as slots');
      }
      return;
    }
    final bySlot = {
      for (final n in nodes)
        if (n.slotIndex >= 0) n.slotIndex: n,
    };
    for (var i = 0; i < c.saves.slotMax; i++) {
      final load = slotButton(i, c.l10n.saveTreeSlotLoadTooltip);
      if (load.evaluate().isEmpty) continue; // not built (scrolled away)
      final button = c.tester.widget<IconButton>(
        find.ancestor(of: load, matching: find.byType(IconButton)).first,
      );
      final shownData = button.onPressed != null;
      if (shownData != bySlot.containsKey(i)) {
        c.problem(
          '$when: slot ${i + 1} shows ${shownData ? 'a save' : 'no save'}, '
          'the list has ${bySlot.containsKey(i) ? 'one' : 'none'}',
        );
      }
    }
  }

  // ─── The making screen ────────────────────────────────────────────────

  (int, int)? makingCounter(_WCtx c) {
    if (c.screen != _Screen.making) return null;
    final texts = [
      for (final t in c.tester.widgetList<Text>(
        find.descendant(
          of: find.byType(MakingScreen),
          matching: find.bySubtype<Text>(),
        ),
      ))
        t.data ?? '',
    ];
    for (final t in texts) {
      final m = RegExp(r'(\d+)\s*/\s*(\d+)').firstMatch(t);
      if (m != null) return (int.parse(m.group(1)!), int.parse(m.group(2)!));
    }
    return null;
  }

  void expectMakingShown(_WCtx c, String when) {
    final counter = makingCounter(c);
    if (counter == null) return;
    final (i, n) = counter;
    if (i < 1 || i > n) c.problem('$when: the making shows $i / $n');
  }

  bool makingPlaying(_WCtx c) =>
      find.byTooltip(c.l10n.commonPause).evaluate().isNotEmpty;

  // ─── Checks used everywhere ───────────────────────────────────────────

  void expectClean(_WCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (c.dialogOpen) {
      c.problem('$when: a dialog or menu is still open');
    }
    expectExportShown(c, when);
    expectSavesShown(c, when);
    expectMakingShown(c, when);
  }

  // ─── The operations ───────────────────────────────────────────────────

  final ops = <_Op>[
    // The export screen (opened from the timeline).
    _Op('expFormat', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final now = shownFormat(c)!;
      final next =
          ExportFormat.values[(ExportFormat.values.indexOf(now) + 1) %
              ExportFormat.values.length];
      await tapF(c, find.text(formatTitle(c, next)));
      c.notes['format'] = next;
      if (shownFormat(c) != next) {
        c.problem('choosing ${next.name} shows ${shownFormat(c)?.name}');
      }
      if (c.settings.exportFormat != next.name) {
        c.problem(
          'the export format ${next.name} was not remembered '
          '(${c.settings.exportFormat})',
        );
      }
    }),
    _Op('expFps', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final segments = find.byKey(const Key('exportPresetSegments'));
      if (segments.evaluate().isNotEmpty) {
        await tapF(
          c,
          find.descendant(
            of: segments,
            matching: find.text(c.l10n.exportPresetCustom),
          ),
        );
      } else {
        await tapF(c, find.byKey(const Key('exportPresetMenu')));
        await tapF(
          c,
          find.byKey(const ValueKey('exportPresetOption-custom')).last,
        );
      }
      final slider = find.byWidgetPredicate(
        (w) => w is LabeledSlider && w.label == c.l10n.exportFpsLabel,
      );
      if (slider.evaluate().isEmpty) {
        c.problem('カスタム shows no frame rate');
        return;
      }
      final before = c.tester.widget<LabeledSlider>(slider).value;
      final plus = find.descendant(
        of: slider,
        matching: find.byIcon(Icons.add_circle_outline),
      );
      await tapF(c, plus);
      final after = c.tester.widget<LabeledSlider>(slider).value;
      if (after != before + 1 && before < 60) {
        c.problem('＋ moved the frame rate $before → $after');
      }
    }),
    _Op('expSize', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      await tapF(c, find.byKey(const ValueKey('exportSize-0.50')));
      final q = find.byKey(const ValueKey('exportQuality-high'));
      if (q.evaluate().isNotEmpty) await tapF(c, q);
      if (!chipSelected(c, const ValueKey('exportSize-0.50'))) {
        c.problem('the half size is not chosen after choosing it');
      }
    }),
    _Op('expRange', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final scene = c.scenes.length > 1 ? c.scenes[1] : c.scenes[0];
      final chip = find.byKey(ValueKey('exportRangeScene-${scene.id}'));
      if (chip.evaluate().isEmpty) {
        c.problem('no range chip for ${scene.id}');
        return;
      }
      await tapF(c, chip);
      final slider = find.byKey(const ValueKey('exportRangeFrames'));
      if (slider.evaluate().isNotEmpty) {
        // Move the start one frame on (drag the left knob). The range
        // slider has no halo, so its track starts half a thumb (10px) in.
        final box = c.tester.getRect(slider);
        final steps = scene.frames.length - 1;
        final step = (box.width - 20) / steps;
        await c.tester.ensureVisible(slider);
        await c.tester.pump();
        final r = c.tester.getRect(slider);
        await c.tester.dragFrom(
          Offset(r.left + 10, r.center.dy),
          Offset(step * 1.05, 0),
        );
        await settle(c, 2);
      }
    }),
    _Op('expRun', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final shown = shownExport(c);
      if (shown == null) return;
      final before = c.exportedFiles();
      c.mp4Frames.clear();
      c.ffmpegRuns.clear();
      final start = find.widgetWithText(FilledButton, c.l10n.exportStartButton);
      await tapF(c, start, rounds: 2);
      final end = await waitExportEnd(c);
      if (end != 'done') {
        final snack = find.byType(SnackBar).evaluate().isNotEmpty
            ? find
                  .descendant(
                    of: find.byType(SnackBar),
                    matching: find.bySubtype<Text>(),
                  )
                  .evaluate()
                  .map((e) => (e.widget as Text).data)
                  .join(' ')
            : '';
        c.problem(
          '書き出し開始 ended "$end" ($snack) for ${shown.format.name} '
          '${shown.fps}fps ${shown.window} ${shown.width}x${shown.height}',
        );
        return;
      }
      final made = c.exportedFiles().difference(before).toList();
      final project = c.service.projects.firstWhere((p) => p.id == c.id);
      final frames = ExportTiming(
        sourceFps: project.fps,
        outputFps: shown.fps,
        window: shown.window,
      ).outputFrames(c.scenes);
      const endCard = 5;
      if (made.length != 1) {
        c.problem('書き出し made ${made.length} files: $made');
      } else {
        final path = made.single;
        switch (shown.format) {
          case ExportFormat.mp4:
            final given = c.mp4Frames.isEmpty ? -1 : c.mp4Frames.last.length;
            if (given != frames + shown.fps * endCard) {
              c.problem(
                'the MP4 got $given frames, ${shown.fps}fps × the work '
                '(${shown.window}) is $frames + the end mark',
              );
            }
          case ExportFormat.gif:
            final gif = img.decodeGif(File(path).readAsBytesSync());
            if (gif == null) {
              c.problem('the GIF cannot be read');
            } else {
              if ((gif.width, gif.height) != (shown.width, shown.height)) {
                c.problem(
                  'the GIF is ${gif.width}x${gif.height}, the screen chose '
                  '${shown.width}x${shown.height}',
                );
              }
              var ms = 0;
              for (final f in gif.frames) {
                ms += f.frameDuration;
              }
              final want = frames * 1000 / shown.fps;
              if ((ms - want).abs() > 120) {
                c.problem(
                  'the GIF lasts $ms ms, $frames frames at ${shown.fps}fps '
                  'are ${want.round()} ms',
                );
              }
            }
          case ExportFormat.webm:
          case ExportFormat.avi:
            final n = frameCountOf(path);
            if (n != frames + shown.fps * endCard && n >= 0) {
              c.problem(
                'the ${shown.format.name} has $n frames, $frames + the end '
                'mark were chosen',
              );
            }
        }
      }
      await tapF(c, find.byKey(const ValueKey('exportCompleteAgain')));
    }),
    _Op('expCancel', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final before = c.exportedFiles();
      await c.tester.tap(
        find.widgetWithText(FilledButton, c.l10n.exportStartButton),
      );
      await c.tester.pump();
      await c.tester.pump(const Duration(milliseconds: 50));
      final cancel = find.descendant(
        of: find.byType(ProgressDialog),
        matching: find.text(c.l10n.commonCancel),
      );
      if (cancel.evaluate().isEmpty) {
        c.log.add('(the export ended before 中止 could be pressed)');
      } else {
        await c.tester.tap(cancel.first);
        await c.tester.pump();
      }
      final end = await waitExportEnd(c);
      if (end == 'done') {
        // Finished before the cancel: close the dialog.
        await tapF(c, find.byKey(const ValueKey('exportCompleteAgain')));
      } else {
        await settle(c, 4);
        final left = c.exportedFiles().difference(before);
        if (left.isNotEmpty) {
          c.problem('a cancelled export left $left');
        }
      }
    }),
    _Op('expSequence', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final shown = shownExport(c, forSequence: true);
      if (shown == null) return;
      final before = c.exportedFiles();
      await tapF(
        c,
        find.byKey(const ValueKey('exportFrameSequence')),
        rounds: 2,
      );
      final end = await waitExportEnd(c);
      final made = c.exportedFiles().difference(before)
        ..removeWhere((p) => !p.endsWith('.png'));
      final want = ExportTiming(
        sourceFps: 1,
        outputFps: 1,
        window: shown.window,
      ).framesIn(c.scenes);
      if (made.length != want) {
        c.problem(
          '連番 made ${made.length} pictures ($end), the range has $want frames',
        );
      } else if (made.isNotEmpty) {
        final png = img.decodePng(File(made.first).readAsBytesSync());
        if (png != null &&
            (png.width, png.height) != (shown.width, shown.height)) {
          c.problem(
            '連番 pictures are ${png.width}x${png.height}, the screen chose '
            '${shown.width}x${shown.height}',
          );
        }
      }
    }),
    _Op('expPreviewFps', (c) async {
      if (!await goTo(c, _Screen.export)) return;
      final button = find.byKey(const ValueKey('exportPreviewAtFps'));
      if (button.evaluate().isEmpty) {
        c.log.add('expPreviewFps: the frame rates are the same');
        return;
      }
      await c.tester.ensureVisible(button);
      await c.tester.pump();
      // A notice at the bottom may cover it for a few seconds.
      await waitUntil(
        c,
        () => button.hitTestable().evaluate().isNotEmpty,
        rounds: 60,
      );
      await tapF(c, button, rounds: 6);
      if (c.screen != _Screen.timeline) {
        c.problem('プレビュー at the export rate did not go back to the timeline');
      }
    }),
    // The save screen (from the timeline's ⋮).
    _Op(
      'saveNew',
      (c) async {
        if (!await goTo(c, _Screen.save)) return;
        final id = await saveNewHere(c, 'N${c.saves.getNodes(c.id).length}');
        c.notes['saveNew'] = id;
      },
      check: (c, b, a) {
        final id = c.notes['saveNew'] as String?;
        if (id != null && !c.saves.getNodes(c.id).any((n) => n.id == id)) {
          c.problem('the new save is not in the list');
        }
      },
    ),
    _Op('saveOverwrite', (c) async {
      if (!await goTo(c, _Screen.save)) return;
      await showManual(c);
      final target = firstSave(c);
      if (target == null) {
        c.log.add('saveOverwrite: no save');
        return;
      }
      final before = {for (final n in c.saves.getNodes(c.id)) n.id};
      final work = c.snap();
      if (c.saves.isTreeMode) {
        if (!await openTreeMenu(c, target)) return;
        await c.tester.tap(find.text(c.l10n.saveTreeRestoreAction).last);
        await settle(c, 3);
        await tapF(c, inDialog(find.text(c.l10n.saveTreeOverwriteAction)));
        await tapF(c, inDialog(find.text(c.l10n.commonOk)));
      } else {
        final slot = c.saves
            .getNodes(c.id)
            .firstWhere((n) => n.id == target)
            .slotIndex;
        await tapF(c, slotButton(slot, c.l10n.saveTreeSlotWriteTooltip));
        await tapF(c, inDialog(find.text(c.l10n.commonOk)));
      }
      final field = inDialog(find.byType(TextField));
      if (field.evaluate().isEmpty) {
        c.problem('上書き did not open the save dialog');
        return;
      }
      await c.tester.enterText(field.first, 'O');
      await c.tester.tap(inDialog(find.text(c.l10n.commonSave)).last);
      String? made;
      await waitUntil(c, () {
        made = c.saves
            .getNodes(c.id)
            .where((n) => !before.contains(n.id))
            .firstOrNull
            ?.id;
        return made != null && !c.dialogOpen;
      });
      await settle(c, 2);
      if (made == null) {
        c.problem('上書き made no save');
        return;
      }
      c.saved[made!] = work;
      if (!c.saves.isTreeMode &&
          c.saves.getNodes(c.id).any((n) => n.id == target)) {
        c.problem('上書き left the old save of the slot');
      }
    }),
    _Op(
      'saveLoad',
      (c) async {
        if (!await goTo(c, _Screen.save)) return;
        await showManual(c);
        // The oldest save (the fixture's), so the work changes.
        final nodes = [...c.saves.getNodes(c.id)]
          ..sort((a, b) => a.savedAt.compareTo(b.savedAt));
        final target = nodes.firstOrNull?.id;
        if (target == null) {
          c.log.add('saveLoad: no save');
          return;
        }
        if (c.saves.isTreeMode) {
          if (!await openTreeMenu(c, target)) return;
          await c.tester.tap(find.text(c.l10n.saveTreeRestoreAction).last);
          await settle(c, 3);
          // From the timeline: 「ここから再開」.
          await tapF(
            c,
            inDialog(
              find.widgetWithText(FilledButton, c.l10n.saveTreeRestoreAction),
            ),
          );
        } else {
          final slot = nodes.first.slotIndex;
          final load = slotButton(slot, c.l10n.saveTreeSlotLoadTooltip);
          await c.tester.scrollUntilVisible(
            load,
            80,
            scrollable: find.byType(Scrollable).last,
          );
          await tapF(c, load);
        }
        await settle(c, 4);
        final restore = inDialog(
          find.widgetWithText(FilledButton, c.l10n.saveTreeRestoreAction),
        );
        if (restore.evaluate().isEmpty) {
          c.problem('読み込み did not ask to confirm');
          return;
        }
        await tapF(c, restore, rounds: 6);
        c.notes['loaded'] = target;
      },
      changesWork: true,
      check: (c, b, a) {
        final id = c.notes['loaded'] as String?;
        if (id == null) return;
        final want = c.saved[id];
        if (want != null && !a.same(want)) {
          c.problem(
            'after 読み込み the work differs from the save: ${a.diff(want)}',
          );
        }
        if (c.saves.isTreeMode && c.saves.currentNodeOf(c.id) != id) {
          c.problem(
            'after 読み込み the work continues from '
            '${c.saves.currentNodeOf(c.id)}, not the loaded $id',
          );
        }
      },
      lastingCheck: (c, b, a) {
        final id = c.notes['loaded'] as String?;
        if (id == null || !c.saves.isTreeMode) return;
        if (c.saves.currentNodeOf(c.id) case final now?
            when !c.saved.containsKey(now) || now != id) {
          // A later save continues from the loaded one; that is fine.
          final node = c.saves.getNodes(c.id).where((n) => n.id == now);
          if (node.isNotEmpty && node.first.parentId != id && now != id) {
            c.problem(
              'the tree continues from $now, made from ${node.first.parentId}, '
              'not from the loaded $id',
            );
          }
        }
      },
      lostBy: {'saveLoad', 'saveNew', 'saveOverwrite', 'saveThenBack'},
    ),
    _Op('saveDelete', (c) async {
      if (!await goTo(c, _Screen.save)) return;
      await showManual(c);
      final nodes = [...c.saves.getNodes(c.id)]
        ..sort((a, b) => a.savedAt.compareTo(b.savedAt));
      if (nodes.length < 2) {
        c.log.add('saveDelete: keeps the last save');
        return;
      }
      final target = nodes.last;
      if (c.saves.isTreeMode) {
        if (!await openTreeMenu(c, target.id)) return;
        await c.tester.tap(find.text(c.l10n.commonDelete).last);
        await settle(c, 3);
      } else {
        final del = slotButton(
          target.slotIndex,
          c.l10n.saveTreeSlotDeleteTooltip,
        );
        await c.tester.scrollUntilVisible(
          del,
          80,
          scrollable: find.byType(Scrollable).last,
        );
        await tapF(c, del);
      }
      final confirm = inDialog(find.byType(FilledButton));
      if (confirm.evaluate().isEmpty) {
        c.problem('削除 did not ask to confirm');
        return;
      }
      await tapF(c, confirm.last, rounds: 6);
      await waitUntil(
        c,
        () => !c.saves.getNodes(c.id).any((n) => n.id == target.id),
      );
      if (c.saves.getNodes(c.id).any((n) => n.id == target.id)) {
        c.problem('削除 left the save');
      }
      c.saved.remove(target.id);
    }),
    _Op('saveMemo', (c) async {
      if (!await goTo(c, _Screen.save)) return;
      await showManual(c);
      final target = firstSave(c);
      if (c.saves.isTreeMode) {
        if (target == null) {
          c.log.add('saveMemo: no save in the tree');
          return;
        }
        await tapF(c, find.byKey(Key('saveRename_$target')));
      } else {
        await tapF(c, find.byKey(Key('saveSlotMemo_${c.id}_0')));
      }
      final field = inDialog(find.byType(TextField));
      if (field.evaluate().isEmpty) {
        c.problem('the memo dialog did not open');
        return;
      }
      await c.tester.enterText(field.first, 'メモ1');
      await c.tester.pump();
      await tapF(c, inDialog(find.text(c.l10n.commonSave)), rounds: 5);
      final name = c.saves.isTreeMode
          ? c.saves.getNodes(c.id).firstWhere((n) => n.id == target).comment
          : c.saves.slotMemoOf(c.id, 0);
      if (name != 'メモ1') c.problem('the memo is "$name", not メモ1');
    }),
    _Op('saveMode', (c) async {
      if (!await goTo(c, _Screen.save)) return;
      await showManual(c);
      final tree = c.saves.isTreeMode;
      await tapF(c, find.byKey(const ValueKey('saveModeMenu')));
      await tapF(
        c,
        find.byKey(ValueKey('saveModeMenu-${tree ? 'slot' : 'tree'}')).last,
        rounds: 6,
      );
      if (c.saves.isTreeMode == tree) {
        c.problem('choosing the other way of saving did not change it');
      }
    }),
    _Op('saveAutos', (c) async {
      if (!await goTo(c, _Screen.save)) return;
      final chip = find.widgetWithText(ChoiceChip, c.l10n.helpAutoSaveTitle);
      await tapF(c, chip, rounds: 6);
      if (!c.tester.widget<ChoiceChip>(chip.first).selected) {
        c.problem('the automatic saves are not shown after choosing them');
      }
    }),
    _Op('saveThenBack', (c) async {
      if (!await goTo(c, _Screen.timeline)) return;
      await tapF(
        c,
        find.byTooltip(c.l10n.timelineBackToProjectListTooltip).first,
        rounds: 5,
      );
      if (c.screen == _Screen.home) {
        c.log.add('saveThenBack: nothing changed, went home');
        return;
      }
      final save = inDialog(
        find.text(c.l10n.timelineBackToProjectListSaveButton),
      );
      if (save.evaluate().isEmpty) {
        c.problem('ホーム asked nothing and stayed on ${c.screen}');
        return;
      }
      await tapF(c, save, rounds: 6);
      if (c.screen != _Screen.save) {
        c.problem('保存して戻る did not open the save screen');
        return;
      }
      final id = await saveNewHere(c, 'B', andReturn: true);
      await settle(c, 6);
      if (id != null && c.screen != _Screen.home) {
        c.problem('保存して戻る saved but stayed on ${c.screen}');
      }
    }),

    // The making (from the work's details).
    _Op('makingPlay', (c) async {
      // Already on the making: 再生 (opening it with メイキング再生 plays).
      final already = c.screen == _Screen.making;
      if (!await goTo(c, _Screen.making)) return;
      await settle(c, 3);
      final counter = makingCounter(c);
      if (counter == null) {
        c.log.add('makingPlay: no recording to play');
        return;
      }
      if (already) {
        final play = find.byTooltip(c.l10n.commonPlay);
        if (play.evaluate().isNotEmpty && !makingPlaying(c)) {
          await c.tester.tap(play.first);
          await c.tester.pump(const Duration(milliseconds: 50));
          if (!makingPlaying(c) && counter.$2 > 1) {
            c.problem('再生 did not play the making');
          }
        }
      } else if (counter.$2 > 1 &&
          !makingPlaying(c) &&
          counter.$1 < counter.$2) {
        c.problem(
          'メイキング再生 opened at ${counter.$1}/${counter.$2} without playing',
        );
      }
      await settle(c, 4);
    }),
    _Op('makingSpeed', (c) async {
      if (!await goTo(c, _Screen.making)) return;
      final chip = find.byKey(const Key('makingExportSpeed2'));
      if (chip.evaluate().isEmpty) {
        c.log.add('makingSpeed: no 2倍速 for this recording');
        return;
      }
      await tapF(c, chip);
      if (!c.tester.widget<ChoiceChip>(chip).selected) {
        c.problem('2倍速 is not chosen after choosing it');
      }
    }),
    _Op('makingExport', (c) async {
      if (!await goTo(c, _Screen.making)) return;
      final button = find.widgetWithText(
        FilledButton,
        c.l10n.makingExportLabel,
      );
      if (button.evaluate().isEmpty ||
          c.tester.widget<FilledButton>(button.first).onPressed == null) {
        c.log.add('makingExport: nothing to export');
        return;
      }
      final before = c.exportedFiles();
      // A notice at the bottom may cover it for a few seconds.
      await c.tester.ensureVisible(button.first);
      await waitUntil(
        c,
        () => button.hitTestable().evaluate().isNotEmpty,
        rounds: 60,
      );
      await tapF(c, button, rounds: 2);
      // Until the export ends (its button can be pressed again).
      final done = await waitUntil(
        c,
        () =>
            c.tester.widget<FilledButton>(button.first).onPressed != null &&
            find.byKey(const Key('makingExportProgress')).evaluate().isEmpty,
        rounds: 800,
      );
      await settle(c, 2);
      final made = c.exportedFiles().difference(before);
      // A notice shown before may still hold the place (each lasts at most
      // about 4 seconds).
      await waitUntil(
        c,
        () => find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.bySubtype<Text>(),
            )
            .evaluate()
            .any(
              (e) =>
                  (e.widget as Text).data?.contains(
                    c.l10n.makingExportComplete,
                  ) ??
                  false,
            ),
        rounds: 60,
      );
      final text = find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.bySubtype<Text>(),
          )
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .join(' ');
      if (!done ||
          made.length != 1 ||
          !text.contains(c.l10n.makingExportComplete)) {
        c.problem('メイキングを書き出す: "$text", files $made, ended $done');
      }
    }),
    _Op('makingDelete', (c) async {
      if (!await goTo(c, _Screen.making)) return;
      final del = find.byKey(const Key('makingDeleteHistoryButton'));
      if (del.evaluate().isEmpty) {
        c.log.add('makingDelete: no history');
        return;
      }
      // A notice at the bottom may cover it for a few seconds.
      await c.tester.ensureVisible(del);
      await waitUntil(
        c,
        () => del.hitTestable().evaluate().isNotEmpty,
        rounds: 60,
      );
      await tapF(c, del);
      await tapF(c, inDialog(find.byType(FilledButton)), rounds: 6);
      if (makingCounter(c) != null) {
        c.problem('履歴を削除 still shows ${makingCounter(c)}');
      }
    }),
    _Op(
      'makingToggle',
      (c) async {
        if (!await goTo(c, _Screen.detail)) return;
        final was = c.makingOn;
        final sw = find.byKey(const Key('projectDetailMakingEnabled'));
        await tapF(c, sw);
        await waitUntil(c, () => c.makingOn != was, rounds: 10);
        if (c.makingOn == was) c.problem('the making switch did not change');
        c.notes['makingOn'] = c.makingOn;
      },
      lastingCheck: (c, b, a) {
        final want = c.notes['makingOn'] as bool?;
        if (want != null && c.makingOn != want) {
          c.problem('the making recording switch went back to ${c.makingOn}');
        }
      },
      lostBy: {'makingToggle'},
    ),

    // The timeline.
    _Op('tlAddFrame', (c) async {
      if (!await goTo(c, _Screen.timeline)) return;
      final n = c.scenes.first.frames.length + c.scenes.last.frames.length;
      c.notes['frames'] = n;
      await tapF(c, find.byTooltip(c.l10n.timelineSkipToEnd));
      final add = find.byTooltip(c.l10n.customAutomationStepAddFrame);
      if (add.hitTestable().evaluate().isEmpty) {
        c.problem('no frame add button at the last frame');
        return;
      }
      await c.tester.tap(add.hitTestable().first);
      await settle(c, 4);
    }, changesWork: true),
    _Op('tlUndo', (c) async {
      if (!await goTo(c, _Screen.timeline)) return;
      final undo = find.byTooltip(c.l10n.commonUndo);
      if (c.tester
              .widget<IconButton>(
                find.ancestor(
                  of: undo.first,
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed ==
          null) {
        c.log.add('tlUndo: nothing to undo');
        return;
      }
      // Redoing everything comes back to the work before the undo.
      c.notes['beforeUndo'] ??= c.snap();
      await tapF(c, undo);
    }, changesWork: true),
    _Op('tlDeleteScene', (c) async {
      if (!await goTo(c, _Screen.timeline)) return;
      if (c.scenes.length < 2) {
        c.log.add('tlDeleteScene: one scene');
        return;
      }
      final s = c.scenes.last.id;
      await tapF(c, find.byKey(ValueKey('timelineSceneMenu_$s')));
      await c.tester.tap(find.text(c.l10n.timelineSceneDeleteMenuItem).last);
      await settle(c, 3);
      await tapF(
        c,
        inDialog(find.widgetWithText(FilledButton, c.l10n.commonDelete)),
      );
      if (c.scenes.any((x) => x.id == s)) c.problem('シーン削除 left $s');
    }, changesWork: true),
  ];

  Future<void> drive(_WCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e) {
      if (e is! StateError && e is! FlutterError) rethrow;
      c.log.add('(could not drive ${op.name} here: ${'$e'.split('\n').first})');
      await closeOverlays(c);
    }
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(
    _WCtx c,
    String when,
    _WSnap end, {
    required bool saveProbe,
  }) async {
    if (!await goTo(c, _Screen.timeline)) {
      c.problem('$when: could not go back to the timeline');
      return;
    }
    // Undo everything: the work at the floor; redo everything: the end.
    var steps = 0;
    Future<bool> press(String tooltip) async {
      final f = find.byTooltip(tooltip);
      if (f.evaluate().isEmpty) return false;
      // The phone top bar's undo/redo are IconButtons; the PC top bar's
      // are PcToolButtons.
      final iconButton = find.ancestor(
        of: f.first,
        matching: find.byType(IconButton),
      );
      final pcButton = find.ancestor(
        of: f.first,
        matching: find.byType(PcToolButton),
      );
      final enabled = iconButton.evaluate().isNotEmpty
          ? c.tester.widget<IconButton>(iconButton.first).onPressed != null
          : pcButton.evaluate().isNotEmpty &&
                c.tester.widget<PcToolButton>(pcButton.first).onPressed != null;
      if (!enabled) return false;
      await c.tester.tap(f.first);
      await settle(c, 3);
      return true;
    }

    while (steps < 12 && await press(c.l10n.commonUndo)) {
      steps++;
      final e = c.tester.takeException();
      if (e != null) c.problem('$when: exception on undo #$steps: $e');
    }
    final undone = c.snap();
    if (!undone.same(c.floor)) {
      c.problem(
        '$when: after $steps undos the work is not the first one: '
        '${undone.diff(c.floor)}',
      );
    }
    var redone = 0;
    while (redone < 12 && await press(c.l10n.commonRedo)) {
      redone++;
    }
    // After 元に戻す in the pair, everything redone is the work before it.
    final top = c.notes['beforeUndo'] as _WSnap?;
    if (top == null && redone != steps) {
      c.problem('$when: $steps undos but $redone redos');
    }
    final again = c.snap();
    end = top ?? end;
    if (!again.same(end)) {
      c.problem(
        '$when: after redoing all the work differs: ${again.diff(end)}',
      );
    }
    // Save the work as it is now and read it straight back: the same work.
    if (!saveProbe) return;
    if (!await goTo(c, _Screen.save)) return;
    final id = await saveNewHere(c, 'P');
    if (id == null) return;
    final work = c.snap();
    final data = await c.tester.runAsync(() => c.saves.loadNode(c.id, id));
    if (data == null) {
      c.problem('$when: the probe save cannot be read');
      return;
    }
    final project = data.project;
    final inWork = <String>{};
    for (final scene in data.scenes) {
      for (var f = 0; f < scene.frames.length; f++) {
        for (final l in scene.frames[f].layers) {
          inWork.add(frameLayerKey(scene.id, f, l.id));
        }
      }
    }
    final held = _snapOf(
      NiaproSerializer.contentSignature(project, data.scenes),
      data.tileData,
      inWork,
    );
    if (!held.same(work)) {
      c.problem(
        '$when: a save made now holds another work: ${held.diff(work)}',
      );
    }
    expectClean(c, '$when, after the probe save');
  }

  // ─── The fixture ──────────────────────────────────────────────────────

  Future<_WCtx> open(WidgetTester tester) async {
    tester.view.physicalSize = Size(
      double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 400,
      double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 860,
    );
    tester.view.devicePixelRatio = 1;
    final textScale = double.tryParse(
      Platform.environment['PAIRS_SCALE'] ?? '',
    );
    if (textScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = _WCtx(tester, root);
    current = c;
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(c, 4);
    final home = tester.element(find.byType(HomeScreen));
    c.service = home.read<ProjectService>();
    c.saves = home.read<SaveTreeService>();
    c.settings = home.read<SettingsService>();
    c.undo = home.read<app_undo.UndoManager>();
    await tester.runAsync(() async {
      final project = await c.service.createProject(
        name: '組E',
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
      for (var y = y0; y < y0 + 10; y++) {
        for (var x = x0; x < x0 + 10; x++) {
          final i = (y * _w + x) * 4;
          pixels[i] = (argb >> 16) & 0xFF;
          pixels[i + 1] = (argb >> 8) & 0xFF;
          pixels[i + 2] = argb & 0xFF;
          pixels[i + 3] = 0xFF;
        }
      }
      return pixels;
    }

    while (ps.frameCount(c.id, c.scene1) < 4) {
      ps.addFrame(c.id, c.scene1);
    }
    while (ps.frameCount(c.id, c.scene1) > 4) {
      ps.removeFrame(c.id, c.scene1, ps.frameCount(c.id, c.scene1) - 1);
    }
    for (var f = 0; f < 4; f++) {
      final layer = ps.layersOf(c.id, c.scene1, f).first;
      tiles.replaceLayerPixels(
        ps.tileKeyFor(c.id, c.scene1, f, layer.id),
        block(4 + 18 * f, 8, 0xFF000000 | (0x30 * f + 0x20) << 16 | 0x40),
      );
    }
    final s2 = ps.addScene(c.id);
    c.scene2 = s2.id;
    ps.addFrame(c.id, c.scene2);
    ps.addFrame(c.id, c.scene2);
    for (var f = 0; f < 3; f++) {
      final layer = ps.layersOf(c.id, c.scene2, f).first;
      tiles.replaceLayerPixels(
        ps.tileKeyFor(c.id, c.scene2, f, layer.id),
        block(4 + 24 * f, 36, 0xFF0000FF | (0x40 * f) << 8),
      );
    }
    await tester.runAsync(() async {
      await ps.setMakingEnabled(c.id, true);
      await ps.saveProject(c.id);
    });
    debugPrint('fixture: work saved');
    // A save of the first work (slot 1), then two recorded steps (making).
    final first = c.snap();
    await tester.runAsync(() async {
      final node = await c.saves.saveToSlot(
        projectId: c.id,
        slotIndex: 0,
        project: ps.projects.firstWhere((p) => p.id == c.id),
        scenes: ps.scenesOf(c.id),
        tileManager: ps.tileManagerOf(c.id),
        comment: 'first',
      );
      c.saved[node.id] = first;
    });
    debugPrint('fixture: first save');
    // 18 recorded steps: a making long enough for 2倍速.
    final layer = ps.layersOf(c.id, c.scene1, 0).first;
    await tester.runAsync(() async {
      for (var step = 0; step < 18; step++) {
        ps.replaceLayerPixels(
          projectId: c.id,
          sceneId: c.scene1,
          frameIndex: 0,
          layerId: layer.id,
          pixels: block(30 + 3 * step, 30, 0xFF208020),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(c, 2);
    await tester.runAsync(() async {
      await ps.saveProject(c.id);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    debugPrint('fixture: steps recorded');
    // A second save of the work as it is now (slot 2).
    final second = c.snap();
    await tester.runAsync(() async {
      final node = await c.saves.saveToSlot(
        projectId: c.id,
        slotIndex: 1,
        project: ps.projects.firstWhere((p) => p.id == c.id),
        scenes: ps.scenesOf(c.id),
        tileManager: ps.tileManagerOf(c.id),
        comment: 'second',
      );
      c.saved[node.id] = second;
    });
    c.undo.clear();
    appRouter.push('/project/${c.id}');
    await settle(c, 6);
    appRouter.push('/timeline/${c.id}');
    await settle(c, 10);
    expect(c.screen, _Screen.timeline);
    c.floor = c.snap();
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

  final sequenceOnly = Platform.environment['PAIRS_SEQ'] != null;
  final onlyA = sequenceOnly ? const <String>[] : listFrom('PAIRS_A');
  final onlyB = listFrom('PAIRS_B');
  final only = listFrom('PAIRS_ONLY');
  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final guard =
      !runAll &&
      !sequenceOnly &&
      onlyA == null &&
      onlyB == null &&
      only == null;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  final sequenceCount =
      int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '') ?? 0;
  if (sequenceCount > 0) {
    final sequenceLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 10;
    final random = math.Random(
      int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1,
    );
    for (var index = 0; index < sequenceCount; index++) {
      final sequenceNumber = index + 1;
      final sequence = [
        for (var step = 0; step < sequenceLength; step++)
          ops[random.nextInt(ops.length)],
      ];
      final name = sequence.map((op) => op.name).join(' > ');
      testWidgets('random sequence $sequenceNumber: $name', (tester) async {
        final onError = FlutterError.onError;
        final framework = <String>[];
        FlutterError.onError = (details) {
          if ('${details.exception}'.contains(
            'identical(childRenderObject, parentRenderObject)',
          )) {
            framework.add('${details.exception}'.split('\n').first);
            return;
          }
          onError?.call(details);
        };
        addTearDown(() => FlutterError.onError = onError);
        final c = await open(tester);
        var end = c.snap();
        final completed = <_Op>[];
        final beforeStates = <_WSnap>[];
        for (var step = 0; step < sequence.length; step++) {
          final op = sequence[step];
          c.log.add('step ${step + 1}: ${op.name}');
          final beforeStep = c.snap();
          await drive(c, op);
          await settle(c, 2);
          expectClean(c, 'after step ${step + 1} (${op.name})');
          final afterStep = c.snap();
          if (!op.changesWork && !afterStep.same(beforeStep)) {
            c.problem(
              '${op.name} changed the work: ${afterStep.diff(beforeStep)}',
            );
          }
          if (op.name != 'tlUndo' && !afterStep.same(beforeStep)) {
            c.notes.remove('beforeUndo');
          }
          op.check?.call(c, beforeStep, afterStep);
          completed.add(op);
          beforeStates.add(beforeStep);
          for (final (i, earlier) in completed.indexed) {
            final later = sequence
                .skip(i + 1)
                .take(step - i)
                .map((op) => op.name);
            if (!later.any(earlier.lostBy.contains)) {
              earlier.lastingCheck?.call(c, beforeStates[i], afterStep);
            }
          }
          end = afterStep;
        }
        c.log.add('probe');
        final saveProbe = sequence.any(
          (op) => op.name.startsWith('save') || op.name.startsWith('tl'),
        );
        await probe(
          c,
          'after random sequence $sequenceNumber',
          end,
          saveProbe: saveProbe,
        );
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        if (framework.isNotEmpty) {
          c.log.add('(Flutter semantics assertion ×${framework.length})');
        }
        debugPrint('NOTES sequence $sequenceNumber: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('sequence $sequenceNumber:\n${c.log.join('\n')}');
        }
      });
    }
  }

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        // Flutter's own semantics assertion when a Slider (its value
        // indicator is an OverlayPortal) goes away while the route still
        // settles: logged, not counted (it is not the app's).
        final onError = FlutterError.onError;
        final framework = <String>[];
        FlutterError.onError = (details) {
          if ('${details.exception}'.contains(
            'identical(childRenderObject, parentRenderObject)',
          )) {
            framework.add('${details.exception}'.split('\n').first);
            return;
          }
          onError?.call(details);
        };
        final c = await open(tester);
        final start = c.snap();

        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        expectClean(c, 'after ${a.name}');
        final afterA = c.snap();
        if (!a.changesWork && !afterA.same(start)) {
          c.problem('${a.name} changed the work: ${afterA.diff(start)}');
        }
        a.check?.call(c, start, afterA);

        c.log.add('B: ${b.name}');
        final beforeB = c.snap();
        await drive(c, b);
        if (b.name != 'tlUndo' && !c.snap().same(beforeB)) {
          // A new step of the history: nothing is left to redo.
          c.notes.remove('beforeUndo');
        }
        await settle(c, 2);
        expectClean(c, 'after ${a.name} > ${b.name}');
        final afterB = c.snap();
        if (!b.changesWork && !afterB.same(afterA)) {
          c.problem('${b.name} changed the work: ${afterB.diff(afterA)}');
        }
        b.check?.call(c, afterA, afterB);
        if (!a.lostBy.contains(b.name)) a.lastingCheck?.call(c, start, afterB);

        c.log.add('probe');
        await probe(
          c,
          'after ${a.name} > ${b.name}',
          afterB,
          saveProbe: [
            a.name,
            b.name,
          ].any((n) => n.startsWith('save') || n.startsWith('tl')),
        );
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        FlutterError.onError = onError;
        if (framework.isNotEmpty) {
          c.log.add('(Flutter semantics assertion ×${framework.length})');
        }
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }

  // ─── Follow-ups (by default) ──────────────────────────────────────────
  if (guard) {
    // The notice of 連番 outlives the export screen: its 作品一覧を開く used
    // the closed screen's context (an exception, nothing opened).
    testWidgets('extra: 連番, leave the export screen, then 作品一覧を開く '
        'on its notice', (tester) async {
      final c = await open(tester);
      await goTo(c, _Screen.export);
      await tapF(
        c,
        find.byKey(const ValueKey('exportFrameSequence')),
        rounds: 2,
      );
      final action = find.widgetWithText(
        SnackBarAction,
        c.l10n.exportOpenWorks,
      );
      await waitUntil(c, () => action.evaluate().isNotEmpty, rounds: 300);
      await back(c);
      if (c.screen != _Screen.timeline) {
        c.problem('back from the export screen is on ${c.screen}');
      }
      await waitUntil(
        c,
        () => action.hitTestable().evaluate().isNotEmpty,
        rounds: 20,
      );
      if (action.hitTestable().evaluate().isEmpty) {
        c.problem('the notice of 連番 is gone after leaving the screen');
      } else {
        await c.tester.tap(action.hitTestable().first);
        await settle(c, 6);
        final e = tester.takeException();
        if (e != null) c.problem('作品一覧を開く threw: $e');
        if (c.screen != _Screen.home) {
          c.problem('作品一覧を開く on the notice left the app on ${c.screen}');
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      debugPrint('NOTES extra sequence notice: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });

    // 作品一覧を開く in the done dialog goes home over the timeline and the
    // work's details (home's tab changed while the closing screens still had
    // the focus).
    testWidgets('extra: 書き出し, then 作品一覧を開く in the done dialog', (tester) async {
      final c = await open(tester);
      await goTo(c, _Screen.export);
      await tapF(
        c,
        find.widgetWithText(FilledButton, c.l10n.exportStartButton),
        rounds: 2,
      );
      if (await waitExportEnd(c) != 'done') {
        c.problem('the export did not finish');
      } else {
        await tapF(c, inDialog(find.text(c.l10n.exportOpenWorks)), rounds: 6);
        final e = tester.takeException();
        if (e != null) c.problem('作品一覧を開く threw: $e');
        if (c.screen != _Screen.home) {
          c.problem('作品一覧を開く left the app on ${c.screen}');
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      debugPrint('NOTES extra done dialog works: ${c.log.join(' | ')}');
      if (c.problems.isNotEmpty) fail(c.log.join('\n'));
    });
  }
}
