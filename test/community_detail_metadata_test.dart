import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';

import 'helpers/load_app_fonts.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/google_auth_service.dart';

void main() {
  testWidgets('作品詳細にNIARIM制作情報が表示される', (tester) async {
    final service = CommunityService();
    final work = service.works.first;
    service.applyServerWork(
      work.copyWith(containsGenerativeAiImageOrVideo: true),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityWorkDetailScreen(workId: work.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('${work.projectFrameCount}f'), findsOneWidget);
    // 初期表示はサムネイル＋大きな再生ボタンだけ（2026-12-25）。
    // YouTubeのプレーヤーはまだ読み込まず、押して初めて出る。
    // 再生・シークバー・全画面はYouTubeのプレーヤー自身の操作だけ
    // （NIARIMのシークバー・再生の列は重ねて出さない）。
    expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
    expect(find.byKey(const Key('communityDetailPlayButton')), findsOneWidget);
    expect(find.byType(CommunityYoutubePlayer), findsNothing);
    expect(find.byKey(const Key('communityDetailSeekBar')), findsNothing);
    expect(find.byKey(const Key('communityDetailFrameCounter')), findsNothing);
    expect(find.byIcon(Icons.fullscreen), findsNothing);
    // The frame rate uses the language's unit (French: i/s), not a
    // hand-written "fps".
    expect(
      find.text(
        AppLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        )!.pcStatusFps(work.projectFps),
      ),
      findsOneWidget,
    );
    expect(
      find.text('${work.projectCanvasWidth}×${work.projectCanvasHeight}'),
      findsOneWidget,
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CommunityWorkDetailScreen)),
    )!;
    final workTime = find.text(
      formatProjectWorkTime(l10n, work.projectWorkSeconds),
    );
    // 制作情報のAI表示はキーで取る（自分の作品では設定スイッチ側にも
    // 同じ文言が出て、そちらが先に来るため）。
    final aiLabel = find.byKey(
      const ValueKey('communityDetailAiImageVideoLabel'),
    );
    expect(workTime, findsOneWidget);
    expect(
      tester.getTopLeft(aiLabel).dx,
      greaterThan(tester.getTopRight(workTime).dx),
    );
    expect(
      tester.getCenter(aiLabel).dy,
      closeTo(tester.getCenter(workTime).dy, 1),
    );
  });

  testWidgets('tag edit and delete require explicit actions', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere(
      (work) => work.tags.any((tag) => !work.lockedTags.contains(tag)),
    );
    service.setCurrentUserId('viewer-for-detail-test');
    final original = work.tags.firstWhere(
      (tag) => !work.lockedTags.contains(tag),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityWorkDetailScreen(workId: work.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(
      tester.element(find.byType(CommunityWorkDetailScreen)),
    )!;
    final originalChip = find.byKey(ValueKey('communityDetailTag-$original'));
    // The chip's leading mark is the tag icon; editing/deleting only
    // happens through the explicit actions dialog opened by tapping it.
    expect(
      find.descendant(
        of: originalChip,
        matching: find.byIcon(Icons.sell_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: originalChip,
        matching: find.byIcon(Icons.edit_outlined),
      ),
      findsNothing,
    );
    expect(find.byTooltip(l.communityRemoveTagTooltip), findsNothing);
    await tester.ensureVisible(originalChip);
    await tester.tap(originalChip);
    await tester.pumpAndSettle();
    expect(find.text(l.communityTagLockAction), findsNothing);
    await tester.tap(find.text(l.commonDelete));
    await tester.pumpAndSettle();
    expect(find.text(l.communityTagDeleteConfirm), findsOneWidget);
    await tester.tap(find.text(l.commonCancel));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, contains(original));

    await tester.tap(originalChip);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.commonEdit));
    await tester.pumpAndSettle();
    final editor = find.byKey(const Key('communityDetailTagEditor'));
    expect(tester.widget<TextField>(editor).controller!.text, original);
    await tester.enterText(editor, '回帰テスト用のタグ');
    await tester.tap(find.text(l.commonApply));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, contains('回帰テスト用のタグ'));
    expect(service.byId(work.id)!.tags, isNot(contains(original)));
    await tester.pumpWidget(const SizedBox());
    service.dispose();
  });

  testWidgets('横画面と縦画面の詳細操作が選んだ作品の本番ルートへ遷移する', (tester) async {
    SharedPreferences.setMockInitialValues({
      'is_premium': true,
      'first_launch': false,
    });
    final temp = Directory.systemTemp.createTempSync('niarim_detail_routes_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => temp.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);
    final providers = await tester.runAsync(buildAppProviders);
    appRouter.go('/community');
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(CommunityScreen));
    final community = context.read<CommunityService>();
    final work = community.discoverableWorks.first;
    final preview = context.read<CommunityPreviewService>();
    preview.show(work);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityPreviewDetails')));
    await tester.pumpAndSettle();
    expect(preview.work, isNull);
    expect(
      GoRouterState.of(
        tester.element(find.byType(CommunityWorkDetailScreen)),
      ).uri.path,
      '/community/work/${work.id}',
    );
    expect(
      tester
          .widget<CommunityWorkDetailScreen>(
            find.byType(CommunityWorkDetailScreen),
          )
          .workId,
      work.id,
    );
    expect(tester.takeException(), isNull);

    appRouter.go('/community');
    await tester.pumpAndSettle();
    final communityContext = tester.element(find.byType(CommunityScreen));
    Navigator.of(communityContext).push(
      adMockMaterialPageRoute(
        builder: (_) => CommunityShortsScreen(
          works: [work],
          bookmarkedIds: const {},
          onToggleBookmark: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 縦画面モードでは、操作の列の「その他」から作品の詳細の画面へ移る。
    await tester.tap(find.byKey(const Key('communityShortsMore')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithIcon(PopupMenuItem<String>, Icons.info_outline_rounded),
    );
    await tester.pumpAndSettle();
    expect(
      GoRouterState.of(
        tester.element(find.byType(CommunityWorkDetailScreen)),
      ).uri.path,
      '/community/work/${work.id}',
    );
    expect(
      tester
          .widget<CommunityWorkDetailScreen>(
            find.byType(CommunityWorkDetailScreen),
          )
          .workId,
      work.id,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('縦画面の作品情報と操作はYouTubeのプレーヤーの外（隣）に置く', () {
    final source = File(
      'lib/screens/community/widgets/community_shorts_viewer.dart',
    ).readAsStringSync();
    // The YouTube player is the only child of its own box; the action column
    // and the work-info panel are its siblings, never drawn over it
    // (YouTube's embedded-player rules forbid anything in front of it).
    final player = source.indexOf(
      'final Widget player = work.youtubeAgeRestricted',
    );
    final box = source.indexOf(
      'child: ColoredBox(color: Colors.black, child: player)',
    );
    // The actions (rail beside, bottom rows below) and the info panel
    // are laid out in Rows and Columns next to the player's box, never
    // as its children. In the beside layout the panel sits in the same
    // Row, after the player's box.
    final rail = source.indexOf('actions(_ShortsActionsLayout.rail)');
    final besideRow = source.indexOf('videoBox(videoWidth),', box);
    final panel = source.indexOf('_panel(open!)', besideRow);
    expect(player, greaterThanOrEqualTo(0));
    expect(box, greaterThan(player));
    expect(rail, greaterThan(player), reason: 'actions beside the player');
    expect(besideRow, greaterThan(box));
    expect(
      panel,
      greaterThan(besideRow),
      reason: 'info panel beside the player, not over it',
    );
    // The only Stack over the beside Row carries the close button at the
    // top-left, inside the 52px action rail, so it never covers the
    // player box that starts after the rail.
    expect(
      source.contains(
        'const Positioned(top: 4, left: 4, child: _ShortsCloseButton())',
      ),
      isTrue,
      reason: 'close button stays in the rail, off the player',
    );
    expect(
      RegExp(r'Stack\([^)]*player').hasMatch(source),
      isFalse,
      reason: 'the player must not sit in a Stack under other widgets',
    );
  });
}
