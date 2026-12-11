import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/project/project_detail_screen.dart';
import 'package:niarim/screens/splash/splash_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/name_entry_dialog.dart';
import 'package:niarim/widgets/sort_mode_control.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// 作品・フォルダの選択、一括の操作、切り取り・コピー・貼り付け、
/// 右クリックのメニュー、名前の入力。実際の起動画面から入ったホームで
/// 確かめる。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  late GlobalKey captureBoundaryKey;

  setUp(() {
    captureBoundaryKey = GlobalKey();
    tempDir = Directory.systemTemp.createTempSync('niarim_selection_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'home.projectViewMode.v1': 'medium',
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  // ファイルの読み書きを伴う操作（複製・保存）を実時間で終わらせる。
  Future<void> captureClipboardScreen(WidgetTester tester, String name) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 75));
    }
    expect(tester.takeException(), isNull);
    final boundary =
        captureBoundaryKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
    final pngBytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final dest = Directory('build/home-clipboard-captures')
      ..createSync(recursive: true);
    await tester.runAsync(() async {
      await File('${dest.path}/$name.png').writeAsBytes(pngBytes!, flush: true);
    });
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // ゴミ箱から戻すと作品をファイルから読み直すので、[done]になるまで実時間で
  // 待つ。
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await settleIo(tester);
    }
  }

  Future<ProjectService> boot(
    WidgetTester tester, {
    List<String> names = const [],
    Future<void> Function(ProjectService service)? extra,
    Size size = const Size(800, 900),
    String viewMode = 'medium',
  }) async {
    if (viewMode != 'medium') {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('home.projectViewMode.v1', viewMode);
    }
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureBoundaryKey,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final service = tester
        .element(find.byType(SplashScreen))
        .read<ProjectService>();
    await tester.runAsync(() async {
      for (final name in names) {
        await service.createProject(
          name: name,
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        );
        await Future<void>.delayed(const Duration(milliseconds: 3));
      }
      await extra?.call(service);
    });
    await tester.tap(find.byIcon(Icons.brush_outlined));
    await settle(tester);
    return service;
  }

  Finder card(String name) => find.descendant(
    of: find.byType(ProjectListWidget),
    matching: find.text(name),
  );

  String? snackText(WidgetTester tester) {
    final texts = find.descendant(
      of: find.byType(SnackBar),
      matching: find.bySubtype<Text>(),
    );
    if (texts.evaluate().isEmpty) return null;
    return (texts.evaluate().first.widget as Text).data;
  }

  for (final (size, scale) in const [
    (Size(320, 700), 1.0),
    (Size(390, 844), 1.0),
    (Size(390, 844), 2.0),
  ]) {
    testWidgets('the selection bar fits a ${size.width.toInt()}px phone at '
        '${scale}x text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await boot(
        tester,
        size: size,
        names: ['apple'],
        extra: (service) async {
          await service.createFolder('フォルダ');
        },
      );
      await tester.longPress(card('apple'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      // 削除まで押せる位置にある（以前は86pxはみ出して削除が画面外だった）。
      final delete = find.byTooltip('ゴミ箱へ移動');
      expect(delete, findsOneWidget);
      final rect = tester.getRect(delete);
      expect(rect.right, lessThanOrEqualTo(size.width));
      expect(rect.left, greaterThanOrEqualTo(0));
    });
  }

  for (final mode in ['detail', 'medium']) {
    testWidgets('selection and copying retain card coordinates in $mode', (
      tester,
    ) async {
      final service = await boot(
        tester,
        size: const Size(1280, 800),
        viewMode: mode,
        names: ['apple', 'banana', 'cherry'],
      );
      final second = tester.getCenter(card('banana'));
      await tester.longPress(card('apple'));
      await settle(tester);
      expect(tester.getCenter(card('banana')).dy, second.dy);
      await tester.tapAt(second);
      await settle(tester);
      final list = tester.widget<ProjectListWidget>(
        find.byType(ProjectListWidget),
      );
      expect(list.selectedIds, {
        for (final project in service.projects)
          if (project.name != 'cherry') project.id,
      });
      await tester.tap(find.byTooltip('コピー'));
      await settle(tester);
      expect(tester.getCenter(card('banana')).dy, second.dy);
      await tester.tap(find.byKey(const Key('homeClearClipboardButton')));
      await settle(tester);
      expect(tester.getCenter(card('banana')).dy, second.dy);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('name ordering starts at A to Z', (tester) async {
    await boot(tester, names: ['apple', 'zebra']);
    expect(
      tester.getCenter(card('zebra')).dx,
      lessThan(tester.getCenter(card('apple')).dx),
    );
    tester
        .widget<SortModeControl>(find.byType(SortModeControl).first)
        .onSortByNameChanged(true);
    await settle(tester);
    expect(
      tester.getCenter(card('apple')).dx,
      lessThan(tester.getCenter(card('zebra')).dx),
    );
  });

  for (final (width, mode) in [
    (320.0, 'small'),
    (1280.0, 'small'),
    (1280.0, 'medium'),
  ]) {
    testWidgets(
      'folder cover keeps both actions outside its picture at $width/$mode',
      (tester) async {
        final service = await boot(
          tester,
          size: Size(width, 800),
          viewMode: mode,
          extra: (service) async {
            await service.createFolder('Storyboards');
          },
        );
        final id = service.folders.single.id;
        final cover = tester.getRect(
          find.byKey(ValueKey('projectFolderCover_$id')),
        );
        final star = tester.getRect(find.byKey(Key('collectionFavorite_$id')));
        final menu = tester.getRect(find.byKey(Key('collectionMenu_$id')));
        expect(star.top, greaterThanOrEqualTo(cover.bottom));
        expect(menu.top, greaterThanOrEqualTo(cover.bottom));
        expect(star.right, lessThanOrEqualTo(menu.left));
        final seam = (star.right + menu.left) / 2;
        await tester.tapAt(star.centerLeft - const Offset(2, 0));
        await settleIo(tester);
        expect(service.folders.single.isFavorite, isTrue);
        await tester.tapAt(Offset(seam - 0.5, star.center.dy));
        await settleIo(tester);
        expect(service.folders.single.isFavorite, isFalse);
        await tester.tapAt(Offset(seam + 0.5, menu.center.dy));
        await settle(tester);
        expect(find.byType(PopupMenuItem<String>), findsWidgets);
      },
    );
  }

  testWidgets('rapid second paste is ignored after a fast folder copy', (
    tester,
  ) async {
    final service = await boot(
      tester,
      size: const Size(1280, 800),
      extra: (service) async {
        await service.createFolder('Storyboards');
      },
    );
    await tester.longPress(card('Storyboards'));
    await settle(tester);
    await tester.tap(find.byTooltip('コピー'));
    await settle(tester);
    final paste = find.byKey(const Key('homeCrossTabPasteButton'));

    Future<void> pressAndFinishIo(int expectedFolders) async {
      await tester.tap(paste, kind: PointerDeviceKind.mouse);
      for (var i = 0; i < 12; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        if (service.folders.length == expectedFolders &&
            tester.widget<TextButton>(paste).enabled) {
          break;
        }
      }
      await tester.pump();
    }

    await pressAndFinishIo(2);
    expect(service.folders, hasLength(2));
    await tester.pump(const Duration(milliseconds: 60));
    await pressAndFinishIo(2);
    expect(service.folders, hasLength(2));

    await tester.pump(kDoubleTapTimeout);
    await pressAndFinishIo(3);
    expect(service.folders, hasLength(3));
    await tester.pump(kDoubleTapTimeout);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bulk delete moves folders with their contents and can be '
      'undone; unselected favorites stay', (tester) async {
    await loadAppFonts(tester);
    final service = await boot(
      tester,
      names: ['apple', 'banana', 'cherry'],
      extra: (service) async {
        await service.toggleFavorite(
          service.projects.firstWhere((p) => p.name == 'banana').id,
        );
        final folder = await service.createFolder('フォルダ');
        final child = await service.createFolder(
          '子',
          parentFolderId: folder.id,
        );
        await service.moveToFolder(
          service.projects.firstWhere((p) => p.name == 'cherry').id,
          child.id,
        );
      },
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(card('フォルダ'));
    await settle(tester);
    await tester.tap(find.byTooltip('ゴミ箱へ移動'));
    await settle(tester);
    // 確認はdev_branchの作り（失敗したらやり直せるダイアログ）で、本文は
    // 1つの文に2行で入る。
    expect(find.textContaining('2件をゴミ箱へ移動しますか？'), findsOneWidget);
    expect(
      find.textContaining('フォルダの中のプロジェクト1件・フォルダ1件も一緒に移動します。'),
      findsOneWidget,
    );
    await captureClipboardScreen(tester, '23_bulk_folder_trash_confirmation');
    await tester.tap(find.widgetWithText(FilledButton, 'ゴミ箱へ移動'));
    await waitFor(tester, () => snackText(tester) != null);
    expect(service.projects.map((p) => p.name), ['banana']);
    expect(service.folders, isEmpty);
    expect(service.trashedFolders.single.folder.name, 'フォルダ');
    expect(snackText(tester), '2件をゴミ箱へ移動しました');
    await tester.tap(find.text('元に戻す'));
    // 戻した作品はファイルから読み直すので、読み終わるまで実時間で待つ。
    for (
      var i = 0;
      i < 100 &&
          (service.trash.isNotEmpty ||
              service.projects.any((p) => service.scenesOf(p.id).isEmpty));
      i++
    ) {
      await settleIo(tester);
    }
    expect(service.projects.map((p) => p.name).toSet(), {
      'apple',
      'banana',
      'cherry',
    });
    expect(service.folders.map((f) => f.name).toSet(), {'フォルダ', '子'});
    expect(service.trashedFolders, isEmpty);
    expect(service.trash, isEmpty);
    // 中の作品は元のフォルダへ戻り、中身ごと読み直される。
    final child = service.folders.firstWhere((f) => f.name == '子');
    final cherry = service.projects.firstWhere((p) => p.name == 'cherry');
    expect(cherry.folderId, child.id);
    expect(service.scenesOf(cherry.id), isNotEmpty);
    final apple = service.projects.firstWhere((p) => p.name == 'apple');
    expect(service.scenesOf(apple.id), isNotEmpty);
    expect(card('apple'), findsOneWidget);
  });

  // dev_branchの決まり：お気に入りが1件でも入っていれば、選んだ作品でも
  // フォルダの中の作品でも、一括の削除そのものを止める（保護を外してから）。
  testWidgets('bulk delete stops when a favorite is selected or inside a '
      'selected folder', (tester) async {
    final service = await boot(
      tester,
      names: ['apple', 'banana', 'cherry'],
      extra: (service) async {
        await service.toggleFavorite(
          service.projects.firstWhere((p) => p.name == 'banana').id,
        );
        final folder = await service.createFolder('フォルダ');
        final cherry = service.projects.firstWhere((p) => p.name == 'cherry');
        await service.toggleFavorite(cherry.id);
        await service.moveToFolder(cherry.id, folder.id);
      },
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(card('banana'));
    await settle(tester);
    await tester.tap(find.byTooltip('ゴミ箱へ移動'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(snackText(tester), contains('お気に入り登録中は削除できません'));
    await tester.tap(card('banana'));
    await tester.tap(card('フォルダ'));
    await settle(tester);
    await tester.tap(find.byTooltip('ゴミ箱へ移動'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    // 選んだフォルダの中の作品がお気に入りなら、それが理由だと言う
    // （DISC124の（4））。
    expect(snackText(tester), contains('お気に入りの作品・フォルダが入っているフォルダ'));
    expect(service.projects, hasLength(3));
    expect(service.folders, hasLength(1));
  });

  testWidgets('a cut folder pasted into itself stays cut and says why', (
    tester,
  ) async {
    final service = await boot(
      tester,
      extra: (service) async {
        await service.createFolder('親');
      },
    );
    await tester.longPress(card('親'));
    await settle(tester);
    await tester.tap(find.byTooltip('切り取り'));
    await settle(tester);
    expect(snackText(tester), contains('1件を切り取りました'));
    // 切り取った項目は薄く表示される。
    expect(
      find.ancestor(of: card('親'), matching: find.byType(Opacity)),
      findsOneWidget,
    );
    await tester.tap(card('親'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    expect(snackText(tester), contains('自分自身やその中へは移動できない'));
    expect(service.folders.single.parentFolderId, isNull);
    // まだ切り取ったままなので、別の場所へ貼り付けられる。
    expect(find.byKey(const Key('homeCrossTabPasteButton')), findsOneWidget);
  });

  testWidgets('pasting a copy of a work that was trashed says so', (
    tester,
  ) async {
    final service = await boot(tester, names: ['apple', 'banana']);
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('コピー'));
    await settle(tester);
    expect(snackText(tester), contains('1件をコピーしました'));
    await tester.runAsync(
      () => service.deleteProject(
        service.projects.firstWhere((p) => p.name == 'apple').id,
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    expect(
      snackText(tester),
      lookupAppLocalizations(const Locale('ja')).homePasteSkippedMissing(1),
    );
    expect(service.projects.map((p) => p.name), ['banana']);
  });

  testWidgets('a pasted copy gets its own materials and thumbnail', (
    tester,
  ) async {
    late String sourceId;
    final service = await boot(
      tester,
      extra: (service) async {
        final source = await service.createProject(
          name: 'apple',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        );
        sourceId = source.id;
        final materials = Directory(
          '${tempDir.path}/niarim/projects/$sourceId/Materials',
        )..createSync(recursive: true);
        File('${materials.path}/m1.png').writeAsBytesSync([1, 2, 3]);
        File(
          '${materials.path}/materials.json',
        ).writeAsStringSync('{"nextCounter":1,"materials":[]}');
        await service.generateAndSaveThumbnail(sourceId);
      },
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('コピー'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    final copy = service.projects.firstWhere((p) => p.id != sourceId);
    expect(copy.name, 'apple (コピー)');
    final copied = Directory(
      '${tempDir.path}/niarim/projects/${copy.id}/Materials',
    );
    expect(File('${copied.path}/m1.png').readAsBytesSync(), [1, 2, 3]);
    expect(File('${copied.path}/materials.json').existsSync(), isTrue);
    // サムネイルは複製元と別のファイル（複製元を消しても残る）。
    final original = service.projects.firstWhere((p) => p.id == sourceId);
    expect(copy.thumbnailPath, isNotNull);
    expect(copy.thumbnailPath, isNot(original.thumbnailPath));
    expect(copy.thumbnailPath, contains(copy.id));
    expect(File(copy.thumbnailPath!).existsSync(), isTrue);
  });

  testWidgets('pasting the same copy again numbers the new copies', (
    tester,
  ) async {
    final service = await boot(
      tester,
      extra: (service) => service.createProject(
        name: 'apple',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      ),
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('コピー'));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
      await settleIo(tester);
    }
    expect(service.projects.map((p) => p.name).toSet(), {
      'apple',
      'apple (コピー)',
      'apple (コピー 2)',
      'apple (コピー 3)',
    });
  });

  testWidgets(
    'cut and paste renames a folder that collides in the destination',
    (tester) async {
      final service = await boot(
        tester,
        extra: (service) async {
          final destination = await service.createFolder('Storyboards');
          await service.createFolder('Episode 1');
          await service.createFolder(
            'Episode 1',
            parentFolderId: destination.id,
          );
        },
      );
      final moved = service.folders.singleWhere(
        (folder) => folder.name == 'Episode 1' && folder.parentFolderId == null,
      );
      final destination = service.folders.singleWhere(
        (folder) => folder.name == 'Storyboards',
      );

      await tester.longPress(card('Episode 1'));
      await settle(tester);
      await tester.tap(find.byTooltip('切り取り'));
      await settle(tester);
      await tester.tap(card('Storyboards'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
      await settleIo(tester);

      expect(card('Episode 1'), findsOneWidget);
      expect(card('Episode 1 (2)'), findsOneWidget);
      final movedFolder = service.folders.singleWhere((f) => f.id == moved.id);
      expect(movedFolder.parentFolderId, destination.id);
      expect(movedFolder.name, 'Episode 1 (2)');
    },
  );

  testWidgets('the detail screen move sheet scrolls to every folder', (
    tester,
  ) async {
    final service = await boot(
      tester,
      names: ['apple'],
      size: const Size(360, 760),
      extra: (service) async {
        final parent = await service.createFolder('まとめ');
        for (var i = 1; i <= 30; i++) {
          await service.createFolder('F$i', parentFolderId: parent.id);
        }
      },
    );
    await tester.tap(card('apple'));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(ProjectDetailScreen),
        matching: find.byIcon(Icons.more_vert),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('フォルダへ移動').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    final last = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('F30'),
    );
    await tester.scrollUntilVisible(
      last,
      200,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(last);
    await settleIo(tester);
    final folder = service.folders.firstWhere((f) => f.name == 'F30');
    expect(service.projects.single.folderId, folder.id);
  });

  testWidgets('right-clicking a card opens its menu', (tester) async {
    await loadAppFonts(tester);
    await boot(tester, names: ['apple']);
    await tester.tap(card('apple'), buttons: kSecondaryMouseButton);
    await settle(tester);
    expect(find.text('名前変更'), findsOneWidget);
    expect(find.text('ゴミ箱へ移動'), findsOneWidget);
    await captureClipboardScreen(tester, '24_project_right_click_menu');
    await tester.tap(find.text('名前変更'));
    await settle(tester);
    expect(find.byType(NameEntryDialog), findsOneWidget);
  });

  testWidgets('Escape ends selection', (tester) async {
    await boot(tester, names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    expect(find.text('1件選択中'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('1件選択中'), findsNothing);
  });

  testWidgets('names must not be blank; Enter renames; a double tap makes one '
      'folder', (tester) async {
    final service = await boot(tester, names: ['apple']);
    await tester.tap(card('apple'), buttons: kSecondaryMouseButton);
    await settle(tester);
    await tester.tap(find.text('名前変更'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    final change = find.widgetWithText(FilledButton, '変更');
    expect(tester.widget<FilledButton>(change).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '  りんご  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(service.projects.single.name, 'りんご');

    var created = 0;
    final context = tester.element(find.byType(ProjectListWidget));
    showCreateFolderNameDialog(context, (name) async {
      created++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'シリーズ');
    await tester.pump();
    final create = find.widgetWithText(FilledButton, '作成');
    await tester.tap(create);
    await tester.tap(create, warnIfMissed: false);
    await settle(tester);
    expect(created, 1);
  });

  testWidgets('moving one work to the trash from its menu can be undone', (
    tester,
  ) async {
    final service = await boot(tester, names: ['apple']);
    await tester.tap(card('apple'), buttons: kSecondaryMouseButton);
    await settle(tester);
    await tester.tap(find.text('ゴミ箱へ移動'));
    // The menu starts an acknowledged asynchronous save; a few fake frames
    // cannot prove the project has reached persistent Trash.
    await waitFor(
      tester,
      () => service.projects.isEmpty && snackText(tester) == '1件をゴミ箱へ移動しました',
    );
    expect(service.projects, isEmpty);
    expect(snackText(tester), '1件をゴミ箱へ移動しました');
    await tester.tap(find.text('元に戻す'));
    await waitFor(tester, () => service.projects.isNotEmpty);
    expect(service.projects.single.name, 'apple');
    expect(service.scenesOf(service.projects.single.id), isNotEmpty);
    expect(card('apple'), findsOneWidget);
  });

  testWidgets('the undo bar goes away by itself', (tester) async {
    await boot(tester, names: ['apple']);
    await tester.tap(card('apple'), buttons: kSecondaryMouseButton);
    await settle(tester);
    await tester.tap(find.text('ゴミ箱へ移動'));
    await waitFor(tester, () => find.text('元に戻す').evaluate().isNotEmpty);
    expect(find.text('元に戻す'), findsOneWidget);
    // 操作ボタン付きのSnackBarは既定では消えず、次の画面のツールバーに
    // 重なり続けた。出てくる動きが終わってから、消えるまでの時間を数える。
    await settle(tester);
    await tester.pump(const Duration(seconds: 7));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('undo puts a work back at the top when its folder is gone', (
    tester,
  ) async {
    late String folderId;
    final service = await boot(
      tester,
      extra: (service) async {
        folderId = (await service.createFolder('箱')).id;
        final project = await service.createProject(
          name: 'apple',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
        );
        await service.moveToFolder(project.id, folderId);
      },
    );
    final id = service.projects.single.id;
    await tester.tap(card('箱'));
    await settle(tester);
    await tester.tap(card('apple'), buttons: kSecondaryMouseButton);
    await settle(tester);
    await tester.tap(find.text('ゴミ箱へ移動'));
    // Complete the Trash save before deleting the original folder. Deleting
    // while the project save is still queued can deadlock this widget test.
    await waitFor(
      tester,
      () => service.projects.isEmpty && find.text('元に戻す').evaluate().isNotEmpty,
    );
    final deleted = service.deleteFolder(folderId);
    await waitFor(tester, () => !service.folders.any((f) => f.id == folderId));
    // Fail with a useful assertion instead of waiting forever for a blocked
    // project/folder save queue.
    expect(service.folders.any((f) => f.id == folderId), isFalse);
    await tester.runAsync(() => deleted);
    await tester.tap(find.text('元に戻す'));
    await waitFor(tester, () => service.projects.isNotEmpty);
    expect(service.projects.single.folderId, isNull);
    // 一番上の一覧に出る（消えたフォルダを指したままだと検索でしか
    // 見つからなかった）。
    await tester.tap(find.byIcon(Icons.home).first);
    await settle(tester);
    expect(card('apple'), findsOneWidget);
    expect(service.projects.single.id, id);
  });

  testWidgets('the selection bar is one line when it fits', (tester) async {
    await boot(tester, size: const Size(1280, 800), names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    final selectAll = tester.getCenter(find.text('全選択'));
    final delete = tester.getCenter(find.byTooltip('ゴミ箱へ移動'));
    // 同じ行の左端と右端（以前はどの幅でも2行で、左上と右下に分かれた）。
    // PC幅では左にナビレール（96px）があるので、左端はその右から数える。
    expect(delete.dy, moreOrLessEquals(selectAll.dy, epsilon: 1));
    final railRight = tester.getRect(find.byKey(const Key('pcNavRail'))).right;
    expect(selectAll.dx - railRight, lessThan(200));
    expect(delete.dx, greaterThan(1100));
  });

  testWidgets('on a phone the bar stays on one line without bulk favorites', (
    tester,
  ) async {
    await boot(tester, size: const Size(390, 844), names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    final selectAll = tester.getCenter(find.text('全選択'));
    final delete = tester.getCenter(find.byTooltip('ゴミ箱へ移動'));
    // 1行のまま、全選択は左、ゴミ箱は右。
    expect(delete.dy, moreOrLessEquals(selectAll.dy, epsilon: 1));
    expect(selectAll.dx, lessThan(80));
    expect(delete.dx, greaterThan(330));
    // お気に入りは一括では付け外ししない（各項目のメニューから）。
    expect(find.byTooltip('お気に入りに登録'), findsNothing);
    expect(find.byTooltip('お気に入りを解除'), findsNothing);
    // 収まる幅では全選択・全解除は文字のまま。
    expect(find.byIcon(Icons.select_all), findsNothing);
    expect(find.byIcon(Icons.deselect), findsNothing);
  });

  // 仏語の「Tout sélectionner」「Tout désélectionner」はどちらも「Tou…」、
  // 韓国語の「전체 선택」「전체 선택 해제」はどちらも「전체 …」と同じに
  // 省略され、2つのボタンを見分けられなかった。省略されるほど狭いときは
  // 2つともアイコンにする（全文はツールチップ）。
  for (final language in const ['fr', 'ko']) {
    testWidgets('at 320px in $language, select and deselect become icons', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        'first_launch': false,
        'home.projectViewMode.v1': 'medium',
        'language': language,
      });
      final l10n = lookupAppLocalizations(Locale(language));
      await boot(tester, size: const Size(320, 700), names: ['apple', 'pear']);
      await tester.longPress(card('apple'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.homeSelectionAllSelect), findsNothing);
      expect(find.text(l10n.homeSelectionAllDeselect), findsNothing);
      final selectAll = find.byTooltip(l10n.homeSelectionAllSelect);
      final deselectAll = find.byTooltip(l10n.homeSelectionAllDeselect);
      expect(
        find.descendant(of: selectAll, matching: find.byIcon(Icons.select_all)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: deselectAll, matching: find.byIcon(Icons.deselect)),
        findsOneWidget,
      );
      // 押せば今までどおり全選択・全解除になる。
      await tester.tap(selectAll);
      await settle(tester);
      expect(find.byTooltip(l10n.homeSelectionCount(2)), findsOneWidget);
      await tester.tap(deselectAll);
      await settle(tester);
      expect(find.byIcon(Icons.content_cut), findsNothing);
    });
  }

  testWidgets('Ctrl+C copies a folder with its contents', (tester) async {
    final service = await boot(
      tester,
      names: ['apple', 'banana'],
      extra: (service) async {
        final box = await service.createFolder('箱');
        await service.moveToFolder(
          service.projects.firstWhere((p) => p.name == 'banana').id,
          box.id,
        );
      },
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(card('箱'));
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(snackText(tester), contains('2件をコピーしました'));
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    await settleIo(tester);
    expect(service.folders.map((f) => f.name).toSet(), {'箱', '箱 (コピー)'});
    final copy = service.folders.firstWhere((f) => f.name == '箱 (コピー)');
    expect(copy.parentFolderId, isNull);
    final inside = service.projects.where((p) => p.folderId == copy.id);
    expect(inside.map((p) => p.name), ['banana']);
    expect(service.scenesOf(inside.single.id), isNotEmpty);
    expect(card('apple (コピー)'), findsOneWidget);
    // コピーは貼り付けた後も残る（もう一度貼ると番号が付く）。
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    await settleIo(tester);
    expect(service.folders.where((f) => f.name == '箱 (コピー 2)'), hasLength(1));
  });

  testWidgets('incompatible tab paste explains why and leaves project intact', (
    tester,
  ) async {
    await loadAppFonts(tester);
    final service = await boot(tester, names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('home_tab_1')));
    await settleIo(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settle(tester);
    expect(find.byKey(const Key('homePasteRestrictionDialog')), findsOneWidget);
    expect(find.textContaining('形式の違うタブ・区分へは貼り付けられません'), findsOneWidget);
    await captureClipboardScreen(tester, '09_project_cross_format_restriction');
    expect(service.projects.where((p) => p.name == 'apple'), hasLength(1));
    await tester.tap(
      find.byType(AlertDialog).evaluate().isNotEmpty
          ? find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextButton),
            )
          : find.byType(TextButton).first,
    );
    await settle(tester);
    expect(service.trash, isEmpty);
  });

  testWidgets('pasting a project to Trash requires confirmation and '
      'shows the configured retention period', (tester) async {
    await loadAppFonts(tester);
    final service = await boot(tester, names: ['apple']);
    final appleId = service.projects.single.id;
    final context = tester.element(find.byType(ProjectListWidget));
    await tester.runAsync(
      () => context.read<SettingsService>().setTrashAutoDelete(30),
    );
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('home_tab_3')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settle(tester);
    expect(find.byKey(const Key('homePasteToTrashDialog')), findsOneWidget);
    expect(find.textContaining('以下の作品・フォルダをゴミ箱へ移動しますか'), findsOneWidget);
    expect(find.textContaining('30日後に完全削除'), findsOneWidget);
    await captureClipboardScreen(
      tester,
      '10_project_trash_30days_confirmation',
    );
    expect(service.trash, isEmpty);
    await tester.tap(find.byKey(const Key('homePasteTrashConfirmButton')));
    await settleIo(tester);
    expect(service.trash.map((p) => p.id), contains(appleId));
    await captureClipboardScreen(tester, '11_project_in_trash');
    await tester.tap(find.byKey(ValueKey('trashCopyProject_$appleId')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('home_tab_0')));
    await settleIo(tester);
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settle(tester);
    expect(find.byKey(const Key('homePasteRestoreDialog')), findsOneWidget);
    await captureClipboardScreen(tester, '12_project_restore_confirmation');
    await tester.tap(find.byKey(const Key('homePasteRestoreConfirmButton')));
    // Disk deserialization is asynchronous and can outlive a few pump frames.
    // Verify the *completed* restore instead of checking a fixed-delay race.
    await waitFor(
      tester,
      () => service.projects.any((project) => project.id == appleId),
    );
    expect(service.projects.map((p) => p.id), contains(appleId));
    await captureClipboardScreen(tester, '13_project_restored');
  });

  testWidgets('Escape closes the drawer before ending selection', (
    tester,
  ) async {
    await boot(tester, names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
    // メニューは右から開く。
    scaffold.openEndDrawer();
    await settle(tester);
    expect(scaffold.isEndDrawerOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(scaffold.isEndDrawerOpen, isFalse);
    expect(find.text('1件選択中'), findsOneWidget);
  });

  testWidgets('a cut can be cancelled; screen readers hear it is cut', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await boot(tester, names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('切り取り'));
    await settle(tester);
    // 読み上げが止まる、押せるカードの節に付く。
    expect(
      tester.getSemantics(card('apple')).parent,
      isSemantics(hint: '切り取り中（貼り付けを待っています）', hasTapAction: true),
    );
    // SnackBarの「元に戻す」でやめられる。
    await tester.tap(find.text('元に戻す'));
    await settle(tester);
    expect(find.byKey(const Key('homeCrossTabPasteButton')), findsNothing);
    expect(
      find.ancestor(of: card('apple'), matching: find.byType(Opacity)),
      findsNothing,
    );
    // Escでもやめられる。
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('切り取り'));
    await settle(tester);
    expect(find.byKey(const Key('homeCrossTabPasteButton')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byKey(const Key('homeCrossTabPasteButton')), findsNothing);
    handle.dispose();
  });

  testWidgets('a paste that fails part way says so and adds no copy', (
    tester,
  ) async {
    final service = await boot(tester, names: ['apple']);
    await tester.longPress(card('apple'));
    await settle(tester);
    await tester.tap(find.byTooltip('コピー'));
    await settle(tester);
    // 作品のフォルダが取れない状態にする。
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        throw PlatformException(code: 'gone');
      }
      return tempDir.path;
    });
    await tester.tap(find.byKey(const Key('homeCrossTabPasteButton')));
    await settleIo(tester);
    messenger.setMockMethodCallHandler(
      pathChannel,
      (call) async => tempDir.path,
    );
    expect(
      snackText(tester),
      lookupAppLocalizations(const Locale('ja')).homePasteSkippedFailed(1),
    );
    // 素材を写せないうちは、複製を一覧へ加えない。
    expect(service.projects, hasLength(1));
    // 貼り付けはもう一度できる。
    expect(find.byKey(const Key('homeCrossTabPasteButton')), findsOneWidget);
  });

  testWidgets('a name dialog that fails to save stays open', (tester) async {
    await boot(tester);
    final context = tester.element(find.byType(ProjectListWidget));
    var calls = 0;
    showCreateFolderNameDialog(context, (name) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (calls == 1) throw const FileSystemException('full');
    });
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'シリーズ');
    await tester.pump();
    final create = find.widgetWithText(FilledButton, '作成');
    await tester.tap(create);
    await tester.pump(const Duration(milliseconds: 10));
    // 保存中は作成を二度押せない。
    expect(tester.widget<FilledButton>(create).onPressed, isNull);
    await settle(tester);
    expect(find.byType(Dialog), findsOneWidget);
    // 失敗を伝え、打った名前は残る。
    expect(find.text('シリーズ'), findsOneWidget);
    expect(tester.widget<FilledButton>(create).onPressed, isNotNull);
    await tester.tap(create);
    await settle(tester);
    expect(calls, 2);
    expect(find.byType(Dialog), findsNothing);
    // ホームは閉じていない。
    expect(find.byType(ProjectListWidget), findsOneWidget);
  });
}
