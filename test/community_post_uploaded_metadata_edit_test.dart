import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump_real_async.dart';

/// After the YouTube upload, the NIARIM title/description on the post
/// screen stay editable until the work is registered (item 16 No.6, owner
/// decision 2026-12-07: NIARIM side only). A retry registers the edited
/// text; the YouTube title/description are already on YouTube and stay
/// locked, with the same note as the settings screen's edit dialog saying
/// so. The settings screen already edits the title/description of a
/// registered work the same way (PATCH /works/{id}/metadata).
class _Account implements GoogleSignInAccount {
  @override
  String get id => 'test-account';

  @override
  String get email => 'account@example.invalid';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _Account();

  @override
  bool get isConfigured => true;

  @override
  Future<String?> youtubeUploadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'test-token';

  @override
  Future<String?> youtubeReadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'read-only-token';
}

Future<void> _pumpPostScreen(
  WidgetTester tester,
  List<Map<String, dynamic>> registrations,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(480, 2000);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final community = CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        httpClient: MockClient((request) async {
          if (request.url.path == '/me/works') {
            return http.Response('{"authorId":"owner","works":[]}', 200);
          }
          if (request.url.path == '/works' && request.method == 'POST') {
            registrations.add(jsonDecode(request.body) as Map<String, dynamic>);
            return http.Response('{}', 500);
          }
          return http.Response('{}', 404);
        }),
        maxGetRetries: 0,
        tokenProvider: () async => 'test-token',
      ),
    ),
  );
  addTearDown(community.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
        ChangeNotifierProvider<CommunityService>.value(value: community),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CommunityPostScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, Object> _pendingUpload({bool closed = false}) => {
  'community.pendingUpload.videoId': 'test-video',
  'community.pendingUpload.googleAccountId': 'test-account',
  'community.pendingUpload.googleAccountEmail': 'account@example.invalid',
  'community.pendingUpload.title': '古い題',
  'community.pendingUpload.youtubeTitle': 'YouTubeの題',
  'community.pendingUpload.description': '古い説明',
  'community.pendingUpload.youtubeDescription': 'YouTubeの説明',
  if (closed) 'community.pendingUpload.closedReason': 'postQuotaUsedUp',
};

void main() {
  testWidgets(
    'uploaded video keeps the NIARIM title/description editable, locks '
    'the YouTube ones, and a retry registers the edited text',
    (tester) async {
      SharedPreferences.setMockInitialValues(_pendingUpload());
      final registrations = <Map<String, dynamic>>[];
      await _pumpPostScreen(tester, registrations);
      final l10n = lookupAppLocalizations(const Locale('ja'));

      bool fieldEnabled(String key) =>
          tester.widget<TextField>(find.byKey(Key(key))).enabled ?? true;
      expect(fieldEnabled('communityPostTitle'), isTrue);
      expect(fieldEnabled('communityPostDescription'), isTrue);
      expect(fieldEnabled('communityPostYoutubeTitle'), isFalse);
      expect(fieldEnabled('communityPostYoutubeDescription'), isFalse);
      expect(
        find.byKey(const Key('communityPostUploadedMetadataNote')),
        findsOneWidget,
      );
      expect(find.text(l10n.communityWorkMetadataInfo), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('communityPostTitle')))
            .controller!
            .text,
        '古い題',
      );

      await tester.enterText(
        find.byKey(const Key('communityPostTitle')),
        '新しい題',
      );
      await tester.enterText(
        find.byKey(const Key('communityPostDescription')),
        '新しい説明',
      );
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('community.pendingUpload.title'), '新しい題');
      expect(prefs.getString('community.pendingUpload.description'), '新しい説明');
      // The YouTube side is never written from this form after the upload.
      expect(
        prefs.getString('community.pendingUpload.youtubeTitle'),
        'YouTubeの題',
      );
      expect(
        prefs.getString('community.pendingUpload.youtubeDescription'),
        'YouTubeの説明',
      );

      Future<void> tapVisible(Finder finder) async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
        await tester.pump();
        await tester.tap(finder.hitTestable());
        await tester.pump();
      }

      await tapVisible(find.byKey(const Key('communityPostSubmitButton')));
      final agree = find.text(l10n.legalConsentAgree);
      for (var i = 0; agree.evaluate().isEmpty && i < 30; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(agree.hitTestable(), findsOneWidget);
      await tester.tap(agree);
      await tester.pump();
      for (var i = 0; registrations.length < 2 && i < 30; i++) {
        await pumpRealAsync(tester, const Duration(milliseconds: 40));
      }
      // A server error retries POST /works once with the same payload.
      expect(registrations, hasLength(2));
      expect(registrations.first, registrations.last);
      expect(registrations.first['youtubeVideoId'], 'test-video');
      expect(registrations.first['title'], '新しい題');
      expect(registrations.first['description'], '新しい説明');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a closed registration keeps the uploaded title/description locked',
    (tester) async {
      SharedPreferences.setMockInitialValues(_pendingUpload(closed: true));
      await _pumpPostScreen(tester, <Map<String, dynamic>>[]);

      bool fieldEnabled(String key) =>
          tester.widget<TextField>(find.byKey(Key(key))).enabled ?? true;
      expect(fieldEnabled('communityPostTitle'), isFalse);
      expect(fieldEnabled('communityPostDescription'), isFalse);
      expect(
        find.byKey(const Key('communityPostUploadedMetadataNote')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
