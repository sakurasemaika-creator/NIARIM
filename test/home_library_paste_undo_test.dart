import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/screens/home/widgets/shared_direction_switch.dart';
import 'package:niarim/services/local_file_trash_service.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:provider/provider.dart';

import 'helpers/home_clipboard_harness.dart';

/// ホームの取り消し（Ctrl+Z）で、作品一覧・共有・ゴミ箱の貼り付けも取り消す
/// （所有者の依頼、2026-12-02「貼り付けもコントロールゼットで戻せるように
/// してください。」「同じタブへの切り取り貼り付けはそのままでいいです。」）。
///
/// 以前はプロジェクトのタブへの貼り付けしか覚えておらず、ほかの貼り付けの
/// 後のCtrl+Zは、その前にゴミ箱へ移したものを戻した。
/// - コピーの貼り付けの取り消しは、作った複製をゴミ箱へ移す（消さない）。
/// - ゴミ箱への貼り付けの取り消しは、元の場所へ戻す（フォルダは同じIDで）。
/// - ゴミ箱からの貼り付け（元の場所へ戻す）の取り消しは、またゴミ箱へ移す。
/// - 空のフォルダのほかのタブへの切り取りの取り消しは、元のフォルダを同じ
///   IDで戻し、作ったフォルダを消す。
/// - 切り取ったものを同じタブへ貼り付けた（何も動かない）ときは何も覚えない。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<HomeClipboardHarness> open(WidgetTester tester) {
    appRouter.go('/home');
    return HomeClipboardHarness.open(
      tester,
      exports: const ['alpha.gif', 'beta.gif', 'delta.gif'],
    );
  }

  WorkFolderService worksOf(HomeClipboardHarness home) =>
      home.tester.element(find.byType(HomeScreen)).read<WorkFolderService>();

  Directory exportsOf(HomeClipboardHarness home) =>
      Directory('${home.dir.path}/exports');

  Set<String> exportNames(HomeClipboardHarness home) => {
    for (final e in exportsOf(home).listSync())
      if (e is File) e.uri.pathSegments.last,
  };

  Future<List<LocalTrashedFile>> trashedFiles(
    HomeClipboardHarness home,
  ) async =>
      (await home.tester.runAsync(LocalFileTrashService.list)) ?? const [];

  Future<void> pressUndo(HomeClipboardHarness home) async {
    await home.tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await home.tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await home.tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await home.settleIo();
  }

  Future<void> letNoticeGo(HomeClipboardHarness home) async {
    for (var i = 0; i < 14; i++) {
      await home.tester.pump(const Duration(milliseconds: 500));
    }
    await home.settle();
  }

  Future<void> showTab(HomeClipboardHarness home, int index) async {
    await home.showTab(index);
    await home.settleIo(2);
    if (index == 2) {
      final toggle = find.byType(SharedDirectionSwitch);
      if (toggle.evaluate().isNotEmpty &&
          home.tester.widget<SharedDirectionSwitch>(toggle.first).outgoing) {
        await home.tester.tap(
          find.byIcon(SharedDirectionSwitch.receivedIcon).first,
        );
        await home.settleIo(2);
      }
    }
  }

  Finder workCard(String name) => find.byWidgetPredicate(
    (w) => w is ExportedWorkCard && w.name == name,
    description: 'the card of $name',
  );

  Finder folderTile(String id) => find.byKey(ValueKey('collectionFolder_$id'));

  Finder receivedCard(String id) => find.ancestor(
    of: find.byKey(ValueKey('receivedShareMenu_$id')),
    matching: find.byType(Card),
  );

  /// [card]を長押しで選び、選択の帯のコピー（[cut]なら切り取り）を押す。
  Future<void> copyCard(
    HomeClipboardHarness home,
    Finder card, {
    bool cut = false,
  }) async {
    await home.waitFor(() => card.evaluate().isNotEmpty);
    await home.tester.ensureVisible(card.first);
    await home.tester.pump();
    await home.tester.longPress(card.first);
    await home.settle();
    await home.tester.tap(
      find.byTooltip(cut ? home.l10n.commonCut : home.l10n.commonCopy),
    );
    await home.settle();
    expect(home.pasteButton, findsOneWidget);
  }

  /// 貼り付けを押し、確かめ（ゴミ箱へ移す・ゴミ箱から戻す）に答えて、
  /// [done]になり貼り付けが終わる（ボタンがまた押せる・消える）まで待つ。
  Future<void> pasteHere(
    HomeClipboardHarness home,
    bool Function() done,
  ) async {
    final tester = home.tester;
    await tester.tap(home.pasteButton);
    await tester.pump();
    bool finished() {
      if (find.byType(Dialog).evaluate().isNotEmpty || !done()) return false;
      final button = home.pasteButton.evaluate();
      if (button.isEmpty) return true;
      final widget = button.first.widget;
      return widget is! ButtonStyleButton || widget.onPressed != null;
    }

    for (var i = 0; i < 100 && !finished(); i++) {
      for (final key in [
        'homePasteTrashConfirmButton',
        'homePasteRestoreConfirmButton',
      ]) {
        final confirm = find.byKey(Key(key));
        if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm);
          await tester.pump();
        }
      }
      await home.settleIo(1);
    }
    expect(finished(), isTrue, reason: 'the paste never finished');
    await home.settleIo(2);
    await tester.pump(kDoubleTapTimeout);
  }

  /// Ctrl+Zの取り消しが終わる（[message]の知らせが出る）まで待つ。
  Future<void> undoneWith(HomeClipboardHarness home, String message) =>
      home.waitFor(
        () => home.snackText() == message,
        reason: 'Ctrl+Z did not say "$message" (it says ${home.snackText()})',
      );

  testWidgets('a works file copy: Ctrl+Z moves the copy to the trash', (
    tester,
  ) async {
    final home = await open(tester);
    await showTab(home, 1);
    await copyCard(home, workCard('alpha.gif'));
    await pasteHere(home, () => exportNames(home).length == 4);
    final copy = exportNames(
      home,
    ).difference({'alpha.gif', 'beta.gif', 'delta.gif'}).single;
    expect(copy, startsWith('alpha ('));

    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneToTrash(1));
    expect(exportNames(home), {'alpha.gif', 'beta.gif', 'delta.gif'});
    expect((await trashedFiles(home)).map((e) => e.fileName), contains(copy));
    await letNoticeGo(home);
    // 取り消した貼り付けは二度取り消さない。
    await pressUndo(home);
    expect(find.byType(SnackBar), findsNothing);
    expect(exportNames(home), {'alpha.gif', 'beta.gif', 'delta.gif'});
    expect((await trashedFiles(home)).map((e) => e.fileName), contains(copy));
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('a works folder copy: Ctrl+Z moves the copied folder and its '
      'files to the trash', (tester) async {
    final home = await open(tester);
    final works = worksOf(home);
    final clips = (await tester.runAsync(() async {
      final folder = await works.createFolder('Clips');
      await works.moveFileToFolder('beta.gif', folder.id);
      return folder;
    }))!;
    await showTab(home, 1);
    await copyCard(home, folderTile(clips.id));
    await pasteHere(
      home,
      () =>
          works.folders.length == 2 &&
          exportNames(home).any(
            (name) =>
                works.folderIdOf(name) != null &&
                works.folderIdOf(name) != clips.id,
          ),
    );
    final copy = works.folders.singleWhere((f) => f.id != clips.id);
    final copiedFile = exportNames(
      home,
    ).difference({'alpha.gif', 'beta.gif', 'delta.gif'}).single;
    expect(works.folderIdOf(copiedFile), copy.id);

    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneToTrash(1));
    expect(works.folders.single.id, clips.id);
    expect(works.folderIdOf('beta.gif'), clips.id);
    expect(exportNames(home), {'alpha.gif', 'beta.gif', 'delta.gif'});
    final trashed = (await trashedFiles(home)).singleWhere((e) => e.isFolder);
    expect(trashed.fileName, copy.name);
    expect(trashed.fileNames, [copiedFile]);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('a received work copy and a received folder copy: Ctrl+Z moves '
      'each copy to the trash', (tester) async {
    final home = await open(tester);
    final ps = home.projects;
    final recv = await home.addReceived('recvA');
    final box = (await tester.runAsync(() => ps.createSharedFolder('SBox')))!;
    final inside = await home.addReceived('recvC', sharedFolderId: box.id);
    await showTab(home, 2);

    await copyCard(home, receivedCard(recv.id));
    await pasteHere(home, () => ps.shared.length == 3);
    final copy = ps.shared.singleWhere(
      (p) => p.id != recv.id && p.id != inside.id,
    );
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneToTrash(1));
    expect(ps.shared.map((p) => p.id).toSet(), {recv.id, inside.id});
    expect(ps.looseTrash.single.id, copy.id);
    await letNoticeGo(home);

    await copyCard(home, folderTile(box.id));
    await pasteHere(
      home,
      () => ps.sharedFolders.length == 2 && ps.shared.length == 3,
    );
    final folderCopy = ps.sharedFolders.singleWhere((f) => f.id != box.id);
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneToTrash(1));
    expect(ps.sharedFolders.single.id, box.id);
    expect(ps.shared.map((p) => p.id).toSet(), {recv.id, inside.id});
    final trashed = ps.trashedFolders.single;
    expect(trashed.folder.id, folderCopy.id);
    expect(trashed.isShared, isTrue);
    expect(trashed.projectIds, hasLength(1));
    // 前の取り消しでゴミ箱へ移した複製はそのまま。
    expect(ps.looseTrash.single.id, copy.id);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('pasting into the trash: Ctrl+Z puts each back where it was', (
    tester,
  ) async {
    final home = await open(tester);
    final ps = home.projects;
    final works = worksOf(home);
    final clips = (await tester.runAsync(() async {
      final folder = await works.createFolder('Clips');
      await works.moveFileToFolder('beta.gif', folder.id);
      return folder;
    }))!;
    final recv = await home.addReceived('recvA');
    final box = (await tester.runAsync(() => ps.createSharedFolder('SBox')))!;
    final inside = await home.addReceived('recvC', sharedFolderId: box.id);
    final apple = await home.addWork('apple');
    final folder = await home.addFolder('箱');
    final grape = await home.addWork('grape', folderId: folder.id);
    final movedBack = home.l10n.homePasteUndoneMovedBack(1);

    // 作品一覧のファイル。
    await showTab(home, 1);
    await copyCard(home, workCard('alpha.gif'));
    await showTab(home, 3);
    await pasteHere(home, () => !exportNames(home).contains('alpha.gif'));
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(exportNames(home), contains('alpha.gif'));
    expect(
      (await trashedFiles(home)).map((e) => e.fileName),
      isNot(contains('alpha.gif')),
    );
    await letNoticeGo(home);

    // 作品一覧のフォルダ（同じフォルダ、同じ中身で戻る）。
    await showTab(home, 1);
    await copyCard(home, folderTile(clips.id));
    await showTab(home, 3);
    await pasteHere(home, () => works.folders.isEmpty);
    expect(exportNames(home), isNot(contains('beta.gif')));
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(works.folders.single.id, clips.id);
    expect(works.folderIdOf('beta.gif'), clips.id);
    expect(exportNames(home), contains('beta.gif'));
    await letNoticeGo(home);

    // 受け取った作品。
    await showTab(home, 2);
    await copyCard(home, receivedCard(recv.id));
    await showTab(home, 3);
    await pasteHere(home, () => ps.looseTrash.any((p) => p.id == recv.id));
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(ps.shared.any((p) => p.id == recv.id), isTrue);
    expect(ps.trash, isEmpty);
    await letNoticeGo(home);

    // 受け取ったフォルダ（中の作品と一緒に戻る）。
    await showTab(home, 2);
    await copyCard(home, folderTile(box.id));
    await showTab(home, 3);
    await pasteHere(home, () => ps.trashedFolders.isNotEmpty);
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(ps.trashedFolders, isEmpty);
    expect(ps.sharedFolders.single.id, box.id);
    expect(
      ps.shared.singleWhere((p) => p.id == inside.id).sharedFolderId,
      box.id,
    );
    await letNoticeGo(home);

    // プロジェクトの作品とフォルダ（1回のCtrl+Zで両方）。
    await showTab(home, 0);
    await home.copy(['apple', '箱']);
    await showTab(home, 3);
    await pasteHere(
      home,
      () => ps.looseTrash.length == 1 && ps.trashedFolders.length == 1,
    );
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneMovedBack(2));
    expect(ps.trash, isEmpty);
    expect(ps.trashedFolders, isEmpty);
    expect(ps.folders.single.id, folder.id);
    expect(
      ps.projects.singleWhere((p) => p.id == grape.id).folderId,
      folder.id,
    );
    expect(ps.projects.singleWhere((p) => p.id == apple.id).folderId, isNull);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('pasting out of the trash: Ctrl+Z moves it back to the trash', (
    tester,
  ) async {
    final home = await open(tester);
    final ps = home.projects;
    final works = worksOf(home);
    final old = await home.addWork('old');
    await tester.runAsync(() async {
      await LocalFileTrashService.move(
        File('${exportsOf(home).path}/delta.gif'),
        LocalTrashKind.exportedWork,
      );
      // 空の作品一覧のフォルダ（戻ったフォルダは中のファイルから分からない）。
      final empty = await works.createFolder('Empty');
      await LocalFileTrashService.moveWorkFolder(
        folderName: empty.name,
        files: const [],
        saveFolderRemoval: () => works.deleteFolder(empty.id),
        folder: empty,
      );
      await ps.deleteProject(old.id);
    });
    await home.settleIo(2);
    final trashed = await trashedFiles(home);
    final delta = trashed.singleWhere((e) => e.fileName == 'delta.gif');
    final emptyEntry = trashed.singleWhere((e) => e.isFolder);
    final movedBack = home.l10n.homePasteUndoneMovedBack(1);

    Future<void> copyInTrash(String key) async {
      await showTab(home, 3);
      await home.waitFor(() => find.byKey(ValueKey(key)).evaluate().isNotEmpty);
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(key)));
      // ゴミ箱でコピーしたものは、ゴミ箱のタブには貼り付けられない
      // （貼り付けのボタンは元のタブで出る）。
      await home.settle();
    }

    // 書き出したファイル。
    await copyInTrash('trashCopyLocal_${delta.id}');
    await showTab(home, 1);
    await pasteHere(home, () => exportNames(home).contains('delta.gif'));
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(exportNames(home), isNot(contains('delta.gif')));
    expect(
      (await trashedFiles(home)).map((e) => e.fileName),
      contains('delta.gif'),
    );
    await letNoticeGo(home);

    // 空の作品一覧のフォルダ（同じIDで戻り、取り消すとまたゴミ箱へ）。
    await copyInTrash('trashCopyLocal_${emptyEntry.id}');
    await showTab(home, 1);
    await pasteHere(home, () => works.folders.isNotEmpty);
    expect(works.folders.single.name, 'Empty');
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(works.folders, isEmpty);
    expect(
      (await trashedFiles(home)).where((e) => e.isFolder).single.fileName,
      'Empty',
    );
    await letNoticeGo(home);

    // プロジェクトの作品。
    await copyInTrash('trashCopyProject_${old.id}');
    await showTab(home, 0);
    await pasteHere(home, () => ps.trash.isEmpty);
    await pressUndo(home);
    await undoneWith(home, movedBack);
    expect(ps.looseTrash.single.id, old.id);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('an empty folder copied or cut to another tab: Ctrl+Z', (
    tester,
  ) async {
    final home = await open(tester);
    final ps = home.projects;
    final works = worksOf(home);
    final copied = await home.addFolder('空');
    final cut = await home.addFolder('空2');
    final workFolder = (await tester.runAsync(() => works.createFolder('W')))!;

    // コピー：作ったフォルダをゴミ箱へ移す。
    await home.copy(['空']);
    await showTab(home, 1);
    await pasteHere(home, () => works.folders.length == 2);
    final made = works.folders.singleWhere((f) => f.id != workFolder.id);
    expect(made.name, '空');
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneToTrash(1));
    expect(works.folders.single.id, workFolder.id);
    expect(
      (await trashedFiles(home)).singleWhere((e) => e.isFolder).fileName,
      '空',
    );
    expect(ps.folders.any((f) => f.id == copied.id), isTrue);
    await letNoticeGo(home);

    // 切り取り：元のフォルダを同じIDで戻し、作ったフォルダを消す。
    await showTab(home, 0);
    await home.cut(['空2']);
    await showTab(home, 2);
    await pasteHere(home, () => !ps.folders.any((f) => f.id == cut.id));
    expect(ps.sharedFolders.single.name, '空2');
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneMovedBack(1));
    expect(ps.folders.where((f) => f.id == cut.id).single.name, '空2');
    expect(ps.sharedFolders, isEmpty);
    expect(ps.trashedFolders, isEmpty);
    await letNoticeGo(home);

    // 作品一覧の空のフォルダを切り取ってプロジェクトへ。
    await showTab(home, 1);
    await copyCard(home, folderTile(workFolder.id), cut: true);
    await showTab(home, 0);
    await pasteHere(home, () => works.folders.isEmpty);
    expect(ps.folders.where((f) => f.name == 'W'), hasLength(1));
    await pressUndo(home);
    await undoneWith(home, home.l10n.homePasteUndoneMovedBack(1));
    expect(works.folders.single.id, workFolder.id);
    expect(ps.folders.where((f) => f.name == 'W'), isEmpty);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('a cut pasted on its own tab moves nothing and records nothing: '
      'Ctrl+Z undoes the move to the trash before it', (tester) async {
    final home = await open(tester);
    final ps = home.projects;
    await home.addWork('cherry');
    await tester.tap(home.card('cherry').first, buttons: kSecondaryMouseButton);
    await home.settle();
    await tester.tap(find.text(home.l10n.projectDetailTrashMenuItem).last);
    await home.waitFor(() => ps.trash.length == 1);
    await letNoticeGo(home);

    await showTab(home, 1);
    await copyCard(home, workCard('alpha.gif'), cut: true);
    await pasteHere(home, () => home.pasteButton.evaluate().isEmpty);
    expect(exportNames(home), {'alpha.gif', 'beta.gif', 'delta.gif'});
    await letNoticeGo(home);

    await pressUndo(home);
    await undoneWith(home, home.l10n.homeTrashMoveUndone(1));
    expect(ps.trash, isEmpty);
    expect(ps.projects.single.name, 'cherry');
    expect(exportNames(home), {'alpha.gif', 'beta.gif', 'delta.gif'});
    expect(tester.takeException(), isNull);
    await home.close();
  });
}
