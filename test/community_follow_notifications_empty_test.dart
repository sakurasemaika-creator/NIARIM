// 通知が0件のときの表示は、ログイン済みでも未ログインのときと同じく
// 通知の印と文を出す（中央の文だけだと読み込み失敗に見えた）。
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
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/empty_state_placeholder.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'empty-notifications-account';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpNotifications(
    WidgetTester tester, {
    required bool signedIn,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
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
            final body = switch (request.url.path) {
              '/me/missions/activity/sync' => {
                'hadMore': false,
                'nextWorkCursor': null,
              },
              '/me/missions/activity' => {
                'events': const <Object>[],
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
          ChangeNotifierProvider<GoogleAuthService>.value(
            value: signedIn ? _SignedIn() : GoogleAuthService(),
          ),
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
  }

  testWidgets('signed-in empty notifications show the bell mark and text', (
    tester,
  ) async {
    await pumpNotifications(tester, signedIn: true);
    expect(find.text('通知はありません'), findsOneWidget);
    expect(find.byType(EmptyStateIcon), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('signed-out notifications show the same bell mark', (
    tester,
  ) async {
    await pumpNotifications(tester, signedIn: false);
    expect(find.byType(EmptyStateIcon), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
