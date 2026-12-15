// 契約状態の画面：特典ごとに、始まった（始まる）日時と期限を分まで出す。
//
// 所有者の依頼（2026-12-01）：「契約画面では特典を契約した日が違っていれば
// それぞれ特典ごとに別日で書かれているか」「契約系は日付だけじゃなくて時間を
// 分まで書くことは可能ですか？」。以前は期限だけで、サーバーも始まりを
// 持っていなかった。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'membership-expiry-account';
  @override
  String get email => 'example.invalid';
  @override
  String get displayName => 'Example';
  @override
  String? get photoUrl => null;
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

/// Google Playで確認済みの年額会員で、コインで交換した全機能も利用中の状態。
/// 画面は状態を読むだけなので、読む値だけを差し替える。
class _Member extends PremiumService {
  _Member(this.playUntil, this.coinUntil);
  final DateTime playUntil;
  final DateTime coinUntil;
  @override
  bool get hasVerifiedPlayPremium => true;
  @override
  String? get verifiedSubscriptionProductId => PremiumService.yearlyProductId;
  @override
  DateTime? get verifiedExpiryDate => playUntil;
  @override
  DateTime? get activeCoinPremiumExpiry => coinUntil;
  @override
  void applyServerCoinPremiumExpiry(
    DateTime? expiresAt, {
    String? accountId,
    DateTime? startsAt,
  }) {}
}

/// Google Playの会員ではなく、オパールで交換した全機能だけを利用中の状態
/// （カードの見出しが「オパールで解放中」になる）。
class _OpalOnlyMember extends PremiumService {
  _OpalOnlyMember(this.opalUntil);
  final DateTime opalUntil;
  @override
  bool get hasVerifiedPlayPremium => false;
  @override
  bool get hasCoinPremium => true;
  @override
  DateTime? get activeCoinPremiumExpiry => opalUntil;
  @override
  void applyServerCoinPremiumExpiry(
    DateTime? expiresAt, {
    String? accountId,
    DateTime? startsAt,
  }) {}
}

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

CommunityService _server(List<Map<String, Object>> rows) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      maxGetRetries: 0,
      tokenProvider: () async => 'test-token',
      httpClient: MockClient((request) async {
        if (request.url.path == '/me/rewards') {
          return _json({'entitlements': rows});
        }
        return _json(<String, Object>{});
      }),
    ),
  ),
);

Future<List<String>> _open(
  WidgetTester tester,
  PremiumService premium,
  List<Map<String, Object>> rows,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 2000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<PremiumService>.value(value: premium),
        ChangeNotifierProvider<SettingsService>.value(value: SettingsService()),
        ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
        ChangeNotifierProvider<CommunityService>.value(value: _server(rows)),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MembershipBenefitsScreen(),
      ),
    ),
  );
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  return [
    for (final text in tester.widgetList<Text>(find.bySubtype<Text>()))
      text.data ?? text.textSpan?.toPlainText() ?? '',
  ];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'language': 'ja'}));
  final l10n = lookupAppLocalizations(const Locale('ja'));

  testWidgets('each benefit shows its own start and end, to the minute', (
    tester,
  ) async {
    final now = DateTime.now();
    // Two benefits bought on different days, and one waiting to start
    // after Opal Premium.
    final toneSince = DateTime(
      now.year,
      now.month,
      now.day,
      9,
      41,
    ).subtract(const Duration(days: 3));
    final toneUntil = toneSince.add(const Duration(days: 7));
    final adsSince = DateTime(
      now.year,
      now.month,
      now.day,
      22,
      5,
    ).subtract(const Duration(days: 1));
    final adsUntil = adsSince.add(const Duration(days: 2));
    final waitSince = now.add(const Duration(days: 4, minutes: 13));
    final waitUntil = waitSince.add(const Duration(days: 30));
    final texts = await _open(tester, _OpalOnlyMember(waitSince), [
      {
        'feature': 'toneCurve',
        'status': 'active',
        'activeSinceEpochMs': toneSince.millisecondsSinceEpoch,
        'expiresAtEpochMs': toneUntil.millisecondsSinceEpoch,
      },
      {
        'feature': 'allAds',
        'status': 'active',
        'activeSinceEpochMs': adsSince.millisecondsSinceEpoch,
        'expiresAtEpochMs': adsUntil.millisecondsSinceEpoch,
      },
      {
        'feature': 'watermark',
        'status': 'active',
        'activeSinceEpochMs': waitSince.millisecondsSinceEpoch,
        'expiresAtEpochMs': waitUntil.millisecondsSinceEpoch,
      },
    ]);
    expect(
      texts,
      contains(l10n.rewardNavigationMembershipPeriod(toneSince, toneUntil)),
    );
    expect(
      texts,
      contains(l10n.rewardNavigationMembershipPeriod(adsSince, adsUntil)),
    );
    expect(
      texts,
      contains(l10n.rewardNavigationMembershipWaiting(waitSince, waitUntil)),
    );
    final minutes = DateFormat.yMMMd('ja').add_jm().format(toneSince);
    expect(texts.where((t) => t.contains(minutes)), hasLength(1));
    expect(find.byKey(const Key('membershipPausedByPlay')), findsNothing);
  });

  testWidgets('a Google Play member is told the Opal benefits pause', (
    tester,
  ) async {
    final now = DateTime.now();
    final until = now.add(const Duration(days: 40));
    await _open(tester, _Member(now.add(const Duration(days: 9)), until), [
      {
        'feature': 'fullPremium',
        'status': 'active',
        'activeSinceEpochMs': now.millisecondsSinceEpoch - 1000,
        'expiresAtEpochMs': until.millisecondsSinceEpoch,
      },
    ]);
    expect(find.byKey(const Key('membershipPausedByPlay')), findsOneWidget);
  });
}
