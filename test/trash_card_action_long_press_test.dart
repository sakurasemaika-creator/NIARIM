import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/splash/splash_screen.dart';
import 'package:niarim/services/local_file_trash_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

/// ゴミ箱のカードの「コピー」「復元」「完全削除」を長押し（ゆっくり押す・
/// マウスで押し続ける）しても、カードの選択を始めず、そのボタンを押した
/// ことになる。カード全体を長押しで選べるようにしたとき（DISC098の4）、
/// ボタンの上の長押しまでカードが取り、ボタンが消えて何も起きなかった。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  final l10n = lookupAppLocalizations(const Locale('ja'));

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_trash_long_press_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    for (var attempt = 0; tempDir.existsSync(); attempt++) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        if (attempt == 19) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
  });

  Future<void> settle(WidgetTester tester, {int rounds = 4}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('holding a trash card button presses that button and does not '
      'start selecting the card (touch at 360, mouse at 1280)', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final service = tester
        .element(find.byType(SplashScreen))
        .read<ProjectService>();
    late final String workId;
    late final String folderId;
    // 書き出したファイルは、戻して「元に戻す」でゴミ箱へ移し直すと別の控えに
    // なる（IDが変わる）。
    late String fileId;
    await tester.runAsync(() async {
      final work = await service.createProject(
        name: '海辺のスケッチ',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      );
      workId = work.id;
      await service.deleteProject(work.id);
      final folder = await service.createFolder('旅行');
      folderId = folder.id;
      final inside = await service.createProject(
        name: '海',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      );
      await service.moveToFolder(inside.id, folder.id);
      await service.moveFolderToTrash(folder.id);
      final exported = File('${tempDir.path}/clip_001.mp4')
        ..writeAsBytesSync(List<int>.filled(64, 7));
      fileId = (await LocalFileTrashService.move(
        exported,
        LocalTrashKind.exportedWork,
      )).id;
    });
    await tester.tap(find.byIcon(Icons.brush_outlined));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('home_tab_3')));
    await settle(tester, rounds: 8);

    // カードの種類ごとの選択の印とボタン（コピー・復元・完全削除）。
    // 書き出したファイルのIDは途中で変わるので、使うたびに作る。
    (String, List<String>) cardOf(String card) => switch (card) {
      'project' => (
        'trash_project:$workId',
        [
          'trashCopyProject_$workId',
          'trash-restore-$workId',
          'trash-delete-$workId',
        ],
      ),
      'folder' => (
        'trash_folder:$folderId',
        [
          'trashCopyFolder_$folderId',
          'trashedFolderRestore_$folderId',
          'trashedFolderDelete_$folderId',
        ],
      ),
      _ => (
        'trash_local:$fileId',
        [
          'trashCopyLocal_$fileId',
          'trash-restore-local-$fileId',
          'trash-delete-local-$fileId',
        ],
      ),
    };
    final restoreNotice = find.byKey(
      const ValueKey('homeRestoredFromTrashNotice'),
    );
    final restoreUndo = find.byKey(const ValueKey('homeRestoredFromTrashUndo'));

    final problems = <String>[];
    for (final (size, kind) in const [
      (Size(360, 800), PointerDeviceKind.touch),
      (Size(1280, 800), PointerDeviceKind.mouse),
    ]) {
      tester.view.physicalSize = size;
      await settle(tester, rounds: 3);
      for (final card in const ['project', 'folder', 'local']) {
        for (var index = 0; index < 3; index++) {
          final (selectionId, keys) = cardOf(card);
          final key = keys[index];
          final where = '${size.width.toInt()} ${kind.name} $key';
          final button = find.byKey(ValueKey(key), skipOffstage: false);
          if (button.evaluate().isEmpty) {
            problems.add('$where: the button is not shown');
            continue;
          }
          await tester.scrollUntilVisible(
            button,
            80,
            scrollable: find.byType(Scrollable).last,
          );
          await settle(tester, rounds: 1);
          // 前の操作の知らせが消えるまで待つ（知らせは順に出るので、残って
          // いると戻した知らせが後ろで待ち、その「元に戻す」が前の知らせの
          // ものになる）。
          for (
            var i = 0;
            i < 40 && find.byType(SnackBar).evaluate().isNotEmpty;
            i++
          ) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          final gesture = await tester.startGesture(
            tester.getCenter(button),
            kind: kind,
          );
          await tester.pump(kLongPressTimeout + kPressTimeout);
          await gesture.up();
          if (kind == PointerDeviceKind.mouse) await gesture.removePointer();
          await settle(tester, rounds: 3);
          // 復元は作品を確かめて戻し終えてから知らせる（ファイルの読み書きの
          // 間、少し待つ）。
          for (
            var i = 0;
            index == 1 && i < 30 && restoreNotice.evaluate().isEmpty;
            i++
          ) {
            await settle(tester, rounds: 1);
          }

          final selected = find
              .byKey(ValueKey('homeSelectedMarker_$selectionId'))
              .evaluate()
              .isNotEmpty;
          if (selected) problems.add('$where: the hold selected the card');
          // 復元はその場で戻すので、ボタンはカードごと一覧から消える
          // （所有者の判断 2026-11-30、1a2735aa：確かめを出さずに戻し、
          // 知らせの「元に戻す」でゴミ箱へ移し直す）。
          if (index != 1 && find.byKey(ValueKey(key)).evaluate().isEmpty) {
            problems.add('$where: the buttons went away');
          }
          // コピーは操作バー、復元は戻した知らせ、完全削除は確認ダイアログに
          // 反映される。
          final ran = switch (index) {
            0 => find.text(l10n.homeTrashPasteElsewhere).evaluate().isNotEmpty,
            1 => restoreNotice.evaluate().isNotEmpty,
            _ => find.byType(AlertDialog).evaluate().isNotEmpty,
          };
          if (!ran) problems.add('$where: the button did not run');
          if (index == 1 && ran) {
            // 戻した物を「元に戻す」でゴミ箱へ移し直す（知らせが出切って
            // 押せるようになってから）。
            for (
              var i = 0;
              i < 20 && restoreUndo.hitTestable().evaluate().isEmpty;
              i++
            ) {
              await settle(tester, rounds: 1);
            }
            await tester.tap(restoreUndo);
            await settle(tester, rounds: 6);
            if (card == 'local') {
              // 移し直しはファイルを写してから一覧に出る。
              var entries = const <LocalTrashedFile>[];
              for (var i = 0; i < 30 && entries.isEmpty; i++) {
                entries = (await tester.runAsync(LocalFileTrashService.list))!;
                if (entries.isEmpty) await settle(tester, rounds: 1);
              }
              if (entries.length == 1) {
                fileId = entries.single.id;
              } else {
                problems.add(
                  '$where: undo left ${entries.length} files in the trash',
                );
              }
            }
            // ゴミ箱の一覧は読み直して（書き出したファイルは別のisolateで
            // 読む）カードを出し直す。
            final (_, again) = cardOf(card);
            final back = find.byKey(
              ValueKey(again[index]),
              skipOffstage: false,
            );
            for (var i = 0; i < 30 && back.evaluate().isEmpty; i++) {
              await settle(tester, rounds: 1);
            }
            if (back.evaluate().isEmpty) {
              problems.add('$where: undo did not put the card back');
            }
          }

          // 後片付け：ダイアログは「キャンセル」で閉じ、選択は終える。
          final cancel = find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(l10n.commonCancel),
          );
          if (cancel.evaluate().isNotEmpty) {
            await tester.tap(cancel.first);
            await settle(tester, rounds: 3);
          }
          if (selected) {
            await tester.tap(
              find.byTooltip(l10n.homeSelectionAllDeselect).first,
            );
            await settle(tester, rounds: 3);
          }
          final clear = find.byKey(const Key('homeClearClipboardButton'));
          if (clear.evaluate().isNotEmpty) {
            await tester.tap(clear);
            await settle(tester, rounds: 3);
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
    // カードのボタン以外の所の長押しは、これまでどおりカードを選ぶ。
    final title = find.text('海辺のスケッチ', skipOffstage: false);
    await tester.scrollUntilVisible(
      title,
      -80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.longPress(title);
    await settle(tester, rounds: 3);
    expect(
      find.byKey(ValueKey('homeSelectedMarker_trash_project:$workId')),
      findsOneWidget,
    );
    expect(service.trash.map((p) => p.id), contains(workId));
    expect(service.trashedFolders.single.folder.id, folderId);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
