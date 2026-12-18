// Windows版のオパール回り（2026-12-18）:
// - リワード広告は無い：広告タブ自体を出さず、ログインボーナスの
//   ポップアップ内の2倍広告の入口も出さない（付与はそのまま）。
// - 特典交換は残す。スマホやログインで貯めたオパールを同じく使える。
// - スマホ版×Windows版連携ミッション：両方で同じアカウントに
//   ログインすると1回だけ受け取れる。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/coin_benefits_screen.dart';
import 'package:niarim/screens/rewards/cross_platform_mission_panel.dart';
import 'package:niarim/screens/rewards/opal_earned_dialog.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/login_ad_double_fakes.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'windows-opal-account';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedIn extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
}

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// The linkage mission's server state, with the backend's rules.
class _Server {
  bool mobileVisited = true;
  bool windowsVisited = true;
  bool claimed = false;

  CommunityService community() => CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        maxGetRetries: 0,
        tokenProvider: () async => 'test-token',
        httpClient: MockClient((request) async {
          final path = request.url.path;
          if (path == '/me/missions/cross-platform') {
            return _json({
              'enabled': true,
              'missionId': 'cross_platform_link',
              'coins': 50,
              'mobileVisited': mobileVisited,
              'windowsVisited': windowsVisited,
              'eligible': mobileVisited && windowsVisited,
              'claimed': claimed,
              'ready': mobileVisited && windowsVisited && !claimed,
            });
          }
          if (path == '/me/missions/cross-platform/claim') {
            if (claimed || !mobileVisited || !windowsVisited) {
              return _json({
                'claimed': claimed,
                'duplicate': claimed,
                'awardedCoins': 0,
                'missionId': 'cross_platform_link',
              });
            }
            claimed = true;
            return _json({
              'claimed': true,
              'duplicate': false,
              'awardedCoins': 50,
              'missionId': 'cross_platform_link',
            });
          }
          if (path == '/me/rewards') {
            return _json({
              'balanceCoins': 60000,
              'redemptionEnabled': true,
              'rewardEarningEnabled': true,
              'rewardedDailyLimit': 5,
              'rewardedDailyRemaining': 3,
              'entitlements': <Object>[],
            });
          }
          return _json(<String, Object>{});
        }),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  required _Server server,
  AdvertisingService? ads,
}) async {
  final premium = PremiumService();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PremiumService>.value(value: premium),
        ChangeNotifierProvider<AdvertisingService>.value(
          value: ads ?? AdvertisingService(premiumService: premium),
        ),
        ChangeNotifierProvider<SettingsService>.value(value: SettingsService()),
        ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
        ChangeNotifierProvider<CommunityService>.value(
          value: server.community(),
        ),
        ChangeNotifierProvider<ProjectService>.value(value: ProjectService()),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        theme: ThemeService().themeDataFor(const Locale('ja')),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final l10n = lookupAppLocalizations(const Locale('ja'));

  testWidgets('Windows版は広告タブが無く、ミッションと特典交換だけ', (tester) async {
    await _pump(
      tester,
      server: _Server(),
      home: const CoinBenefitsScreen(initialTab: 2, windowsDesktop: true),
    );
    expect(find.text(l10n.rewardNavigationMissions), findsWidgets);
    expect(find.text(l10n.rewardNavigationExchange), findsWidgets);
    expect(find.text(l10n.rewardNavigationEarnTab), findsNothing);
    expect(find.byKey(const Key('rewardWatchAdButton')), findsNothing);
  });

  testWidgets('スマホ版は広告タブが残る', (tester) async {
    await _pump(
      tester,
      server: _Server(),
      home: const CoinBenefitsScreen(initialTab: 2, windowsDesktop: false),
    );
    expect(find.text(l10n.rewardNavigationEarnTab), findsWidgets);
  });

  testWidgets('連携ミッションは両方ログイン済みで受け取れる', (tester) async {
    final server = _Server();
    await _pump(
      tester,
      server: server,
      home: const Scaffold(body: CrossPlatformMissionPanel()),
    );
    expect(find.text(l10n.crossPlatformMissionTitle), findsOneWidget);
    expect(find.text(l10n.crossPlatformMissionMobile), findsOneWidget);
    expect(find.text(l10n.crossPlatformMissionWindows), findsOneWidget);
    final claim = find.byKey(const Key('claimCrossPlatformMission'));
    expect(tester.widget<OutlinedButton>(claim).onPressed, isNotNull);
    await tester.tap(claim);
    await tester.pumpAndSettle();
    expect(server.claimed, isTrue);
    // The earned dialog tells what was paid and why.
    expect(find.byKey(const Key('opalEarnedTitle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('opalEarnedClose')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.missionClaimed), findsOneWidget);
  });

  testWidgets('片方だけでは連携ミッションを受け取れない', (tester) async {
    final server = _Server()..windowsVisited = false;
    await _pump(
      tester,
      server: server,
      home: const Scaffold(body: CrossPlatformMissionPanel()),
    );
    final claim = find.byKey(const Key('claimCrossPlatformMission'));
    expect(tester.widget<OutlinedButton>(claim).onPressed, isNull);
    expect(find.text(l10n.missionNotYet), findsOneWidget);
  });

  testWidgets('ログインボーナスのポップアップは広告入口なしで付与だけ出す', (tester) async {
    // Windows版: canOfferRewardedAds is false there (no mobile plugin
    // runtime), so even with a server offer the dialog shows no ad entry.
    final adServer = LoginAdDoubleServer();
    final premium = PremiumService();
    final ads = LoginAdDoubleAds(premiumService: premium, server: adServer)
      ..canShow = false;
    await _pump(
      tester,
      server: _Server(),
      ads: ads,
      home: Builder(
        builder: (context) => TextButton(
          key: const Key('open'),
          onPressed: () => showOpalEarnedDialog(
            context,
            api: LoginAdDoubleApi(adServer),
            owner: 'windows-opal-account',
            credits: [OpalCredit(reason: l10n.loginBonusDaily, coins: 10)],
            offer: LoginAdDoubleOffer.fromJson(adServer.offerJson()),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalEarnedTitle')), findsOneWidget);
    expect(find.byKey(const Key('loginAdDoubleWatch')), findsNothing);
    expect(find.byKey(const Key('loginAdDoubleOffer')), findsNothing);
    expect(ads.shown, 0);
  });
}
