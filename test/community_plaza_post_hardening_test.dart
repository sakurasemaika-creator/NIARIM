import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/widgets/community_post_copy_button.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_models.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/youtube_upload_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/community_post_exported_video.dart';
import 'helpers/pump_real_async.dart';

/// Regression tests for the plaza/posting hardening pass:
/// - posting cannot start twice while its pre-upload checks are running,
/// - damaged saved searches / history do not crash or take each other down,
/// - mute tags match however the # and spaces were typed,
/// - API replies with a field of the wrong type read as absent,
/// - character limits count grapheme clusters (emoji), as the fields do.

CommunityWork _work({required String id, List<String> tags = const []}) =>
    CommunityWork(
      id: id,
      title: '作品$id',
      authorId: 'author_x',
      authorName: '作者',
      likeCount: 0,
      bookmarkCount: 0,
      postedAt: DateTime(2026),
      durationSeconds: 10,
      thumbnailColorIndex: 0,
      tags: tags,
    );

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'poster';
  @override
  String get email => 'poster@example.invalid';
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
  }) async => 'upload-token';
  @override
  Future<String?> youtubeReadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'read-token';
}

void main() {
  group('character limits count grapheme clusters', () {
    test('a 100-emoji title copies; 101 emoji do not', () {
      final source = TextEditingController(text: '🎨' * 100);
      final target = TextEditingController();
      addTearDown(source.dispose);
      addTearDown(target.dispose);
      expect(
        copyCommunityFieldText(
          source: source,
          destination: target,
          maxLength: 100,
        ),
        isNull,
      );
      expect(target.text, '🎨' * 100);

      source.text = '🎨' * 101;
      expect(
        copyCommunityFieldText(
          source: source,
          destination: target,
          maxLength: 100,
        ),
        CommunityFieldCopyError.tooLong,
      );
      expect(target.text, '🎨' * 100);
    });

    test('a ZWJ family emoji is one character', () {
      final source = TextEditingController(text: '👨‍👩‍👧‍👦' * 100);
      final target = TextEditingController();
      addTearDown(source.dispose);
      addTearDown(target.dispose);
      expect(
        copyCommunityFieldText(
          source: source,
          destination: target,
          maxLength: 100,
        ),
        isNull,
      );
    });

    test('tag add/rename accept 30 emoji and refuse 31', () async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      service.replaceWorksForTest([
        _work(id: 'w1', tags: const ['旧タグ']),
      ]);
      expect(await service.addTag('w1', '🎨' * 30), isTrue);
      expect(await service.addTag('w1', '🎨' * 31), isNull);
      expect(await service.renameTag('w1', '旧タグ', '🖌' * 30), isTrue);
      expect(await service.renameTag('w1', '🖌' * 30, '🖌' * 31), isNull);
    });
  });

  group('API models tolerate fields of the wrong type', () {
    test('work page with mistyped cursor/tags/privacy reads as absent', () {
      final page = ApiWorkPage.fromJson({
        'works': [
          {
            'workId': 'abcdefghijk',
            'title': '題',
            'tags': '手描き',
            'lockedTags': 3,
            'youtubePrivacyStatus': 42,
            'bookmarkCount': '7',
          },
          'not-a-work',
        ],
        'nextCursor': 123,
      });
      expect(page.works, hasLength(1));
      expect(page.works.single.tags, isEmpty);
      expect(page.works.single.lockedTags, isEmpty);
      expect(page.works.single.youtubePrivacyStatus, isNull);
      expect(page.works.single.bookmarkCount, 7);
      expect(page.nextCursor, isNull);
    });

    test('repost page and user ref with mistyped fields', () {
      final page = ApiRepostPage.fromJson({
        'reposts': 'none',
        'nextCursor': true,
        'hiddenWorkKeys': {'a': 1},
      });
      expect(page.reposts, isEmpty);
      expect(page.nextCursor, isNull);
      expect(page.hiddenWorkKeys, isEmpty);

      final ref = ApiUserRef.fromJson({
        'niarimUserId': 'u1',
        'channelName': 9,
        'channelAvatarUrl': ['x'],
      });
      expect(ref.channelName, isNull);
      expect(ref.channelAvatarUrl, isNull);
      expect(ref.displayName, 'u1');

      final ranking = ApiRankingPage.fromJson({
        'period': 'week',
        'works': null,
        'nextCursor': 0,
        'windowId': 5,
      });
      expect(ranking.works, isEmpty);
      expect(ranking.nextCursor, isNull);
      expect(ranking.windowId, isNull);
    });
  });

  group('mute tags', () {
    test('typed with # and spaces still mutes the tag', () async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      await service.setMutedTags(['＃ 作画', '# #風景', '　人物　']);
      service.replaceWorksForTest([
        _work(id: 'a', tags: const ['作画']),
        _work(id: 'b', tags: const ['風景']),
        _work(id: 'c', tags: const ['人物']),
        _work(id: 'd', tags: const ['作画風']),
      ]);
      final muted = {
        for (final work in service.works) work.id: service.isWorkMuted(work),
      };
      expect(muted, {'a': true, 'b': true, 'c': true, 'd': false});
    });
  });

  group('saved searches and history', () {
    Widget plazaApp() => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CommunityService()),
        ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ],
      child: const MaterialApp(
        locale: Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CommunityScreen(),
      ),
    );

    Future<void> openSearchTab(WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(plazaApp());
      await tester.pumpAndSettle();
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(3);
      await tester.pumpAndSettle();
    }

    testWidgets('broken saved list does not take the history down', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'community.savedSearches.v1.guest': '[{"name": broken',
        'community.searchHistory.v1.guest': jsonEncode([
          {'name': 42, 'query': '手描き', 'tagMode': 'yes'},
          {'query': ''},
          'junk',
        ]),
      });
      await openSearchTab(tester);
      await tester.tap(
        find.byKey(const Key('communitySearchHistoryAccordion')),
      );
      await tester.pumpAndSettle();
      // The mistyped name falls back to the query; the empty/junk
      // entries are dropped instead of crashing the list.
      expect(find.text('手描き'), findsWidgets);
      expect(
        find.byKey(const ValueKey('communitySearchHistory-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('communitySearchHistory-1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('broken history does not take the saved list down', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'community.savedSearches.v1.guest': jsonEncode([
          {'name': 'お気に入り', 'query': '風景', 'minimumViews': 'many'},
        ]),
        'community.searchHistory.v1.guest': '{"not":"a list"}',
      });
      await openSearchTab(tester);
      await tester.tap(find.byKey(const Key('communitySavedSearchAccordion')));
      await tester.pumpAndSettle();
      expect(find.text('お気に入り'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('posting', () {
    testWidgets('double tap during the consent check posts only once', (
      tester,
    ) async {
      // No legal consent yet: the first tap parks in the consent dialog,
      // before _busy is set. A second tap must not start a second post.
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      final community = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://niarim.invalid',
            maxGetRetries: 0,
            tokenProvider: () async => 'id-token',
            httpClient: MockClient((request) async {
              calls.add('${request.method} ${request.url.path}');
              return switch (request.url.path) {
                '/me/post-quota' => http.Response(
                  jsonEncode({'remaining': 0}),
                  200,
                  headers: {'content-type': 'application/json'},
                ),
                _ => http.Response('{"error":"no route"}', 404),
              };
            }),
          ),
        ),
      );
      tester.view.physicalSize = const Size(480, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
            ChangeNotifierProvider.value(value: community),
          ],
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CommunityPostScreen(
              createUploader: () => YoutubeUploadService(
                httpClient: MockClient((_) async => fail('nothing may upload')),
              ),
            ),
          ),
        ),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 100));

      final l10n = lookupAppLocalizations(const Locale('ja'));
      await seedCommunityPostExportedVideo(tester);
      for (final field in ['communityPostTitle', 'communityPostYoutubeTitle']) {
        await tester.enterText(find.byKey(Key(field)), 'My film');
      }
      Future<void> tapVisible(Finder finder) async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
        await tester.pump();
        await tester.tap(finder.hitTestable());
        await tester.pump();
      }

      await tapVisible(find.text(l10n.communityPostPickVideo));
      await tester.pump(const Duration(milliseconds: 500));
      await tapVisible(communityPostExportedVideo('film.mp4'));
      for (final group in [
        'communityYoutubeSyntheticMedia',
        'communityYoutubeMadeForKids',
      ]) {
        await tapVisible(
          find.descendant(
            of: find.byKey(Key(group)),
            matching: find.widgetWithText(
              RadioListTile<bool>,
              l10n.customAutomationNo,
            ),
          ),
        );
      }

      final submit = find.byKey(const Key('communityPostSubmitButton'));
      await tapVisible(submit);
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      // The consent dialog is up and the submit button is already
      // disabled, so a second tap cannot queue another post.
      expect(find.byKey(const Key('legalConsentAgree')), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);

      await tester.tap(find.byKey(const Key('legalConsentAgree')));
      await pumpRealAsync(tester, const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(calls, ['GET /me/post-quota']);
      expect(tester.takeException(), isNull);
    });
  });
}
