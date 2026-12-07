// 複数フレームの削除は、件数の知らせと「取り消し」を出す（監査 F2）。
//
// 以前は削除ボタンが黙って消すだけで、気づかず保存すると復旧できな
// かった。削除は1手順の取り消しで戻るので、知らせのボタンからすぐ
// 戻せる（確認ダイアログは出さない）。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_frames_del_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settleIo(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('deleting selected frames shows a notice with undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final service = home.read<ProjectService>();
    late String id;
    late String sceneId;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '削除',
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      id = project.id;
      sceneId = service.scenesOf(id).first.id;
    });
    expect(service.frameCount(id, sceneId), 24);
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);

    // 「設定/編集」のメニューから複数選択に入る。
    await tester.tap(find.byIcon(Icons.settings));
    await settleIo(tester, 3);
    final item = find.text(l10n.canvasEditMenuFrameMultiSelect);
    await tester.scrollUntilVisible(
      item,
      120,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(item);
    await settleIo(tester, 3);
    expect(find.byKey(const ValueKey('frameMultiSelectBar')), findsOneWidget);

    // 全選択して1コマだけ外し、23コマを削除する。
    // 幅が足りないときは札の行が文字なしの絵だけの行になる（削除のボタンと
    // 同じ）ので、文字がなければ絵の方を押す。
    final selectAllText = find.text(l10n.canvasSelectAllButton);
    await tester.tap(
      selectAllText.evaluate().isNotEmpty
          ? selectAllText
          : find.descendant(
              of: find.byKey(const ValueKey('frameMultiSelectBar')),
              matching: find.byIcon(Icons.select_all),
            ),
    );
    await settleIo(tester, 2);
    expect(find.text(l10n.canvasFrameSelectedCount(24, 24)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('frameStripCell0')));
    await settleIo(tester, 2);
    expect(find.text(l10n.canvasFrameSelectedCount(23, 24)), findsOneWidget);
    final deleteButton = find.byKey(const ValueKey('frameMultiSelectDelete'));
    await tester.tap(
      deleteButton.evaluate().isNotEmpty
          ? deleteButton
          : find.byKey(const ValueKey('frameMultiSelectDeleteIcon')),
    );
    await settleIo(tester, 3);

    // 件数の知らせが出て、1コマだけ残る。
    expect(find.text(l10n.canvasFramesDeletedNotice(23)), findsOneWidget);
    expect(service.frameCount(id, sceneId), 1);

    // 知らせの「取り消し」で24コマに戻る。
    await tester.tap(find.text(l10n.commonUndo));
    await settleIo(tester, 3);
    expect(service.frameCount(id, sceneId), 24);
    expect(tester.takeException(), isNull);
  });
}
