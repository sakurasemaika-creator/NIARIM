// ミッション画面を開いてもログインボーナスの visit が登録されないことを
// 確かめる。
//
// ログインボーナスは広場入場時にのみ付与する（2026-12-07 の決定）。
// 以前はログインボーナス欄と毎週／毎月のミッション欄も開くたびに
// visitLoginBonus() を呼んでいたため、ミッション画面を開いただけでも
// その日の visit が登録されていた。広場入場（CommunityScreen）だけが
// visit を登録し、ミッション画面は状態の読み取りだけをすること。
// 受け取り自体は変わらない：ログインボーナス欄・ミッション欄は
// myLoginBonus() / myRecurringMissions() を読み、受け取りボタンは
// claimLoginBonus() / claimRecurringMission() を呼ぶ。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/creator_missions_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'login-bonus-visit-plaza-only';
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

http.Response _json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'language': 'ja'}));

  testWidgets('ミッション画面を開いても visit は登録されない', (tester) async {
    // 送られた要求をすべて記録する。visit の登録は
    // POST /me/login-bonus/visit だけがする。
    final requests = <String>[];
    final service = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          maxGetRetries: 0,
          tokenProvider: () async => 'test-token',
          httpClient: MockClient((request) async {
            requests.add('${request.method} ${request.url.path}');
            if (request.method == 'POST') return _json({});
            return _json(switch (request.url.path) {
              '/me/missions' => {
                'enabled': true,
                'candidateEditSeconds': 5400,
                'missions': const [],
              },
              '/me/missions/grid' => {'missions': [], 'rewardEnabled': true},
              '/me/missions/work-achievements' => {
                'items': [],
                'nextCursor': null,
              },
              '/me/login-bonus' => {
                // まだ広場に入っていないので、その日の visit はない。
                'totalDays': 3,
                'visitedToday': false,
                'dailyCoins': 10,
                'dailyClaimed': false,
                'rewardEnabled': true,
                'milestones': const [],
              },
              '/me/missions/recurring' => {
                'enabled': true,
                'missions': [
                  {
                    'id': 'visit_week_3',
                    'period': 'week',
                    'requiredDays': 3,
                    'progressDays': 3,
                    'coins': 2,
                    'claimed': false,
                    'eligible': true,
                  },
                ],
              },
              '/me/missions/plaza' => {'enabled': true, 'missions': const []},
              _ => <String, Object>{},
            });
          }),
        ),
      ),
    );
    final themes = ThemeService();
    await themes.init();
    addTearDown(themes.dispose);
    final settings = SettingsService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<ProjectService>.value(value: ProjectService()),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          theme: themes.themeData,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CreatorMissionsScreen(),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }

    // 両方の欄が状態を読み込んで出ていること（出ていなければ、visit が
    // 呼ばれなかったのか、欄が動いていないのか区別できない）。
    expect(find.byKey(const Key('loginBonusPanel')), findsOneWidget);
    expect(find.byKey(const Key('recurringMissionsPanel')), findsOneWidget);
    expect(find.byKey(const Key('loginDailyClaimButton')), findsOneWidget);
    expect(
      find.byKey(const Key('recurringMission_visit_week_3')),
      findsOneWidget,
    );
    expect(requests, contains('GET /me/login-bonus'));
    expect(requests, contains('GET /me/missions/recurring'));

    // ミッション画面を開いただけでは visit は登録されない。
    expect(requests.where((r) => r == 'POST /me/login-bonus/visit'), isEmpty);

    // 両方の欄の更新ボタンを押しても visit は登録されない。
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('loginBonusPanel')),
        matching: find.byIcon(Icons.refresh),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('recurringMissionsPanel')),
        matching: find.byIcon(Icons.refresh),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(requests.where((r) => r == 'POST /me/login-bonus/visit'), isEmpty);
    // 更新で状態は読み直されている。
    expect(
      requests.where((r) => r == 'GET /me/login-bonus').length,
      greaterThanOrEqualTo(2),
    );
    expect(
      requests.where((r) => r == 'GET /me/missions/recurring').length,
      greaterThanOrEqualTo(2),
    );
  });
}
