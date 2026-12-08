// 画面端の初回タップで、ダブルタップ専用ゾーンの知らせが出る（監査 F1）。
//
// 端の32pxはダブルタップで前後のコマへ移る専用ゾーンのため、1回目の
// タップでは描けない。何も起きないように見えるので、初回だけその旨を
// 知らせる。2回目以降は出さない。
import 'dart:io';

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

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('niarim_canvas_edge_');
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

  /// [finder] に合う部品が木から消えるまで進める。固定の時間だけ進めるの
  /// ではなく、消えたことを確かめてから戻る（`app_toast_messenger_test.dart`
  /// の `timeUntilGone` と同じ形）。閉じる動き（知らせは 400ms かけて
  /// 薄くなる）の始まりが何フレーム遅れても、消えるまで待つので遅い CI
  /// でも大丈夫。[timeout] までに消えなければ失敗させる。3秒は、知らせが
  /// 時間切れで勝手に消える約 4.2 秒より短いので、「閉じる」が当たらな
  /// かったのを時間切れでごまかさない。
  Future<void> waitUntilGone(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    const step = Duration(milliseconds: 100);
    var waited = Duration.zero;
    while (finder.evaluate().isNotEmpty) {
      if (waited >= timeout) {
        fail('widget did not disappear within $timeout: $finder');
      }
      await tester.pump(step);
      waited += step;
    }
  }

  Future<void> openCanvas(WidgetTester tester) async {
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
        name: '端',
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
  }

  const hint = '画面の端をダブルタップすると、前後のコマへ移動します';

  testWidgets('edge tap shows the double-tap hint once', (tester) async {
    await openCanvas(tester);
    // 画面左端（ダブルタップ専用ゾーン）を1回押す。
    await tester.tapAt(const Offset(10, 422));
    await tester.pump();
    expect(find.text(hint), findsOneWidget);
    // 閉じて、ダブルタップ判定の窓（350ms）を実時間で過ぎてから
    // もう一度押しても、知らせは出ない。
    // SnackBar は出始め（250ms）に高さ 0 から広がるため、開いた直後の
    // pump では「閉じる」が切り抜かれて当たらない。入りきるまで進める。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('閉じる'));
    // 「閉じる」で知らせは 400ms かけて薄くなってから木から外れる。
    // 固定の 500ms だけ進めても、閉じる動きの始まりが1フレーム遅れると
    // まだ見つかってしまう（#1130 shard 0）。消えたことを確かめるまで進める。
    await waitUntilGone(tester, find.text(hint));
    await tester.pump();
    expect(find.text(hint), findsNothing);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.tapAt(const Offset(10, 422));
    await tester.pump();
    expect(find.text(hint), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
