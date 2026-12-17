// Microsoft Store / Windows 版の実態に合わせた法務文面と画面の分岐
// （2026-12-17）：Windows では広告・プッシュ通知が無く、購入は
// Microsoft Store、プレミアムは同一 NIARIM アカウントで Android と共通。
// 年齢制限・キッズ向けの扱いも詳細画面とそろえる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_floating_preview.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_youtube_comments_section.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/screens/settings/community_notification_settings_screen.dart';
import 'package:niarim/screens/settings/license_screen.dart';
import 'package:niarim/screens/settings/privacy_policy_screen.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/utils/runtime_platform.dart';
import 'package:niarim/widgets/legal_consent.dart';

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

Widget _app(Widget home, {List<ChangeNotifierProvider> providers = const []}) {
  final app = MaterialApp(
    locale: const Locale('ja'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
  if (providers.isEmpty) return app;
  return MultiProvider(providers: providers, child: app);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // 有効な動画IDの作品は実プレーヤーがマウントされ、Linux CI では
    // WebViewPlatform.instance の assertion になるため、キャプチャ用
    // テストと同じく黒い箱へ差し替える。
    CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) =>
        const ColoredBox(color: Colors.black);
  });
  tearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);

  test('法務文面は7言語とも Microsoft Store / Windows の実態を述べる', () {
    expect(kLegalDocumentsVersion, '2026-12-17');
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      final reason = '$locale';
      expect(l.legalLastUpdated, contains('17'), reason: reason);
      // 動作環境・解約・返金・共通化・反映期限
      expect(
        l.licenseTermsArt2Body,
        contains('Microsoft Store'),
        reason: reason,
      );
      expect(l.licenseTermsArt2Body, contains('Windows'), reason: reason);
      expect(
        l.licenseTermsArt6Body,
        contains('https://account.microsoft.com/services'),
        reason: reason,
      );
      expect(l.licenseTermsArt6Body, contains('Google Play'), reason: reason);
      expect(l.licenseTermsArt6Body, contains('7'), reason: reason);
      // 広告は表示環境のみ、Windows は現在なし
      expect(l.licenseTermsArt7Body, contains('Windows'), reason: reason);
      // プライバシー：広告・FCM の限定、Microsoft 購入確認、越境、保存・削除
      expect(
        l.privacyPolicyArt3Body,
        contains('Microsoft Store'),
        reason: reason,
      );
      expect(l.privacyPolicyArt3Body, contains('Store ID key'), reason: reason);
      expect(l.privacyPolicyArt3Body, contains('SHA-256'), reason: reason);
      expect(l.privacyPolicyArt3Body, contains('Windows'), reason: reason);
      expect(l.privacyPolicyArt4Body, contains('Windows'), reason: reason);
      expect(
        l.privacyPolicyArt6Body,
        contains('Microsoft Corporation'),
        reason: reason,
      );
      expect(
        l.privacyPolicyArt7Body,
        contains('Microsoft Store'),
        reason: reason,
      );
      expect(l.privacyPolicyArt7Body, contains('Store ID key'), reason: reason);
      expect(l.licenseTermsOnlineLink, isNotEmpty, reason: reason);
      expect(
        l.communityNotificationSettingsUnavailable,
        isNotEmpty,
        reason: reason,
      );
    }
  });

  testWidgets('利用規約画面にオンライン版へのリンクが出る', (tester) async {
    tester.view.physicalSize = const Size(800, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const LicenseScreen()));
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(find.byKey(const Key('licenseTermsOnlineLink')), findsOneWidget);
    expect(find.text(l.licenseTermsOnlineLink), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('通知未対応の環境ではスイッチを出さず利用できない旨を出す', (tester) async {
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      _app(
        const CommunityNotificationSettingsScreen(
          pushNotificationsSupported: false,
        ),
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(
      find.byKey(const Key('communityNotificationSettingsUnavailable')),
      findsOneWidget,
    );
    expect(
      find.text(l.communityNotificationSettingsUnavailable),
      findsOneWidget,
    );
    expect(find.byKey(const Key('pushNotificationsOnDevice')), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('通知対応の環境では従来どおりスイッチが出る', (tester) async {
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      _app(
        const CommunityNotificationSettingsScreen(
          pushNotificationsSupported: true,
        ),
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pushNotificationsOnDevice')), findsOneWidget);
    expect(
      find.byKey(const Key('communityNotificationSettingsUnavailable')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  test('広告非対応の環境では同意状態をプラグインへ問い合わせない', () async {
    final premium = PremiumService();
    addTearDown(premium.dispose);
    final advertising = AdvertisingService(premiumService: premium);
    addTearDown(advertising.dispose);
    if (!supportsMobilePluginRuntime) {
      expect(
        await advertising.privacyOptionsRequirementStatus(),
        PrivacyOptionsRequirementStatus.notRequired,
      );
      await advertising.showPrivacyOptionsForm();
    }
  });

  testWidgets('広告非対応の環境ではプライバシー画面に同意ボタンが出ない', (tester) async {
    if (supportsMobilePluginRuntime) return;
    final premium = PremiumService();
    addTearDown(premium.dispose);
    tester.view.physicalSize = const Size(800, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const PrivacyPolicyScreen(),
        providers: [
          ChangeNotifierProvider<AdvertisingService>(
            create: (_) => AdvertisingService(premiumService: premium),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('privacyPolicyAdConsentButton')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Future<CommunityService> pumpShorts(
    WidgetTester tester,
    CommunityWork work,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = CommunityService();
    addTearDown(service.dispose);
    service.replaceWorksForTest([work]);
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      _app(
        CommunityShortsScreen(
          works: [work],
          bookmarkedIds: const <String>{},
          onToggleBookmark: (_) {},
        ),
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>(
            create: (_) => PremiumService(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    return service;
  }

  testWidgets('Shorts の年齢制限作品は埋め込まず「YouTubeでみる」が出る', (tester) async {
    await pumpShorts(tester, _work(youtubeAgeRestricted: true));
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(
      find.byKey(const Key('communityShortsWatchOnYoutube')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('communityShortsWatchOnYoutube')),
        matching: find.text(l.communityWorkDetailViewOnYoutube),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('communityShortsYoutube-abcdefghijk')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shorts のキッズ向け作品はコメント欄に無効の説明が出る', (tester) async {
    await pumpShorts(tester, _work(youtubeMadeForKids: true));
    await tester.tap(find.byKey(const Key('communityShortsComments')));
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l.communityYoutubeCommentMadeForKids), findsOneWidget);
    expect(find.text(l.communityYoutubeCommentUnavailable), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('キッズ向け作品は浮かぶプレビューに入らない', () {
    final preview = CommunityPreviewService();
    addTearDown(preview.dispose);
    preview.show(_work(youtubeMadeForKids: true));
    expect(preview.work, isNull);
    preview.show(_work());
    expect(preview.work?.id, 'abcdefghijk');
  });

  testWidgets('開いた後にキッズ向けと分かった作品は浮かぶプレビューを閉じる', (tester) async {
    final community = CommunityService();
    addTearDown(community.dispose);
    final work = _work();
    community.replaceWorksForTest([work]);
    final preview = CommunityPreviewService();
    addTearDown(preview.dispose);
    preview.show(work);
    await tester.pumpWidget(
      _app(
        const Scaffold(body: Stack(children: [CommunityFloatingPreview()])),
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<CommunityPreviewService>.value(value: preview),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(preview.work, isNotNull);
    community.applyRefreshedMadeForKids(work.id, true);
    await tester.pumpAndSettle();
    expect(preview.work, isNull);
    expect(find.byKey(const Key('communityPreviewPlayer')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('キッズ向けコメントは取得結果によらず無効の説明を出す', (tester) async {
    final apiClient = NiarimApiClient(
      baseUrl: 'https://mock.invalid',
      httpClient: MockClient(
        (_) async => http.Response('{"comments":[]}', 200),
      ),
    );
    final service = CommunityService(api: CommunityApi(apiClient));
    addTearDown(apiClient.close);
    addTearDown(service.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: CommunityYoutubeCommentsSection(
            workId: 'abcdefghijk',
            initiallyExpanded: true,
            isMadeForKids: true,
            onOpenYouTube: () {},
          ),
        ),
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l.communityYoutubeCommentMadeForKids), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
