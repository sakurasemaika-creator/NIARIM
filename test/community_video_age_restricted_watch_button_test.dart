// An age-restricted video (restricted by YouTube after it was posted)
// stays in the plaza, but the embedded player refuses it. The app shows a
// "Watch on YouTube" button instead, opening the video externally.
// Posting an age-restricted video is still refused (400
// VIDEO_AGE_RESTRICTED) — this is only for videos YouTube restricted
// after they were posted.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  CommunityWork makeWork({
    required String id,
    bool youtubeAgeRestricted = false,
  }) => CommunityWork(
    id: id,
    title: 'テスト作品',
    authorId: 'author_01',
    authorName: 'あにめ工房ミラ',
    bookmarkCount: 3,
    repostCount: 7,
    postedAt: DateTime(2026, 12, 1, 10, 0),
    durationSeconds: 60,
    thumbnailColorIndex: 0,
    youtubeAgeRestricted: youtubeAgeRestricted,
  );

  Future<CommunityService> makeServiceWithPlayback(
    Completer<http.Response> playbackResponse,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/playback-status')) {
        return playbackResponse.future;
      }
      return http.Response('{}', 200);
    });
    final apiClient = NiarimApiClient(
      baseUrl: 'https://mock.invalid',
      httpClient: httpClient,
      tokenProvider: () async => 'T',
      maxGetRetries: 0,
      retryBackoff: Duration.zero,
    );
    final community = CommunityService(api: CommunityApi(apiClient));
    addTearDown(community.dispose);
    addTearDown(apiClient.close);
    return community;
  }

  Future<void> pumpDetail(
    WidgetTester tester,
    CommunityService community,
    String workId,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityWorkDetailScreen(workId: workId),
        ),
      ),
    );
  }

  http.Response playbackAvailable({bool? youtubeAgeRestricted}) =>
      http.Response(
        jsonEncode({
          'status': 'available',
          'youtubeAgeRestricted': ?youtubeAgeRestricted,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );

  test('playback-status の答えに年齢制限が含まれるときに読み取る', () async {
    final httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'available', 'youtubeAgeRestricted': true}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://mock.invalid',
        httpClient: httpClient,
        tokenProvider: () async => 'T',
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
      ),
    );
    final result = await api.playbackStatus('w1');
    expect(result.status, CommunityPlaybackStatus.available);
    expect(result.youtubeAgeRestricted, isTrue);
  });

  test('playback-status の答えに年齢制限が無いときは null のまま', () async {
    final httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'available'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://mock.invalid',
        httpClient: httpClient,
        tokenProvider: () async => 'T',
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
      ),
    );
    final result = await api.playbackStatus('w1');
    expect(result.youtubeAgeRestricted, isNull);
  });

  test('取り直した年齢制限の判定はキャッシュに反映され、無いときは前回のまま', () {
    final community = CommunityService();
    addTearDown(community.dispose);
    community.replaceWorksForTest([makeWork(id: 'w1')]);
    expect(community.byId('w1')?.youtubeAgeRestricted, isFalse);

    community.applyRefreshedAgeRestricted('w1', true);
    expect(community.byId('w1')?.youtubeAgeRestricted, isTrue);

    // 答えに含まれないときは前回のまま。
    community.applyRefreshedAgeRestricted('w1', null);
    expect(community.byId('w1')?.youtubeAgeRestricted, isTrue);

    // 知らない作品では何もしない。
    community.applyRefreshedAgeRestricted('unknown', true);
    expect(community.byId('unknown'), isNull);
  });

  testWidgets('年齢制限の作品は埋め込みの代わりに「YouTubeでみる」ボタンが出る', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(makeWork(id: 'w1', youtubeAgeRestricted: true));
    await pumpDetail(tester, community, 'w1');

    playbackResponse.complete(playbackAvailable(youtubeAgeRestricted: true));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('communityDetailWatchOnYoutube')),
      findsOneWidget,
    );
    // The player-area button carries the full label. The existing action
    // button below also says "YouTubeでみる" at the full-name stage (it
    // shortens to "YouTube", then to an icon, as the width narrows), so the
    // full label can appear twice; locate each button on its own: the
    // player-area one by its key, the action one by its always-full-name
    // tooltip.
    expect(
      find.descendant(
        of: find.byKey(const Key('communityDetailWatchOnYoutube')),
        matching: find.text('YouTubeでみる'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('YouTubeでみる'), findsOneWidget);
    expect(find.byKey(const Key('communityDetailPlayer')), findsNothing);
    expect(find.byKey(const Key('communityDetailSwipeToMini')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('開いたあとに年齢制限が付いた作品もボタンに変わる', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(makeWork(id: 'w1'));
    await pumpDetail(tester, community, 'w1');

    playbackResponse.complete(playbackAvailable(youtubeAgeRestricted: true));
    await tester.pumpAndSettle();

    expect(community.byId('w1')?.youtubeAgeRestricted, isTrue);
    expect(
      find.byKey(const Key('communityDetailWatchOnYoutube')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('communityDetailPlayer')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('年齢制限のない作品はサムネイル＋再生ボタンが出て、押すとプレーヤーが出る', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(makeWork(id: 'w1'));
    await pumpDetail(tester, community, 'w1');

    playbackResponse.complete(playbackAvailable());
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('communityDetailWatchOnYoutube')),
      findsNothing,
    );
    // 初期表示はサムネイル＋大きな再生ボタンだけ。プレーヤーは
    // まだ読み込まない（2026-12-25）。
    expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
    expect(find.byKey(const Key('communityDetailPlayButton')), findsOneWidget);
    expect(find.byType(CommunityYoutubePlayer), findsNothing);

    await tester.tap(find.byKey(const Key('communityDetailPlayButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communityDetailPlayButton')), findsNothing);
    expect(find.byType(CommunityYoutubePlayer), findsOneWidget);
    expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
