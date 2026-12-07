// 所有者の判断（2026-11-30、利用者の動きで見つかった残りの判断カード）：
// （1）ゴミ箱の「復元」は確かめずに戻し、知らせの「元に戻す」でゴミ箱へ戻せる、
// （2）「お気に入りだけ」に絞っても、お気に入りが中にあるフォルダは残す、
// （3）複製の印（「(コピー)」）はカードの名前の上限に数えず、元の名前と同じ
// 所まで出す。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';

import 'helpers/home_clipboard_harness.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  testWidgets('a work restored from the trash comes back at once, and the '
      'notice’s undo puts it back in the trash', (tester) async {
    final home = await HomeClipboardHarness.open(tester);
    final work = await home.addWork('練習の作品');
    await tester.runAsync(() => home.projects.deleteProject(work.id));
    await home.settleIo(3);
    await home.showTab(3);
    final restore = find.byKey(ValueKey('trash-restore-${work.id}'));
    await tester.ensureVisible(restore);
    await home.settle();
    await tester.tap(restore);
    await home.settle();

    // 確かめのダイアログを出さずに戻る。
    expect(find.byType(AlertDialog), findsNothing);
    await home.waitFor(
      () => home.projects.projects.any((p) => p.id == work.id),
      reason: 'the work never came back',
    );
    expect(home.projects.projects.any((p) => p.id == work.id), isTrue);
    expect(home.projects.trash.any((p) => p.id == work.id), isFalse);
    expect(
      find.byKey(const ValueKey('homeRestoredFromTrashNotice')),
      findsOneWidget,
    );

    // 「元に戻す」でゴミ箱へ戻る（知らせが出切って押せるようになってから）。
    final undo = find.byKey(const ValueKey('homeRestoredFromTrashUndo'));
    await home.waitFor(() => undo.hitTestable().evaluate().isNotEmpty);
    await tester.tap(undo);
    await home.waitFor(
      () => home.projects.trash.any((p) => p.id == work.id),
      reason: 'undo never put the work back in the trash',
    );
    expect(home.projects.projects.any((p) => p.id == work.id), isFalse);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('a folder restored from the trash also comes back without a '
      'question and goes back with undo', (tester) async {
    final home = await HomeClipboardHarness.open(tester);
    final folder = await home.addFolder('課題');
    await home.addWork('課題の作品', folderId: folder.id);
    await tester.runAsync(() => home.projects.moveFolderToTrash(folder.id));
    await home.settleIo(3);
    await home.showTab(3);
    final restore = find.byKey(ValueKey('trashedFolderRestore_${folder.id}'));
    await tester.ensureVisible(restore);
    await home.settle();
    await tester.tap(restore);
    await home.settle();
    expect(find.byType(AlertDialog), findsNothing);
    await home.waitFor(
      () => home.projects.folders.any((f) => f.id == folder.id),
      reason: 'the folder never came back',
    );
    final undo = find.byKey(const ValueKey('homeRestoredFromTrashUndo'));
    await home.waitFor(() => undo.hitTestable().evaluate().isNotEmpty);
    await tester.tap(undo);
    await home.waitFor(
      () => home.projects.trashedFolders.any((t) => t.folder.id == folder.id),
      reason: 'undo never put the folder back in the trash',
    );
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('favourites only keeps the folders that hold a favourite', (
    tester,
  ) async {
    final home = await HomeClipboardHarness.open(tester);
    final outer = await home.addFolder('学校');
    final inner = await home.addFolder('課題', parentId: outer.id);
    await home.addFolder('空のフォルダ');
    final starred = await home.addWork('提出する作品', folderId: inner.id);
    await home.addWork('ふつうの作品');
    await tester.runAsync(() => home.projects.setFavorite(starred.id, true));
    await home.settleIo(2);
    await home.showTab(0);
    await tester.tap(find.text(home.l10n.homeFavoritesOnly).first);
    await home.settle();

    // 一番上：お気に入りが下の階層にある「学校」は残り、ほかは出ない。
    expect(find.text('学校'), findsWidgets);
    expect(find.text('空のフォルダ'), findsNothing);
    expect(find.text('ふつうの作品'), findsNothing);

    // 開いていくと、お気に入りの作品まで行ける。
    await tester.tap(find.text('学校').first);
    await home.settle();
    expect(find.text('課題'), findsWidgets);
    await tester.tap(find.text('課題').first);
    await home.settle();
    expect(find.text('提出する作品'), findsWidgets);
    expect(tester.takeException(), isNull);
    await home.close();
  });

  testWidgets('a copy is cut where its original is, with the mark after it', (
    tester,
  ) async {
    await loadAppFonts(tester);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    const name = '冬休みの課題のアニメーション作品のための長い題名';
    final original = collectionTileDisplayName(context, name);
    expect(original, endsWith('…'), reason: 'the name is long enough to cut');
    for (final mark in const [' (コピー)', ' (コピー 2)']) {
      expect(
        collectionTileDisplayName(context, '$name$mark'),
        '$original$mark',
        reason: mark,
      );
    }
    // 書き出したファイルの複製も、拡張子の前の名前を元のファイルと同じ所で。
    const file = '冬休みの課題のアニメーション作品のための長い題名.mp4';
    final fileOriginal = collectionTileDisplayName(
      context,
      file,
      keepFileSuffix: true,
    );
    final fileHead = fileOriginal.substring(0, fileOriginal.length - 4);
    expect(
      collectionTileDisplayName(
        context,
        '冬休みの課題のアニメーション作品のための長い題名 (コピー).mp4',
        keepFileSuffix: true,
      ),
      '$fileHead (コピー).mp4',
    );
  });
}
