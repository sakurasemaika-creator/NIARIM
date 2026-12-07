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
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';

/// 開くたびの取り直しが画面にすぐ反映されること。
///
/// - 投稿したばかりなどで数が一度も取れていない作品は、取り直しが終わる
///   まで「取得中」で、終わったら取れた数が表示される。
/// - 取り直し中は前回取れた数が表示されたままになり、終わったら新しい数に
///   置き換わる。取り直しに失敗しても前回の数は消えない。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  CommunityWork makeWork({
    required String id,
    int? viewCount,
    int? likeCount,
    int? commentCount,
  }) => CommunityWork(
    id: id,
    title: 'テスト作品',
    authorId: 'author_01',
    authorName: 'あにめ工房ミラ',
    viewCount: viewCount,
    likeCount: likeCount,
    commentCount: commentCount,
    bookmarkCount: 3,
    // 再生回数・高評価数・コメント数と数字が被らないようにする。
    repostCount: 7,
    postedAt: DateTime(2026, 12, 1, 10, 0),
    durationSeconds: 60,
    thumbnailColorIndex: 0,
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

  http.Response playbackAvailable({
    int? viewCount,
    int? likeCount,
    int? commentCount,
  }) => http.Response(
    jsonEncode({
      'status': 'available',
      'viewCount': ?viewCount,
      'likeCount': ?likeCount,
      'commentCount': ?commentCount,
    }),
    200,
    headers: {'content-type': 'application/json'},
  );

  test('playback-status の答えに取れた数が含まれるときに読み取る', () async {
    final httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'status': 'available',
          'viewCount': 42,
          'likeCount': 9,
          'commentCount': 4,
        }),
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
    expect(result.viewCount, 42);
    expect(result.likeCount, 9);
    expect(result.commentCount, 4);
  });

  test('playback-status の答えに数が無いときは数を返さない', () async {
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
    expect(result.status, CommunityPlaybackStatus.available);
    expect(result.viewCount, isNull);
    expect(result.likeCount, isNull);
    expect(result.commentCount, isNull);
  });

  test('playback-status の答えにキッズ向けが含まれるときに読み取る', () async {
    final httpClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'status': 'available', 'youtubeMadeForKids': true}),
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
    expect(result.youtubeMadeForKids, isTrue);
  });

  test('playback-status の答えにキッズ向けが無いときは null のまま', () async {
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
    expect(result.youtubeMadeForKids, isNull);
  });

  test('取り直したキッズ向けの判定はキャッシュに反映され、無いときは前回のまま', () {
    final community = CommunityService();
    addTearDown(community.dispose);
    community.replaceWorksForTest([
      makeWork(id: 'w1', viewCount: 100, likeCount: 5, commentCount: 2),
    ]);
    expect(community.byId('w1')?.youtubeMadeForKids, isFalse);

    community.applyRefreshedMadeForKids('w1', true);
    expect(community.byId('w1')?.youtubeMadeForKids, isTrue);

    // 答えに含まれないときは前回のまま。
    community.applyRefreshedMadeForKids('w1', null);
    expect(community.byId('w1')?.youtubeMadeForKids, isTrue);

    // 知らない作品では何もしない。
    community.applyRefreshedMadeForKids('unknown', true);
    expect(community.byId('unknown'), isNull);
  });

  test('取り直した数はキャッシュに反映され、無いときは前回の数のまま', () {
    final community = CommunityService();
    addTearDown(community.dispose);
    community.replaceWorksForTest([
      makeWork(id: 'w1', viewCount: 100, likeCount: 5, commentCount: 2),
    ]);

    community.applyRefreshedCounts(
      'w1',
      viewCount: 42,
      likeCount: 9,
      commentCount: 4,
    );
    expect(community.byId('w1')?.viewCount, 42);
    expect(community.byId('w1')?.likeCount, 9);
    expect(community.byId('w1')?.commentCount, 4);

    // 取れなかった項目は前回の数のまま。片方だけ取れたときも同じ。
    community.applyRefreshedCounts('w1', likeCount: 10);
    expect(community.byId('w1')?.viewCount, 42);
    expect(community.byId('w1')?.likeCount, 10);
    expect(community.byId('w1')?.commentCount, 4);
    community.applyRefreshedCounts('w1');
    expect(community.byId('w1')?.viewCount, 42);
    expect(community.byId('w1')?.likeCount, 10);
    expect(community.byId('w1')?.commentCount, 4);

    // 知らない作品では何もしない。
    community.applyRefreshedCounts('unknown', likeCount: 1);
    expect(community.byId('unknown'), isNull);
  });

  testWidgets('数が無い作品を開くと「取得中」から取れた数に変わる', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(makeWork(id: 'w1'));
    // 投稿者は確認中でも内容が見えるため、取り直し中の表示も確認できる。
    community.setCurrentUserId('author_01');
    await pumpDetail(tester, community, 'w1');

    // 取り直しが終わるまで「取得中」。
    await tester.pump();
    expect(find.text('取得中'), findsNWidgets(3));

    playbackResponse.complete(
      playbackAvailable(viewCount: 42, likeCount: 9, commentCount: 4),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('community-like-count-w1')),
      findsOneWidget,
    );
    expect(find.text('42'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('取得中'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('取り直し中は前回の数が表示されたままになる', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(
      makeWork(id: 'w1', viewCount: 100, likeCount: 5, commentCount: 2),
    );
    community.setCurrentUserId('author_01');
    await pumpDetail(tester, community, 'w1');

    // 取り直しが終わるまで前回の数が表示されたまま。
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('取得中'), findsNothing);

    playbackResponse.complete(
      playbackAvailable(viewCount: 42, likeCount: 9, commentCount: 4),
    );
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('100'), findsNothing);
    expect(find.text('5'), findsNothing);
    expect(find.text('2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('見る人が開くと確認が終わってから取れた数が表示される', (tester) async {
    final playbackResponse = Completer<http.Response>();
    final community = await makeServiceWithPlayback(playbackResponse);
    community.applyServerWork(makeWork(id: 'w1'));
    await pumpDetail(tester, community, 'w1');

    // 見る人には確認が終わるまで内容を見せない（再生可否の確認画面）。
    await tester.pump();
    expect(find.text('取得中'), findsNothing);
    expect(find.text('42'), findsNothing);

    playbackResponse.complete(
      playbackAvailable(viewCount: 42, likeCount: 9, commentCount: 4),
    );
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('取得中'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
