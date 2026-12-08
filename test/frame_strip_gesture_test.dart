import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/editable_slider_value.dart';
import 'package:niarim/screens/canvas/widgets/frame_strip_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FrameStripTestAccount implements GoogleSignInAccount {
  @override
  String get id => 'frame-strip-test';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FrameStripTestAuth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _FrameStripTestAccount();
}

/// キャンバス下部のフレーム一覧（[FrameStripWidget]）の独自ジェスチャーを
/// 検証する。
///
/// 28章では長く「タップで現在地が移動するか」「スワイプ後に中央の現在
/// フレーム枠へ自動吸着するか」を**実機でしか確認できない項目**として
/// 挙げていたが、どちらもウィジェットテストで駆動・検証できる：
/// - タップ →`onFrameSelected`へ渡るindex
/// - ドラッグして離す →`ScrollEndNotification`を受けた
///   `_handleScrollEnd`が最寄りのコマへ吸着し、そのindexを通知する
/// - `currentFrame`が変わったとき →`_scrollToCurrent`がそのコマを
///   ビューポート中央へ寄せる
///
/// 実機でしか分からないのは「指の感触」だけで、上記の配線・計算は
/// ここで機械的に守れる。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// フレーム一覧のコマ幅。
  ///
  /// **実装のソースから読む**。ここへ数値を直書きすると、コマ幅を変えた
  /// ときにテストだけが古い値のまま落ちる（実際に上流の
  /// 「ui: standardize canvas frame cells at 50x50」で48→50へ変わり、
  /// 192を期待して200が返る形で落ちた）。吸着の計算はコマ幅に比例するので、
  /// 値そのものではなく「コマ幅の整数倍に吸着すること」を検証したい。
  final itemExtent = double.parse(
    RegExp(r'static const double _phoneItemExtent = ([0-9.]+)')
        .firstMatch(
          File(
            'lib/screens/canvas/widgets/frame_strip_widget.dart',
          ).readAsStringSync(),
        )!
        .group(1)!,
  );

  /// path_providerのモック（ProjectServiceが保存でディスクを触るため）。
  void mockPathProvider() {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final tempDir = Directory.systemTemp.createTempSync('niarim_frame_strip_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => tempDir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
  }

  /// フレーム一覧だけを載せた最小の画面を組み立てる。
  /// [selected]には`onFrameSelected`で通知されたindexが積まれる。
  ///
  /// 画面幅を広く取っているのは、`SliverMultiBoxAdaptorElement`が
  /// **描画範囲内の子だけ**をonstage扱いにするため（キャッシュ範囲に
  /// あるだけのコマは`find.byKey`から見えない）。全コマと末尾の
  /// 「＋」セルが同時に描画される幅にしておく。
  Future<({String projectId, String sceneId, List<int> selected})> pumpStrip(
    WidgetTester tester, {
    int frameCount = 10,
    int currentFrame = 0,
    int durationSeconds = 1,
    double screenWidth = 1400,
    double screenHeight = 320,
    bool desktopMode = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    mockPathProvider();
    tester.view.physicalSize = Size(screenWidth, screenHeight);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = await tester.runAsync(buildAppProviders);
    final selected = <int>[];

    // まずProviderだけを立ち上げ、そのcontextからProjectServiceを取って
    // テスト用プロジェクト（＝フレーム）を作る。フレーム一覧はフレーム数を
    // Serviceから読むため、先に用意しておく必要がある。
    // なお`MultiProvider`自身のElementは、それが差し込むProviderより
    // **上**にいるため`context.read`が失敗する。必ず子孫のcontextを使う。
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const SizedBox.shrink()),
    );
    final ps = tester.element(find.byType(SizedBox)).read<ProjectService>();
    final project = await tester.runAsync(
      () => ps.createProject(
        name: 'frame-strip-test',
        // fps×秒数がフレーム数になる。
        fps: frameCount,
        durationSeconds: durationSeconds,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 64,
      ),
    );
    final projectId = project!.id;
    final sceneId = ps.scenesOf(projectId).first.id;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: _StripHost(
                projectId: projectId,
                sceneId: sceneId,
                initialFrame: currentFrame,
                onSelected: selected.add,
                desktopMode: desktopMode,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    return (projectId: projectId, sceneId: sceneId, selected: selected);
  }

  for (final (desktopMode, cellSize, stripHeight) in [
    (true, 44.0, 50.0),
    (false, 50.0, 56.0),
  ]) {
    testWidgets(
      '${desktopMode ? 'PC' : 'phone'} frame strip uses its intended thumbnail density',
      (tester) async {
        await pumpStrip(tester, screenWidth: 1280, desktopMode: desktopMode);
        expect(
          tester.getSize(find.byType(FrameStripWidget)).height,
          stripHeight,
        );
        expect(
          tester.getSize(
            find.byKey(const ValueKey('canvasCurrentFrameOutline')),
          ),
          Size(cellSize, cellSize),
        );
        final frameCell = find.byKey(const ValueKey('frameStripCell0'));
        final frameVisual = find
            .descendant(of: frameCell, matching: find.byType(DecoratedBox))
            .first;
        expect(tester.getSize(frameVisual), Size(cellSize, cellSize));
        final addCell = find.byKey(const ValueKey('frameStripAddCell'));
        final addVisual = find
            .descendant(of: addCell, matching: find.byType(DecoratedBox))
            .first;
        expect(tester.getSize(addVisual), Size(cellSize, cellSize));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (desktopMode, expectedHeight) in [
    (true, 40.0),
    (false, 56.0),
  ]) {
    testWidgets(
      '${desktopMode ? 'PC' : 'phone'} frame context menu uses matching row density',
      (tester) async {
        await pumpStrip(
          tester,
          screenWidth: 1280,
          desktopMode: desktopMode,
        );
        await tester.longPress(
          find.byKey(const ValueKey('frameStripCell1')),
        );
        await tester.pumpAndSettle();

        for (final key in [
          const Key('frameStripMenuDuplicate'),
          const Key('frameStripMenuDelete'),
          const Key('frameStripMenuHold'),
        ]) {
          final item = find.byKey(key);
          expect(item, findsOneWidget, reason: key.toString());
          expect(
            tester.getSize(item).height,
            expectedHeight,
            reason: 'menu row $key',
          );
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final size in [const Size(1280, 800), const Size(360, 640)]) {
    testWidgets('frame hold dialog fits its controls at $size', (tester) async {
      final strip = await pumpStrip(
        tester,
        screenWidth: size.width,
        screenHeight: size.height,
      );
      final context = tester.element(find.byType(FrameStripWidget));
      final projects = context.read<ProjectService>();
      final undo = context.read<UndoManager>();
      final l10n = AppLocalizations.of(context)!;
      final frame = find.byKey(const ValueKey('frameStripCell1'));
      // 長押しはメニュー（複製・削除・保持セル数）。保持セル数を選ぶ。
      await tester.longPress(frame);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('frameStripMenuHold')));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(find.text(l10n.frameStripHoldDialogTitle(2)), findsOneWidget);
      final card = find.descendant(
        of: dialog,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.type == MaterialType.card,
        ),
      );
      // The dialog holds the count and the two ways (shift / overwrite) on
      // the screen, its buttons included.
      expect(tester.getSize(card).height, lessThan(size.height));
      expect(
        tester.getRect(find.widgetWithText(FilledButton, l10n.commonOk)).bottom,
        lessThanOrEqualTo(size.height),
      );
      expect(find.text(l10n.frameStripHoldShiftTitle), findsOneWidget);
      expect(find.text(l10n.frameStripHoldOverwriteTitle), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.commonIncrease));
      await tester.pump();
      expect(
        find.descendant(of: dialog, matching: find.text('2')),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.commonOk));
      await tester.pumpAndSettle();
      expect(projects.frameHold(strip.projectId, strip.sceneId, 1), 2);
      undo.undo(projectId: strip.projectId);
      await tester.pumpAndSettle();
      expect(projects.frameHold(strip.projectId, strip.sceneId, 1), 1);
      expect(tester.takeException(), isNull);
    });
  }

  /// フレーム一覧のスクロール位置（`_scrollController.offset`相当）。
  double stripOffset(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  for (final screenWidth in [390.0, 1440.0]) {
    testWidgets('the current frame is centered at screen width $screenWidth', (
      tester,
    ) async {
      await pumpStrip(tester, currentFrame: 2, screenWidth: screenWidth);
      final cell = find.byKey(const ValueKey('frameStripCell2'));
      expect(tester.getCenter(cell).dx, closeTo(screenWidth / 2, .5));
      expect(
        find.byKey(const ValueKey('frameStripTimelineButton')),
        findsNothing,
      );

      final last = find.byKey(const ValueKey('frameStripCell4'));
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(tester.getCenter(last).dx, closeTo(screenWidth / 2, .5));
    });
  }

  testWidgets('コマをタップすると、そのコマのindexが現在フレームとして通知される', (tester) async {
    final ctx = await pumpStrip(tester, frameCount: 10);

    // 先頭が中央に来ている状態から、右隣（index 1）をタップする。
    final cell1 = find.byKey(const ValueKey('frameStripCell1'));
    expect(cell1, findsOneWidget);
    await tester.tap(cell1);
    await tester.pump();

    expect(ctx.selected, [1]);
  });

  testWidgets('現在フレームが変わると、そのコマがビューポート中央へ寄る（吸着表示）', (tester) async {
    await pumpStrip(tester, frameCount: 10);
    expect(stripOffset(tester), 0.0, reason: '先頭フレームでは左端（＝中央寄せ）');

    await tester.tap(find.byKey(const ValueKey('frameStripCell4')));
    await tester.pumpAndSettle();

    expect(stripOffset(tester), closeTo(4 * itemExtent, 0.5));
  });

  testWidgets('スワイプして離すと、最寄りのコマへ吸着してそのindexが通知される', (tester) async {
    final ctx = await pumpStrip(tester, frameCount: 10);
    expect(stripOffset(tester), 0.0);

    // 指を離す位置をコマ境界からわざと外す。実際にどれだけ動いたかは
    // タッチスロップの扱いで変わるので、「離した時点の位置」を読んでから
    // 期待値を組み立てる（＝吸着の計算そのものを検証する）。
    // 最初の1回はタッチスロップの消化に使われ、スクロールへは効かない
    // （`DragStartBehavior.start`が受理時点を起点に取り直すため）ので、
    // スロップ用と本番用の2回に分けて動かす。
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(FrameStripWidget)),
    );
    await gesture.moveBy(const Offset(-kDragSlopDefault, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-125, 0));
    await tester.pump();
    final released = stripOffset(tester);
    expect(
      released % itemExtent,
      isNot(closeTo(0, 1)),
      reason: '中途半端な位置で離さないと吸着を検証できない',
    );
    final expectedIndex = (released / itemExtent).round();
    expect(ctx.selected.last, expectedIndex);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(ctx.selected, isNotEmpty, reason: 'ドラッグ後に離した時点で最寄りのコマが通知されるはず');
    expect(ctx.selected.last, expectedIndex);
    // 通知を受けた側がcurrentFrameを更新した結果、位置もそのコマへ揃う。
    expect(stripOffset(tester), closeTo(expectedIndex * itemExtent, 0.5));
  });

  testWidgets('Shift+wheel selects and centers the nearest frame', (
    tester,
  ) async {
    final strip = await pumpStrip(tester);
    final position = tester.getCenter(find.byType(FrameStripWidget));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    for (var i = 0; i < 6; i++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          kind: PointerDeviceKind.mouse,
          position: position,
          scrollDelta: Offset(0, itemExtent / 3),
        ),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(strip.selected, [1, 2]);
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pumpAndSettle();
    expect(strip.selected, [1, 2]);
    expect(stripOffset(tester), closeTo(2 * itemExtent, 0.5));
  });

  testWidgets('five frames added at once can be undone and redone together', (
    tester,
  ) async {
    final strip = await pumpStrip(tester, frameCount: 3);
    final context = tester.element(find.byType(FrameStripWidget));
    final projects = context.read<ProjectService>();
    final undo = context.read<UndoManager>();
    final l10n = AppLocalizations.of(context)!;
    final initialUndoCount = undo.undoCount;
    int frames() => projects.frameCount(strip.projectId, strip.sceneId);

    await tester.longPress(find.byKey(const ValueKey('frameStripAddCell')));
    await tester.pumpAndSettle();
    // The count is typed by tapping it (the app's one slider layout).
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('frameStripBulkAddCount')),
        matching: find.byType(EditableSliderValue),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.commonOk));
    await tester.pumpAndSettle();
    expect(frames(), 8);
    expect(undo.undoCount, initialUndoCount + 1);
    undo.undo(projectId: strip.projectId);
    await tester.pumpAndSettle();
    expect(frames(), 3);
    undo.redo(projectId: strip.projectId);
    await tester.pumpAndSettle();
    expect(frames(), 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最大尺の単品特典がある間だけ90秒からフレームを増やせる', (tester) async {
    final ctx = await pumpStrip(
      tester,
      frameCount: 1,
      durationSeconds: 90,
      currentFrame: 89,
    );
    final element = tester.element(find.byType(FrameStripWidget));
    final project = element.read<ProjectService>();
    final premium = element.read<PremiumService>();
    final auth = _FrameStripTestAuth();
    addTearDown(auth.dispose);
    premium.bindGoogleAuth(auth);

    void setEnd(DateTime end) {
      premium.applyServerCoinBenefitEntitlements([
        {
          'feature': PremiumFeature.unlimitedDuration.name,
          'status': 'active',
          'expiresAtEpochMs': end.millisecondsSinceEpoch,
        },
      ], accountId: auth.account.id);
    }

    setEnd(DateTime.now().add(const Duration(minutes: 1)));
    final addCell = find.byKey(const ValueKey('frameStripAddCell'));
    await tester.tap(addCell);
    await tester.pump();
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 91);

    setEnd(DateTime.now().subtract(const Duration(seconds: 1)));
    await tester.tap(addCell);
    await tester.pumpAndSettle();
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 91);
    final l10n = AppLocalizations.of(element)!;
    expect(find.text(l10n.premiumBannerMembershipDetails), findsOneWidget);
    expect(find.text(l10n.premiumBannerBenefitDetails), findsOneWidget);
    final close = find.text(l10n.commonClose);
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text(l10n.premiumBannerMembershipDetails), findsNothing);

    final undo = element.read<UndoManager>();
    final frames = project.scenesOf(ctx.projectId).first.frames;
    final layerId = frames[0].layers.first.id;
    final tileManager = project.tileManagerOf(ctx.projectId);
    final removedKey = project.tileKeyFor(
      ctx.projectId,
      ctx.sceneId,
      0,
      layerId,
    );
    final neighborKey = project.tileKeyFor(
      ctx.projectId,
      ctx.sceneId,
      1,
      layerId,
    );
    tileManager.setPixel(
      tileManager.getOrCreateTile(removedKey, 0, 0),
      0,
      0,
      255,
      0,
      0,
      255,
    );
    tileManager.setPixel(
      tileManager.getOrCreateTile(neighborKey, 0, 0),
      0,
      0,
      0,
      255,
      0,
      255,
    );

    project.removeFrame(ctx.projectId, ctx.sceneId, 0);
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 90);
    expect(tileManager.exportAll()[removedKey]!.values.first.take(4), [
      0,
      255,
      0,
      255,
    ]);
    undo.undo();
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 91);
    expect(tileManager.exportAll()[removedKey]!.values.first.take(4), [
      255,
      0,
      0,
      255,
    ]);
    expect(tileManager.exportAll()[neighborKey]!.values.first.take(4), [
      0,
      255,
      0,
      255,
    ]);
    expect(find.byType(AlertDialog), findsNothing);
    undo.redo();
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 90);
    undo.undo();
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 91);
    project.reorderFrames(ctx.projectId, ctx.sceneId, [
      ...List<int>.generate(90, (i) => i + 1),
      0,
    ]);
    expect(undo.canRedo, isFalse);
    undo.undo(); // Undo the reorder, then the restored frame is back at index 0.
    expect(project.frameCount(ctx.projectId, ctx.sceneId), 91);
    expect(tileManager.exportAll()[removedKey]!.values.first.take(4), [
      255,
      0,
      0,
      255,
    ]);
    undo.redo();
    expect(tileManager.exportAll()[removedKey]!.values.first.take(4), [
      0,
      255,
      0,
      255,
    ]);
    premium.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('末尾の「＋」セルをタップするとフレームが1コマ増える', (tester) async {
    final ctx = await pumpStrip(tester, frameCount: 6);
    final ps = tester
        .element(find.byType(FrameStripWidget))
        .read<ProjectService>();
    final before = ps.frameCount(ctx.projectId, ctx.sceneId);

    final addCell = find.byKey(const ValueKey('frameStripAddCell'));
    expect(addCell, findsOneWidget);
    await tester.tap(addCell);
    await tester.pump();

    expect(ps.frameCount(ctx.projectId, ctx.sceneId), before + 1);
  });
}

/// `currentFrame`を保持して[FrameStripWidget]へ渡すだけのホスト。
/// 実際のキャンバス画面と同じく「通知を受けたら現在フレームを更新する」
/// 側の振る舞いを再現する（これが無いと吸着後の位置合わせが起きない）。
class _StripHost extends StatefulWidget {
  final String projectId;
  final String sceneId;
  final int initialFrame;
  final ValueChanged<int> onSelected;
  final bool desktopMode;
  const _StripHost({
    required this.projectId,
    required this.sceneId,
    required this.initialFrame,
    required this.onSelected,
    required this.desktopMode,
  });

  @override
  State<_StripHost> createState() => _StripHostState();
}

class _StripHostState extends State<_StripHost> {
  late int _current = widget.initialFrame;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1400,
      child: FrameStripWidget(
        currentFrame: _current,
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        desktopMode: widget.desktopMode,
        onFrameSelected: (index) {
          widget.onSelected(index);
          setState(() => _current = index);
        },
      ),
    );
  }
}
