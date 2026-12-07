// The notice an author gets when a closed bookmark ranking settles with their
// work placed in it: the work, the period, the place within its side of the
// plaza and the side, in every language, in the plaza's notifications list.
// A notice whose fields cannot be read still says the work placed.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_follow_notifications_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_notice.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/push_notification_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'ranking-notice-account';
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

Locale _localeOf(String name) => name == 'zh_Hant'
    ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
    : Locale(name);

Map<String, dynamic> _event({
  String eventId = 'ranking_weekly_2027W23_abcdefghijk',
  Object? title = 'Sky',
  Object? period = 'weekly',
  Object? place = 10,
  Object? side = 'landscape',
}) => {
  'eventId': eventId,
  'kind': rankingPlacedKind,
  'occurredAt': '2027-06-13T15:00:00.000Z',
  'targetRoute': '/community/work/abcdefghijk',
  'workId': 'abcdefghijk',
  'workTitle': ?title,
  'rankPeriod': ?period,
  'rankWindowId': '2027W23',
  'rankPlace': ?place,
  'rankSide': ?side,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the notice names the work, period, place and side in each language', () {
    const expected = {
      'ja': '作品「Sky」が週間ランキング（横画面）の10位に入りました',
      'en': '“Sky” ranked #10 in the weekly ranking (Landscape)',
      'es':
          '«Sky» quedó en el puesto 10 de la clasificación semanal (horizontal)',
      'fr':
          'Votre œuvre « Sky » s’est classée 10e au classement '
          'hebdomadaire (horizontal)',
      'ko': '“Sky” 작품이 주간 랭킹(가로 화면)에서 10위에 올랐습니다',
      'zh': '作品《Sky》在每周排行榜（横屏）中获得第10名',
      'zh_Hant': '作品《Sky》在每週排行榜（橫向）中獲得第10名',
    };
    for (final entry in expected.entries) {
      final l10n = lookupAppLocalizations(_localeOf(entry.key));
      expect(rankingNoticeText(l10n, _event()), entry.value, reason: entry.key);
    }
  });

  test('each period and side has its own words', () {
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(
      rankingNoticeText(
        ja,
        _event(period: 'daily', place: 1, side: 'portrait'),
      ),
      '作品「Sky」がデイリーランキング（縦画面）の1位に入りました',
    );
    expect(
      rankingNoticeText(ja, _event(period: 'monthly', place: 50)),
      '作品「Sky」が月間ランキング（横画面）の50位に入りました',
    );
    expect(
      rankingNoticeText(ja, _event(period: 'yearly', place: 3)),
      '作品「Sky」が年間ランキング（横画面）の3位に入りました',
    );
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(
      rankingNoticeText(fr, _event(period: 'daily', place: 1)),
      'Votre œuvre « Sky » s’est classée 1re au classement '
      'quotidien (horizontal)',
    );
    final en = lookupAppLocalizations(const Locale('en'));
    expect(
      rankingNoticeText(
        en,
        _event(period: 'yearly', place: 2, side: 'portrait'),
      ),
      '“Sky” ranked #2 in the yearly ranking (Portrait)',
    );
  });

  test('a notice without a title or with unreadable fields still reads', () {
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(
      rankingNoticeText(ja, _event(title: null)),
      '作品が週間ランキング（横画面）の10位に入りました',
    );
    expect(
      rankingNoticeText(ja, _event(title: '  ')),
      '作品が週間ランキング（横画面）の10位に入りました',
    );
    for (final broken in [
      _event(period: 'hourly'),
      _event(period: null),
      _event(side: 'square'),
      _event(place: 0),
      _event(place: 51),
      _event(place: 2.5),
      _event(place: '10'),
    ]) {
      expect(
        rankingNoticeText(ja, broken),
        ja.communityNoticeRankingPlacedGeneric,
        reason: '$broken',
      );
    }
    expect(
      communityNoticeText(ja, rankingPlacedKind),
      ja.communityNoticeRankingPlacedGeneric,
    );
  });

  test('a tapped ranking push opens the work', () {
    expect(supportsNotificationType(rankingPlacedKind), isTrue);
    expect(
      PushNotificationService.routeForData({
        'type': rankingPlacedKind,
        'targetRoute': '/community/work/abcdefghijk',
      }),
      '/community/work/abcdefghijk',
    );
    expect(
      PushNotificationService.routeForData({
        'type': rankingPlacedKind,
        'targetRoute': 'https://example.invalid/',
      }),
      isNull,
    );
  });

  test('the ranking switch is saved where Android reads it', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    addTearDown(settings.dispose);
    expect(CommunityPushCategory.ranking.preferenceKey, 'push_notice_ranking');
    expect(settings.pushEnabledFor(CommunityPushCategory.ranking), isTrue);
    await settings.setPushCategory(CommunityPushCategory.ranking, false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('push_notice_ranking'), isFalse);
    // Turning the ranking notices off leaves the others on.
    expect(settings.pushEnabledFor(CommunityPushCategory.publication), isTrue);
  });

  testWidgets('the notifications list shows the ranking notice', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const headers = {'content-type': 'application/json; charset=utf-8'};
    final community = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          maxGetRetries: 0,
          tokenProvider: () async => 'test-token',
          httpClient: MockClient((request) async {
            final path = request.url.path;
            final body = switch (path) {
              '/me/missions/activity/sync' => {
                'hadMore': false,
                'nextWorkCursor': null,
              },
              '/me/missions/activity' => {
                'events': [
                  _event(),
                  _event(
                    eventId: 'ranking_weekly_2027W23_bcdefghijkl',
                    title: null,
                    place: 3,
                  ),
                ],
                'nextCursor': null,
              },
              _ => <String, Object>{},
            };
            return http.Response(jsonEncode(body), 200, headers: headers);
          }),
        ),
      ),
    );
    addTearDown(community.dispose);
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityFollowNotificationsScreen(),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('作品「Sky」が週間ランキング（横画面）の10位に入りました'), findsOneWidget);
    expect(find.text('作品が週間ランキング（横画面）の3位に入りました'), findsOneWidget);
    expect(find.byIcon(Icons.leaderboard_outlined), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
