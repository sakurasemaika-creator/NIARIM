// 作品詳細の画面で、操作を2つ続けたときにだけ出る不具合を探す。
//
// 本物のアプリ（起動処理とNiarimApp）でホームから作品詳細を開き、利用者と
// 同じように上部バーのメニュー・操作の行・再生の欄・メイキングの欄を押して、
// 操作A→操作B→確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない。開いたままのダイアログ・シートが無い
//   - 画面に出ているもの（題・タグ・お気に入り・メイキングの入切と再生の行・
//     フレームの数と今のフレーム・情報のフレーム数・取り消し/やり直しの
//     ボタン）が作品のデータどおり
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）。作品・フォルダが黙って無くならない
//   - 確かめ：再生して止め（フレームが進み、範囲の中）、ホームへ戻って
//     一覧の作品がデータどおり（名前・フォルダ）なのを見て、もう一度開く
//
// 何も指定しないと、見張りの組（[_guardPairs]）だけを流す（数分）。全部の組は
// PAIRS_ALL=1（PAIRS_A・PAIRS_B・PAIRS_ONLY＝a>b,…で絞れる。-j 1）。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/project/project_detail_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_share_channel.dart';
import 'helpers/home_clipboard_harness.dart';

/// The pairs run when nothing is chosen: the one that found a bug (fixed on
/// 2026-12-02; it failed before) and a few that show the ordinary flow
/// still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // Playing went on under the canvas, drawing frames nobody saw.
  'play>canvas',
  'play>makingPlay',
  'folder>trash',
  'rename>tags',
  'tags>untag',
  'folder>back',
  'favorite>trash',
  'making>makingPlay',
  'play>rename',
  'undo>redo',
  'canvas>undo',
  'duplicate>rename',
  'seek>fullscreen',
};

/// How many times the share sheet has been called in this process.
///
/// Process-wide, not per test: `SharePlus.instance` captures
/// `SharePlatform.instance` the first time it is read and keeps that
/// platform for the life of the process (share_plus 12.0.2,
/// `static final SharePlus instance = SharePlus._(SharePlatform.instance)`),
/// so the fake platform installed by the first test that shares is the one
/// every later test's share reaches, however often `open` installs a new
/// fake. Counting into that first test's context made every later sequence
/// report 共有 called the share sheet 0 times with no dialog, no busy mark,
/// no notice and no error, because the share had in fact succeeded into the
/// earlier context (Linux e2e #350: sequence 1 shared, sequences 2 and 3
/// never counted). The share operation compares against a snapshot, so a
/// shared counter is exact.
int _shareCalls = 0;

class _DCtx {
  _DCtx(this.home);

  final HomeClipboardHarness home;
  WidgetTester get tester => home.tester;
  ProjectService get service => home.projects;
  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(Scaffold).first))!;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};
  final Map<String, String> ids = {};
  int get shareCalls => _shareCalls;

  String get workId => ids['work']!;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  Project? project(String id) => [
    ...service.projects,
    ...service.trash,
  ].where((p) => p.id == id).firstOrNull;

  Project? get work => project(workId);

  bool inTrash(String id) => service.trash.any((p) => p.id == id);

  UndoManager get undo =>
      tester.element(find.byType(MaterialApp).first).read<UndoManager>();

  bool get onDetail {
    final f = find.byType(ProjectDetailScreen);
    if (f.evaluate().isEmpty) return false;
    return ModalRoute.of(tester.element(f.first))?.isCurrent ?? false;
  }

  bool get onHome {
    final f = find.byType(HomeScreen);
    if (f.evaluate().isEmpty) return false;
    return ModalRoute.of(tester.element(f.first))?.isCurrent ?? false;
  }

  Future<bool> waitUntil(bool Function() done, {int rounds = 40}) async {
    for (var i = 0; i < rounds && !done(); i++) {
      await home.settleIo(1);
    }
    return done();
  }

  int frameCount() {
    var n = 0;
    for (final scene in service.scenesOf(workId)) {
      n += scene.frames.length;
    }
    return n;
  }

  Map<String, String> snap() => {
    for (final p in service.projects)
      'p:${p.id}':
          '${p.name}|in=${p.folderId}|fav=${p.isFavorite}|tags=${p.tags.join(',')}|making=${p.makingEnabled}',
    for (final p in service.trash) 'p:${p.id}': '${p.name}|TRASH',
    for (final f in service.folders) 'f:${f.id}': f.name,
    for (final t in service.trashedFolders) 'f:${t.folder.id}': 'TRASH',
  };
}

typedef _AsyncCheck = Future<void> Function(_DCtx c);

class _Op {
  const _Op(this.name, this.run, {this.lastingCheck, this.lostBy = const {}});
  final String name;
  final Future<void> Function(_DCtx c) run;
  final _AsyncCheck? lastingCheck;
  final Set<String> lostBy;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(_DCtx c, [int rounds = 4]) => c.home.settleIo(rounds);

  Future<void> tapF(_DCtx c, Finder f, {int rounds = 4}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Finder inDetail(Finder f) =>
      find.descendant(of: find.byType(ProjectDetailScreen), matching: f);

  /// The ︙ menu of the app bar: picks [label].
  Future<bool> menuItem(_DCtx c, String label) async {
    final menu = inDetail(find.byIcon(Icons.more_vert)).first;
    if (find.byIcon(Icons.more_vert).evaluate().isEmpty) return false;
    await c.tester.tap(menu);
    await settle(c, 3);
    await c.tester.pump(const Duration(milliseconds: 400));
    final item = find.text(label).last;
    await c.tester.tap(item);
    await settle(c, 4);
    return true;
  }

  Finder quickAction(String label) => inDetail(
    find.descendant(
      of: find.byKey(const Key('projectDetailQuickActions')),
      // The row joins Korean/CJK words with U+2060 so a line cannot split
      // inside a word. Compare the visible text after removing that layout
      // character rather than requiring the raw Text.data to equal the label.
      matching: find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').replaceAll('\u2060', '') == label,
      ),
    ),
  );

  Finder quickActionByKey(Key key) => inDetail(find.byKey(key));

  String counterText() {
    final f = inDetail(find.byKey(const Key('projectDetailFrameCounter')));
    if (f.evaluate().isEmpty) return '';
    return (f.evaluate().first.widget as Text).data ?? '';
  }

  int? currentFrame() => int.tryParse(counterText().split('/').first.trim());

  bool playing(_DCtx c) => inDetail(
    find.byTooltip(c.l10n.projectDetailPauseTooltip),
  ).evaluate().isNotEmpty;

  /// Opens the detail of the work again from home.
  Future<void> reopen(_DCtx c) async {
    if (c.work == null || c.inTrash(c.workId)) return;
    appRouter.push('/project/${c.workId}');
    await settle(c, 8);
  }

  /// Leaves whatever is on top until the detail (or home) shows.
  Future<void> backToDetail(_DCtx c) async {
    for (var i = 0; i < 6 && !c.onDetail; i++) {
      if (c.onHome) {
        await reopen(c);
        continue;
      }
      // A question on the way back (save before leaving?): leave unsaved.
      final dialog = find.byType(AlertDialog);
      if (dialog.evaluate().isNotEmpty) {
        final buttons = find.descendant(
          of: dialog,
          matching: find.byType(TextButton),
        );
        await c.tester.tap(
          buttons.evaluate().length > 1 ? buttons.at(1) : buttons.first,
        );
        await settle(c, 6);
        continue;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }
  }

  // ─── What the detail must show ──────────────────────────────────────────

  void expectShownAsData(_DCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (!c.onDetail) {
      c.problem('$when: the detail is not shown');
      return;
    }
    final p = c.work;
    if (p == null || c.inTrash(c.workId)) return;
    if (find.byType(Dialog).evaluate().isNotEmpty ||
        find.byType(BottomSheet).evaluate().isNotEmpty) {
      c.problem('$when: a dialog or sheet is still open');
    }
    // The title.
    final title = inDetail(
      find.descendant(of: find.byType(AppBar), matching: find.text(p.name)),
    );
    if (title.evaluate().isEmpty) {
      c.problem('$when: the title does not say "${p.name}"');
    }
    // The tags.
    for (final tag in p.tags) {
      if (inDetail(find.text('#$tag')).evaluate().isEmpty) {
        c.problem('$when: the tag #$tag is not shown');
      }
    }
    for (final t in inDetail(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data?.startsWith('#') ?? false),
      ),
    ).evaluate()) {
      final tag = (t.widget as Text).data!.substring(1);
      if (!p.tags.contains(tag)) {
        c.problem('$when: the tag #$tag is shown, the work has ${p.tags}');
      }
    }
    // The favourite.
    final favLabel = p.isFavorite
        ? c.l10n.projectDetailFavoriteRegistered
        : c.l10n.projectDetailFavoriteUnregistered;
    if (!c.service.isFavoriteSaving(p.id) &&
        quickAction(favLabel).evaluate().isEmpty) {
      c.problem('$when: the favourite does not say "$favLabel"');
    }
    // The making.
    final making = inDetail(
      find.byKey(const Key('projectDetailMakingEnabled')),
    );
    // The row is a SwitchListTile, or a ListTile with the switch below the
    // words when they do not fit beside it (narrow width, large text).
    final makingSwitch = find.descendant(
      of: making,
      matching: find.byType(Switch),
    );
    if (makingSwitch.evaluate().isNotEmpty &&
        c.tester.widget<Switch>(makingSwitch.first).value != p.makingEnabled) {
      c.problem('$when: the making switch is not ${p.makingEnabled}');
    }
    // The frames.
    final n = c.frameCount();
    final text = counterText();
    final parts = text.split('/');
    if (parts.length != 2 || int.tryParse(parts[1]) != n) {
      c.problem('$when: the frame counter says "$text" for $n frames');
    } else {
      final at = int.tryParse(parts[0]) ?? -1;
      if (at < (n == 0 ? 0 : 1) || at > n) {
        c.problem('$when: the frame counter says "$text"');
      }
    }
    final info = inDetail(
      find.descendant(
        of: find.byKey(const Key('projectDetailInfoSheet')),
        matching: find.text('$n'),
      ),
    );
    if (info.evaluate().isEmpty) {
      c.problem('$when: the information does not say $n frames');
    }
    // Undo / redo.
    final canUndo = c.undo.canUndoFor(p.id);
    final canRedo = c.undo.canRedoFor(p.id);
    final undoButton = inDetail(find.byTooltip(c.l10n.commonUndo));
    final redoButton = inDetail(find.byTooltip(c.l10n.commonRedo));
    if ((canUndo || canRedo) != undoButton.evaluate().isNotEmpty) {
      c.problem(
        '$when: undo/redo buttons ${undoButton.evaluate().isNotEmpty ? 'shown' : 'hidden'}'
        ' with canUndo $canUndo canRedo $canRedo',
      );
    }
    if (undoButton.evaluate().isNotEmpty) {
      final u = c.tester.widget<IconButton>(
        find.ancestor(of: undoButton, matching: find.byType(IconButton)).first,
      );
      final r = c.tester.widget<IconButton>(
        find.ancestor(of: redoButton, matching: find.byType(IconButton)).first,
      );
      if ((u.onPressed != null) != canUndo ||
          (r.onPressed != null) != canRedo) {
        c.problem('$when: undo/redo enabled state is not the history');
      }
    }
  }

  void expectNothingLost(_DCtx c, Map<String, String> start, String when) {
    final now = c.snap();
    for (final key in start.keys) {
      if (!now.containsKey(key)) {
        c.problem('$when: ${start[key]} ($key) is gone');
      }
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  Future<void> enterInDialog(_DCtx c, String text) async {
    final field = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await c.tester.enterText(field.first, text);
    await c.tester.pump();
  }

  final ops = <_Op>[
    _Op(
      'rename',
      (c) async {
        c.notes['renamed'] = null;
        final want = c.work!.name == 'workZ' ? 'workY' : 'workZ';
        await menuItem(c, c.l10n.commonRename);
        if (find.byType(Dialog).evaluate().isEmpty) {
          c.problem('the rename dialog did not open');
          return;
        }
        await enterInDialog(c, want);
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonChange),
              )
              .last,
        );
        await c.waitUntil(() => c.work?.name == want);
        await settle(c, 2);
        c.notes['renamed'] = want;
        if (c.work?.name != want) {
          c.problem('the rename left "${c.work?.name}"');
        }
      },
      lastingCheck: (c) async {
        if (c.notes['renamed'] != null && c.work?.name == 'work') {
          c.problem('the work is named "work" again');
        }
      },
      // Renaming is a step of the work's history: 取り消し takes it back.
      lostBy: {'undo'},
    ),
    _Op(
      'tags',
      (c) async {
        c.notes['tagged'] = null;
        await tapF(c, quickAction(c.l10n.projectDetailTagsQuickAction));
        if (find.byType(Dialog).evaluate().isEmpty) {
          c.problem('the tags dialog did not open');
          return;
        }
        await enterInDialog(c, 'tagA');
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonSave),
              )
              .last,
        );
        await c.waitUntil(() => c.work!.tags.contains('tagA'));
        await settle(c, 2);
        c.notes['tagged'] = true;
        if (!c.work!.tags.contains('tagA')) c.problem('tagA was not added');
      },
      lastingCheck: (c) async {
        if (c.notes['tagged'] == true && !c.work!.tags.contains('tagA')) {
          c.problem('tagA is gone');
        }
      },
      // The tags are a step of the work's history: 取り消し takes them back.
      lostBy: {'undo'},
    ),
    _Op(
      'untag',
      (c) async {
        c.notes['untagged'] = null;
        if (!c.work!.tags.contains('tagB')) {
          c.log.add('untag: no tagB');
          return;
        }
        await tapF(c, quickAction(c.l10n.projectDetailTagsQuickAction));
        final chip = find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(Chip, 'tagB'),
        );
        if (chip.evaluate().isEmpty) {
          c.problem('the tags dialog does not show tagB');
          await c.tester.binding.handlePopRoute();
          await settle(c, 3);
          return;
        }
        await c.tester.tap(
          find.descendant(of: chip, matching: find.byIcon(Icons.cancel)),
        );
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonSave),
              )
              .last,
        );
        await c.waitUntil(() => !c.work!.tags.contains('tagB'));
        await settle(c, 2);
        c.notes['untagged'] = true;
        if (c.work!.tags.contains('tagB')) c.problem('tagB was not removed');
      },
      lastingCheck: (c) async {
        if (c.notes['untagged'] == true && c.work!.tags.contains('tagB')) {
          c.problem('tagB is back');
        }
      },
      lostBy: {'undo'},
    ),
    _Op(
      'folder',
      (c) async {
        c.notes['folder'] = null;
        final box = c.service.folders
            .where((f) => f.id == c.ids['Box'])
            .firstOrNull;
        if (box == null) {
          c.log.add('folder: Box is gone');
          return;
        }
        await tapF(c, quickAction(c.l10n.creativePanelFolderButton));
        final target = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(box.name),
        );
        if (target.evaluate().isEmpty) {
          c.problem('the folder sheet does not list ${box.name}');
          await c.tester.binding.handlePopRoute();
          await settle(c, 3);
          return;
        }
        final want = c.work!.folderId == box.id ? null : box.id;
        await tapF(
          c,
          want == null
              ? find.descendant(
                  of: find.byType(BottomSheet),
                  matching: find.text(c.l10n.folderNone),
                )
              : target,
          rounds: 5,
        );
        await c.waitUntil(() => c.work!.folderId == want);
        await settle(c, 2);
        c.notes['folder'] = want ?? '';
        if (c.work!.folderId != want) {
          c.problem('the work is in ${c.work!.folderId}, not $want');
        }
      },
      lastingCheck: (c) async {
        final want = c.notes['folder'] as String?;
        if (want != null && (c.work!.folderId ?? '') != want) {
          c.problem('the work left the folder it was moved to');
        }
      },
      lostBy: {'folder'},
    ),
    _Op(
      'favorite',
      (c) async {
        c.notes['fav'] = null;
        final was = c.work!.isFavorite;
        final label = was
            ? c.l10n.projectDetailFavoriteRegistered
            : c.l10n.projectDetailFavoriteUnregistered;
        await tapF(c, quickAction(label));
        await c.waitUntil(() => c.work!.isFavorite != was);
        c.notes['fav'] = !was;
        if (c.work!.isFavorite == was) {
          c.problem('the favourite did not change');
        }
      },
      lastingCheck: (c) async {
        final want = c.notes['fav'] as bool?;
        if (want != null && c.work!.isFavorite != want) {
          c.problem('the favourite changed back');
        }
      },
      lostBy: {'favorite'},
    ),
    _Op('duplicate', (c) async {
      final before = c.service.projects.length;
      await menuItem(c, c.l10n.themeDuplicateAction);
      await c.waitUntil(() => c.service.projects.length == before + 1);
      await settle(c, 2);
      if (c.service.projects.length != before + 1) {
        c.problem('複製 made ${c.service.projects.length - before} works');
      }
      c.notes['dups'] = c.service.projects.length;
    }),
    _Op('trash', (c) async {
      if (c.work!.isFavorite) {
        await menuItem(c, c.l10n.projectDetailTrashMenuItem);
        c.log.add('trash: the work is a favourite (refused)');
        if (!c.onDetail) c.problem('a refused trash left the detail');
        return;
      }
      await menuItem(c, c.l10n.projectDetailTrashMenuItem);
      await c.waitUntil(() => c.inTrash(c.workId) && c.onHome);
      if (!c.inTrash(c.workId)) {
        c.problem('ゴミ箱へ移動 left the work out of the trash');
        return;
      }
      if (!c.onHome) c.problem('moving to the trash did not go home');
      // Take it back with the notice and open it again.
      // A notice shown before it (moved to a folder…) goes first.
      final undo = find.widgetWithText(SnackBarAction, c.l10n.homeUndoAction);
      for (var i = 0; i < 80 && undo.hitTestable().evaluate().isEmpty; i++) {
        await c.tester.pump(const Duration(milliseconds: 100));
      }
      if (undo.evaluate().isEmpty) {
        c.problem('no 元に戻す after moving the work to the trash');
        return;
      }
      await c.tester.tap(undo.first);
      await c.waitUntil(() => !c.inTrash(c.workId));
      if (c.inTrash(c.workId)) {
        c.problem('元に戻す left the work in the trash');
        return;
      }
      await reopen(c);
    }),
    _Op(
      'making',
      (c) async {
        c.notes['making'] = null;
        final was = c.work!.makingEnabled;
        await tapF(
          c,
          inDetail(find.byKey(const Key('projectDetailMakingEnabled'))),
        );
        await c.waitUntil(() => c.work!.makingEnabled != was);
        c.notes['making'] = !was;
        if (c.work!.makingEnabled == was) {
          c.problem('the making switch did not change the work');
        }
      },
      lastingCheck: (c) async {
        final want = c.notes['making'] as bool?;
        if (want != null && c.work!.makingEnabled != want) {
          c.problem('the making setting changed back');
        }
      },
      lostBy: {'making'},
    ),
    _Op('makingPlay', (c) async {
      final row = inDetail(find.byKey(const Key('projectDetailPlayMaking')));
      if (!c.work!.makingEnabled) {
        // Off: the row does nothing.
        await tapF(c, row);
        if (!c.onDetail) c.problem('the making row opened while it is off');
        return;
      }
      await tapF(c, row, rounds: 8);
      if (c.onDetail) {
        c.problem('メイキング再生 did not open');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }),
    _Op('canvas', (c) async {
      await tapF(
        c,
        inDetail(find.text(c.l10n.projectDetailStartEditButton)),
        rounds: 10,
      );
      if (find.byType(CanvasScreen).evaluate().isEmpty) {
        c.problem('編集開始 did not open the canvas');
        return;
      }
      // The detail under the canvas does not go on playing (drawing each
      // frame of the preview nobody sees while the canvas is in use).
      String hiddenCounter() {
        final f = find.byKey(
          const Key('projectDetailFrameCounter'),
          skipOffstage: false,
        );
        if (f.evaluate().isEmpty) return '';
        return (f.evaluate().first.widget as Text).data ?? '';
      }

      final at = hiddenCounter();
      for (var i = 0; i < 6; i++) {
        await c.tester.pump(const Duration(milliseconds: 100));
        await settle(c, 1);
      }
      if (hiddenCounter() != at) {
        c.problem(
          'the detail went on playing under the canvas ($at → ${hiddenCounter()})',
        );
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }),
    _Op('timeline', (c) async {
      await tapF(
        c,
        inDetail(find.text(c.l10n.projectDetailStartEditButton)),
        rounds: 10,
      );
      final button = find.byKey(const Key('canvasTimelineModeButton'));
      if (button.evaluate().isEmpty) {
        c.problem('the canvas has no timeline button');
        return;
      }
      await c.tester.tap(button);
      await settle(c, 12);
      if (find.byType(TimelineScreen).evaluate().isEmpty) {
        c.problem('the timeline did not open');
      }
      // Back to the detail (through home: the timeline replaces the stack).
      for (var i = 0; i < 4 && !c.onHome && !c.onDetail; i++) {
        await c.tester.tap(
          find.byTooltip(c.l10n.timelineBackToProjectListTooltip).first,
        );
        await settle(c, 8);
        // No save confirmation on the way back.
        if (find.byType(AlertDialog).evaluate().isNotEmpty) {
          c.problem('the timeline asked for a save confirmation');
          break;
        }
      }
    }),
    _Op('play', (c) async {
      if (playing(c)) {
        c.log.add('play: already playing');
        return;
      }
      final before = currentFrame();
      await tapF(c, inDetail(find.byTooltip(c.l10n.projectDetailPlayTooltip)));
      for (var i = 0; i < 4; i++) {
        await c.tester.pump(const Duration(milliseconds: 100));
        await settle(c, 1);
      }
      if (currentFrame() == before && c.frameCount() > 1) {
        c.problem('playing did not move from frame $before');
      }
    }),
    _Op('pause', (c) async {
      if (!playing(c)) {
        c.log.add('pause: not playing');
        return;
      }
      await tapF(c, inDetail(find.byTooltip(c.l10n.projectDetailPauseTooltip)));
      final at = currentFrame();
      await c.tester.pump(const Duration(milliseconds: 400));
      await settle(c, 2);
      if (currentFrame() != at) c.problem('paused, but the frame moved');
    }),
    _Op('seek', (c) async {
      final bar = inDetail(find.byKey(const Key('projectDetailSeekBar')));
      final slider = find.descendant(of: bar, matching: find.byType(Slider));
      if (slider.evaluate().isEmpty) {
        c.log.add('seek: no slider');
        return;
      }
      await c.tester.ensureVisible(slider.first);
      await c.tester.pump();
      final rect = c.tester.getRect(slider.first);
      await c.tester.tapAt(
        Offset(rect.left + rect.width * 0.5, rect.center.dy),
      );
      await settle(c, 3);
      final n = c.frameCount();
      final at = currentFrame() ?? 0;
      if (n > 2 && (at < 2 || at > n - 1)) {
        c.problem('seeking to the middle shows frame $at of $n');
      }
      if (playing(c)) c.problem('seeking left the preview playing');
    }),
    _Op('next', (c) async {
      final before = currentFrame() ?? 1;
      final wasPlaying = playing(c);
      await tapF(
        c,
        inDetail(find.byTooltip(c.l10n.projectDetailNextFrameTooltip)),
      );
      if (!wasPlaying &&
          before < c.frameCount() &&
          currentFrame() != before + 1) {
        c.problem('次のフレーム went from $before to ${currentFrame()}');
      }
    }),
    _Op('fullscreen', (c) async {
      await tapF(
        c,
        inDetail(find.byKey(const Key('projectDetailFullscreenButton'))),
      );
      if (find
          .byKey(const Key('projectDetailFullscreenImage'))
          .evaluate()
          .isEmpty) {
        c.problem('全画面 did not open');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 4);
      if (find
          .byKey(const Key('projectDetailFullscreenImage'))
          .evaluate()
          .isNotEmpty) {
        c.problem('Back did not leave the fullscreen preview');
      }
    }),
    _Op('loop', (c) async {
      await tapF(c, quickActionByKey(const Key('projectDetailLoopButton')));
    }),
    _Op(
      'undo',
      (c) async {
        c.notes['undone'] = null;
        final button = inDetail(find.byTooltip(c.l10n.commonUndo));
        if (button.evaluate().isEmpty || !c.undo.canUndoFor(c.workId)) {
          c.log.add('undo: nothing to undo');
          return;
        }
        await tapF(c, button);
        c.notes['undone'] = true;
        if (!c.undo.canRedoFor(c.workId)) {
          c.problem('undo left nothing to redo');
        }
      },
      lastingCheck: (c) async {
        if (c.notes['undone'] == true && !c.undo.canRedoFor(c.workId)) {
          c.problem('the undone step can no longer be redone');
        }
      },
      // A new step of the history (a rename, the tags) clears what could be
      // redone, as everywhere.
      lostBy: {'redo', 'canvas', 'timeline', 'rename', 'tags', 'untag'},
    ),
    _Op('redo', (c) async {
      final button = inDetail(find.byTooltip(c.l10n.commonRedo));
      if (button.evaluate().isEmpty || !c.undo.canRedoFor(c.workId)) {
        c.log.add('redo: nothing to redo');
        return;
      }
      await tapF(c, button);
      if (!c.undo.canUndoFor(c.workId)) c.problem('redo left nothing to undo');
    }),
    _Op('saveTree', (c) async {
      await tapF(c, inDetail(find.byKey(const Key('projectDetailSaveRow'))));
      if (c.onDetail) {
        c.problem('the save row did not open the save screen');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }),
    _Op('share', (c) async {
      // Drive by the state on screen, not by one tap and a fixed wait. (The
      // sequences' 共有 called the share sheet 0 times with no dialog, busy
      // mark, notice or error — Linux e2e #343/#350 — was the per-test
      // counter, not a missed tap: see _shareCalls.) Each retry below is
      // idempotent: the action is tapped again only while no dialog is
      // open and no build is running (a second tap then joins the
      // confirmation already under way instead of opening another), and
      // 作成 is tapped again only while its dialog is still open long
      // after the closing animation would have ended. A build/share
      // failure records an error and shows a notice; that ends the
      // operation as a problem with the evidence in the log instead of
      // being retried away.
      final action = inDetail(
        find.byKey(const Key('projectDetailShareAction')),
      );
      final include = find.byKey(const Key('niashareIncludeDialog'));
      bool busy() => find
          .descendant(
            of: action,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  (w.data ?? '').replaceAll('\u2060', '') ==
                      c.l10n.homeTrashWorking,
            ),
          )
          .evaluate()
          .isNotEmpty;
      String? latestError() => AppErrorReporter.recentErrors.firstOrNull;
      String diag() =>
          'dialog=${include.evaluate().isNotEmpty} busy=${busy()} '
          'notice="${c.home.snackText()}" error="${latestError()}"';
      // A share started by an earlier step may still be building; the
      // action is disabled then and a tap on it does nothing.
      if (busy()) {
        c.log.add('share: waiting for the earlier share (${diag()})');
        await c.waitUntil(() => !busy(), rounds: 120);
      }
      final before = c.shareCalls;
      final errorBefore = latestError();
      var failed = false;
      for (
        var attempt = 1;
        attempt <= 3 && c.shareCalls == before && !failed;
        attempt++
      ) {
        if (busy()) {
          c.log.add('share: still busy before attempt $attempt (${diag()})');
          break;
        }
        await tapF(c, action);
        // What to put in the file (the default choices). The dialog
        // follows loading the materials, so wait for the state itself.
        await c.waitUntil(
          () => include.evaluate().isNotEmpty || c.shareCalls > before,
          rounds: 40,
        );
        if (include.evaluate().isEmpty && c.shareCalls == before) {
          c.log.add('share: no include dialog on attempt $attempt (${diag()})');
          continue;
        }
        for (var tap = 1; tap <= 3 && include.evaluate().isNotEmpty; tap++) {
          await c.tester.tap(
            find
                .descendant(of: include, matching: find.byType(FilledButton))
                .first,
          );
          // Still open after this wait means the tap did not land: the
          // closing animation is long over, so tapping again cannot pop
          // the route under a closing dialog.
          await c.waitUntil(
            () => include.evaluate().isEmpty || c.shareCalls > before,
            rounds: 20,
          );
          if (include.evaluate().isNotEmpty) {
            c.log.add(
              'share: include dialog still open after tap $tap (${diag()})',
            );
          }
        }
        if (include.evaluate().isNotEmpty) break;
        // Building the file, then the share sheet. A recorded error with
        // nothing running is the build/share failure notice: stop there.
        await c.waitUntil(
          () =>
              c.shareCalls > before ||
              (!busy() &&
                  include.evaluate().isEmpty &&
                  latestError() != errorBefore),
          rounds: 120,
        );
        failed =
            c.shareCalls == before && !busy() && latestError() != errorBefore;
        if (c.shareCalls == before) {
          c.log.add('share: no share call after attempt $attempt (${diag()})');
        }
      }
      if (c.shareCalls != before + 1) {
        c.problem(
          '共有 called the share sheet ${c.shareCalls - before} times '
          '(${diag()})',
        );
      }
      await settle(c, 4);
    }),
    _Op('back', (c) async {
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
      if (!c.onHome) c.problem('Back from the detail did not go home');
      await reopen(c);
    }),
  ];

  Future<void> drive(_DCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e) {
      if (e is! StateError && e is! FlutterError) rethrow;
      c.log.add('(could not drive ${op.name} here: ${'$e'.split('\n').first})');
    }
    if (!c.onDetail) {
      c.log.add('(${op.name} did not end on the detail: back to it)');
      await backToDetail(c);
    }
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(_DCtx c, String when) async {
    if (!c.onDetail || c.work == null) return;
    // Play a moment and pause.
    if (!playing(c)) {
      await tapF(c, inDetail(find.byTooltip(c.l10n.projectDetailPlayTooltip)));
    }
    await c.tester.pump(const Duration(milliseconds: 300));
    await settle(c, 1);
    if (playing(c)) {
      await tapF(c, inDetail(find.byTooltip(c.l10n.projectDetailPauseTooltip)));
    }
    expectShownAsData(c, '$when, after playing');
    // Home lists the work as it is.
    await c.tester.binding.handlePopRoute();
    await settle(c, 6);
    if (!c.onHome) {
      c.problem('$when: Back from the detail did not go home');
      return;
    }
    final list = c.tester.widget<ProjectListWidget>(
      find.byType(ProjectListWidget).first,
    );
    final listed = list.projects?.where((p) => p.id == c.workId).firstOrNull;
    if (listed == null) {
      c.problem('$when: home does not list the work');
    } else if (listed.name != c.work!.name ||
        listed.folderId != c.work!.folderId) {
      c.problem(
        '$when: home lists the work as ${listed.name} in '
        '${listed.folderId}',
      );
    }
    if (list.currentFolderId == c.work!.folderId) {
      final card = find.descendant(
        of: find.byType(ProjectListWidget),
        matching: find.text(c.work!.name),
      );
      if (card.evaluate().isEmpty) {
        c.problem('$when: home has no card "${c.work!.name}"');
      }
    }
    await reopen(c);
    expectShownAsData(c, '$when, opened again');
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

  Future<_DCtx> open(WidgetTester tester) async {
    appRouter.go('/home');
    final home = await HomeClipboardHarness.open(
      tester,
      language: Platform.environment['PAIRS_LANG'] ?? 'ja',
      size: Size(
        double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 800,
        double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 900,
      ),
      textScale:
          double.tryParse(Platform.environment['PAIRS_SCALE'] ?? '') ?? 1,
    );
    final c = _DCtx(home);
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(share, (call) async {
      _shareCalls++;
      return 'dev.fluttercommunity.plus/share/success';
    });
    installFakeSharePlatform((paths) async {
      _shareCalls++;
      return 'dev.fluttercommunity.plus/share/success';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(share, null));
    await tester.runAsync(() async {
      final ps = home.projects;
      final box = await ps.createFolder('Box');
      c.ids['Box'] = box.id;
      final p = await ps.createProject(
        name: 'work',
        fps: 12,
        // Long enough to go on playing while another screen opens.
        durationSeconds: 5,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      c.ids['work'] = p.id;
      await ps.setProjectTags(p.id, ['tagB']);
      // One step to undo (a filter applied in place).
      final scene = ps.scenesOf(p.id).first;
      final layer = scene.frames.first.layers.first;
      final pixels = Uint8List(320 * 180 * 4);
      for (var i = 0; i < 40 * 4; i += 4) {
        pixels[i] = 200;
        pixels[i + 3] = 255;
      }
      ps.replaceLayerPixels(
        projectId: p.id,
        sceneId: scene.id,
        frameIndex: 0,
        layerId: layer.id,
        pixels: pixels,
      );
      await ps.saveProject(p.id);
      final other = await ps.createProject(
        name: 'other',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      await ps.saveProject(other.id);
    });
    await home.settleIo(4);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await home.settle();
    await reopen(c);
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    return c;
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
        final c = await open(tester);
        final start = c.snap();
        expectShownAsData(c, 'at the start of sequence $sequenceNumber');
        final completed = <_Op>[];
        for (var step = 0; step < sequence.length; step++) {
          final op = sequence[step];
          c.log.add('step ${step + 1}: ${op.name}');
          await drive(c, op);
          await settle(c, 2);
          completed.add(op);
          // Keep every earlier state under observation until a later operation
          // explicitly declares that it may replace that state.
          for (final (i, earlier) in completed.indexed) {
            final later = sequence
                .skip(i + 1)
                .take(step - i)
                .map((op) => op.name);
            if (!later.any(earlier.lostBy.contains)) {
              await earlier.lastingCheck?.call(c);
            }
          }
          expectShownAsData(c, 'after step ${step + 1} (${op.name})');
          expectNothingLost(c, start, 'after step ${step + 1}');
        }
        c.log.add('probe');
        await probe(c, 'after random sequence $sequenceNumber');
        expectNothingLost(c, start, 'after the probe');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await c.home.close();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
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
        final c = await open(tester);
        final start = c.snap();
        expectShownAsData(c, 'at the start');
        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        expectShownAsData(c, 'after ${a.name}');
        expectNothingLost(c, start, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        await settle(c, 2);
        if (!a.lostBy.contains(b.name)) await a.lastingCheck?.call(c);
        expectShownAsData(c, 'after ${a.name} > ${b.name}');
        expectNothingLost(c, start, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        await probe(c, 'after ${a.name} > ${b.name}');
        expectNothingLost(c, start, 'after the probe');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await c.home.close();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }
}
