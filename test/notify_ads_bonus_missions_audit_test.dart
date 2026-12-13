// 順位7/9: 通知・広告・ログインボーナス・ミッションの監査回帰。
// ページング中の更新で古い行が混ざらないこと、重複行が出ないこと、
// 広場ミッションの再読み込み失敗が古い表示のまま黙らないこと、
// SP390/PC1440/横向き/文字2倍で通知・通知設定・ミッションが溢れないこと。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_follow_notifications_screen.dart';
import 'package:niarim/screens/rewards/creator_missions_screen.dart';
import 'package:niarim/screens/rewards/plaza_missions_panel.dart';
import 'package:niarim/screens/settings/community_notification_settings_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'audit7-account';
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

const _headers = {'content-type': 'application/json; charset=utf-8'};

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: _headers);

Map<String, Object?> _event(String id, String title) => {
  'eventId': id,
  'kind': 'workBookmarks',
  'workTitle': title,
  'required': 10,
  'occurredAt': '2026-12-14T00:00:00.000Z',
  'targetRoute': null,
};

CommunityService _service(
  Future<http.Response> Function(http.Request) handler,
) => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      maxGetRetries: 0,
      tokenProvider: () async => 'test-token',
      httpClient: MockClient(handler),
    ),
  ),
);

Widget _app(CommunityService community, Widget home, {double textScale = 1}) {
  final settings = SettingsService();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
      ChangeNotifierProvider<CommunityService>.value(value: community),
      ChangeNotifierProvider<SettingsService>.value(value: settings),
      ChangeNotifierProvider<ProjectService>(create: (_) => ProjectService()),
    ],
    child: MaterialApp(
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('refresh during paging drops the stale page and duplicates', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var activityCalls = 0;
    final pageGate = Completer<void>();
    final community = _service((request) async {
      switch (request.url.path) {
        case '/me/missions/activity/sync':
          return _json({'hadMore': false, 'nextWorkCursor': null});
        case '/me/missions/activity':
          activityCalls++;
          if (request.url.queryParameters.containsKey('cursor')) {
            await pageGate.future;
            return _json({
              'events': [_event('e1', '古い重複'), _event('e3', '古いページ')],
              'nextCursor': null,
            });
          }
          return _json(
            activityCalls == 1
                ? {
                    'events': [_event('e1', '最初の通知')],
                    'nextCursor': 'cursor1',
                  }
                : {
                    'events': [_event('e2', '更新後の通知')],
                    'nextCursor': null,
                  },
          );
        default:
          return _json({});
      }
    });
    addTearDown(community.dispose);
    await tester.pumpWidget(
      _app(community, const CommunityFollowNotificationsScreen()),
    );
    await _settle(tester);
    expect(find.textContaining('最初の通知'), findsOneWidget);

    // Start paging, then refresh before the page lands.
    final more = find.byIcon(Icons.expand_more);
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.refresh).first);
    await _settle(tester);
    expect(find.textContaining('更新後の通知'), findsOneWidget);

    pageGate.complete();
    await _settle(tester);
    expect(find.textContaining('古いページ'), findsNothing);
    expect(find.textContaining('古い重複'), findsNothing);
    expect(find.textContaining('更新後の通知'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('plaza missions reload failure is shown, not stale rows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    final community = _service((request) async {
      if (request.url.path == '/me/missions/plaza') {
        calls++;
        if (calls > 1) return _json({'error': 'down'}, 500);
        return _json({
          'enabled': true,
          'missions': [
            {
              'id': 'plaza_day_5m',
              'period': 'day',
              'requiredSeconds': 300,
              'progressSeconds': 60,
              'coins': 10,
              'eligible': false,
              'claimed': false,
            },
          ],
        });
      }
      return _json({});
    });
    addTearDown(community.dispose);
    await tester.pumpWidget(
      _app(
        community,
        const Scaffold(
          body: SingleChildScrollView(child: PlazaMissionsPanel()),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('plazaMission_plaza_day_5m')), findsOne);
    await tester.tap(find.byIcon(Icons.refresh).first);
    await _settle(tester);
    expect(find.text('作品広場ミッションを読み込めません'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('captures: notifications/settings/missions at 4 shapes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final community = _service((request) async {
      switch (request.url.path) {
        case '/me/missions/activity/sync':
          return _json({'hadMore': false, 'nextWorkCursor': null});
        case '/me/missions/activity':
          return _json({
            'events': [for (var i = 0; i < 12; i++) _event('e$i', '作品タイトル$i')],
            'nextCursor': 'cursor1',
          });
        case '/me/login-bonus':
          return _json({
            'totalDays': 31,
            'visitedToday': true,
            'dailyClaimed': false,
            'dailyCoins': 10,
            'rewardEnabled': true,
            'milestones': [
              {'days': 30, 'coins': 10, 'eligible': true, 'claimed': false},
              {'days': 35, 'coins': 10, 'eligible': false, 'claimed': false},
            ],
          });
        case '/me/missions/recurring':
          return _json({
            'enabled': true,
            'missions': [
              {
                'id': 'visit_week_3',
                'period': 'week',
                'requiredDays': 3,
                'progressDays': 3,
                'coins': 10,
                'eligible': true,
                'claimed': false,
              },
            ],
          });
        case '/me/missions/plaza':
          return _json({
            'enabled': true,
            'missions': [
              {
                'id': 'plaza_day_5m',
                'period': 'day',
                'requiredSeconds': 300,
                'progressSeconds': 300,
                'coins': 10,
                'eligible': true,
                'claimed': false,
              },
            ],
          });
        case '/me/missions':
          return _json({
            'enabled': true,
            'missions': [
              {
                'id': 'followers_10',
                'kind': 'followers',
                'required': 10,
                'progress': 10,
                'coins': 20,
                'eligible': true,
                'readyForClaim': true,
                'claimed': false,
                'rewardEnabled': true,
              },
            ],
          });
        case '/me/missions/grid':
          return _json({'rewardEnabled': true, 'missions': const []});
        case '/me/missions/work-achievements':
          return _json({
            'rewardEnabled': true,
            'items': const [],
            'nextCursor': null,
          });
        default:
          return _json({});
      }
    });
    addTearDown(community.dispose);
    final boundary = GlobalKey();
    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/audit7-captures')
          ..createSync(recursive: true);
        File(
          '${dir.path}/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    final shapes = <String, (Size, double)>{
      'sp390': (const Size(390, 844), 1),
      'pc1440': (const Size(1440, 900), 1),
      'landscape': (const Size(844, 390), 1),
      'text2x': (const Size(390, 844), 2),
    };
    for (final entry in shapes.entries) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = entry.value.$1;
      for (final screen in <String, Widget>{
        'notifications': const CommunityFollowNotificationsScreen(),
        'notifsettings': const CommunityNotificationSettingsScreen(),
        'missions': const CreatorMissionsScreen(),
      }.entries) {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: _app(community, screen.value, textScale: entry.value.$2),
          ),
        );
        await _settle(tester);
        // Scroll to the bottom and back: no overflow at either end.
        final scrollable = find.byType(Scrollable).first;
        await tester.drag(scrollable, const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.drag(scrollable, const Offset(0, 600));
        await tester.pump(const Duration(milliseconds: 300));
        await capture('${entry.key}_${screen.key}');
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} ${screen.key}',
        );
      }
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
