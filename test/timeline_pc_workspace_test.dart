import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/camera_keyframe.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/timeline/widgets/stack_order_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/pc_workspace.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// PC/DeXモードのタイムラインは、スマホと同じボタン（上部バー・ツールバー・
/// 三点メニュー）を1段の上部バーに並べ、［シーン・素材｜プレビュー｜詳細］の
/// 段と、横幅いっぱいのタイムラインで区切る。他のソフトのメニューの分類は
/// 持ち込まない。各段階を`build/timeline-pc-workspace/`へ撮る。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final out = Directory('build/timeline-pc-workspace');
  late Directory tempDir;
  final rootKey = GlobalKey();

  setUpAll(() => out.createSync(recursive: true));

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary =
          rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '${out.path}/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
      image.dispose();
    });
  }

  Future<void> openTimeline(
    WidgetTester tester, {
    required Size size,
    String language = 'ja',
  }) async {
    tempDir = Directory.systemTemp.createTempSync('niarim_pc_timeline_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': language,
      'force_pc_mode': 1,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      RepaintBoundary(
        key: rootKey,
        child: MultiProvider(providers: providers, child: const NiarimApp()),
      ),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      final project = await service.createProject(
        name: 'PCのタイムライン',
        fps: 4,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      id = project.id;
    });
    appRouter.push('/timeline/$id');
    await settle(tester, 12);
  }

  Future<void> window(WidgetTester tester, String item) async {
    await tester.tap(find.byKey(const ValueKey('pcTimelineWindowMenu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(ValueKey('pcWindow.$item')));
    await settle(tester, 3);
  }

  String statusFrame(WidgetTester tester) => tester
      .widget<PcStatusItem>(find.byKey(const ValueKey('pcStatusFrame')))
      .text;

  testWidgets('the PC timeline lays out monitor, bin, inspector and tracks', (
    tester,
  ) async {
    await openTimeline(tester, size: const Size(1440, 900));
    await capture(tester, '01_default');
    expect(tester.takeException(), isNull);

    expect(find.byType(MenuBar), findsNothing);
    final topBar = tester.getRect(find.byKey(const ValueKey('pcTopBar')));
    final status = tester.getRect(find.byType(PcStatusBar));
    final bin = tester.getRect(find.byKey(const ValueKey('pcTimelineBin')));
    final monitor = tester.getRect(
      find.byKey(const ValueKey('pcProgramMonitor')),
    );
    final inspector = tester.getRect(
      find.byKey(const ValueKey('pcTimelineInspector')),
    );
    final tracks = tester.getRect(
      find.byKey(const ValueKey('pcTimelineTracks')),
    );
    expect(topBar.top, 0);
    expect(status.bottom, 900);
    // 上の段：左にシーン・素材、中央にプレビュー、右に詳細。
    expect(bin.right, lessThanOrEqualTo(monitor.left));
    expect(inspector.left, greaterThanOrEqualTo(monitor.right));
    // 下の段：タイムラインは横幅いっぱい。
    expect(tracks.top, greaterThanOrEqualTo(monitor.bottom));
    expect(tracks.width, 1440);
    // スマホのツールバー・上部バーのボタンは上部バーへ（素材を追加・三点
    // メニュー・書き出しはスマホと同じもの）。
    expect(find.byKey(const Key('timelineExportButton')), findsNothing);
    expect(find.byKey(const Key('timelineAddMaterialMenu')), findsOneWidget);
    expect(find.byKey(const Key('timelineSelectionMenu')), findsOneWidget);
    expect(find.byKey(const ValueKey('timelineMoreMenu')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcCommandExport')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcCommandBackToCanvas')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcInspectorProject')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcTimecode')), findsOneWidget);
    // 借りた呼び名（プログラム・インスペクター）は使わない。
    expect(find.text('プレビュー'), findsWidgets);
    expect(find.text('詳細'), findsOneWidget);
    expect(find.text('インスペクター'), findsNothing);
    expect(find.text('プログラム'), findsNothing);

    // プレビューの下の再生の操作の「1フレーム進む」で時刻とステータスバーが
    // 進む。
    expect(statusFrame(tester), contains('1/8'));
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('pcProgramMonitor')),
        matching: find.byIcon(Icons.fast_forward),
      ),
    );
    await settle(tester, 2);
    expect(statusFrame(tester), contains('2/8'));

    // 重なり順は右の「詳細」に出て、見出しの×で戻る。タイムラインは隠れない。
    await tester.tap(find.byKey(const ValueKey('pcCommandStackOrder')));
    await settle(tester, 3);
    expect(find.byType(TimelineStackOrderPanel), findsOneWidget);
    expect(find.byKey(const ValueKey('pcTimelineTracks')), findsOneWidget);
    await capture(tester, '02_stack_order');
    await tester.tap(find.byKey(const ValueKey('pcPaneClose.inspector')));
    await settle(tester, 3);
    expect(find.byType(TimelineStackOrderPanel), findsNothing);
    expect(find.byKey(const ValueKey('pcInspectorProject')), findsOneWidget);

    // 素材のタブ：まだ素材が無い案内と、種類ごとの追加ボタン。
    await tester.tap(find.byKey(const ValueKey('pcPaneTab.materials')));
    await settle(tester, 2);
    expect(find.text('素材はまだありません'), findsOneWidget);
    expect(find.byKey(const ValueKey('pcMaterialBinAdd.text')), findsOneWidget);

    // 上部バーの区画の一覧で左右の区画を隠すと、プレビューが広がる。
    await window(tester, 'bin');
    await window(tester, 'inspector');
    expect(find.byKey(const ValueKey('pcTimelineBin')), findsNothing);
    expect(
      tester.getRect(find.byKey(const ValueKey('pcProgramMonitor'))).width,
      greaterThan(monitor.width + 400),
    );
    await capture(tester, '03_monitor_only');
    expect(tester.takeException(), isNull);

    // 上部バーの左端（スマホと同じ「キャンバスへ戻る」）でキャンバスへ。
    await tester.tap(find.byKey(const ValueKey('pcCommandBackToCanvas')));
    await settle(tester, 12);
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PC timeline pane handles resize and move panes', (tester) async {
    await openTimeline(tester, size: const Size(1280, 800));
    final bin = find.byKey(const ValueKey('pcTimelineBin'));
    final monitor = find.byKey(const ValueKey('pcProgramMonitor'));
    final tracks = find.byKey(const ValueKey('pcTimelineTracks'));
    final oldWidth = tester.getSize(bin).width;
    final oldHeight = tester.getSize(tracks).height;
    await tester.drag(
      find.byKey(const ValueKey('pcTimelineBinSplitter')),
      const Offset(72, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(bin).width, greaterThan(oldWidth));
    await tester.drag(
      find.byKey(const ValueKey('pcTimelineRowSplitter')),
      const Offset(0, -50),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(tracks).height, greaterThan(oldHeight));
    final grip = tester.getCenter(
      find.byKey(const ValueKey('pcTimelineGrip.bin')),
    );
    await tester.dragFrom(grip, tester.getCenter(monitor) - grip);
    await tester.pumpAndSettle();
    expect(tester.getRect(bin).left, greaterThan(tester.getRect(monitor).left));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PC: Ctrl + wheel scrolls the timeline horizontally without zooming',
    (tester) async {
      await openTimeline(tester, size: const Size(1280, 800));
      final frame = find.byKey(const ValueKey('timelineFrameCell0'));
      final at = tester.getCenter(frame);
      final beforeWidth = tester.getSize(frame).width;
      expect(statusFrame(tester), contains('1/8'));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final pointer = TestPointer(31, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(at));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 36)));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester, 2);

      expect(statusFrame(tester), contains('2/8'));
      expect(
        tester.getSize(frame).width,
        closeTo(beforeWidth, 0.1),
        reason: 'Ctrl + wheel must pan, not zoom',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('PC: Shift + wheel zooms the frame width', (tester) async {
    await openTimeline(tester, size: const Size(1280, 800));
    final frame = find.byKey(const ValueKey('timelineFrameCell0'));
    final at = tester.getCenter(frame);
    final beforeWidth = tester.getSize(frame).width;
    expect(statusFrame(tester), contains('1/8'));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final pointer = TestPointer(32, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(at));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -100)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(tester, 2);

    expect(tester.getSize(frame).width, greaterThan(beforeWidth));
    expect(statusFrame(tester), contains('1/8'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PC: plain wheel scrolls everything below the header', (
    tester,
  ) async {
    await openTimeline(tester, size: const Size(1280, 800));
    // Only the header is fixed: the body scroll (panes, tracks and the
    // status bar) carries the visible, draggable scrollbar.
    final bodyScrollbar = tester.widget<Scrollbar>(
      find.ancestor(
        of: find.byKey(const ValueKey('timelineBodyScroll')),
        matching: find.byType(Scrollbar),
      ),
    );
    expect(bodyScrollbar.thumbVisibility, isTrue);
    expect(bodyScrollbar.interactive, isTrue);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('timelineBodyScroll')),
        matching: find.byKey(const ValueKey('pcTopBar')),
      ),
      findsNothing,
    );
    final tracks = find.byKey(const ValueKey('pcTimelineTracks'));
    final service = tester.element(tracks).read<ProjectService>();
    final projectId = service.projects.single.id;
    final sceneId = service.scenesOf(projectId).single.id;
    // Several shared layers plus the camera and end-card rows make the
    // tracks taller than their share of the window.
    for (var i = 0; i < 4; i++) {
      service.addLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: 0,
        type: LayerType.common,
        name: 'Shared ${i + 1}',
      );
    }
    service.addCameraKeyframe(
      projectId,
      sceneId,
      const CameraKeyframe(frameIndex: 0),
    );
    await settle(tester, 3);

    // Make the upper preview panes tall, leaving the tracks at their minimum
    // share; the overflow is reached by scrolling the whole body.
    await tester.drag(
      find.byKey(const ValueKey('pcTimelineRowSplitter')),
      const Offset(0, 600),
    );
    await settle(tester, 2);

    final scrollController = tester
        .widget<SingleChildScrollView>(
          find.byKey(const ValueKey('timelineBodyScroll')),
        )
        .controller!;
    expect(scrollController.position.maxScrollExtent, greaterThan(0));
    final beforeOffset = scrollController.offset;
    final frame = find.byKey(const ValueKey('timelineFrameCell0'));
    final frameTop = tester.getRect(frame).top;
    final topBarTop = tester
        .getRect(find.byKey(const ValueKey('pcTopBar')))
        .top;
    final pointer = TestPointer(33, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(frame)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 80)));
    await settle(tester, 2);

    expect(scrollController.offset, greaterThan(beforeOffset));
    expect(tester.getRect(frame).top, lessThan(frameTop));
    expect(
      tester.getRect(find.byKey(const ValueKey('pcTopBar'))).top,
      closeTo(topBarTop, 0.5),
    );
    expect(statusFrame(tester), contains('1/8'));
    expect(tester.takeException(), isNull);
  });

  // Phone/tablet keeps its existing Ctrl + wheel zoom behaviour.
  for (final (layout, size) in const [('phone', Size(390, 844))]) {
    testWidgets(
      '$layout: Ctrl + wheel zooms the timeline, the wheel alone scrolls',
      (tester) async {
        await openTimeline(tester, size: size);
        final frame = find.byKey(const ValueKey('timelineFrameCell0'));
        final at = tester.getCenter(frame);
        double frameWidth() => tester.getSize(frame).width;
        final before = frameWidth();
        Future<void> scroll(Offset delta, {LogicalKeyboardKey? holding}) async {
          if (holding != null) await tester.sendKeyDownEvent(holding);
          final pointer = TestPointer(1, PointerDeviceKind.mouse);
          await tester.sendEventToBinding(pointer.hover(at));
          await tester.sendEventToBinding(pointer.scroll(delta));
          if (holding != null) await tester.sendKeyUpEvent(holding);
          await settle(tester, 2);
        }

        await scroll(
          const Offset(0, -100),
          holding: LogicalKeyboardKey.controlLeft,
        );
        final zoomed = frameWidth();
        expect(zoomed, greaterThan(before));
        await scroll(
          const Offset(0, 100),
          holding: LogicalKeyboardKey.controlLeft,
        );
        expect(frameWidth(), lessThan(zoomed));
        // Ctrlを押さないホイールでは大きさは変わらない。
        final unchanged = frameWidth();
        await scroll(const Offset(0, 100));
        expect(frameWidth(), unchanged);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (name, size, language) in [
    ('narrow_1024x700', const Size(1024, 700), 'ja'),
    ('small_900x600', const Size(900, 600), 'ja'),
    ('compact_760x600', const Size(760, 600), 'ja'),
    ('fr_1280x800', const Size(1280, 800), 'fr'),
  ]) {
    testWidgets('the PC timeline fits at $name', (tester) async {
      await openTimeline(tester, size: size, language: language);
      await capture(tester, name);
      expect(tester.takeException(), isNull);
      final monitor = tester.getRect(
        find.byKey(const ValueKey('pcProgramMonitor')),
      );
      expect(monitor.width, greaterThanOrEqualTo(300));
      expect(monitor.left, greaterThanOrEqualTo(0));
      expect(monitor.right, lessThanOrEqualTo(size.width));
      expect(
        tester.getRect(find.byKey(const ValueKey('pcTimelineTracks'))).width,
        size.width,
      );
    });
  }

  testWidgets('the PC top bar has split, opening the split toolbar above '
      'the tracks', (tester) async {
    await openTimeline(tester, size: const Size(1440, 900));
    final split = find.byKey(const ValueKey('pcCommandSplit'));
    expect(split, findsOneWidget);
    expect(find.byKey(const Key('timelineSplitBar')), findsNothing);
    await tester.tap(split);
    await settle(tester, 3);
    final bar = find.byKey(const Key('timelineSplitBar'));
    expect(bar, findsOneWidget);
    // 分割ツールバーはトラック欄の上部に出る。
    final tracks = tester.getRect(
      find.byKey(const ValueKey('pcTimelineTracks')),
    );
    final barRect = tester.getRect(bar);
    expect(barRect.top, greaterThanOrEqualTo(tracks.top));
    expect(barRect.bottom, lessThan(tracks.bottom));
    await tester.tap(find.byKey(const Key('timelineSplitCancelButton')));
    await settle(tester, 3);
    expect(find.byKey(const Key('timelineSplitBar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet portrait gives the monitor more than its minimum', (
    tester,
  ) async {
    // 800×1280（タブレット縦）：左右を比例で縮めるとプレビューが最小幅
    // 300に張り付き、トラックの下半分も空白だった。補助ペインは最小幅に
    // して余りをプレビューへ回し、上部ペインも広めに取る。
    await openTimeline(tester, size: const Size(800, 1280));
    final monitor = tester.getRect(
      find.byKey(const ValueKey('pcProgramMonitor')),
    );
    final upper = tester.getRect(
      find.byKey(const ValueKey('pcTimelineUpperPanes')),
    );
    expect(monitor.width, greaterThan(400));
    expect(upper.height, greaterThan(1280 * 0.58));
    expect(tester.takeException(), isNull);
  });
}
