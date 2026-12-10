// プレビューの高さを変えるつまみを、本物の指のドラッグで動かす（所有者の
// 指摘、2026-12-06「作品詳細でもTLモードでもプレビューサイズのリサイズを
// するドラッグハンドルが動きません」）。
//
// tester.dragはタッチスロップぶん短く動き、手で書いたジェスチャーの最初の
// moveByはスロップで捨てられるので、押してから何度かに分けて動かす。
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/drag_handle_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

void main() {
  Future<String> openTimeline(
    WidgetTester tester, {
    required Size screen,
    double? previewFraction,
    bool withMarker = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'timeline_preview_height_fraction': ?previewFraction,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync('preview-resize-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final ps = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final id = await tester.runAsync(() async {
      final project = await ps.createProject(
        name: 'resize',
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      if (withMarker) {
        final sceneId = ps.scenesOf(project.id).single.id;
        ps.addTimelineMarker(project.id, sceneId, 3, 'mark');
      }
      return project.id;
    });
    appRouter.go('/timeline/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    return id!;
  }

  /// Drags [finder] by [dy] with a finger: down, then several small moves
  /// (the first ones only get past the touch slop), then up.
  Future<void> fingerDrag(WidgetTester tester, Finder finder, double dy) async {
    final gesture = await tester.startGesture(
      tester.getCenter(finder),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 20));
    const steps = 8;
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
  }

  double previewHeight(WidgetTester tester) =>
      tester.getSize(find.byKey(const Key('timelinePreviewArea'))).height;

  for (final screen in [const Size(390, 844), const Size(360, 640)]) {
    testWidgets('the timeline preview grows and shrinks with a finger '
        '(${screen.width.toInt()}x${screen.height.toInt()})', (tester) async {
      await openTimeline(tester, screen: screen, withMarker: true);
      final handle = find.byKey(const Key('timelinePreviewResizeHandle'));
      expect(handle, findsOneWidget);
      // It can be held anywhere across the width, not only on the bar.
      expect(tester.getSize(handle).width, screen.width);

      final start = previewHeight(tester);
      // Up: smaller at once. The default band now fits the picture height,
      // so on a tall phone the saved minimum fraction (18% of the screen
      // plus the portrait bonus) is only a little below the start; the
      // drag still shrinks it immediately to that floor.
      await fingerDrag(tester, handle, -60);
      final smaller = previewHeight(tester);
      expect(smaller, lessThan(start - 15), reason: 'dragged up');
      // Down again: back to where it was, and further while the tracks keep
      // a row (the default height already fills the default room, so a
      // drag down used to do nothing).
      await fingerDrag(tester, handle, 90);
      final larger = previewHeight(tester);
      expect(larger, greaterThan(smaller + 30), reason: 'dragged down');
      expect(larger, greaterThan(start), reason: 'past the default');
      // The height is kept for the next time.
      final settings = tester
          .element(find.byType(TimelineScreen))
          .read<SettingsService>();
      final saved = settings.timelinePreviewHeightFraction;
      expect(saved, isNot(0.42));
      expect(tester.takeException(), isNull);
    });
  }

  // 横向きで高さが足りない画面では左右に分け、プレビューが潰れない
  // （760×360で約64×36px、568×320では消えていた）。
  for (final screen in [const Size(760, 360), const Size(568, 320)]) {
    testWidgets('the timeline preview stays large in short landscape '
        '(${screen.width.toInt()}x${screen.height.toInt()})', (tester) async {
      await openTimeline(tester, screen: screen);
      final area = tester.getSize(find.byKey(const Key('timelinePreviewArea')));
      expect(area.height, greaterThan(110), reason: 'preview height');
      expect(area.width, greaterThan(200), reason: 'preview width');
      expect(find.byKey(const Key('timelineExportButton')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // 作品広場の作品の詳細（画面名「作品詳細」）の再生欄のつまみ。
  for (final screen in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('the community work preview follows a finger '
        '(${screen.width.toInt()}x${screen.height.toInt()})', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final community = CommunityService();
      addTearDown(community.dispose);
      final work = community.works.first;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ja'),
            theme: ThemeService().themeDataFor(const Locale('ja')),
            home: CommunityWorkDetailScreen(workId: work.id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = find.byKey(
        const Key('communityWorkDetailPreviewResizeHandle'),
      );
      double handleTop() => tester.getRect(handle).top;
      final start = handleTop();
      // Down: the grip stays under the finger (it used to lose the touch
      // slop, and in landscape it had only 14px to go, less than the slop).
      await fingerDrag(tester, handle, 80);
      if (screen.height > screen.width) {
        expect(handleTop(), closeTo(start + 80, 0.5), reason: 'dragged down');
      } else {
        // 横向きの初期高さは上部バーの下ほぼいっぱい（最大）なので、
        // 下へはもう伸びない。
        expect(handleTop(), closeTo(start, 0.5), reason: 'already largest');
      }
      // The grip's bar stays on the screen at the largest height.
      expect(
        tester.getRect(handle).top +
            DragHandleBar.heightFor(DragHandleBar.resizeGap),
        lessThanOrEqualTo(screen.height),
      );
      // Up to YouTube's 200px: the 20px from the default height all count.
      // 横向きは初期高さが最大（390px画面で254px）なので、200pxまで
      // 54px縮む。
      await fingerDrag(tester, handle, -120);
      expect(
        handleTop(),
        closeTo(screen.height > screen.width ? start - 20 : start - 54, 0.5),
        reason: 'dragged up',
      );
      expect(tester.takeException(), isNull);
    });
  }
  // プロジェクト詳細画面（画面名「プロジェクト詳細」）のプレビューのつまみ。
  // 作品広場の作品詳細と同じ仕組み：つまみは横いっぱいでつかめ、指で
  // 動かしたぶんだけプレビューの高さが変わる。
  Future<String> openProjectDetail(
    WidgetTester tester, {
    required Size screen,
  }) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final directory = Directory.systemTemp.createTempSync(
      'project-detail-resize-',
    );
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/');
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final ps = tester
        .element(find.byType(MaterialApp).first)
        .read<ProjectService>();
    final id = await tester.runAsync(() async {
      final project = await ps.createProject(
        name: 'resize',
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 160,
        exportHeight: 90,
      );
      return project.id;
    });
    appRouter.go('/project/$id');
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    return id!;
  }

  double projectPreviewHeight(WidgetTester tester) =>
      tester.getSize(find.byKey(const Key('projectDetailPreviewArea'))).height;

  for (final screen in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('the project detail preview follows a finger '
        '(${screen.width.toInt()}x${screen.height.toInt()})', (tester) async {
      await openProjectDetail(tester, screen: screen);
      final handle = find.byKey(const Key('projectDetailPreviewResizeHandle'));
      expect(handle, findsOneWidget);
      // The same resize tooltip as the community work detail.
      expect(find.byTooltip('プレビューのサイズを変更'), findsOneWidget);
      // It can be held anywhere across the content width, not only on the
      // bar.
      final contentWidth = screen.width <= 720 ? screen.width - 32 : 720 - 32;
      expect(tester.getSize(handle).width, contentWidth);
      // The grip may start below the fold (landscape): scroll it into view.
      // In portrait it is already visible, so leave the page unscrolled:
      // scrolling it to the very top would let the drag up slide it under
      // the app bar, where the following drag could no longer grab it.
      if (screen.height < screen.width) {
        await tester.ensureVisible(handle);
        await tester.pump();
      }

      final start = projectPreviewHeight(tester);
      if (screen.height > screen.width) {
        // Portrait: the default 16:9 height has room both ways.
        await fingerDrag(tester, handle, -60);
        final smaller = projectPreviewHeight(tester);
        expect(smaller, closeTo(start - 60, 0.5), reason: 'dragged up');
        await fingerDrag(tester, handle, 90);
        final larger = projectPreviewHeight(tester);
        expect(larger, closeTo(smaller + 90, 0.5), reason: 'dragged down');
        expect(larger, greaterThan(start), reason: 'past the default');
        // Up past the floor: the height stops at the 120px minimum.
        await fingerDrag(tester, handle, -200);
        expect(
          projectPreviewHeight(tester),
          closeTo(120, 0.5),
          reason: 'clamped at the minimum',
        );
      } else {
        // Landscape: the default 16:9 height is already the maximum, so
        // dragging down does nothing and dragging up shrinks it.
        await fingerDrag(tester, handle, 80);
        expect(
          projectPreviewHeight(tester),
          closeTo(start, 0.5),
          reason: 'clamped at the maximum',
        );
        await fingerDrag(tester, handle, -60);
        expect(
          projectPreviewHeight(tester),
          closeTo(start - 60, 0.5),
          reason: 'dragged up',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  // 縦画面の既定時はプレビュー帯を絵の高さ（幅いっぱいの16:9）で上限し、
  // 余りをトラックへ渡す。つまみで決めた保存値は尊重する。
  testWidgets('the phone timeline preview band fits the picture by '
      'default, and a saved height wins', (tester) async {
    await openTimeline(tester, screen: const Size(390, 844));
    expect(previewHeight(tester), closeTo(390 * 9 / 16, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved timeline preview height is respected in portrait', (
    tester,
  ) async {
    await openTimeline(
      tester,
      screen: const Size(390, 844),
      previewFraction: 0.6,
    );
    expect(previewHeight(tester), greaterThan(390 * 9 / 16 + 40));
    expect(tester.takeException(), isNull);
  });

  // 縦長の作品はスマホ縦画面でも幅いっぱい・画面高55%上限で初期表示する
  // （220px固定では124x220pxだった）。
  testWidgets('a portrait work starts large on a phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final community = CommunityService();
    addTearDown(community.dispose);
    final work = community.works.firstWhere((w) => w.isShort);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          theme: ThemeService().themeDataFor(const Locale('ja')),
          home: CommunityWorkDetailScreen(workId: work.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final handle = find.byKey(
      const Key('communityWorkDetailPreviewResizeHandle'),
    );
    // つまみの位置 = 上部バー + 余白 + 再生欄の高さ。55%（464px）近い
    // 高さで始まり、220px固定の頃（約292px）よりずっと下にある。
    expect(tester.getRect(handle).top, greaterThan(420));
    expect(tester.takeException(), isNull);
  });
}
