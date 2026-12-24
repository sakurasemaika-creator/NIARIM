// ホームの操作を2つ続けたときにだけ出る不具合を探す。
//
// 本物のアプリ（起動処理とNiarimApp）でホームを開き、利用者と同じように
// カード・メニュー・選択の帯・検索・タブ・引き出し・キーを押して、
// 操作A→操作B→確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない
//   - 一覧に出ている作品・フォルダが、データと今の絞り込み（フォルダ・
//     検索・お気に入り）どおり。開いているフォルダが無くなっていない
//   - 選んでいるものは見えているものだけ（検索・別のフォルダ・ゴミ箱へ
//     移ったものを選んだままにしない）。選んだ件数の表示がその数
//   - Ctrl+Aで見えているものだけが選ばれ、Escで選ぶのが終わる
//   - クリップボードに残ったものを貼り付けると、コピー・切り取りした
//     ものが今の場所へ入り、Ctrl+Zでその貼り付けだけが戻る
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）。作品が黙って無くならない
//
// 何も指定しないと、見張りの組（[_guardPairs]）と、見つけた不具合（名前を
// 変えた後に別のカードのメニューを選ぶ）の追加のtestだけを流す（数分）。
// 全部の組（29×29）はPAIRS_ALL=1。PAIRS_A・PAIRS_B・PAIRS_ONLY（a>b,…）で
// 絞れ、PAIRS_EXTRA=1は追加のtestだけ。全部はPAIRS_AでAを5つずつに分けて
// 流す（1つの束で約12分、-j 1）。PAIRS_SEQ=20でランダムな操作の並び（既定
// 6手、PAIRS_SEQ_LEN・PAIRS_SEEDで変える。落ちた並びはPAIRS_CHAIN=a,b,c）。
// PAIRS_LANG=en・PAIRS_WIDTH=360・PAIRS_SCALE=2で表示の言語・画面の幅・文字の倍率。
// 検索欄にフォーカスがある間のCtrl+Zは欄の取り消し（決まりどおり）なので、
// 確かめのCtrl+Zの前にEnterで欄を抜ける。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/project/new_project_screen.dart';
import 'package:niarim/screens/project/project_detail_screen.dart';
import 'package:niarim/services/project_service.dart';

import 'helpers/home_clipboard_harness.dart';

/// The pairs run when nothing is chosen: those that found a bug (fixed on
/// 2026-12-01; they failed before) and a few that show the ordinary flow
/// still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // Sorted by update time, a rename re-sorted the list only at the next
  // rebuild (opening another card's menu), which dropped the menu's choice.
  'rename>rename',
  'rename>duplicate',
  'rename>renameFolder',
  'rename>trash',
  // The ordinary flow.
  'copy>paste',
  'cut>paste',
  'trash>undoToast',
  'selectAll>esc',
  'search>openDetail',
  'openFolder>leaveFolder',
  'favorite>favFilter',
  'restore>ctrlZ',
};

class _HCtx {
  _HCtx(this.home);

  final HomeClipboardHarness home;
  WidgetTester get tester => home.tester;
  ProjectService get service => home.projects;
  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(Scaffold).first))!;

  /// Waits (real file work) until [done], at most about 8 seconds.
  Future<bool> waitUntil(bool Function() done, {int rounds = 50}) async {
    for (var i = 0; i < rounds && !done(); i++) {
      await home.settleIo(1);
    }
    return done();
  }

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  /// Fixture ids by their first name.
  final Map<String, String> ids = {};

  /// Ids allowed to be gone for good (deleted on purpose).
  final Set<String> mayBeGone = {};

  bool get onHome => find.byType(HomeScreen).evaluate().isNotEmpty;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  Project? project(String id) => [
    ...service.projects,
    ...service.trash,
  ].where((p) => p.id == id).firstOrNull;

  bool inTrash(String id) => service.trash.any((p) => p.id == id);

  ProjectFolder? folder(String id) =>
      service.folders.where((f) => f.id == id).firstOrNull;

  ProjectListWidget? get list {
    final f = find.byType(ProjectListWidget);
    if (f.evaluate().isEmpty) return null;
    return tester.widget<ProjectListWidget>(f.first);
  }

  Set<String> visibleIds() {
    final w = list;
    if (w == null) return const {};
    return ProjectListWidget.visibleIds(
      source: service.projects.where((p) => !p.isSharedImport).toList(),
      allFolders: service.folders,
      currentFolderId: w.currentFolderId,
      showFavoritesOnly: w.showFavoritesOnly,
      searchQuery: w.searchQuery,
      searchByTag: w.searchByTag,
    );
  }

  /// The work: one line per project and folder.
  Map<String, String> snap() => {
    for (final p in service.projects)
      'p:${p.id}':
          '${p.name}|in=${p.folderId}|fav=${p.isFavorite}|shared=${p.isSharedImport}',
    for (final p in service.trash) 'p:${p.id}': '${p.name}|TRASH',
    for (final f in service.folders)
      'f:${f.id}': '${f.name}|in=${f.parentFolderId}|fav=${f.isFavorite}',
    for (final t in service.trashedFolders)
      'f:${t.folder.id}': '${t.folder.name}|TRASH',
  };

  String? idNamed(String name) =>
      [
        ...service.projects,
        ...service.trash,
      ].where((p) => p.name == name).firstOrNull?.id ??
      service.folders.where((f) => f.name == name).firstOrNull?.id;
}

typedef _Check =
    void Function(
      _HCtx c,
      Map<String, String> before,
      Map<String, String> after,
    );

class _Op {
  const _Op(
    this.name,
    this.run, {
    this.check,
    this.lastingCheck,
    this.lostBy = const {},
  });
  final String name;
  final Future<void> Function(_HCtx c) run;
  final _Check? check;
  final _Check? lastingCheck;
  final Set<String> lostBy;
}

const _undoers = {'undoToast', 'ctrlZ'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(_HCtx c, [int rounds = 4]) => c.home.settleIo(rounds);

  /// Waits (as a user would) until nothing lies over [f]: with large text
  /// on a narrow screen a notice can cover the button for a few seconds.
  Future<void> waitHittable(_HCtx c, Finder f) async {
    for (var i = 0; i < 30; i++) {
      if (f.hitTestable().evaluate().isNotEmpty) return;
      await c.tester.pump(const Duration(milliseconds: 250));
    }
    c.log.add('(still covered after 7.5s: $f)');
  }

  Future<void> tapF(_HCtx c, Finder f, {int rounds = 4}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await waitHittable(c, f.first);
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Future<void> sendKey(
    _HCtx c,
    LogicalKeyboardKey key, {
    bool ctrl = false,
  }) async {
    if (ctrl) await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await c.tester.sendKeyEvent(key);
    if (ctrl) await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(c, 4);
  }

  Finder card(String name) => find.descendant(
    of: find.byType(ProjectListWidget),
    matching: find.text(name),
  );

  bool cardShown(String name) => card(name).hitTestable().evaluate().isNotEmpty;

  Future<bool> openMenuOf(_HCtx c, String id, {bool folder = false}) async {
    var menu = find.byKey(ValueKey('collectionMenu_$id'));
    if (folder && menu.evaluate().isEmpty) {
      menu = find.byKey(ValueKey('collectionFolderMenu_$id'));
    }
    if (menu.evaluate().isEmpty) {
      c.log.add('(no menu for $id here)');
      return false;
    }
    await c.tester.ensureVisible(menu.first);
    await c.tester.pump();
    await waitHittable(c, menu.first);
    await c.tester.tap(menu.first);
    // The menu grows in for 300 ms; its last items show last.
    await settle(c, 3);
    await c.tester.pump(const Duration(milliseconds: 400));
    return true;
  }

  Future<void> chooseMenuItem(_HCtx c, String label) async {
    final item = find.text(label).last;
    // A long menu scrolls: bring the item into it first.
    await c.tester.ensureVisible(item);
    await c.tester.pump();
    await c.tester.tap(item);
    await settle(c, 4);
  }

  bool selecting() =>
      find.byKey(const Key('home-selection-count')).evaluate().isNotEmpty;

  Future<void> showTab(_HCtx c, int i) async {
    await c.tester.tap(find.byKey(ValueKey('home_tab_$i')));
    await settle(c, 4);
    await c.tester.pump(const Duration(milliseconds: 500));
    await settle(c, 2);
  }

  Future<bool> longPressCard(_HCtx c, String name) async {
    if (card(name).evaluate().isEmpty) {
      c.log.add('("$name" is not in the list)');
      return false;
    }
    await c.tester.ensureVisible(card(name).first);
    await c.tester.pump();
    await c.tester.longPress(card(name).first);
    await settle(c, 3);
    return true;
  }

  Future<bool> tapCard(_HCtx c, String name) async {
    if (card(name).evaluate().isEmpty) {
      c.log.add('("$name" is not in the list)');
      return false;
    }
    await c.tester.ensureVisible(card(name).first);
    await c.tester.pump();
    await c.tester.tap(card(name).first);
    // A card waits to see whether a second tap follows (double tap opens
    // the canvas).
    await c.tester.pump(kDoubleTapTimeout);
    await settle(c, 3);
    return true;
  }

  /// Copies [name] (select it, コピー) as a user would.
  Future<bool> copyOne(_HCtx c, String name, {bool cut = false}) async {
    if (!await longPressCard(c, name)) return false;
    final button = find.byTooltip(cut ? c.l10n.commonCut : c.l10n.commonCopy);
    if (button.evaluate().isEmpty) {
      c.log.add('(no ${cut ? 'cut' : 'copy'} button)');
      return false;
    }
    await tapF(c, button);
    return true;
  }

  // ─── Checks used everywhere ───────────────────────────────────────────

  void expectShownAsData(_HCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (!c.onHome) return;
    final w = c.list;
    if (w == null) return;
    // The list is given the work's projects.
    final live = {
      for (final p in c.service.projects)
        if (!p.isSharedImport) p.id,
    };
    final given = {for (final p in w.projects ?? const <Project>[]) p.id};
    if (w.projects != null && !_setEq(live, given)) {
      c.problem(
        '$when: the list holds ${given.difference(live)} extra / '
        '${live.difference(given)} missing projects',
      );
    }
    // The folder shown still exists.
    final folderId = w.currentFolderId;
    if (folderId != null && c.folder(folderId) == null) {
      final trashed = c.service.trashedFolders.any(
        (t) => t.folder.id == folderId,
      );
      c.problem(
        '$when: the list shows the inside of folder $folderId, which is '
        '${trashed ? 'in the trash' : 'gone'}',
      );
    }
    // What is selected is shown.
    final visible = c.visibleIds();
    if (w.isSelectionMode) {
      final hidden = w.selectedIds.difference(visible);
      if (hidden.isNotEmpty) {
        final names = [
          for (final id in hidden)
            c.project(id)?.name ?? c.folder(id)?.name ?? id,
        ];
        c.problem('$when: selected but not shown: $names');
      }
      final countText = find.byKey(const Key('home-selection-count'));
      if (countText.evaluate().isNotEmpty) {
        final text = (c.tester.widget(countText.first) is Text)
            ? (c.tester.widget<Text>(countText.first).data ?? '')
            : '';
        final n = RegExp(r'\d+').firstMatch(text)?.group(0);
        if (n != null &&
            int.parse(n) != w.selectedIds.intersection(visible).length) {
          c.problem(
            '$when: the bar says "$text" for '
            '${w.selectedIds.intersection(visible).length} selected and shown',
          );
        }
      }
    } else if (w.selectedIds.isNotEmpty) {
      c.problem(
        '$when: not selecting, but ${w.selectedIds} are still selected',
      );
    }
    // No card of a project that is not shown.
    for (final p in [...c.service.projects, ...c.service.trash]) {
      if (visible.contains(p.id)) continue;
      if (visible.any(
        (id) => (c.project(id)?.name ?? c.folder(id)?.name) == p.name,
      )) {
        continue;
      }
      if (card(p.name).evaluate().isNotEmpty) {
        c.problem(
          '$when: the card "${p.name}" is shown, but it is not in this list',
        );
      }
    }
    // The search field shows what is searched for.
    final input = find.byKey(const Key('homeSearchInput'));
    if (input.evaluate().isNotEmpty) {
      final text = c.tester.widget<TextField>(input).controller?.text ?? '';
      if (text != w.searchQuery) {
        c.problem(
          '$when: the search field says "$text", the list searches "${w.searchQuery}"',
        );
      }
    } else if (w.searchQuery.isNotEmpty) {
      c.problem(
        '$when: no search field, but the list still searches "${w.searchQuery}"',
      );
    }
  }

  /// No project or folder vanished without being deleted on purpose.
  void expectNothingLost(_HCtx c, Map<String, String> start, String when) {
    final now = c.snap();
    for (final key in start.keys) {
      final id = key.substring(2);
      if (c.mayBeGone.contains(id)) continue;
      if (!now.containsKey(key)) {
        c.problem(
          '$when: ${start[key]} ($id) is gone from the work and the trash',
        );
      }
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  final ops = <_Op>[
    _Op('openDetail', (c) async {
      final id = c.ids['apple']!;
      final name = c.project(id)!.name;
      if (!cardShown(name) || selecting()) {
        c.log.add('openDetail: "$name" not shown or selecting');
        return;
      }
      await tapCard(c, name);
      if (find.byType(ProjectDetailScreen).evaluate().isEmpty) {
        c.problem('tapping "$name" did not open its detail');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
      if (!c.onHome || find.byType(ProjectDetailScreen).evaluate().isNotEmpty) {
        c.log.add(
          '(detail still there; dialogs '
          '${find.byType(Dialog).evaluate().length})',
        );
        c.problem('back from the detail did not return home');
      }
    }),
    _Op(
      'rename',
      (c) async {
        final id = c.ids['apple']!;
        if (!await openMenuOf(c, id)) return;
        await chooseMenuItem(c, c.l10n.commonRename);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the rename dialog did not open');
          return;
        }
        await c.tester.enterText(field.first, 'apricot');
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonChange),
              )
              .last,
        );
        await c.waitUntil(() => c.project(id)?.name == 'apricot');
        await settle(c, 2);
        c.notes['renamed'] = true;
      },
      check: (c, b, a) {
        if (c.notes['renamed'] == true &&
            c.project(c.ids['apple']!)?.name != 'apricot') {
          c.problem('renaming left "${c.project(c.ids['apple']!)?.name}"');
        }
      },
      lastingCheck: (c, b, a) {
        final p = c.project(c.ids['apple']!);
        if (c.notes['renamed'] == true && p != null && p.name != 'apricot') {
          c.problem('the renamed work is "${p.name}" again');
        }
      },
    ),
    _Op(
      'favorite',
      (c) async {
        // A skipped invocation must not inherit the previous toggle's
        // expected starting value.
        c.notes['fav.was'] = null;
        final id = c.ids['cherry']!;
        final star = find.byKey(ValueKey('collectionFavorite_$id'));
        if (star.hitTestable().evaluate().isEmpty) {
          c.log.add('favorite: no star for cherry here');
          return;
        }
        final was = c.project(id)!.isFavorite;
        c.notes['fav.was'] = was;
        await tapF(c, star.hitTestable());
        await c.waitUntil(() => c.project(id)!.isFavorite != was);
      },
      check: (c, b, a) {
        final was = c.notes['fav.was'] as bool?;
        if (was != null && c.project(c.ids['cherry']!)!.isFavorite == was) {
          c.problem('the star did not change cherry\'s favourite');
        }
      },
    ),
    _Op(
      'duplicate',
      (c) async {
        // A random chain may invoke duplicate more than once. Clear the
        // previous invocation's result before a later no-op (for example,
        // when the target card is filtered out) can leave it stale.
        c.notes['dup.done'] = false;
        final id = c.ids['apple']!;
        c.notes['dup.count'] = c.service.projects.length;
        if (!await openMenuOf(c, id)) return;
        await chooseMenuItem(c, c.l10n.themeDuplicateAction);
        final n = c.notes['dup.count']! as int;
        await c.waitUntil(() => c.service.projects.length == n + 1);
        await settle(c, 2);
        c.notes['dup.done'] = true;
      },
      check: (c, b, a) {
        if (c.notes['dup.done'] != true) return;
        if (c.service.projects.length != (c.notes['dup.count']! as int) + 1) {
          c.problem(
            '複製 made ${c.service.projects.length - (c.notes['dup.count']! as int)} works',
          );
        }
      },
    ),
    _Op(
      'moveToFolder',
      (c) async {
        final id = c.ids['cherry']!;
        if (!await openMenuOf(c, id)) return;
        await chooseMenuItem(c, c.l10n.folderMoveToTitle);
        final target = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(c.folder(c.ids['箱']!)?.name ?? '箱'),
        );
        if (target.evaluate().isEmpty) {
          c.log.add('moveToFolder: no 箱 in the sheet (in it already?)');
          await c.tester.tapAt(const Offset(10, 10));
          await settle(c, 3);
          return;
        }
        await tapF(c, target.last, rounds: 5);
        await c.waitUntil(() => c.project(id)?.folderId == c.ids['箱']);
        c.notes['moved'] = true;
      },
      check: (c, b, a) {
        if (c.notes['moved'] == true &&
            c.project(c.ids['cherry']!)?.folderId != c.ids['箱']) {
          c.problem('cherry did not move into 箱');
        }
      },
    ),
    _Op(
      'createFolder',
      (c) async {
        // A repeated operation in a random chain must not reuse the previous
        // invocation's success marker if this invocation cannot open the form.
        c.notes['newFolder'] = false;
        c.notes['newFolder.attempted'] = false;
        final add = find.byTooltip(c.l10n.commonAdd);
        if (add.hitTestable().evaluate().isEmpty) {
          c.log.add('createFolder: no ＋ here');
          return;
        }
        c.notes['newFolder.attempted'] = true;
        final folderRun = (c.notes['newFolder.run'] as int? ?? 0) + 1;
        c.notes['newFolder.run'] = folderRun;
        final folderName = 'NEW_$folderRun';
        c.notes['newFolder.name'] = folderName;
        c.notes['newFolder.in'] = c.list?.currentFolderId;
        c.notes['newFolder.beforeIds'] = c.service.folders
            .map((f) => f.id)
            .toSet();
        await tapF(c, add.hitTestable());
        await c.tester.tap(find.text(c.l10n.homeAddSheetNewFolder).last);
        await settle(c, 3);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await c.tester.enterText(field.first, folderName);
        await c.tester.pump();
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        final beforeIds = c.notes['newFolder.beforeIds'] as Set<String>;
        final created = await c.waitUntil(
          () => c.service.folders.any(
            (f) => f.name == folderName && !beforeIds.contains(f.id),
          ),
        );
        await settle(c, 2);
        c.notes['newFolder'] = created;
      },
      check: (c, b, a) {
        if (c.notes['newFolder.attempted'] == true &&
            c.notes['newFolder'] != true) {
          c.problem('submitting a new folder did not create it');
          return;
        }
        if (c.notes['newFolder'] != true) return;
        final beforeIds = c.notes['newFolder.beforeIds'] as Set<String>;
        final folderName = c.notes['newFolder.name'] as String;
        final created = c.service.folders
            .where((f) => f.name == folderName && !beforeIds.contains(f.id))
            .toList();
        if (created.length != 1) {
          c.problem(
            '新規フォルダ made ${created.length} folders "$folderName" in this operation',
          );
        } else if (created.single.parentFolderId != c.notes['newFolder.in']) {
          c.problem(
            'the new folder is in ${created.single.parentFolderId}, the list showed '
            '${c.notes['newFolder.in']}',
          );
        }
      },
    ),
    _Op('openFolder', (c) async {
      final f = c.folder(c.ids['箱']!);
      if (f == null || !cardShown(f.name) || selecting()) {
        c.log.add('openFolder: 箱 not shown');
        return;
      }
      await tapCard(c, f.name);
      c.notes['opened'] = c.list?.currentFolderId == f.id;
      if (c.list?.currentFolderId != f.id) {
        c.problem('tapping 箱 did not open it');
      }
    }),
    _Op('leaveFolder', (c) async {
      if (c.list?.currentFolderId == null) {
        c.log.add('leaveFolder: not in a folder');
        return;
      }
      await tapF(c, find.byTooltip(c.l10n.projectListFolderRootOption));
      if (c.list?.currentFolderId != null) {
        c.problem('the root of the breadcrumb did not leave the folder');
      }
    }),
    _Op(
      'renameFolder',
      (c) async {
        final id = c.ids['箱']!;
        if (!await openMenuOf(c, id, folder: true)) return;
        await chooseMenuItem(c, c.l10n.projectListEditFolderAction);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the folder edit dialog did not open');
          return;
        }
        await c.tester.enterText(field.first, '箱2');
        await c.tester.pump();
        final save = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(FilledButton),
        );
        await c.tester.tap(save.last);
        await c.waitUntil(() => c.folder(id)?.name == '箱2');
        await settle(c, 2);
        c.notes['folderRenamed'] = true;
      },
      check: (c, b, a) {
        if (c.notes['folderRenamed'] == true &&
            c.folder(c.ids['箱']!)?.name != '箱2') {
          c.problem('the folder is named "${c.folder(c.ids['箱']!)?.name}"');
        }
      },
    ),
    _Op('selectTwo', (c) async {
      final a = c.project(c.ids['apple']!)!.name;
      final b = c.project(c.ids['cherry']!)!.name;
      if (!cardShown(a) || !cardShown(b)) {
        c.log.add('selectTwo: apple/cherry not both shown');
        if (cardShown(a)) await longPressCard(c, a);
        return;
      }
      if (!selecting()) {
        await longPressCard(c, a);
      } else {
        await tapCard(c, a);
      }
      await tapCard(c, b);
    }),
    _Op('selectAll', (c) async {
      await sendKey(c, LogicalKeyboardKey.keyA, ctrl: true);
    }),
    _Op('copy', (c) async {
      final name = c.project(c.ids['cherry']!)!.name;
      if (selecting()) await sendKey(c, LogicalKeyboardKey.escape);
      if (!cardShown(name)) {
        c.log.add('copy: cherry not shown');
        return;
      }
      if (await copyOne(c, name)) {
        c.notes['clip'] = (cut: false, ids: [c.ids['cherry']!]);
      }
    }),
    _Op('cut', (c) async {
      final name = c.project(c.ids['cherry']!)!.name;
      if (selecting()) await sendKey(c, LogicalKeyboardKey.escape);
      if (!cardShown(name)) {
        c.log.add('cut: cherry not shown');
        return;
      }
      if (await copyOne(c, name, cut: true)) {
        c.notes['clip'] = (cut: true, ids: [c.ids['cherry']!]);
      }
    }),
    _Op('paste', (c) async {
      if (c.home.pasteButton.evaluate().isEmpty) {
        final name = c.project(c.ids['apple']!)!.name;
        if (selecting()) await sendKey(c, LogicalKeyboardKey.escape);
        if (!cardShown(name) || !await copyOne(c, name)) {
          c.log.add('paste: nothing to paste and apple not shown');
          return;
        }
        c.notes['clip'] = (cut: false, ids: [c.ids['apple']!]);
      }
      c.notes['paste.before'] = c.snap();
      c.notes['paste.in'] = c.list?.currentFolderId;
      await c.home.paste();
      c.notes['pasted'] = true;
    }),
    _Op(
      'trash',
      (c) async {
        final id = c.ids['cherry']!;
        if (c.project(id)?.isFavorite ?? false) {
          c.log.add('trash: cherry is a favourite');
        }
        if (!await openMenuOf(c, id)) return;
        await chooseMenuItem(c, c.l10n.projectDetailTrashMenuItem);
        await c.waitUntil(() => c.inTrash(id));
        if (!c.inTrash(id)) {
          c.log.add(
            '(after trash: menu items '
            '${find.byType(PopupMenuItem<String>).evaluate().length}, snack '
            '${c.home.snackText()}, dialogs ${find.byType(Dialog).evaluate().length}, '
            'trash ${c.service.trash.map((p) => p.name).toList()})',
          );
        }
        await settle(c, 2);
        c.notes['trashed'] = id;
      },
      check: (c, b, a) {
        final id = c.notes['trashed'] as String?;
        if (id != null &&
            !(c.project(id)?.isFavorite ?? true) &&
            !c.inTrash(id)) {
          c.problem('ゴミ箱へ移動 left cherry out of the trash');
        }
      },
      lastingCheck: (c, b, a) {
        final id = c.notes['trashed'] as String?;
        if (id != null &&
            !(c.project(id)?.isFavorite ?? true) &&
            !c.inTrash(id)) {
          c.problem('cherry came back from the trash');
        }
      },
      lostBy: {..._undoers, 'restore'},
    ),
    _Op('undoToast', (c) async {
      final undo = find.widgetWithText(SnackBarAction, c.l10n.homeUndoAction);
      if (undo.evaluate().isEmpty) {
        c.log.add('undoToast: no 元に戻す shown');
        return;
      }
      await waitHittable(c, undo);
      final before = c.snap();
      c.notes['undoToast.before'] = before;
      await c.tester.tap(undo.first);
      await c.waitUntil(() => !_mapEq(c.snap(), before));
      await settle(c, 2);
      c.notes['undoToast.done'] = true;
    }),
    _Op('ctrlZ', (c) async {
      final before = c.snap();
      c.notes['ctrlZ.before'] = before;
      await sendKey(c, LogicalKeyboardKey.keyZ, ctrl: true);
      await c.waitUntil(() => !_mapEq(c.snap(), before), rounds: 15);
      await settle(c, 2);
    }),
    _Op(
      'restore',
      (c) async {
        await showTab(c, 3);
        final id = c.ids['old']!;
        final button = find.byKey(ValueKey('trash-restore-$id'));
        if (button.evaluate().isEmpty) {
          c.log.add('restore: old is not in the trash tab');
        } else {
          await c.tester.ensureVisible(button);
          await c.tester.pump();

          await tapF(c, button, rounds: 6);
          await c.waitUntil(() => !c.inTrash(id));
          c.notes['restored'] = id;
        }
        await showTab(c, 0);
      },
      check: (c, b, a) {
        final id = c.notes['restored'] as String?;
        if (id != null && c.inTrash(id)) c.problem('復元 left old in the trash');
      },
    ),
    _Op('permanentDelete', (c) async {
      await showTab(c, 3);
      final id = c.ids['old']!;
      final button = find.byKey(ValueKey('trash-delete-$id'));
      if (button.evaluate().isEmpty) {
        c.log.add('permanentDelete: old is not in the trash tab');
      } else {
        await tapF(c, button);
        final confirm = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(FilledButton),
        );
        if (confirm.evaluate().isNotEmpty) {
          await c.tester.tap(confirm.last);
          await c.waitUntil(() => c.project(id) == null);
          await settle(c, 2);
        }
        c.mayBeGone.add(id);
        if (c.project(id) != null) c.problem('完全削除 left old');
      }
      await showTab(c, 0);
    }),
    _Op('search', (c) async {
      if (find.byKey(const Key('homeSearchInput')).evaluate().isEmpty) {
        await tapF(c, find.byKey(const Key('homeSearchButton')));
      }
      await c.tester.enterText(find.byKey(const Key('homeSearchInput')), 'an');
      await settle(c, 3);
    }),
    _Op('closeSearch', (c) async {
      // PCの検索欄は常設で、閉じるボタンはクエリがある間だけ出る。
      // 「入力欄がある＝検索中」ではないので、閉じるボタンの有無で見る。
      final close = find.byKey(const Key('homeSearchCloseButton'));
      if (close.evaluate().isEmpty) {
        final input = find.byKey(const Key('homeSearchInput'));
        if (input.evaluate().isEmpty) {
          await tapF(c, find.byKey(const Key('homeSearchButton')));
        }
        await c.tester.enterText(input, 'e');
        await settle(c, 2);
      }
      await tapF(c, close);
    }),
    _Op('favFilter', (c) async {
      final chip = find.widgetWithText(FilterChip, c.l10n.homeFavoritesOnly);
      if (chip.evaluate().isEmpty) {
        c.log.add('favFilter: no chip');
        return;
      }
      await tapF(c, chip);
    }),
    _Op('sort', (c) async {
      final header = find.byKey(const Key('homeCollectionSortHeader'));
      final buttons = find.descendant(
        of: header,
        matching: find.byType(IconButton),
      );
      if (buttons.evaluate().isEmpty) {
        c.log.add('sort: no direction button');
        return;
      }
      await tapF(c, buttons.last);
    }),
    _Op('viewMode', (c) async {
      await tapF(c, find.byKey(const Key('homeCollectionViewModeMenu')));
      final items = find.byType(PopupMenuItem<ProjectViewMode>);
      if (items.evaluate().isEmpty) {
        c.log.add('viewMode: no menu');
        return;
      }
      await c.tester.tap(items.at(items.evaluate().length ~/ 2 + 1));
      await settle(c, 4);
    }),
    _Op('tabs', (c) async {
      await showTab(c, 1);
      await showTab(c, 0);
    }),
    _Op('drawer', (c) async {
      await tapF(c, find.byKey(const Key('homeMenuButton')));
      await sendKey(c, LogicalKeyboardKey.escape);
      await settle(c, 4);
    }),
    _Op('esc', (c) async {
      await sendKey(c, LogicalKeyboardKey.escape);
    }),
    _Op('back', (c) async {
      final w = c.list;
      final open =
          selecting() ||
          // PCの検索欄は常設なので、入力欄の有無では検索中か分からない。
          // 閉じるボタンはスマホでは検索中、PCではクエリがある間だけ出る。
          find
              .byKey(const Key('homeSearchCloseButton'))
              .evaluate()
              .isNotEmpty ||
          (w?.currentFolderId != null);
      if (!open) {
        c.log.add('back: nothing to close (it would leave home)');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 4);
    }),
    _Op(
      'createProject',
      (c) async {
        // Do not let a prior successful invocation satisfy this invocation's
        // postcondition when the add control is unavailable in the current UI.
        c.notes['create.count'] = null;
        c.notes['create.in'] = null;
        final add = find.byTooltip(c.l10n.commonAdd);
        if (add.hitTestable().evaluate().isEmpty) {
          c.log.add('createProject: no ＋ here');
          return;
        }
        c.notes['create.in'] = c.list?.currentFolderId;
        c.notes['create.count'] = c.service.projects.length;
        await tapF(c, add.hitTestable());
        await c.tester.tap(find.text(c.l10n.homeAddSheetNewProject).last);
        await settle(c, 4);
        if (find.byType(NewProjectScreen).evaluate().isEmpty) {
          c.problem('新規プロジェクト did not open');
          return;
        }
        final create = find.descendant(
          of: find.byType(NewProjectScreen),
          matching: find.byType(FilledButton),
        );
        await tapF(c, create.last, rounds: 10);
        if (find.byType(CanvasScreen).evaluate().isEmpty) {
          c.problem('作成 did not open the canvas');
          return;
        }
        await c.tester.tap(
          find.byTooltip(c.l10n.timelineBackToProjectListTooltip).first,
        );
        await settle(c, 8);
        // No save confirmation: the canvas goes straight back home.
        if (find.byType(AlertDialog).evaluate().isNotEmpty) {
          c.problem('the canvas asked for a save confirmation');
        }
        if (!c.onHome) c.problem('the canvas did not go back home');
      },
      check: (c, b, a) {
        final n = c.notes['create.count'] as int?;
        if (n == null) return;
        if (c.service.projects.length != n + 1) {
          c.problem('作成 made ${c.service.projects.length - n} works');
          return;
        }
        final made = c.service.projects.where(
          (p) => !b.containsKey('p:${p.id}'),
        );
        if (made.length == 1 && made.single.folderId != c.notes['create.in']) {
          c.problem(
            'the new work is in ${made.single.folderId}, the list '
            'showed ${c.notes['create.in']}',
          );
        }
      },
    ),
  ];

  /// Runs [op]; an operation that cannot be driven in the state the one
  /// before left (its button is not there) is logged, not a problem.
  Future<void> drive(_HCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e) {
      if (e is! StateError && e is! FlutterError) rethrow;
      c.log.add('(could not drive ${op.name} here: ${'$e'.split('\n').first})');
      for (var i = 0; i < 3; i++) {
        if (find.byType(Dialog).evaluate().isEmpty &&
            find.byType(BottomSheet).evaluate().isEmpty &&
            find.byType(PopupMenuItem<String>).evaluate().isEmpty) {
          break;
        }
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 3);
      }
    }
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(_HCtx c, String when) async {
    if (!c.onHome) return;
    // Paste what is left on the clipboard, then take it back with Ctrl+Z.
    if (c.home.pasteButton.evaluate().isNotEmpty && !selecting()) {
      final clip = c.notes['clip'] as ({bool cut, List<String> ids})?;
      final before = c.snap();
      final where = c.list?.currentFolderId;
      await c.home.paste();
      expectShownAsData(c, '$when, after pasting what was left');
      final after = c.snap();
      if (clip != null && c.onHome) {
        for (final id in clip.ids) {
          final p = c.project(id);
          if (p == null) continue;
          if (clip.cut) {
            if (c.inTrash(id)) {
              c.log.add('(the cut work is in the trash: the paste may refuse)');
            } else if (p.folderId != where &&
                find.byType(Dialog).evaluate().isEmpty) {
              c.problem(
                '$when: pasting the cut "${p.name}" left it in ${p.folderId}, '
                'the list shows $where',
              );
            }
          } else {
            final copies = after.keys
                .where((k) => !before.containsKey(k))
                .toList();
            if (copies.isEmpty &&
                !c.inTrash(id) &&
                find.byType(Dialog).evaluate().isEmpty) {
              c.problem('$when: pasting the copied "${p.name}" made no copy');
            }
          }
        }
      }
      // Close a refusal, if any.
      if (find.byType(Dialog).evaluate().isNotEmpty) {
        c.log.add('(the paste was refused with a dialog)');
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(TextButton),
              )
              .last,
        );
        await settle(c, 3);
      } else if (!_mapEq(before, after)) {
        // Ctrl+Z takes back exactly that paste. While the search field has
        // the focus, Ctrl+Z is the field's own undo (by design): finish the
        // typing first (Enter gives the focus back to the list).
        // hasAnyClients asserts on the real engine: the integration
        // binding does not register the stub keyboard (real IME), so ask
        // the search field's own focus node instead. receiveAction itself
        // is usable unregistered.
        final searchInput = find.byKey(const Key('homeSearchInput'));
        if (searchInput.evaluate().isNotEmpty &&
            (c.tester.widget<TextField>(searchInput).focusNode?.hasFocus ??
                false)) {
          c.log.add('(the search field had the focus: Enter first)');
          await c.tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(c, 2);
        }
        await sendKey(c, LogicalKeyboardKey.keyZ, ctrl: true);
        await settle(c, 6);
        final undone = c.snap();
        for (final k in before.keys) {
          if (undone[k] != before[k]) {
            final copy = !before.containsKey(k);
            if (!copy) {
              c.problem(
                '$when: Ctrl+Z after the paste left ${before[k]} → ${undone[k]}',
              );
            }
          }
        }
        for (final k in undone.keys) {
          if (!before.containsKey(k) && !undone[k]!.endsWith('|TRASH')) {
            c.problem(
              '$when: Ctrl+Z after the paste left the copy ${undone[k]} out of the trash',
            );
          }
        }
      }
      expectShownAsData(c, '$when, after the paste and Ctrl+Z');
    }
    // Ctrl+A selects what is shown; Esc ends it.
    final w = c.list;
    final searching = find
        .byKey(const Key('homeSearchInput'))
        .evaluate()
        .isNotEmpty;
    if (w != null && !searching && find.byType(Dialog).evaluate().isEmpty) {
      final visible = c.visibleIds();
      await sendKey(c, LogicalKeyboardKey.keyA, ctrl: true);
      final after = c.list;
      if (after != null && visible.isNotEmpty) {
        if (!after.isSelectionMode) {
          c.problem('$when: Ctrl+A did not start selecting()');
        } else if (!_setEq(after.selectedIds, visible)) {
          c.problem(
            '$when: Ctrl+A selected ${after.selectedIds.length}, '
            '${visible.length} are shown',
          );
        }
      }
      expectShownAsData(c, '$when, after Ctrl+A');
      await sendKey(c, LogicalKeyboardKey.escape);
      if (c.list?.isSelectionMode ?? false) {
        c.problem('$when: Esc did not end selecting()');
      }
    }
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

  Future<_HCtx> open(WidgetTester tester) async {
    appRouter.go('/home');
    final width = double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '');
    final home = await HomeClipboardHarness.open(
      tester,
      language: Platform.environment['PAIRS_LANG'] ?? 'ja',
      size: Size(
        width ?? 800,
        double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 900,
      ),
      textScale:
          double.tryParse(Platform.environment['PAIRS_SCALE'] ?? '') ?? 1,
    );
    final c = _HCtx(home);
    // The fixture in one go (real file work), as addWork/addFolder do.
    final made = <String, String>{};
    await tester.runAsync(() async {
      final ps = home.projects;
      Future<String> work(String name, {String? folderId}) async {
        final p = await ps.createProject(
          name: name,
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        );
        await ps.saveProject(p.id);
        if (folderId != null) await ps.moveToFolder(p.id, folderId);
        await Future<void>.delayed(const Duration(milliseconds: 3));
        return p.id;
      }

      made['apple'] = await work('apple');
      made['banana'] = await work('banana');
      made['cherry'] = await work('cherry');
      made['箱'] = (await ps.createFolder('箱')).id;
      made['grape'] = await work('grape', folderId: made['箱']);
      made['old'] = await work('old');
      await ps.setFavorite(made['banana']!, true);
      await ps.deleteProject(made['old']!);
    });
    await home.settleIo(4);
    c.ids.addAll(made);
    // Let the notices of the fixture go.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await home.settle();
    expect(card('apple'), findsWidgets);
    return c;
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
        if (!c.onHome) fail('${c.log.join('\n')}\n(not home after A)');
        final afterA = c.snap();
        a.check?.call(c, start, afterA);
        expectShownAsData(c, 'after ${a.name}');
        expectNothingLost(c, start, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        await settle(c, 2);
        if (!c.onHome) fail('${c.log.join('\n')}\n(not home after B)');
        final afterB = c.snap();
        b.check?.call(c, afterA, afterB);
        if (!a.lostBy.contains(b.name)) a.lastingCheck?.call(c, start, afterB);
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
        Map<String, String>? beforePrevious;
        for (final op in chain) {
          c.log.add('step: ${op.name}');
          await drive(c, op);
          await settle(c, 2);
          if (!c.onHome) fail('${c.log.join('\n')}\n(not home after $name)');
          final after = c.snap();
          op.check?.call(c, before, after);
          if (previous != null && !previous.lostBy.contains(op.name)) {
            previous.lastingCheck?.call(c, beforePrevious!, after);
          }
          expectShownAsData(c, 'after ${op.name}');
          expectNothingLost(c, start, 'after ${op.name}');
          previous = op;
          beforePrevious = before;
          before = after;
        }
        c.log.add('probe');
        await probe(c, 'after $name');
        expectNothingLost(c, start, 'after the probe');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await c.home.close();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        if (c.problems.isNotEmpty) {
          fail('chain $name:\n${c.log.join('\n')}');
        }
      });
    }
  }

  // ─── Follow-ups (by default and PAIRS_EXTRA=1) ────────────────────────
  if (guard || extraOnly) {
    /// The names of the cards from the top left, as shown.
    List<String> cardOrder(_HCtx c) {
      final names = [
        for (final id in c.ids.values)
          if (c.project(id) != null && !c.inTrash(id)) c.project(id)!.name,
      ];
      final shown =
          [
            for (final n in names)
              if (card(n).evaluate().isNotEmpty)
                (n, c.tester.getTopLeft(card(n).first)),
          ]..sort((a, b) {
            final dy = a.$2.dy.compareTo(b.$2.dy);
            return dy != 0 ? dy : a.$2.dx.compareTo(b.$2.dx);
          });
      return [for (final e in shown) e.$1];
    }

    for (final wait in [false, true]) {
      for (final first in ['rename', 'duplicate']) {
        testWidgets('extra: $first apple, ${wait ? 'wait 5 s, ' : ''}then '
            'trash cherry from its menu', (tester) async {
          final c = await open(tester);
          c.log.add('order at start ${cardOrder(c)}');
          await drive(c, ops.firstWhere((o) => o.name == first));
          if (wait) {
            await settle(c, 30);
            await tester.pump(const Duration(seconds: 5));
            await settle(c, 4);
          }
          c.log.add('order after $first ${cardOrder(c)}');
          final id = c.ids['cherry']!;
          await openMenuOf(c, id);
          c.log.add('order with the menu open ${cardOrder(c)}');
          await chooseMenuItem(c, c.l10n.projectDetailTrashMenuItem);
          await c.waitUntil(() => c.inTrash(id));
          c.log.add('order after choosing ${cardOrder(c)}');
          if (!c.inTrash(id)) {
            c.problem(
              'choosing ゴミ箱へ移動 in cherry\'s menu after $first '
              'did nothing',
            );
          }
          await c.home.close();
          debugPrint('NOTES extra $first wait=$wait: ${c.log.join(' | ')}');
          if (c.problems.isNotEmpty) fail(c.log.join('\n'));
        });
      }
    }
  }
}

bool _setEq(Set<Object?> a, Set<Object?> b) =>
    a.length == b.length && a.containsAll(b);

bool _mapEq(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    if (b[e.key] != e.value) return false;
  }
  return true;
}
