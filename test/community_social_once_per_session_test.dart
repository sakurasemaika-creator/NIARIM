import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `GET /me/social` reads every bookmark, repost and follow record of the
/// viewer, so the app asks for it once when a session starts and once per
/// sign-in, not on every screen: the plaza's tabs and the bookmarks list use
/// what that one answer gave, and ask again only when it has not loaded or
/// failed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const headers = {'content-type': 'application/json; charset=utf-8'};

  test('every call of loadSocial is the session start or waits for none', () {
    final call = RegExp(r'(?<![\w])loadSocial\(\)');
    final calls = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!call.hasMatch(lines[i])) continue;
        if (lines[i].contains('Future<bool> loadSocial()')) continue;
        final before = lines.sublist(i < 12 ? 0 : i - 12, i + 1).join('\n');
        calls.add('${file.path}:${i + 1}');
        final atSessionStart =
            file.path.endsWith('app_bootstrap.dart') &&
            before.contains('Future<void> learnPoster(String accountId)');
        final onlyWhenMissing = before.contains('hasLoadedSocial');
        expect(
          atSessionStart || onlyWhenMissing,
          isTrue,
          reason:
              '${file.path}:${i + 1} reads /me/social without checking '
              'that the session has not read it yet',
        );
      }
    }
    expect(calls, hasLength(3), reason: calls.join('\n'));

    // The session start: once when the app starts signed in, and once when
    // another account signs in (the same account signing in again is
    // skipped).
    final bootstrap = File('lib/app_bootstrap.dart').readAsStringSync();
    expect(
      RegExp(r'learnPoster\(accountId\);').allMatches(bootstrap),
      hasLength(2),
    );
    expect(bootstrap, contains('if (accountId == signedInAccountId) return;'));
  });

  testWidgets('switching the plaza tabs does not read /me/social again', (
    tester,
  ) async {
    var socialReads = 0;
    final client = MockClient((request) async {
      final path = request.url.path;
      Object body;
      if (path == '/me/social') {
        socialReads++;
        body = {
          'userId': 'owner',
          'bookmarks': <Object>[],
          'reposts': <Object>[],
          'following': <Object>[],
        };
      } else if (path == '/ranking/visibility') {
        body = {'visibility': <String, Object>{}};
      } else if (path.startsWith('/ranking/')) {
        body = {'period': path.split('/').last, 'works': <Object>[]};
      } else {
        body = {
          'works': <Object>[],
          'items': <Object>[],
          'users': <Object>[],
          'notifications': <Object>[],
        };
      }
      return http.Response(jsonEncode(body), 200, headers: headers);
    });
    final service = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          httpClient: client,
          tokenProvider: () async => 'fixture',
          maxGetRetries: 0,
          retryBackoff: Duration.zero,
        ),
      ),
    );
    addTearDown(service.dispose);
    await service.contentFiltersReady;

    // What the session start does once (app_bootstrap's learnPoster).
    service.setCurrentUserId('owner');
    expect(await service.loadSocial(), isTrue);
    expect(socialReads, 1);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: service),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in [1, 2, 3, 4, 0, 4, 2, 4]) {
      await tester.tap(find.byKey(Key('communityTab$tab')));
      await tester.pumpAndSettle();
    }
    expect(socialReads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the bookmarks tab reads /me/social once when the session has not',
    (tester) async {
      var socialReads = 0;
      final client = MockClient((request) async {
        final path = request.url.path;
        Object body;
        if (path == '/me/social') {
          socialReads++;
          body = {
            'userId': 'owner',
            'bookmarks': <Object>[],
            'reposts': <Object>[],
            'following': <Object>[],
          };
        } else if (path == '/ranking/visibility') {
          body = {'visibility': <String, Object>{}};
        } else if (path.startsWith('/ranking/')) {
          body = {'period': path.split('/').last, 'works': <Object>[]};
        } else {
          body = {
            'works': <Object>[],
            'items': <Object>[],
            'users': <Object>[],
            'notifications': <Object>[],
          };
        }
        return http.Response(jsonEncode(body), 200, headers: headers);
      });
      final service = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: client,
            tokenProvider: () async => 'fixture',
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
          ),
        ),
      );
      addTearDown(service.dispose);
      await service.contentFiltersReady;
      service.setCurrentUserId('owner');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: service),
            ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
          ],
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CommunityScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(socialReads, 0);
      for (final tab in [4, 0, 4, 1, 4]) {
        await tester.tap(find.byKey(Key('communityTab$tab')));
        await tester.pumpAndSettle();
      }
      expect(socialReads, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
