// ホームの作品一覧・共有・ゴミ箱のタブで、操作を2つ続けたときにだけ出る
// 不具合を探す（プロジェクトのタブはhome_operation_pairs_test）。
//
// 本物のアプリ（起動処理とNiarimApp）でホームを開き、利用者と同じように
// カード・メニュー・選択の帯・検索・タブ・キーを押して、操作A→操作B→
// 確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない
//   - 開いているタブの一覧が、データ（書き出したファイル・作品一覧の
//     フォルダ・受け取った作品・ゴミ箱）と今の絞り込み（お気に入りだけ・
//     検索・ゴミ箱の種類）どおり。少し待っても合わなければ不具合
//   - どの書き出したファイルも、一番上か今あるフォルダの中にある（無い
//     フォルダを指して、どこにも出ないファイルが無い）
//   - 選んでいるものは今のタブに出ているものだけ。選んだ数の表示がその数
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）。ファイル・作品・フォルダが黙って無くならない（ファイルは
//     中身の印で追うので、名前を変えても・ゴミ箱へ移しても同じ物と分かる）
//   - 確かめ：クリップボードに残ったものを今のタブへ貼り付け（断りのダイ
//     アログは閉じる）、4つのタブを順に開いて、どのタブも一覧がデータどおり
//
// 何も指定しないと、見張りの組（[_guardPairs]）と、もう少し長い操作の並び
// （chains：ゴミ箱・クリップボード・お気に入りをタブの間で受け渡す）を流す
// （数分。並びだけはPAIRS_CHAIN=1（Linux統合テストではPAIRS_HOME_TABS_CHAIN=1））。全部の組はPAIRS_ALL=1（PAIRS_A・PAIRS_B・
// PAIRS_ONLY＝a>b,…で絞れる。全部はPAIRS_AでAを6つずつに分け、1つずつ順に
// 流す。1束216組で約30分、-j 1）。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/screens/home/widgets/home_selection_toolbar.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/home/widgets/shared_direction_switch.dart';
import 'package:niarim/services/local_file_trash_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:niarim/utils/name_collation.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:niarim/widgets/home_collection_selection_scope.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_share_channel.dart';
import 'helpers/home_clipboard_harness.dart';

/// The pairs run when nothing is chosen: those that found a bug (fixed on
/// 2026-12-02; they failed before) and a few that show the ordinary flow
/// still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // A cut pasted on its own tab made a copy and kept the original (a folder
  // was copied with its files, then removed, which put the files at the top
  // twice).
  'works.cut>paste',
  'works.cutFolder>paste',
  'recv.cut>paste',
  // Copied, then renamed: the paste said the source was gone (a file), or
  // named the copy after the old name (a folder).
  'works.copy>works.rename',
  'works.copyFolder>works.renameFolder',
  // The ordinary flow.
  'works.copy>paste',
  'works.trash>undoToast',
  'works.rename>works.fav',
  'works.fav>works.rename',
  'trash.restoreFile>works.fav',
  'trash.copy>paste',
  'recv.copy>paste',
  'recv.trash>undoToast',
  'works.move>works.openFolder',
  'search>selectAll',
  'favFilter>works.fav',
};

/// The first bytes of every fixture file: the file is followed by what it
/// holds, so a rename or a move to the trash is still the same file.
const _marker = 'NIARIM-PAIR:';

const _favoritePathsKey = 'home.works.favoritePaths.v1';

class _TCtx {
  _TCtx(this.home, this.works);

  final HomeClipboardHarness home;
  final WorkFolderService works;
  WidgetTester get tester => home.tester;
  ProjectService get service => home.projects;
  Directory get dir => home.dir;
  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(HomeScreen)))!;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  /// Fixture ids by their first name.
  final Map<String, String> ids = {};

  /// Markers allowed to be gone for good (deleted on purpose).
  final Set<String> mayBeGone = {};

  int shareCalls = 0;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  bool get onHome {
    final home = find.byType(HomeScreen);
    if (home.evaluate().isEmpty) return false;
    return ModalRoute.of(tester.element(home))?.isCurrent ?? false;
  }

  Future<bool> waitUntil(bool Function() done, {int rounds = 40}) async {
    for (var i = 0; i < rounds && !done(); i++) {
      await home.settleIo(1);
    }
    return done();
  }

  // ─── Files ──────────────────────────────────────────────────────────────

  List<Directory> get exportDirs => [
    Directory('${dir.path}/exports'),
    Directory('${dir.path}/niarim/exports'),
  ];

  bool inExports(String path) =>
      exportDirs.any((d) => File(path).parent.path == d.path);

  /// Marker → the paths of the files holding it (anywhere in the documents).
  Map<String, List<String>> markers() {
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        final result = <String, List<String>>{};
        for (final e in dir.listSync(recursive: true, followLinks: false)) {
          if (e is! File) continue;
          final int length;
          try {
            length = e.lengthSync();
          } on FileSystemException {
            continue;
          }
          if (length > 200) continue;
          final String text;
          try {
            text = e.readAsStringSync();
          } on FileSystemException {
            continue;
          } on FormatException {
            continue;
          }
          if (!text.startsWith(_marker)) continue;
          result
              .putIfAbsent(text.substring(_marker.length).trim(), () => [])
              .add(e.path);
        }
        return result;
      } on FileSystemException {
        sleep(const Duration(milliseconds: 20));
      }
    }
    return const {};
  }

  /// The exported files now (name → path), as the Works tab lists them.
  Map<String, String> exportFiles() {
    const extensions = ['.mp4', '.webm', '.avi', '.gif', '.png', '.jpg'];
    final result = <String, String>{};
    for (final d in exportDirs) {
      if (!d.existsSync()) continue;
      for (final e in d.listSync(followLinks: false)) {
        if (e is! File) continue;
        if (!extensions.any(e.path.toLowerCase().endsWith)) continue;
        result[e.uri.pathSegments.last] = e.path;
      }
    }
    return result;
  }

  /// The path of the exported file holding [marker], if one is listed.
  String? exportPathOf(String marker) =>
      markers()[marker]?.where(inExports).firstOrNull;

  String? exportNameOf(String marker) =>
      exportPathOf(marker)?.split(Platform.pathSeparator).last;

  Future<Set<String>> favoritePaths() async {
    final list = await tester.runAsync(
      () async =>
          (await SharedPreferences.getInstance()).getStringList(
            _favoritePathsKey,
          ) ??
          const <String>[],
    );
    return {...?list};
  }

  Future<List<LocalTrashedFile>> trashedFiles() async =>
      (await tester.runAsync(LocalFileTrashService.list)) ?? const [];

  ProjectFolder? workFolder(String id) =>
      works.folders.where((f) => f.id == id).firstOrNull;

  Project? project(String id) => [
    ...service.projects,
    ...service.trash,
  ].where((p) => p.id == id).firstOrNull;

  bool inTrash(String id) => service.trash.any((p) => p.id == id);

  /// The work: one line per thing that must not vanish.
  Map<String, String> snap() {
    final m = markers();
    return {
      for (final e in m.entries)
        'm:${e.key}': [
          for (final p in e.value)
            inExports(p)
                ? 'exports/${p.split(Platform.pathSeparator).last}'
                : 'trash',
        ].join(','),
      for (final p in service.projects)
        'p:${p.id}':
            '${p.name}|shared=${p.isSharedImport}|fav=${p.isFavorite}|in=${p.folderId}${p.sharedFolderId}',
      for (final p in service.trash) 'p:${p.id}': '${p.name}|TRASH',
      for (final f in service.sharedFolders) 'sf:${f.id}': f.name,
      for (final t in service.trashedFolders)
        (t.isShared ? 'sf:' : 'f:') + t.folder.id: '${t.folder.name}|TRASH',
      for (final f in service.folders) 'f:${f.id}': f.name,
    };
  }

  /// [snap] with the works folders: what a paste and its Ctrl+Z may change.
  Map<String, String> undoState() => {
    ...snap(),
    for (final f in works.folders) 'wf:${f.id}': f.name,
  };
}

/// The keys whose values differ between [a] and [b] (added and removed too).
Set<String> _changedKeys(Map<String, String> a, Map<String, String> b) => {
  for (final k in {...a.keys, ...b.keys})
    if (a[k] != b[k]) k,
};

typedef _Check =
    void Function(
      _TCtx c,
      Map<String, String> before,
      Map<String, String> after,
    );
typedef _AsyncCheck = Future<void> Function(_TCtx c);

class _Op {
  const _Op(
    this.name,
    this.run, {
    this.check,
    this.lastingCheck,
    this.lostBy = const {},
  });
  final String name;
  final Future<void> Function(_TCtx c) run;
  final _Check? check;
  final _AsyncCheck? lastingCheck;
  final Set<String> lostBy;
}

const _undoers = {'undoToast', 'ctrlZ'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(_TCtx c, [int rounds = 4]) => c.home.settleIo(rounds);

  Future<void> tapF(_TCtx c, Finder f, {int rounds = 4}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Future<void> sendKey(
    _TCtx c,
    LogicalKeyboardKey key, {
    bool ctrl = false,
  }) async {
    if (ctrl) await c.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await c.tester.sendKeyEvent(key);
    if (ctrl) await c.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(c, 4);
  }

  Future<void> waitHittable(_TCtx c, Finder f) async {
    for (var i = 0; i < 20; i++) {
      if (f.hitTestable().evaluate().isNotEmpty) return;
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  HomeCollectionSelectionScope? scope(_TCtx c) {
    final f = find.byType(HomeCollectionSelectionScope);
    if (f.evaluate().isEmpty) return null;
    return c.tester.widget<HomeCollectionSelectionScope>(f.first);
  }

  bool selecting(_TCtx c) => scope(c)?.active ?? false;

  /// The selected home tab (0 projects, 1 works, 2 shared, 3 trash).
  /// TabBarView may keep neighbouring pages alive in the element tree, so
  /// detecting a tab by the presence of its screen widget can report an
  /// off-screen page. Read the actual controller index instead.
  int? currentTab(_TCtx c) {
    final home = find.byType(HomeScreen);
    if (home.evaluate().isEmpty) return null;
    final tabs = find.descendant(of: home, matching: find.byType(TabBarView));
    if (tabs.evaluate().isEmpty) return null;
    return c.tester.widget<TabBarView>(tabs.first).controller?.index;
  }

  /// Waits (real file work) while a list of the home still reads its files.
  Future<void> waitLoaded(_TCtx c) async {
    bool loading() =>
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty ||
        find.byKey(const Key('trashFilesLoading')).evaluate().isNotEmpty;
    await c.waitUntil(() => !loading(), rounds: 60);
  }

  Future<void> showTab(_TCtx c, int i) async {
    if (currentTab(c) != i) {
      await c.tester.tap(find.byKey(ValueKey('home_tab_$i')));
      await settle(c, 4);
      await c.tester.pump(const Duration(milliseconds: 500));
      await settle(c, 2);
    }
    await waitLoaded(c);
  }

  String searchText() {
    final input = find.byKey(const Key('homeSearchInput'));
    if (input.evaluate().isEmpty) return '';
    return (input.evaluate().first.widget as TextField).controller?.text ?? '';
  }

  bool chipSelected(Key key) {
    final f = find.byKey(key);
    if (f.evaluate().isEmpty) return false;
    return (f.evaluate().first.widget as FilterChip).selected;
  }

  // ─── Finding things on the tabs ─────────────────────────────────────────

  Finder workCard(String name) => find.byWidgetPredicate(
    (w) => w is ExportedWorkCard && w.name == name,
    description: 'the card of $name',
  );

  Finder workMenu(String name) => find.descendant(
    of: workCard(name),
    matching: find.byKey(const Key('exportedWorkMoreMenu')),
  );

  Finder folderTile(String id) => find.byKey(ValueKey('collectionFolder_$id'));

  Finder receivedMenu(String id) =>
      find.byKey(ValueKey('receivedShareMenu_$id'));

  Finder receivedCard(String id) =>
      find.ancestor(of: receivedMenu(id), matching: find.byType(Card));

  Future<void> chooseMenuItem(_TCtx c, String label) async {
    final item = find.text(label).last;
    await c.tester.ensureVisible(item);
    await c.tester.pump();
    await c.tester.tap(item);
    await settle(c, 4);
  }

  Future<void> openPopup(_TCtx c, Finder menu) async {
    await c.tester.ensureVisible(menu.first);
    await c.tester.pump();
    await c.tester.tap(menu.first);
    await settle(c, 3);
    await c.tester.pump(const Duration(milliseconds: 400));
  }

  /// Confirms the trash question (ProjectTrashDialog) and waits for it to go.
  Future<bool> confirmTrashDialog(_TCtx c) async {
    final confirm = find.byKey(const Key('trash-dialog-confirm'));
    if (!await c.waitUntil(() => confirm.evaluate().isNotEmpty, rounds: 10)) {
      return false;
    }
    await c.tester.tap(confirm);
    await c.waitUntil(
      () => find.byKey(const Key('trash-dialog-confirm')).evaluate().isEmpty,
    );
    await settle(c, 2);
    return true;
  }

  Future<void> ensureReceived(_TCtx c) async {
    final f = find.byType(SharedDirectionSwitch);
    if (f.evaluate().isEmpty) return;
    if (!c.tester.widget<SharedDirectionSwitch>(f.first).outgoing) return;
    await tapF(c, find.byIcon(SharedDirectionSwitch.receivedIcon).first);
  }

  Future<String?> trashEntryId(_TCtx c, String fileName) async {
    final list = await c.trashedFiles();
    return list
        .where((e) => !e.isFolder && e.fileName == fileName)
        .firstOrNull
        ?.id;
  }

  // ─── What each tab must show ────────────────────────────────────────────

  /// The ids (selection-id form) the current tab shows now.
  Set<String> shownIds(_TCtx c, int tab) {
    final ids = <String>{};
    switch (tab) {
      case 1:
        for (final e in find.byType(ExportedWorkCard).evaluate()) {
          final card = e.widget as ExportedWorkCard;
          ids.add(card.selectionId ?? card.name);
        }
        for (final e
            in find
                .byWidgetPredicate(
                  (w) =>
                      w is Card &&
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'collectionFolder_',
                      ),
                )
                .evaluate()) {
          final key = (e.widget.key! as ValueKey<String>).value;
          ids.add('work_folder:${key.substring('collectionFolder_'.length)}');
        }
      case 2:
        for (final e
            in find
                .byWidgetPredicate(
                  (w) =>
                      w.key is ValueKey<String> &&
                      ((w.key! as ValueKey<String>).value.startsWith(
                            'receivedShareMenu_',
                          ) ||
                          (w.key! as ValueKey<String>).value.startsWith(
                            'homeSelectedMarker_shared_file:',
                          )),
                )
                .evaluate()) {
          final key = (e.widget.key! as ValueKey<String>).value;
          ids.add(
            key.startsWith('receivedShareMenu_')
                ? 'shared_file:${key.substring('receivedShareMenu_'.length)}'
                : key.substring('homeSelectedMarker_'.length),
          );
        }
        for (final e
            in find
                .byWidgetPredicate(
                  (w) =>
                      w is Card &&
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'collectionFolder_',
                      ),
                )
                .evaluate()) {
          final key = (e.widget.key! as ValueKey<String>).value;
          ids.add('shared_folder:${key.substring('collectionFolder_'.length)}');
        }
      case 3:
        for (final e
            in find
                .byWidgetPredicate((w) => w.key is ValueKey<String>)
                .evaluate()) {
          final key = (e.widget.key! as ValueKey<String>).value;
          if (key.startsWith('trash-restore-local-')) {
            ids.add(
              'trash_local:${key.substring('trash-restore-local-'.length)}',
            );
          } else if (key.startsWith('trash-restore-')) {
            ids.add('trash_project:${key.substring('trash-restore-'.length)}');
          } else if (key.startsWith('trashedFolderRestore_')) {
            ids.add(
              'trash_folder:${key.substring('trashedFolderRestore_'.length)}',
            );
          } else if (key.startsWith('homeSelectedMarker_trash_')) {
            ids.add(key.substring('homeSelectedMarker_'.length));
          }
        }
    }
    return ids;
  }

  /// What the Works tab should show (selection-id form), from the files on
  /// disk, the folders and the filters on screen.
  Future<Set<String>> expectedWorks(_TCtx c) async {
    final favorites = await c.favoritePaths();
    final favOnly = chipSelected(const Key('worksFavoritesOnlyFilter'));
    final query = foldName(searchText()).trim();
    bool fileShown(String name, String path) =>
        (!favOnly || favorites.contains(path)) &&
        (query.isEmpty || nameMatches(name, query));
    final files = c.exportFiles();
    final result = <String>{};
    final byFolder = <String, bool>{};
    for (final MapEntry(key: name, value: path) in files.entries) {
      final folder = c.works.folderIdOf(name);
      if (folder == null) {
        if (fileShown(name, path)) result.add('work_file:$path');
      } else if (fileShown(name, path)) {
        byFolder[folder] = true;
      }
    }
    for (final f in c.works.folders) {
      if (byFolder.containsKey(f.id) ||
          ((!favOnly || f.isFavorite) &&
              (query.isEmpty || nameMatches(f.name, query)))) {
        result.add('work_folder:${f.id}');
      }
    }
    return result;
  }

  Set<String> expectedShared(_TCtx c) {
    final favOnly = chipSelected(const Key('sharedFavoritesOnlyFilter'));
    final query = foldName(searchText()).trim();
    var shared = c.service.shared;
    if (favOnly) shared = shared.where((p) => p.isFavorite).toList();
    if (query.isNotEmpty) {
      shared = shared.where((p) => nameMatches(p.name, query)).toList();
    }
    final folders = c.service.sharedFolders;
    final visibleFolders = folders
        .where(
          (f) =>
              (!favOnly ||
                  f.isFavorite ||
                  shared.any((p) => p.sharedFolderId == f.id)) &&
              (query.isEmpty ||
                  nameMatches(f.name, query) ||
                  shared.any((p) => p.sharedFolderId == f.id)),
        )
        .toList();
    return {
      for (final f in visibleFolders) 'shared_folder:${f.id}',
      for (final p in shared)
        if (!folders.any((f) => f.id == p.sharedFolderId))
          'shared_file:${p.id}',
    };
  }

  Future<Set<String>> expectedTrash(_TCtx c) async {
    final kinds = {
      for (final kind in TrashEntryKind.values)
        if (chipSelected(ValueKey('trashKind_${kind.name}'))) kind,
    };
    final query = foldName(searchText()).trim();
    final l10n = c.l10n;
    String label(TrashEntryKind kind) => switch (kind) {
      TrashEntryKind.createdProject => l10n.homeTrashKindCreatedProject,
      TrashEntryKind.receivedShare => l10n.homeTrashKindReceivedShare,
      TrashEntryKind.createdShare => l10n.homeTrashKindCreatedShare,
      TrashEntryKind.exportedWork => l10n.homeTrashKindExportedWork,
    };
    bool shown(String name, TrashEntryKind kind) =>
        kinds.contains(kind) &&
        (query.isEmpty ||
            nameMatches(name, query) ||
            nameMatches(label(kind), query));
    final result = <String>{};
    for (final p in c.service.trash) {
      if (c.service.trashedFolderOf(p.id) != null) continue;
      final kind = p.isSharedImport
          ? TrashEntryKind.receivedShare
          : TrashEntryKind.createdProject;
      if (shown(p.name, kind)) result.add('trash_project:${p.id}');
    }
    for (final t in c.service.trashedFolders) {
      final kind = t.isShared
          ? TrashEntryKind.receivedShare
          : TrashEntryKind.createdProject;
      if (shown(t.folder.name, kind)) result.add('trash_folder:${t.folder.id}');
    }
    for (final e in await c.trashedFiles()) {
      final kind = e.kind == LocalTrashKind.outgoingShare
          ? TrashEntryKind.createdShare
          : TrashEntryKind.exportedWork;
      if (shown(e.fileName, kind)) result.add('trash_local:${e.id}');
    }
    return result;
  }

  /// The tab's own vertical list (not the TabBarView, not a chip row).
  ScrollableState? tabList(_TCtx c) {
    ScrollableState? main;
    var best = -1.0;
    for (final e in find.byType(Scrollable).evaluate()) {
      if (e is! StatefulElement) continue;
      final state = e.state;
      if (state is! ScrollableState) continue;
      final position = state.position;
      if (position.axis != Axis.vertical || !position.hasContentDimensions) {
        continue;
      }
      if (position.viewportDimension > best) {
        best = position.viewportDimension;
        main = state;
      }
    }
    return main;
  }

  /// Every id the tab lists, gathered over the whole scroll extent. On a
  /// narrow screen (or a long language) the header alone can push the
  /// first rows below the fold and a lazy list builds only what is near
  /// the viewport, so reading the built rows once reads an empty or
  /// partial tab. The filter chips the expectation reads live in that
  /// header too, so the gathering starts (and ends) at the top.
  Future<Set<String>> collectShownIds(_TCtx c, int tab) async {
    final ids = <String>{};
    final list = tabList(c);
    if (list == null) return shownIds(c, tab);
    final position = list.position;
    position.jumpTo(0);
    await settle(c, 1);
    ids.addAll(shownIds(c, tab));
    for (var i = 0; i < 40; i++) {
      if (!position.hasContentDimensions ||
          position.pixels >= position.maxScrollExtent - 1) {
        break;
      }
      final next = position.pixels + position.viewportDimension * 0.75;
      position.jumpTo(
        next > position.maxScrollExtent ? position.maxScrollExtent : next,
      );
      await settle(c, 1);
      ids.addAll(shownIds(c, tab));
    }
    if (position.hasContentDimensions && position.pixels != 0) {
      position.jumpTo(0);
      await settle(c, 1);
    }
    return ids;
  }

  /// The tab [tab] shows what the data says (waiting a little for a list
  /// that reads the files again).
  Future<void> expectTabShown(_TCtx c, int tab, String when) async {
    Future<Set<String>?> expected() async => switch (tab) {
      1 => expectedWorks(c),
      2 =>
        find.byType(SharedDirectionSwitch).evaluate().isNotEmpty &&
                c.tester
                    .widget<SharedDirectionSwitch>(
                      find.byType(SharedDirectionSwitch).first,
                    )
                    .outgoing
            ? Future.value(null)
            : Future.value(expectedShared(c)),
      3 => expectedTrash(c),
      _ => Future.value(null),
    };
    await waitLoaded(c);
    var have = await collectShownIds(c, tab);
    var want = await expected();
    if (want == null) return;
    if (Platform.environment['PAIRS_DEBUG'] != null) {
      c.log.add(
        '(tab $tab: want ${want.map((id) => _describe(c, id)).toList()} have ${have.map((id) => _describe(c, id)).toList()})',
      );
    }
    for (var i = 0; i < 25 && !_setEq(want!, have); i++) {
      await settle(c, 1);
      have = await collectShownIds(c, tab);
      want = await expected();
      if (want == null) return;
    }
    if (want != null && !_setEq(want, have)) {
      String names(Iterable<String> ids) =>
          [for (final id in ids) _describe(c, id)].join(', ');
      c.problem(
        '$when: tab $tab shows [${names(have.difference(want))}] it should '
        'not, and misses [${names(want.difference(have))}]',
      );
    }
  }

  Future<void> expectSelection(_TCtx c, String when) async {
    final s = scope(c);
    if (s == null) return;
    if (!s.active) {
      if (s.selectedIds.isNotEmpty) {
        c.problem('$when: not selecting, but ${s.selectedIds} are selected');
      }
      return;
    }
    final tab = currentTab(c);
    if (tab != null && tab != 0) {
      final shown = await collectShownIds(c, tab);
      final hidden = s.selectedIds.difference(shown);
      if (hidden.isNotEmpty) {
        c.problem(
          '$when: selected but not shown on tab $tab: '
          '${[for (final id in hidden) _describe(c, id)]}',
        );
      }
    }
    final count = find.byKey(const Key('home-selection-count'));
    if (count.evaluate().isNotEmpty) {
      final text = c.tester.widget<Text>(count.first).data ?? '';
      final n = RegExp(r'\d+').firstMatch(text)?.group(0);
      if (n != null && int.parse(n) != s.selectedIds.length) {
        c.problem(
          '$when: the bar says "$text" for ${s.selectedIds.length} selected',
        );
      }
    }
  }

  /// Every exported file is at the top or in a folder that exists.
  void expectFilesReachable(_TCtx c, String when) {
    for (final name in c.exportFiles().keys) {
      final folder = c.works.folderIdOf(name);
      if (folder != null && c.workFolder(folder) == null) {
        c.problem(
          '$when: $name belongs to the folder $folder, which is gone '
          '(the file is shown nowhere)',
        );
      }
    }
  }

  Future<void> expectShownAsData(_TCtx c, String when) async {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    expectFilesReachable(c, when);
    if (!c.onHome) return;
    final tab = currentTab(c);
    if (tab != null) await expectTabShown(c, tab, when);
    await expectSelection(c, when);
  }

  void expectNothingLost(_TCtx c, Map<String, String> start, String when) {
    final now = c.snap();
    for (final key in start.keys) {
      if (key.startsWith('m:') && c.mayBeGone.contains(key.substring(2))) {
        continue;
      }
      if (!now.containsKey(key)) {
        c.problem('$when: ${start[key]} ($key) is gone');
      }
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  /// Selects [card] by a long press (it starts selecting).
  Future<bool> longPress(_TCtx c, Finder card) async {
    if (card.evaluate().isEmpty) return false;
    await c.tester.ensureVisible(card.first);
    await c.tester.pump();
    await c.tester.longPress(card.first);
    await settle(c, 3);
    return true;
  }

  Future<void> copyWork(_TCtx c, {required bool cut}) async {
    await showTab(c, 1);
    if (selecting(c)) await sendKey(c, LogicalKeyboardKey.escape);
    final name = c.exportNameOf('alpha');
    if (name == null || workCard(name).evaluate().isEmpty) {
      c.log.add('copy: alpha is not shown');
      return;
    }
    await longPress(c, workCard(name));
    final button = find.byTooltip(cut ? c.l10n.commonCut : c.l10n.commonCopy);
    if (button.evaluate().isEmpty) {
      c.log.add('copy: no button');
      return;
    }
    await tapF(c, button);
    c.notes['clip'] = cut ? null : 'workFile';
  }

  /// The work file op on [marker]'s card: opens its ︙ menu and picks [label].
  Future<String?> workMenuItem(_TCtx c, String marker, String label) async {
    await showTab(c, 1);
    final name = c.exportNameOf(marker);
    if (name == null) {
      c.log.add('$marker is not in the works');
      return null;
    }
    final menu = workMenu(name);
    if (menu.evaluate().isEmpty) {
      c.log.add('no menu for $name here');
      return null;
    }
    await openPopup(c, menu);
    await chooseMenuItem(c, label);
    return name;
  }

  final ops = <_Op>[
    // ── Works tab ──
    _Op(
      'works.fav',
      (c) async {
        await showTab(c, 1);
        final path = c.exportPathOf('alpha');
        if (path == null) {
          c.log.add('works.fav: alpha not in the works');
          return;
        }
        final name = path.split(Platform.pathSeparator).last;
        final star = find.descendant(
          of: workCard(name),
          matching: find.byType(CollectionFavoriteButton),
        );
        if (star.hitTestable().evaluate().isEmpty) {
          c.log.add('works.fav: no star for $name here');
          return;
        }
        final was = (await c.favoritePaths()).contains(path);
        await tapF(c, star.hitTestable());
        for (var i = 0; i < 10; i++) {
          if ((await c.favoritePaths()).contains(path) != was) break;
          await settle(c, 1);
        }
        c.notes['wfav.want'] = !was;
      },
      check: (c, b, a) {},
      lastingCheck: (c) async {
        final want = c.notes['wfav.want'] as bool?;
        final path = c.exportPathOf('alpha');
        if (want == null || path == null) return;
        if ((await c.favoritePaths()).contains(path) != want) {
          c.problem(
            'alpha (${path.split(Platform.pathSeparator).last}) is '
            '${want ? 'no longer' : 'again'} a favourite',
          );
        }
      },
      lostBy: {'works.fav'},
    ),
    _Op(
      'works.rename',
      (c) async {
        final now = c.exportNameOf('alpha');
        final want = now == 'alpha2.gif' ? 'alpha3' : 'alpha2';
        if (await workMenuItem(c, 'alpha', c.l10n.commonRename) == null) return;
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the rename dialog did not open');
          return;
        }
        await c.tester.enterText(field.first, want);
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonChange),
              )
              .last,
        );
        await c.waitUntil(() => c.exportNameOf('alpha') == '$want.gif');
        await settle(c, 2);
        c.notes['wrename'] = '$want.gif';
        if (c.exportNameOf('alpha') != '$want.gif') {
          c.problem('renaming alpha left "${c.exportNameOf('alpha')}"');
        }
      },
      lastingCheck: (c) async {
        final want = c.notes['wrename'] as String?;
        final now = c.exportNameOf('alpha');
        if (want != null && now != null && now == 'alpha.gif') {
          c.problem('the renamed alpha is "alpha.gif" again');
        }
      },
    ),
    _Op(
      'works.move',
      (c) async {
        c.notes['wmoved'] = null;
        final folder = c.workFolder(c.ids['Clips']!);
        if (folder == null) {
          c.log.add('works.move: Clips is gone');
          return;
        }
        if (await workMenuItem(c, 'beta', c.l10n.folderMoveToTitle) == null) {
          return;
        }
        final target = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(folder.name),
        );
        if (target.evaluate().isEmpty) {
          c.problem('the move sheet does not list ${folder.name}');
          await sendKey(c, LogicalKeyboardKey.escape);
          return;
        }
        await tapF(c, target.last, rounds: 5);
        final name = c.exportNameOf('beta');
        await c.waitUntil(() => c.works.folderIdOf(name ?? '') == folder.id);
        c.notes['wmoved'] = true;
        if (c.works.folderIdOf(name ?? '') != folder.id) {
          c.problem('beta did not move into ${folder.name}');
        }
      },
      lastingCheck: (c) async {
        final name = c.exportNameOf('beta');
        final folder = c.ids['Clips']!;
        if (c.notes['wmoved'] != true || name == null) return;
        if (c.workFolder(folder) == null) return;
        if (c.works.folderIdOf(name) != folder) {
          c.problem('beta is out of Clips again');
        }
      },
    ),
    _Op(
      'works.trash',
      (c) async {
        c.notes['wtrashed'] = null;
        if (await workMenuItem(c, 'alpha', c.l10n.homeMoveToTrash) == null) {
          return;
        }
        if (!await confirmTrashDialog(c)) {
          c.problem('the trash question for alpha did not open');
          return;
        }
        await c.waitUntil(() => c.exportPathOf('alpha') == null);
        c.notes['wtrashed'] = true;
        if (c.exportPathOf('alpha') != null) {
          c.problem('ゴミ箱へ移動 left alpha in the works');
        }
      },
      lastingCheck: (c) async {
        if (c.notes['wtrashed'] == true && c.exportPathOf('alpha') != null) {
          c.problem('alpha came back from the trash');
        }
      },
      lostBy: _undoers,
    ),
    _Op('works.preview', (c) async {
      await showTab(c, 1);
      final name = c.exportNameOf('alpha');
      if (name == null || selecting(c)) {
        c.log.add('works.preview: alpha not shown or selecting');
        return;
      }
      final card = workCard(name);
      if (card.evaluate().isEmpty) {
        c.log.add('works.preview: no card');
        return;
      }
      final thumb = find.descendant(
        of: card,
        matching: find.byKey(const Key('exportedWorkThumbnailArea')),
      );
      await tapF(c, thumb.evaluate().isEmpty ? card : thumb);
      if (find.byType(Dialog).evaluate().isEmpty) {
        c.problem('tapping $name did not open its preview');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 4);
      if (find.byType(Dialog).evaluate().isNotEmpty) {
        c.problem('the preview of $name did not close with Back');
      }
    }),
    _Op('works.share', (c) async {
      final before = c.shareCalls;
      if (await workMenuItem(c, 'alpha', c.l10n.homeShareOpenWith) == null) {
        return;
      }
      await c.waitUntil(() => c.shareCalls > before, rounds: 15);
      if (c.shareCalls != before + 1) {
        c.problem('共有 called the share sheet ${c.shareCalls - before} times');
      }
    }),
    _Op('works.openFolder', (c) async {
      await showTab(c, 1);
      final id = c.ids['Clips']!;
      final folder = c.workFolder(id);
      if (folder == null || folderTile(id).evaluate().isEmpty || selecting(c)) {
        c.log.add('works.openFolder: Clips not shown');
        return;
      }
      final favOnly = chipSelected(const Key('worksFavoritesOnlyFilter'));
      final query = foldName(searchText()).trim();
      await tapF(c, folderTile(id), rounds: 6);
      if (c.onHome) {
        c.problem('tapping Clips did not open it');
        return;
      }
      // Inside: the files of the folder, with the tab's filters (not the
      // search when the folder's own name matched it).
      final favorites = await c.favoritePaths();
      final keepsFav = favOnly && !folder.isFavorite;
      final keepsQuery = query.isNotEmpty && !nameMatches(folder.name, query);
      Set<String> want() => {
        for (final MapEntry(key: name, value: path) in c.exportFiles().entries)
          if (c.works.folderIdOf(name) == id &&
              (!keepsFav || favorites.contains(path)) &&
              (!keepsQuery || nameMatches(name, query)))
            name,
      };
      Set<String> have() => {
        for (final e in find.byType(ExportedWorkCard).evaluate())
          (e.widget as ExportedWorkCard).name,
      };
      await c.waitUntil(() => _setEq(want(), have()), rounds: 20);
      if (!_setEq(want(), have())) {
        c.problem('inside Clips: shows ${have()}, the folder holds ${want()}');
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
      if (!c.onHome) c.problem('Back from Clips did not return home');
    }),
    _Op(
      'works.newFolder',
      (c) async {
        await showTab(c, 1);
        final add = find.byTooltip(c.l10n.homeAddSheetNewFolder);
        if (add.hitTestable().evaluate().isEmpty) {
          c.log.add('works.newFolder: no button here');
          return;
        }
        final before = c.works.folders.length;
        await tapF(c, add.hitTestable());
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('新規フォルダ did not open its dialog');
          return;
        }
        await c.tester.enterText(field.first, 'NewF');
        await c.tester.pump();
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        await c.waitUntil(() => c.works.folders.length == before + 1);
        await settle(c, 2);
        if (c.works.folders.length != before + 1) {
          c.problem('新規フォルダ made ${c.works.folders.length - before} folders');
        }
        c.notes['wnew'] = c.works.folders
            .where((f) => f.name.startsWith('NewF'))
            .map((f) => f.id)
            .toSet();
      },
      lastingCheck: (c) async {
        final made = c.notes['wnew'] as Set<String>?;
        if (made == null) return;
        for (final id in made) {
          if (c.workFolder(id) == null &&
              !(await c.trashedFiles()).any((e) => e.isFolder)) {
            c.problem('the new works folder $id is gone');
          }
        }
      },
    ),
    _Op(
      'works.renameFolder',
      (c) async {
        await showTab(c, 1);
        final id = c.ids['Clips']!;
        final folder = c.workFolder(id);
        final menu = find.byKey(ValueKey('collectionFolderMenu_$id'));
        if (folder == null || menu.evaluate().isEmpty) {
          c.log.add('works.renameFolder: no menu for Clips here');
          return;
        }
        final want = folder.name == 'Clips2' ? 'Clips3' : 'Clips2';
        await tapF(c, menu);
        await c.tester.pump(const Duration(milliseconds: 300));
        await chooseMenuItem(c, c.l10n.commonRename);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the folder rename dialog did not open');
          return;
        }
        await c.tester.enterText(field.first, want);
        await c.tester.pump();
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        await c.waitUntil(() => c.workFolder(id)?.name == want);
        await settle(c, 2);
        if (c.workFolder(id)?.name != want) {
          c.problem('the works folder is "${c.workFolder(id)?.name}"');
        }
        c.notes['wfrename'] = want;
      },
      lastingCheck: (c) async {
        final want = c.notes['wfrename'] as String?;
        final folder = c.workFolder(c.ids['Clips']!);
        if (want != null && folder != null && folder.name == 'Clips') {
          c.problem('the renamed works folder is "Clips" again');
        }
      },
    ),
    _Op(
      'works.trashFolder',
      (c) async {
        c.notes['wftrashed'] = null;
        await showTab(c, 1);
        final id = c.ids['Clips']!;
        final menu = find.byKey(ValueKey('collectionFolderMenu_$id'));
        if (c.workFolder(id) == null || menu.evaluate().isEmpty) {
          c.log.add('works.trashFolder: no menu for Clips here');
          return;
        }
        await tapF(c, menu);
        await c.tester.pump(const Duration(milliseconds: 300));
        await chooseMenuItem(c, c.l10n.homeMoveToTrash);
        if (!await confirmTrashDialog(c)) {
          c.problem('the trash question for Clips did not open');
          return;
        }
        await c.waitUntil(
          () => c.workFolder(id) == null && c.exportPathOf('gamma') == null,
        );
        c.notes['wftrashed'] = true;
        if (c.workFolder(id) != null || c.exportPathOf('gamma') != null) {
          c.problem('ゴミ箱へ移動 left Clips or gamma in the works');
        }
      },
      lastingCheck: (c) async {
        if (c.notes['wftrashed'] == true &&
            (c.workFolder(c.ids['Clips']!) != null ||
                c.exportPathOf('gamma') != null)) {
          c.problem('Clips or gamma came back from the trash');
        }
      },
      lostBy: {..._undoers, 'trash.restoreWorkFolder'},
    ),
    _Op('works.copy', (c) => copyWork(c, cut: false)),
    _Op('works.cut', (c) => copyWork(c, cut: true)),
    _Op('works.cutFolder', (c) async {
      await showTab(c, 1);
      if (selecting(c)) await sendKey(c, LogicalKeyboardKey.escape);
      final id = c.ids['Clips']!;
      if (folderTile(id).evaluate().isEmpty) {
        c.log.add('works.cutFolder: Clips is not shown');
        return;
      }
      await longPress(c, folderTile(id));
      final button = find.byTooltip(c.l10n.commonCut);
      if (button.evaluate().isEmpty) {
        c.log.add('works.cutFolder: no button');
        return;
      }
      await tapF(c, button);
      c.notes['clip'] = null;
    }),
    _Op('works.copyFolder', (c) async {
      await showTab(c, 1);
      if (selecting(c)) await sendKey(c, LogicalKeyboardKey.escape);
      final id = c.ids['Clips']!;
      if (folderTile(id).evaluate().isEmpty) {
        c.log.add('works.copyFolder: Clips is not shown');
        return;
      }
      await longPress(c, folderTile(id));
      final button = find.byTooltip(c.l10n.commonCopy);
      if (button.evaluate().isEmpty) {
        c.log.add('works.copyFolder: no button');
        return;
      }
      await tapF(c, button);
      c.notes['clip'] = 'workFolder';
    }),
    // ── Shared tab (received) ──
    _Op(
      'recv.fav',
      (c) async {
        await showTab(c, 2);
        await ensureReceived(c);
        final id = c.ids['recvA']!;
        final star = find.byKey(ValueKey('collectionFavorite_$id'));
        if (star.hitTestable().evaluate().isEmpty) {
          c.log.add('recv.fav: no star for recvA here');
          return;
        }
        final was = c.project(id)!.isFavorite;
        await tapF(c, star.hitTestable());
        await c.waitUntil(() => c.project(id)!.isFavorite != was);
        c.notes['rfav.want'] = !was;
        if (c.project(id)!.isFavorite == was) {
          c.problem('the star did not change recvA');
        }
      },
      lastingCheck: (c) async {
        final want = c.notes['rfav.want'] as bool?;
        final p = c.project(c.ids['recvA']!);
        if (want != null && p != null && p.isFavorite != want) {
          c.problem('recvA\'s favourite changed back');
        }
      },
      lostBy: {'recv.fav'},
    ),
    _Op(
      'recv.rename',
      (c) async {
        await showTab(c, 2);
        await ensureReceived(c);
        final id = c.ids['recvA']!;
        if (receivedMenu(id).evaluate().isEmpty) {
          c.log.add('recv.rename: no menu for recvA');
          return;
        }
        final want = c.project(id)!.name == 'recvZ' ? 'recvY' : 'recvZ';
        await openPopup(c, receivedMenu(id));
        await chooseMenuItem(c, c.l10n.commonRename);
        final field = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        if (field.evaluate().isEmpty) {
          c.problem('the rename dialog of recvA did not open');
          return;
        }
        await c.tester.enterText(field.first, want);
        await c.tester.pump();
        await c.tester.tap(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.text(c.l10n.commonChange),
              )
              .last,
        );
        await c.waitUntil(() => c.project(id)?.name == want);
        await settle(c, 2);
        c.notes['rrename'] = want;
        if (c.project(id)?.name != want) {
          c.problem('renaming recvA left "${c.project(id)?.name}"');
        }
      },
      lastingCheck: (c) async {
        final p = c.project(c.ids['recvA']!);
        if (c.notes['rrename'] != null && p != null && p.name == 'recvA') {
          c.problem('recvA has its old name again');
        }
      },
    ),
    _Op('recv.duplicate', (c) async {
      await showTab(c, 2);
      await ensureReceived(c);
      final id = c.ids['recvA']!;
      if (receivedMenu(id).evaluate().isEmpty) {
        c.log.add('recv.duplicate: no menu for recvA');
        return;
      }
      final before = c.service.shared.length;
      await openPopup(c, receivedMenu(id));
      await chooseMenuItem(c, c.l10n.themeDuplicateAction);
      await c.waitUntil(() => c.service.shared.length == before + 1);
      await settle(c, 2);
      if (c.service.shared.length != before + 1) {
        c.problem('複製 made ${c.service.shared.length - before} received works');
      }
    }),
    _Op(
      'recv.trash',
      (c) async {
        c.notes['rtrashed'] = null;
        await showTab(c, 2);
        await ensureReceived(c);
        final id = c.ids['recvA']!;
        if (receivedMenu(id).evaluate().isEmpty) {
          c.log.add('recv.trash: no menu for recvA');
          return;
        }
        final favorite = c.project(id)!.isFavorite;
        await openPopup(c, receivedMenu(id));
        await chooseMenuItem(c, c.l10n.projectDetailTrashMenuItem);
        if (favorite) {
          c.log.add('recv.trash: recvA is a favourite (refused)');
          return;
        }
        if (!await confirmTrashDialog(c)) {
          c.problem('the trash question for recvA did not open');
          return;
        }
        await c.waitUntil(() => c.inTrash(id));
        c.notes['rtrashed'] = true;
        if (!c.inTrash(id)) c.problem('ゴミ箱へ移動 left recvA out of the trash');
      },
      lastingCheck: (c) async {
        if (c.notes['rtrashed'] == true && !c.inTrash(c.ids['recvA']!)) {
          c.problem('recvA came back from the trash');
        }
      },
      lostBy: _undoers,
    ),
    _Op('recv.openFolder', (c) async {
      await showTab(c, 2);
      await ensureReceived(c);
      final id = c.ids['SBox']!;
      if (folderTile(id).evaluate().isEmpty || selecting(c)) {
        c.log.add('recv.openFolder: SBox not shown');
        return;
      }
      await tapF(c, folderTile(id), rounds: 6);
      if (c.onHome) {
        c.problem('tapping SBox did not open it');
        return;
      }
      final inside = c.service.shared
          .where((p) => p.sharedFolderId == id)
          .map((p) => p.id)
          .toSet();
      final shown = {
        for (final e
            in find
                .byWidgetPredicate(
                  (w) =>
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'receivedShareMenu_',
                      ),
                )
                .evaluate())
          (e.widget.key! as ValueKey<String>).value.substring(
            'receivedShareMenu_'.length,
          ),
      };
      if (!shown.every(inside.contains)) {
        c.problem('inside SBox: shows $shown, the folder holds $inside');
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
      if (!c.onHome) c.problem('Back from SBox did not return home');
    }),
    _Op('recv.copy', (c) async {
      await showTab(c, 2);
      await ensureReceived(c);
      if (selecting(c)) await sendKey(c, LogicalKeyboardKey.escape);
      final id = c.ids['recvB']!;
      if (receivedMenu(id).evaluate().isEmpty) {
        c.log.add('recv.copy: recvB is not shown');
        return;
      }
      await longPress(c, receivedCard(id));
      final button = find.byTooltip(c.l10n.commonCopy);
      if (button.evaluate().isEmpty) {
        c.log.add('recv.copy: no button');
        return;
      }
      await tapF(c, button);
      c.notes['clip'] = 'recv';
    }),
    _Op('recv.cut', (c) async {
      await showTab(c, 2);
      await ensureReceived(c);
      if (selecting(c)) await sendKey(c, LogicalKeyboardKey.escape);
      final id = c.ids['recvB']!;
      if (receivedMenu(id).evaluate().isEmpty) {
        c.log.add('recv.cut: recvB is not shown');
        return;
      }
      await longPress(c, receivedCard(id));
      final button = find.byTooltip(c.l10n.commonCut);
      if (button.evaluate().isEmpty) {
        c.log.add('recv.cut: no button');
        return;
      }
      await tapF(c, button);
      c.notes['clip'] = null;
    }),
    // ── Trash tab ──
    _Op(
      'trash.restoreProject',
      (c) async {
        c.notes['trestored'] = null;
        await showTab(c, 3);
        final id = c.ids['old']!;
        final button = find.byKey(ValueKey('trash-restore-$id'));
        if (button.evaluate().isEmpty) {
          c.log.add('trash.restoreProject: old is not shown');
          return;
        }
        await tapF(c, button, rounds: 6);
        await c.waitUntil(() => !c.inTrash(id));
        c.notes['trestored'] = true;
        if (c.inTrash(id)) c.problem('復元 left old in the trash');
      },
      lastingCheck: (c) async {
        if (c.notes['trestored'] == true && c.inTrash(c.ids['old']!)) {
          c.problem('old went back into the trash');
        }
      },
      lostBy: _undoers,
    ),
    _Op(
      'trash.restoreFile',
      (c) async {
        c.notes['tfrestored'] = null;
        await showTab(c, 3);
        final id = await trashEntryId(c, 'delta.gif');
        final button = find.byKey(ValueKey('trash-restore-local-$id'));
        if (id == null || button.evaluate().isEmpty) {
          c.log.add('trash.restoreFile: delta is not shown');
          return;
        }
        await tapF(c, button, rounds: 6);
        await c.waitUntil(() => c.exportPathOf('delta') != null);
        c.notes['tfrestored'] = true;
        if (c.exportPathOf('delta') == null) {
          c.problem('復元 left delta out of the works');
        }
      },
      lastingCheck: (c) async {
        if (c.notes['tfrestored'] == true && c.exportPathOf('delta') == null) {
          c.problem('delta went back into the trash');
        }
      },
      lostBy: _undoers,
    ),
    _Op('trash.deleteFile', (c) async {
      await showTab(c, 3);
      final id = await trashEntryId(c, 'delta.gif');
      final button = find.byKey(ValueKey('trash-delete-local-$id'));
      if (id == null || button.evaluate().isEmpty) {
        c.log.add('trash.deleteFile: delta is not shown');
        return;
      }
      await tapF(c, button);
      if (!await confirmTrashDialog(c)) {
        c.problem('the delete question for delta did not open');
        return;
      }
      c.mayBeGone.add('delta');
      await c.waitUntil(() => !c.markers().containsKey('delta'));
      if (c.markers().containsKey('delta')) c.problem('完全削除 left delta');
    }),
    _Op('trash.copy', (c) async {
      await showTab(c, 3);
      final id = await trashEntryId(c, 'delta.gif');
      final button = find.byKey(ValueKey('trashCopyLocal_$id'));
      if (id == null || button.evaluate().isEmpty) {
        c.log.add('trash.copy: delta is not shown');
        return;
      }
      await tapF(c, button);
      c.notes['clip'] = 'trashFile';
    }),
    _Op('trash.kinds', (c) async {
      await showTab(c, 3);
      final chip = find.byKey(
        ValueKey('trashKind_${TrashEntryKind.exportedWork.name}'),
      );
      if (chip.evaluate().isEmpty) {
        c.log.add('trash.kinds: no chip');
        return;
      }
      await tapF(c, chip);
    }),
    // ── Any tab ──
    _Op('undoToast', (c) async {
      final undo = find.widgetWithText(SnackBarAction, c.l10n.homeUndoAction);
      // A notice shown before it (copied…) goes first.
      for (var i = 0; i < 60 && undo.evaluate().isEmpty; i++) {
        if (find.byType(SnackBar).evaluate().isEmpty && i > 10) break;
        await c.tester.pump(const Duration(milliseconds: 100));
      }
      if (undo.evaluate().isEmpty) {
        c.log.add('undoToast: no 元に戻す shown');
        return;
      }
      await waitHittable(c, undo);
      final before = c.snap();
      await c.tester.tap(undo.first);
      await c.waitUntil(() => !_mapEq(c.snap(), before));
      await settle(c, 2);
    }),
    _Op('ctrlZ', (c) async {
      // Right after a paste that changed something, Ctrl+Z undoes that
      // paste (the owner, 2026-12-02: 「貼り付けもコントロールゼットで戻せる
      // ように」): it changes something, and only what the paste changed.
      // Pastes on the Works, Shared and Trash tabs were not recorded, so
      // Ctrl+Z went past them and brought back what was moved to the trash
      // before (recv.trash > works.copy > paste > ctrlZ brought back recvA).
      final paste = c.notes['previous'] == 'paste'
          ? c.notes['paste'] as Set<String>?
          : null;
      final before = c.undoState();
      await sendKey(c, LogicalKeyboardKey.keyZ, ctrl: true);
      await c.waitUntil(() => !_mapEq(c.undoState(), before), rounds: 15);
      if (paste != null && paste.isNotEmpty) {
        // The undo is over when it says so (a file moved to the trash is
        // copied there before it leaves the works; a paste pressed before
        // the undo is over is ignored).
        final done = {
          for (var n = 1; n <= 5; n++) ...[
            c.l10n.homePasteUndoneToTrash(n),
            c.l10n.homePasteUndoneMovedBack(n),
          ],
        };
        await c.waitUntil(() => done.contains(c.home.snackText()), rounds: 30);
      }
      await settle(c, 2);
      final after = c.undoState();
      final changed = _changedKeys(before, after);
      c.log.add(
        '(Ctrl+Z changed: ${[for (final k in changed) '$k ${before[k]} → ${after[k]}']})',
      );
      if (paste != null && paste.isNotEmpty) {
        if (changed.isEmpty) {
          c.problem('Ctrl+Z right after the paste did not undo it');
        }
        final other = changed.difference(paste);
        if (other.isNotEmpty) {
          c.problem(
            'Ctrl+Z right after the paste changed what the paste did not: '
            '${[for (final k in other) '$k ${before[k]} → ${after[k]}']}',
          );
        }
      }
    }),
    _Op('search', (c) async {
      if (find.byKey(const Key('homeSearchInput')).evaluate().isEmpty) {
        await tapF(c, find.byKey(const Key('homeSearchButton')));
      }
      await c.tester.enterText(find.byKey(const Key('homeSearchInput')), 'a');
      await settle(c, 3);
    }),
    _Op('favFilter', (c) async {
      final chip = switch (currentTab(c)) {
        1 => find.byKey(const Key('worksFavoritesOnlyFilter')),
        2 => find.byKey(const Key('sharedFavoritesOnlyFilter')),
        0 => find.widgetWithText(FilterChip, c.l10n.homeFavoritesOnly),
        _ => null,
      };
      if (chip == null || chip.evaluate().isEmpty) {
        c.log.add('favFilter: no chip here');
        return;
      }
      await tapF(c, chip);
    }),
    _Op('sort', (c) async {
      final buttons = find.descendant(
        of: find.byKey(const Key('homeCollectionSortHeader')),
        matching: find.byType(IconButton),
      );
      if (buttons.evaluate().isEmpty) {
        c.log.add('sort: no direction button');
        return;
      }
      await tapF(c, buttons.last);
    }),
    _Op('viewMode', (c) async {
      final menu = find.byKey(const Key('homeCollectionViewModeMenu'));
      if (menu.evaluate().isEmpty) {
        c.log.add('viewMode: no menu here');
        return;
      }
      await tapF(c, menu);
      final items = find.byType(PopupMenuItem<ProjectViewMode>);
      if (items.evaluate().isEmpty) {
        c.log.add('viewMode: no menu');
        return;
      }
      await c.tester.tap(items.at(items.evaluate().length ~/ 2 + 1));
      await settle(c, 4);
    }),
    _Op('selectAll', (c) async {
      if (!selecting(c)) {
        final tab = currentTab(c);
        final Finder card = switch (tab) {
          1 => find.byType(ExportedWorkCard),
          2 => find.ancestor(
            of: find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'receivedShareMenu_',
                  ),
            ),
            matching: find.byType(Card),
          ),
          3 => find.descendant(
            of: find.byType(TrashScreen),
            matching: find.byType(ListTile),
          ),
          _ => find.descendant(
            of: find.byType(ProjectListWidget),
            matching: find.text('apple'),
          ),
        };
        if (!await longPress(c, card)) {
          c.log.add('selectAll: nothing to long-press on tab $tab');
          return;
        }
      }
      final all = find.byTooltip(c.l10n.homeSelectionAllSelect);
      if (all.evaluate().isEmpty) {
        c.log.add('selectAll: not selecting after the long press');
        return;
      }
      await tapF(c, all);
    }),
    _Op('esc', (c) async {
      await sendKey(c, LogicalKeyboardKey.escape);
    }),
    _Op('paste', (c) async {
      // What was copied in the trash is pasted where it came from.
      if (c.home.pasteButton.evaluate().isEmpty && currentTab(c) == 3) {
        await showTab(c, 1);
      }
      c.notes['paste'] = null;
      if (c.home.pasteButton.evaluate().isEmpty) {
        c.log.add('paste: nothing to paste');
        return;
      }
      final before = c.undoState();
      await _pasteHere(c);
      // What the paste changed (a Ctrl+Z right after it undoes only that).
      c.notes['paste'] = _changedKeys(before, c.undoState());
    }),
    _Op('back', (c) async {
      final open =
          selecting(c) ||
          find.byKey(const Key('homeSearchInput')).evaluate().isNotEmpty;
      if (!open) {
        c.log.add('back: nothing to close (it would leave home)');
        return;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 4);
    }),
  ];

  /// Runs [op]; an operation that cannot be driven in the state the one
  /// before left (its button is not there) is logged, not a problem.
  Future<void> drive(_TCtx c, _Op op) async {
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
    // Every operation ends on home with nothing open over it.
    for (var i = 0; i < 3 && !c.onHome; i++) {
      c.log.add('(${op.name} left something open: Back)');
      await c.tester.binding.handlePopRoute();
      await settle(c, 4);
    }
    c.notes['previous'] = op.name;
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(_TCtx c, String when, Map<String, String> start) async {
    if (!c.onHome) return;
    // Paste what is left on the clipboard here.
    final button = c.home.pasteButton;
    if (button.evaluate().isNotEmpty && !selecting(c)) {
      c.log.add('probe: paste on tab ${currentTab(c)}');
      await _pasteHere(c);
      await expectShownAsData(c, '$when, after pasting what was left');
      expectNothingLost(c, start, '$when, after pasting what was left');
    }
    // Every tab lists what the data says.
    final back = currentTab(c) ?? 1;
    for (final tab in [1, 2, 3, 0, back]) {
      await showTab(c, tab);
      await expectShownAsData(c, '$when, then on tab $tab');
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
  final guard =
      !runAll &&
      onlyA == null &&
      onlyB == null &&
      only == null &&
      Platform.environment['PAIRS_CHAIN'] == null &&
      Platform.environment['PAIRS_HOME_TABS_CHAIN'] == null;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  Future<_TCtx> open(WidgetTester tester) async {
    appRouter.go('/home');
    const files = ['alpha', 'beta', 'gamma', 'delta'];
    final home = await HomeClipboardHarness.open(
      tester,
      language: Platform.environment['PAIRS_LANG'] ?? 'ja',
      size: Size(
        double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 800,
        double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 900,
      ),
      textScale:
          double.tryParse(Platform.environment['PAIRS_SCALE'] ?? '') ?? 1,
      exports: [for (final f in files) '$f.gif'],
      beforeBoot: (documents) {
        for (final f in files) {
          File(
            '${documents.path}/exports/$f.gif',
          ).writeAsStringSync('$_marker$f');
        }
      },
    );
    final works = tester
        .element(find.byType(HomeScreen))
        .read<WorkFolderService>();
    final c = _TCtx(home, works);
    // The share sheet (counted, never shown).
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(share, (call) async {
      c.shareCalls++;
      return 'dev.fluttercommunity.plus/share/success';
    });
    installFakeSharePlatform((paths) async {
      c.shareCalls++;
      return 'dev.fluttercommunity.plus/share/success';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(share, null));
    final made = <String, String>{};
    await tester.runAsync(() async {
      final ps = home.projects;
      final clips = await works.createFolder('Clips');
      made['Clips'] = clips.id;
      await works.moveFileToFolder('gamma.gif', clips.id);
      final p = await ps.createProject(
        name: 'apple',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      );
      await ps.saveProject(p.id);
      made['apple'] = p.id;
      final old = await ps.createProject(
        name: 'old',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      );
      await ps.saveProject(old.id);
      await ps.deleteProject(old.id);
      made['old'] = old.id;
      final box = await ps.createSharedFolder('SBox');
      made['SBox'] = box.id;
      await LocalFileTrashService.move(
        File('${home.dir.path}/exports/delta.gif'),
        LocalTrashKind.exportedWork,
      );
    });
    made['recvA'] = (await home.addReceived('recvA')).id;
    made['recvB'] = (await home.addReceived('recvB')).id;
    made['recvC'] = (await home.addReceived(
      'recvC',
      sharedFolderId: made['SBox'],
    )).id;
    c.ids.addAll(made);
    // The Works tab reads the files when it is first shown: read them now
    // (as the start screen does), so it does not wait on a slow scan.
    await tester.runAsync(
      () => ExportEngine.listExportedFiles(forceRefresh: true),
    );
    await home.settleIo(4);
    // Let the notices of the fixture go.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await home.settle();
    return c;
  }

  // ─── Chains (by default and PAIRS_CHAIN=1 or PAIRS_HOME_TABS_CHAIN=1) ─────────────────────────────
  // A few longer runs of operations that pass a thing from one tab to
  // another and back (the trash, the clipboard, the favourite). The last
  // three found a bug (fixed on 2026-12-02): a works folder back from the
  // trash was a new folder (a new id: not a favourite, its cover gone, and a
  // copy of it on the clipboard no longer found it).
  final chainOps = <_Op>[
    _Op(
      'works.favFolder',
      (c) async {
        await showTab(c, 1);
        final id = c.ids['Clips']!;
        final star = find.byKey(ValueKey('collectionFavorite_$id'));
        if (c.workFolder(id) == null || star.hitTestable().evaluate().isEmpty) {
          c.log.add('works.favFolder: no star for Clips here');
          return;
        }
        final was = c.workFolder(id)!.isFavorite;
        await tapF(c, star.hitTestable());
        await c.waitUntil(() => c.workFolder(id)?.isFavorite != was);
        c.notes['wffav'] = !was;
      },
      lastingCheck: (c) async {
        final want = c.notes['wffav'] as bool?;
        // By its name: a folder back from the trash may have a new id.
        final folder =
            c.workFolder(c.ids['Clips']!) ??
            c.works.folders.where((f) => f.name == 'Clips').firstOrNull;
        if (want != null && folder != null && folder.isFavorite != want) {
          c.problem(
            'Clips is ${want ? 'no longer' : 'again'} a favourite '
            '(${folder.id == c.ids['Clips'] ? 'same' : 'new'} folder id)',
          );
        }
      },
    ),
    _Op('trash.restoreWorkFolder', (c) async {
      await showTab(c, 3);
      final entry = (await c.trashedFiles())
          .where((e) => e.isFolder)
          .firstOrNull;
      final button = find.byKey(ValueKey('trash-restore-local-${entry?.id}'));
      if (entry == null || button.evaluate().isEmpty) {
        c.log.add('trash.restoreWorkFolder: no works folder in the trash');
        return;
      }
      final inside = [...entry.fileNames];
      await tapF(c, button, rounds: 6);
      // The folder comes back first, then each file into it.
      await c.waitUntil(() {
        final folder = c.works.folders
            .where((f) => f.name == entry.fileName)
            .firstOrNull;
        return folder != null &&
            inside.every((name) => c.works.folderIdOf(name) == folder.id);
      }, rounds: 60);
      await settle(c, 2);
      final folder = c.works.folders
          .where((f) => f.name == entry.fileName)
          .firstOrNull;
      if (folder == null) {
        c.problem('復元 did not bring the folder ${entry.fileName} back');
        return;
      }
      for (final name in inside) {
        if (!c.exportFiles().containsKey(name) ||
            c.works.folderIdOf(name) != folder.id) {
          c.problem(
            'the restored folder ${folder.name} does not hold $name '
            '(in ${c.works.folderIdOf(name)})',
          );
        }
      }
    }),
  ];
  const chains = [
    ['works.copy', 'works.rename', 'works.trash', 'paste'],
    ['works.move', 'works.trashFolder', 'trash.restoreWorkFolder'],
    ['works.fav', 'works.rename', 'works.trash', 'undoToast'],
    ['works.cut', 'works.trash', 'undoToast', 'paste'],
    ['works.copyFolder', 'works.trashFolder', 'paste'],
    ['works.fav', 'search', 'works.trash', 'undoToast'],
    ['works.fav', 'favFilter', 'works.rename', 'works.fav'],
    ['recv.rename', 'recv.copy', 'recv.trash', 'undoToast', 'paste'],
    ['works.move', 'works.renameFolder', 'works.openFolder', 'works.copy'],
    // Ctrl+Z right after a paste on the Works, Shared or Trash tab undoes
    // that paste, not the older move to the trash (found on 2026-12-02: the
    // paste was not recorded, and Ctrl+Z brought back recvA).
    ['recv.trash', 'works.copy', 'paste', 'ctrlZ'],
    ['recv.trash', 'works.copyFolder', 'paste', 'ctrlZ'],
    ['works.trash', 'recv.copy', 'paste', 'ctrlZ'],
    ['recv.trash', 'trash.copy', 'paste', 'ctrlZ'],
    ['works.copyFolder', 'works.trashFolder', 'undoToast', 'paste'],
    ['works.favFolder', 'works.trashFolder', 'undoToast'],
    ['works.favFolder', 'works.trashFolder', 'trash.restoreWorkFolder'],
  ];
  final chainOnly =
      Platform.environment['PAIRS_CHAIN'] != null ||
      Platform.environment['PAIRS_HOME_TABS_CHAIN'] != null;
  if (guard || chainOnly) {
    final byName = {
      for (final op in [...ops, ...chainOps]) op.name: op,
    };
    for (final chain in chains) {
      testWidgets('chain: ${chain.join(' > ')}', (tester) async {
        final c = await open(tester);
        final start = c.snap();
        final done = <_Op>[];
        for (final name in chain) {
          final op = byName[name]!;
          c.log.add('step: $name');
          await drive(c, op);
          await settle(c, 2);
          for (final (i, earlier) in done.indexed) {
            final later = [...chain.skip(i + 1)];
            if (!later.any(earlier.lostBy.contains)) {
              await earlier.lastingCheck?.call(c);
            }
          }
          done.add(op);
          await expectShownAsData(c, 'after $name');
          expectNothingLost(c, start, 'after $name');
        }
        c.log.add('probe');
        await probe(c, 'after the chain', start);
        expectNothingLost(c, start, 'after the probe');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await c.home.close();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        debugPrint('NOTES chain ${chain.join(' > ')}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) fail(c.log.join('\n'));
      });
    }
  }
  if (chainOnly) return;

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        final start = c.snap();
        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        final afterA = c.snap();
        a.check?.call(c, start, afterA);
        await expectShownAsData(c, 'after ${a.name}');
        expectNothingLost(c, start, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        await settle(c, 2);
        final afterB = c.snap();
        b.check?.call(c, afterA, afterB);
        if (!a.lostBy.contains(b.name)) await a.lastingCheck?.call(c);
        await expectShownAsData(c, 'after ${a.name} > ${b.name}');
        expectNothingLost(c, start, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        await probe(c, 'after ${a.name} > ${b.name}', start);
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

/// Pastes what is on the clipboard on the tab shown, answering the
/// questions: a refusal is closed, moving to the trash and restoring are
/// confirmed.
Future<void> _pasteHere(_TCtx c) async {
  final tester = c.tester;
  // A cut is moved, never copied: pasting it makes no second file or work.
  final toolbar = find.byType(HomeClipboardToolbar);
  final cut =
      toolbar.evaluate().isNotEmpty &&
      tester.widget<HomeClipboardToolbar>(toolbar.first).isCut;
  int copies() =>
      c.markers().values.fold<int>(0, (n, paths) => n + paths.length) +
      c.service.projects.length +
      c.service.trash.length +
      c.works.folders.length +
      c.service.sharedFolders.length +
      c.service.folders.length;
  final before = copies();
  Key? noticeKey() {
    final notice = find.byType(SnackBar);
    return notice.evaluate().isEmpty
        ? null
        : notice.evaluate().first.widget.key;
  }

  final noticeBefore = noticeKey();
  // What a copy must make when its source is still there and it is pasted
  // on the tab it came from.
  final clip = cut ? null : c.notes['clip'] as String?;
  final alphaFiles = c.markers()['alpha']?.where(c.inExports).length ?? 0;
  final received = c.service.shared.length;
  // The folder copied (by its name when it came back from the trash).
  final clips =
      c.workFolder(c.ids['Clips']!) ??
      c.works.folders.where((f) => f.name == 'Clips').firstOrNull;
  final folderCount = c.works.folders.length;
  final deltaInTrash =
      (c.markers()['delta'] ?? const []).any((p) => !c.inExports(p)) &&
      c.exportPathOf('delta') == null;
  var refused = false;
  final tab = find.byType(TrashScreen).evaluate().isNotEmpty
      ? 3
      : find.byType(SharedScreen).evaluate().isNotEmpty
      ? 2
      : find.byType(ProjectListWidget).evaluate().isNotEmpty
      ? 0
      : 1;
  await tester.tap(c.home.pasteButton);
  for (var i = 0; i < 10; i++) {
    await c.home.settleIo(1);
    final refusal = find.byKey(const Key('homePasteRestrictionDialog'));
    if (refusal.evaluate().isNotEmpty) {
      refused = true;
      c.log.add('(the paste was refused with a dialog)');
      await tester.tap(
        find.descendant(of: refusal, matching: find.byType(TextButton)).last,
      );
      await c.home.settleIo(3);
      break;
    }
    for (final key in [
      'homePasteTrashConfirmButton',
      'homePasteRestoreConfirmButton',
    ]) {
      final confirm = find.byKey(Key(key));
      if (confirm.evaluate().isNotEmpty) {
        c.log.add('(the paste asked: $key)');
        await tester.tap(confirm);
        await c.home.settleIo(2);
      }
    }
  }
  // The paste reads the files before it starts: wait for its result (the
  // notice of the paste, or something made or moved).
  final l10n = c.l10n;
  final results = [
    l10n.homePastedSnackbar(1),
    l10n.homePastedSnackbar(0),
    l10n.homePasteRestoredOriginalCollection,
    l10n.homePasteSkippedMissing(1),
    l10n.homePasteSkippedFailed(1),
    l10n.homePasteSkippedFavorite(1),
  ];
  if (!refused) {
    // A new notice (the one of an earlier paste can still say the same).
    await c.waitUntil(() {
      final text = c.home.snackText() ?? '';
      return copies() != before ||
          (noticeKey() != noticeBefore && results.any(text.contains));
    }, rounds: 50);
  }
  await c.waitUntil(() {
    final button = c.home.pasteButton.evaluate();
    if (button.isEmpty) return true;
    final widget = button.first.widget;
    return widget is ButtonStyleButton ? widget.onPressed != null : true;
  });
  await c.home.settleIo(4);
  if (!refused) {
    switch (clip) {
      case 'workFile' when tab == 1 && alphaFiles > 0:
        final now = c.markers()['alpha']?.where(c.inExports).length ?? 0;
        if (now != alphaFiles + 1) {
          c.problem('pasting the copied alpha made ${now - alphaFiles} files');
        }
      case 'recv'
          when tab == 2 && c.service.shared.any((p) => p.id == c.ids['recvB']):
        if (c.service.shared.length != received + 1) {
          c.problem(
            'pasting the copied recvB made '
            '${c.service.shared.length - received} works',
          );
        }
      case 'workFolder' when tab == 1 && clips != null:
        final made = c.works.folders.length - folderCount;
        // The copy mark is localised (" (copy)", "（副本）", …): the new
        // folder's name starts with the copied folder's name, whatever
        // mark follows it.
        final named = c.works.folders.where(
          (f) =>
              f.id != clips.id &&
              f.name != clips.name &&
              f.name.startsWith(clips.name),
        );
        if (made != 1 || named.isEmpty) {
          c.problem(
            'pasting the copied folder "${clips.name}" made $made folders '
            '${[for (final f in c.works.folders) f.name]}',
          );
        }
      case 'trashFile' when tab == 1 && deltaInTrash:
        if (c.exportPathOf('delta') == null) {
          c.problem('pasting delta copied in the trash did not restore it');
        }
    }
  }
  if (cut && copies() > before) {
    c.problem(
      'pasting a cut on tab $tab made ${copies() - before} copies (a cut must move, not copy)',
    );
  }
}

String _describe(_TCtx c, String id) {
  final colon = id.indexOf(':');
  final raw = colon < 0 ? id : id.substring(colon + 1);
  if (id.startsWith('work_file:')) {
    return raw.split(Platform.pathSeparator).last;
  }
  return c.project(raw)?.name ??
      c.workFolder(raw)?.name ??
      c.service.sharedFolders.where((f) => f.id == raw).firstOrNull?.name ??
      c.service.trashedFolders
          .where((t) => t.folder.id == raw)
          .firstOrNull
          ?.folder
          .name ??
      id;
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
