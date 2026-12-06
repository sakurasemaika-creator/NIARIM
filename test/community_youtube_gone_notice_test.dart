// 作品管理は、YouTubeで動画が見つからない作品（毎日の確認がYouTubeのoEmbedで
// 「無い」と聞いた作品。サーバーが24時間以上あけて2回確かめてから消す）に
// 「YouTubeで動画が見つかりません。数日で作品広場から消えます」と出す
// （所有者の判断、2026-12-06「「見つかりません」と出す」）。以前は
// 「YouTubeが非公開のため一時的に非表示」と出ていて、数日後に何も知らせず
// 作品が消えた。作品広場で公開し直すこともできない。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_models.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/legal_consent.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Account implements GoogleSignInAccount {
  _Account(this.id);
  @override
  final String id;
  @override
  String get email => '$id@example.invalid';
  @override
  String get displayName => 'Owner $id';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends GoogleAuthService {
  final GoogleSignInAccount _current = _Account('owner');
  @override
  GoogleSignInAccount? get account => _current;
  @override
  bool get isConfigured => true;
  @override
  bool get isSignedIn => true;
}

const _goneAt = '2027-01-10T19:00:00.000Z';

Map<String, Object?> _work(String id, {bool gone = false}) => {
  'workId': id,
  'authorId': 'owner',
  'channelName': 'Owner',
  'title': 'Work $id',
  'postedAt': '2027-01-01T00:00:00.000Z',
  'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
  'thumbnailUrl': '',
  'bookmarkCount': 0,
  'repostCount': 0,
  'isShort': false,
  'tags': <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': true,
  'containsGenerativeAiImageOrVideo': false,
  'youtubePrivacyStatus': gone ? 'private' : 'public',
  if (gone) 'youtubeHiddenReason': 'unavailable',
  if (gone) 'youtubeHiddenAt': _goneAt,
  if (gone) 'youtubeGoneAt': _goneAt,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({
      kLegalConsentVersionKey: kLegalDocumentsVersion,
      kLegalConsentAgreedAtKey: '2026-11-23T00:00:00.000Z',
    }),
  );

  test('the owner reply carries the time YouTube said the video is gone', () {
    expect(
      ApiWork.fromJson(
        _work('goneVideo01', gone: true),
      ).youtubeGoneAt!.isAtSameMomentAs(DateTime.parse(_goneAt)),
      isTrue,
    );
    expect(ApiWork.fromJson(_work('keptVideo01')).youtubeGoneAt, isNull);
  });

  for (final lang in ['ja', 'fr']) {
    testWidgets('作品管理 says the video is not found on YouTube and that the '
        'work leaves the plaza ($lang)', (tester) async {
      final l10n = lookupAppLocalizations(Locale(lang));
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = _Auth();
      final settings = SettingsService();
      final patches = <http.Request>[];
      final community = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
            tokenProvider: () async => 'owner',
            httpClient: MockClient((request) async {
              if (request.method == 'PATCH') patches.add(request);
              return http.Response(
                jsonEncode({
                  'authorId': 'owner',
                  'works': [
                    _work('goneVideo01', gone: true),
                    _work('keptVideo01'),
                  ],
                  'nextCursor': null,
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
          ),
        ),
      );
      await community.contentFiltersReady;
      addTearDown(auth.dispose);
      addTearDown(settings.dispose);
      addTearDown(community.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider(create: (_) => PremiumService()),
          ],
          child: MaterialApp(
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CommunityMyWorksScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The card of the gone work says so; the other card does not.
      final goneLabel = find.textContaining(
        l10n.communityMyWorksStatusGoneOnYoutube,
      );
      expect(goneLabel, findsOneWidget);
      expect(
        find.textContaining(l10n.communityMyWorksStatusYoutubePrivate),
        findsNothing,
        reason: 'not "hidden while YouTube is private"',
      );

      // Its settings say it in full, and it cannot be put on the plaza again.
      final settingsButton = find.byKey(
        const ValueKey('communityMyWorksSettings-goneVideo01'),
      );
      await tester.ensureVisible(settingsButton);
      await tester.tap(settingsButton);
      await tester.pumpAndSettle();
      final notice = find.byKey(
        const Key('communityWorkSettingsGoneOnYoutube'),
      );
      expect(notice, findsOneWidget);
      expect(
        find.descendant(
          of: notice,
          matching: find.textContaining(
            l10n.communityMyWorksGoneOnYoutubeNotice.split('.').first,
          ),
        ),
        findsWidgets,
      );
      final visibility = find.byKey(
        const Key('communityWorkSettingsVisibility'),
      );
      final toggle = tester.widget<Switch>(
        find.descendant(of: visibility, matching: find.byType(Switch)),
      );
      if (!toggle.value) {
        expect(toggle.onChanged, isNull, reason: 'cannot publish again');
      } else {
        toggle.onChanged!(true);
        await tester.pumpAndSettle();
        expect(patches, isEmpty);
      }

      // The kept work's settings show no notice.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      final keptButton = find.byKey(
        const ValueKey('communityMyWorksSettings-keptVideo01'),
      );
      await tester.ensureVisible(keptButton);
      await tester.tap(keptButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('communityWorkSettingsGoneOnYoutube')),
        findsNothing,
      );
    });
  }
}
