// 文字入力ダイアログは枠外タップで閉じない（監査 F3）。
//
// 入力途中で枠外を触ると、打った文字が確認なしに消えてしまっていた。
// キャンセルはダイアログ内の「キャンセル」ボタンから行う。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_canvas_text_');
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

  Future<Rect> openCanvas(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settleIo(tester, 4);
    final home = tester.element(find.byType(HomeScreen));
    final service = home.read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: '文字',
        fps: 2,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      );
      id = project.id;
    });
    appRouter.push('/canvas/$id');
    await settleIo(tester, 10);
    expect(find.byType(CanvasScreen), findsOneWidget);
    return canvasPaperBox(tester);
  }

  /// The canvas pixel at the work's (x, y) on screen.
  Offset onCanvas(Rect area, double x, double y) {
    final scale = area.width / 320 < area.height / 180
        ? area.width / 320
        : area.height / 180;
    final origin = area.center - Offset(160 * scale, 90 * scale);
    return origin + Offset(x * scale, y * scale);
  }

  testWidgets('tapping outside the text input dialog does not close it', (
    tester,
  ) async {
    final area = await openCanvas(tester);
    // ツールバーを横に送って文字ツールを画面内へ出してから選ぶ。
    final textTool = find.byIcon(Icons.text_fields).first;
    await tester.ensureVisible(textTool);
    await tester.pump();
    await tester.tap(textTool);
    await settleIo(tester, 2);
    // 何もない所を押して新規入力のダイアログを開く。
    // 紙の真ん中を押す（端の32pxはダブルタップ専用ゾーンで、テキスト用の
    // 押下がそこへ吸われて対話が出ない）。
    await tester.tapAt(onCanvas(area, 160, 90));
    await settleIo(tester, 4);
    expect(find.text('テキスト入力'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'あいう');
    await tester.pump();
    // ダイアログの外（画面左上）を押しても閉じない。
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(find.text('テキスト入力'), findsOneWidget);
    expect(find.text('あいう'), findsOneWidget);
    // 「キャンセル」では閉じる。閉じる動き（150ms）が終わってから木から
    // 外れるまで進める（200ms だけだと、閉じきった直後の1フレームが
    // まだで、題が見つかってしまう）。
    await tester.tap(find.text('キャンセル'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('テキスト入力'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
