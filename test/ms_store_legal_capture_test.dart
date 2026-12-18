// Microsoft Store 向け法務・UGC 対応の目視キャプチャ（2026-12-17）。
// NIARIM_MS_STORE_LEGAL_CAPTURE に出力先を指定したときだけ撮る。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_floating_preview.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/screens/settings/license_screen.dart';
import 'package:niarim/screens/settings/privacy_policy_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';

import 'helpers/load_app_fonts.dart';

CommunityWork _work({
  bool youtubeAgeRestricted = false,
  bool youtubeMadeForKids = false,
}) => CommunityWork(
  id: 'abcdefghijk',
  title: 'テスト作品',
  authorId: 'author_other',
  authorName: 'あにめ工房ミラ',
  bookmarkCount: 3,
  postedAt: DateTime(2026, 12, 1, 10),
  durationSeconds: 60,
  thumbnailColorIndex: 0,
  isShort: true,
  youtubeAgeRestricted: youtubeAgeRestricted,
  youtubeMadeForKids: youtubeMadeForKids,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final directory = Platform.environment['NIARIM_MS_STORE_LEGAL_CAPTURE'];
  if (directory == null) return;
  setUp(() {
    CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) => const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Icon(Icons.play_circle_outline, color: Colors.white, size: 64),
      ),
    );
  });
  tearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);

  Future<void> capture(
    GlobalKey root,
    String filename,
    WidgetTester tester,
  ) async {
    expect(tester.takeException(), isNull, reason: filename);
    await tester.runAsync(() async {
      final render =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      Directory(directory).createSync(recursive: true);
      File(
        '$directory/$filename.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  for (final (label, size) in <(String, Size)>[
    ('wide_1440x900', const Size(1440, 900)),
    ('narrow_390x844', const Size(390, 844)),
  ]) {
    Future<GlobalKey> pump(
      WidgetTester tester,
      Widget home, {
      List<ChangeNotifierProvider> providers = const [],
      bool router = false,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final themes = ThemeService();
      await themes.init();
      addTearDown(themes.dispose);
      await loadAppFonts(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final root = GlobalKey();
      final app = router
          ? MaterialApp.router(
              debugShowCheckedModeBanner: false,
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: themes.themeData,
              routerConfig: GoRouter(
                routes: [GoRoute(path: '/', builder: (_, _) => home)],
              ),
            )
          : MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: themes.themeData,
              home: home,
            );
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: providers.isEmpty
              ? app
              : MultiProvider(providers: providers, child: app),
        ),
      );
      await tester.pumpAndSettle();
      return root;
    }

    testWidgets('$label 設定（Windows相当・通知設定の項目なし）', (tester) async {
      // Windows版はプッシュ通知自体が無いため、設定一覧に通知設定の項目も
      // 利用できない旨の表示も出さない（2026-12-18）。
      final settings = SettingsService();
      final premium = PremiumService();
      final firstUse = FirstUseTooltipService();
      addTearDown(settings.dispose);
      addTearDown(premium.dispose);
      addTearDown(firstUse.dispose);
      final root = await pump(
        tester,
        const SettingsScreen(pushNotificationsSupported: false),
        router: true,
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider<FirstUseTooltipService>.value(value: firstUse),
        ],
      );
      final l = lookupAppLocalizations(const Locale('ja'));
      expect(find.text(l.communityNotificationSettingsTitle), findsNothing);
      expect(find.text(l.settingsNotificationsSubtitle), findsNothing);
      await capture(root, '${label}_01_settings_no_notification', tester);
    });

    testWidgets('$label 法務導線（設定）', (tester) async {
      final settings = SettingsService();
      final premium = PremiumService();
      final firstUse = FirstUseTooltipService();
      addTearDown(settings.dispose);
      addTearDown(premium.dispose);
      addTearDown(firstUse.dispose);
      final root = await pump(
        tester,
        const SettingsScreen(),
        router: true,
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider<FirstUseTooltipService>.value(value: firstUse),
        ],
      );
      final l = lookupAppLocalizations(const Locale('ja'));
      for (var i = 0; i < 12; i++) {
        if (find.text(l.settingsCommerceDisclosure).evaluate().isNotEmpty) {
          break;
        }
        await tester.dragFrom(
          Offset(size.width > 700 ? 220 : size.width / 2, size.height - 120),
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();
      }
      await tester.pumpAndSettle();
      expect(find.text(l.settingsTermsLicense), findsWidgets);
      expect(find.text(l.privacyPolicyScreenTitle), findsWidgets);
      expect(find.text(l.settingsCommerceDisclosure), findsWidgets);
      await capture(root, '${label}_02_settings_legal_links', tester);
    });

    testWidgets('$label 利用規約', (tester) async {
      final root = await pump(tester, const LicenseScreen());
      await tester.scrollUntilVisible(
        find.byKey(const Key('licenseTermsOnlineLink')),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('licenseTermsOnlineLink')), findsOneWidget);
      await capture(root, '${label}_03_terms', tester);
    });

    testWidgets('$label プライバシー（広告同意ボタンなし）', (tester) async {
      final premium = PremiumService();
      addTearDown(premium.dispose);
      final root = await pump(
        tester,
        const PrivacyPolicyScreen(),
        providers: [
          ChangeNotifierProvider<AdvertisingService>(
            create: (_) => AdvertisingService(premiumService: premium),
          ),
        ],
      );
      final l = lookupAppLocalizations(const Locale('ja'));
      await tester.scrollUntilVisible(
        find.text(l.privacyPolicyOnlineLink),
        800,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('privacyPolicyAdConsentButton')),
        findsNothing,
      );
      await capture(root, '${label}_04_privacy_bottom', tester);
    });

    Future<GlobalKey> pumpShorts(WidgetTester tester, CommunityWork work) {
      final apiClient = NiarimApiClient(
        baseUrl: 'https://mock.invalid',
        httpClient: MockClient(
          (_) async => http.Response('{"status":"available"}', 200),
        ),
      );
      final service = CommunityService(api: CommunityApi(apiClient));
      final settings = SettingsService();
      final premium = PremiumService();
      addTearDown(apiClient.close);
      addTearDown(service.dispose);
      addTearDown(settings.dispose);
      addTearDown(premium.dispose);
      service.replaceWorksForTest([work]);
      return pump(
        tester,
        CommunityShortsScreen(
          works: [work],
          bookmarkedIds: const <String>{},
          onToggleBookmark: (_) {},
        ),
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
        ],
      );
    }

    testWidgets('$label Shorts年齢制限', (tester) async {
      final root = await pumpShorts(tester, _work(youtubeAgeRestricted: true));
      await capture(root, '${label}_05_shorts_age_restricted', tester);
      expect(
        find.byKey(const Key('communityShortsWatchOnYoutube')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('communityShortsYoutube-abcdefghijk')),
        findsNothing,
      );
    });

    testWidgets('$label Shortsキッズ向けコメント', (tester) async {
      final root = await pumpShorts(tester, _work(youtubeMadeForKids: true));
      await tester.tap(find.byKey(const Key('communityShortsComments')));
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(const Locale('ja'));
      expect(find.text(l.communityYoutubeCommentMadeForKids), findsOneWidget);
      await capture(root, '${label}_06_shorts_kids_comments', tester);
    });

    testWidgets('$label Shorts通報・ミュート・ブロック', (tester) async {
      final root = await pumpShorts(tester, _work());
      await tester.tap(find.byKey(const Key('communityShortsMore')));
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(const Locale('ja'));
      expect(find.text(l.communityWorkDetailReportButton), findsWidgets);
      expect(find.text(l.communityMuteConfirmAction), findsWidgets);
      expect(find.text(l.communityBlockAuthor), findsWidgets);
      await capture(root, '${label}_07_shorts_moderation_menu', tester);
    });

    testWidgets('$label キッズ向けは浮かぶプレビューに入らない', (tester) async {
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      final work = _work(youtubeMadeForKids: true);
      community.replaceWorksForTest([work]);
      final root = await pump(
        tester,
        Scaffold(
          appBar: AppBar(title: const Text('作品広場')),
          body: Stack(
            fit: StackFit.expand,
            children: [
              CommunityWorkGrid(
                works: [work],
                bookmarkedIds: const {},
                onTapWork: preview.show,
                onToggleBookmark: (_) {},
              ),
              const CommunityFloatingPreview(),
            ],
          ),
        ),
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<CommunityPreviewService>.value(value: preview),
        ],
      );
      preview.show(work);
      await tester.pumpAndSettle();
      expect(preview.work, isNull);
      expect(find.byKey(const Key('communityPreviewPlayer')), findsNothing);
      await capture(root, '${label}_08_kids_no_floating_preview', tester);
    });
  }
}
