import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

/// The number on each ranked work is the server's place within its side of
/// the plaza (ties share the better place), the place the ranking missions
/// settle on. Counting the cards one by one gave tied works different
/// numbers and moved every later number when a blocked author's work was
/// left out. A server without places still gets numbers in order.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const headers = {'content-type': 'application/json; charset=utf-8'};

  Map<String, dynamic> workJson(
    String id, {
    required bool portrait,
    required int score,
    int? place,
  }) => {
    'workId': id,
    'authorId': 'author_$id',
    'channelName': 'Author $id',
    'channelAvatarUrl': '',
    'title': 'Work $id',
    'postedAt': '2027-01-10T12:00:00.000Z',
    'youtubeUrl': 'https://www.youtube.com/watch?v=$id',
    'thumbnailUrl': '',
    'viewCount': 0,
    'likeCount': 0,
    'commentCount': 0,
    'bookmarkCount': score,
    'periodBookmarkCount': score,
    'rankingPlace': ?place,
    'repostCount': 0,
    'isShort': portrait,
    'tags': <String>[],
    'lockedTags': <String>[],
    'isNiarimPublished': true,
    'containsGenerativeAiImageOrVideo': false,
  };

  // The ranking as the server orders it: both sides together.
  List<Map<String, dynamic>> rankingWorks({
    bool places = true,
    bool leaveOutL2 = false,
  }) => [
    workJson('L1', portrait: false, score: 30, place: places ? 1 : null),
    workJson('P1', portrait: true, score: 30, place: places ? 1 : null),
    if (!leaveOutL2)
      workJson('L2', portrait: false, score: 20, place: places ? 2 : null),
    workJson('L3', portrait: false, score: 20, place: places ? 2 : null),
    workJson('P2', portrait: true, score: 10, place: places ? 2 : null),
    workJson('L4', portrait: false, score: 5, place: places ? 4 : null),
  ];

  CommunityService serviceWith(
    List<Map<String, dynamic>> ranked, {
    List<http.Request>? requests,
  }) => CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        httpClient: MockClient((request) async {
          requests?.add(request);
          final reposts =
              request.url.queryParameters['metric'] == 'reposts' ||
              request.url.path == '/ranking/reposts';
          final body = request.url.path.startsWith('/ranking')
              ? {
                  'period': reposts ? 'reposts' : 'daily',
                  'metric': reposts ? 'reposts' : 'periodBookmarks',
                  'windowId': reposts ? null : '20270110',
                  'works': ranked,
                  'nextCursor': null,
                }
              : {'works': <Object>[], 'nextCursor': null};
          return http.Response(jsonEncode(body), 200, headers: headers);
        }),
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
      ),
    ),
  );

  Widget host(
    CommunityService service, {
    Locale locale = const Locale('ja'),
  }) => MultiProvider(
    providers: [
      ChangeNotifierProvider<CommunityService>.value(value: service),
      ChangeNotifierProvider<SettingsService>(create: (_) => SettingsService()),
      ChangeNotifierProvider<PremiumService>(create: (_) => PremiumService()),
      ChangeNotifierProvider<CommunityPreviewService>(
        create: (_) => CommunityPreviewService(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const CommunityScreen(),
    ),
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<String, int?>> shownPlaces(
    WidgetTester tester,
    CommunityService service,
    CommunityOrientation side,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await service.setPlazaOrientation(side);
    await tester.pumpWidget(host(service));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.tap(find.byKey(const Key('communityTab1')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    return {
      for (final card in tester.widgetList<CommunityRankingWorkCard>(
        find.byType(CommunityRankingWorkCard),
      ))
        card.work.id: card.rank,
    };
  }

  testWidgets('repost ranking direction changes refetch the repost endpoint', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final service = serviceWith(rankingWorks(), requests: requests);
    addTearDown(service.dispose);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(service));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.tap(find.byKey(const Key('communityTab1')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    // Period and metric are single choices in joined segmented controls
    // (like the orientation switch): no check marks, only the chosen
    // segment is coloured. Periods run shortest first, and the initial
    // selection is daily bookmarks (not all-time).
    expect(find.byIcon(Icons.check), findsNothing);
    final periodSwitch = tester.widget<SegmentedButton>(
      find.byKey(const Key('communityRankingPeriodSwitch')),
    );
    expect(periodSwitch.showSelectedIcon, isFalse);
    expect(periodSwitch.segments.map((segment) => segment.value.toString()), [
      '_RankingPeriod.daily',
      '_RankingPeriod.weekly',
      '_RankingPeriod.monthly',
      '_RankingPeriod.yearly',
      '_RankingPeriod.allTime',
    ]);
    expect(periodSwitch.selected.single.toString(), '_RankingPeriod.daily');
    final metricSwitch = tester.widget<SegmentedButton>(
      find.byKey(const Key('communityRankingMetricSwitch')),
    );
    expect(metricSwitch.showSelectedIcon, isFalse);
    expect(metricSwitch.selected.single.toString(), '_RankingSort.bookmarks');
    // Shortest period is leftmost.
    expect(
      tester
          .getTopLeft(find.byKey(const Key('communityRankingPeriod_daily')))
          .dx,
      lessThan(
        tester
            .getTopLeft(find.byKey(const Key('communityRankingPeriod_allTime')))
            .dx,
      ),
    );

    // Ranking metric selectors live beside the period chips. There is
    // no posted-date ordering menu beside them any more.
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    await tester.tap(find.byKey(const Key('communityRankingRepostsPill')));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/ranking/daily');
    expect(requests.last.url.queryParameters['metric'], 'reposts');
    expect(requests.last.url.queryParameters['ascending'], isNull);

    await tester.tap(find.byTooltip('降順（多い順）'));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/ranking/daily');
    expect(requests.last.url.queryParameters['metric'], 'reposts');
    expect(requests.last.url.queryParameters['ascending'], 'true');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ranking list renders at PC width 1440 without unbounded flex', (
    tester,
  ) async {
    final service = serviceWith(rankingWorks());
    addTearDown(service.dispose);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(service));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.tap(find.byKey(const Key('communityTab1')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CommunityRankingWorkCard), findsWidgets);
  });

  // 幅1024では左レール（96＋区切り1）の分だけ本文が927しかなく、
  // 期間520＋指標300＋右の操作96＋余白ではみ出していた。境界の
  // 幅と、右に表示サイズのセグメントが増える大きなサムネイル表示でも
  // 1行に収まることを確かめる。
  testWidgets('ranking controls fit the body width at PC boundary widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // 実フォントで測る（既定のテストフォントは全グリフが正方形で、
    // 英語ラベルの幅が実機と大きく違う）。
    await loadAppFonts(tester);
    final cases = <(double, String, Locale)>[
      for (final width in [900.0, 1024.0, 1096.0, 1097.0, 1280.0, 1440.0])
        for (final layout in ['horizontal', 'largeThumbnail'])
          (width, layout, const Locale('ja')),
    ];
    for (final (width, layout, locale) in cases) {
      final service = serviceWith(rankingWorks());
      addTearDown(service.dispose);
      SharedPreferences.setMockInitialValues({
        'community.rankingLayout.v1': layout,
      });
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(
        KeyedSubtree(
          key: ValueKey('$width-$layout-${locale.languageCode}'),
          child: host(service, locale: locale),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.tap(find.byKey(const Key('communityTab1')));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      final scope = '$width $layout ${locale.languageCode}';
      expect(tester.takeException(), isNull, reason: scope);
      for (final key in [
        'communityRankingPeriodSwitch',
        'communityRankingMetricSwitch',
        'communityRankingLayoutButton',
        if (layout == 'largeThumbnail' && width >= 1024)
          'communityRankingTileSizeSegment',
      ]) {
        final rect = tester.getRect(find.byKey(Key(key)));
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$scope $key');
        expect(
          rect.right,
          lessThanOrEqualTo(width + 0.5),
          reason: '$scope $key',
        );
      }
      if (width == 1024 && layout == 'horizontal') {
        // 左ナビレールが細くなり本文が広がったため、期間は元の520の
        // まま収まる（それ以上には広がらない）。
        expect(
          tester
              .getRect(find.byKey(const Key('communityRankingPeriodSwitch')))
              .width,
          lessThanOrEqualTo(520),
          reason: scope,
        );
      }
      if (width == 1440 && layout == 'horizontal') {
        // 余裕のある幅では元の大きさのまま。
        expect(
          tester
              .getRect(find.byKey(const Key('communityRankingPeriodSwitch')))
              .width,
          closeTo(520, 0.5),
          reason: scope,
        );
        expect(
          tester
              .getRect(find.byKey(const Key('communityRankingMetricSwitch')))
              .width,
          closeTo(300, 0.5),
          reason: scope,
        );
      }
    }
  });

  testWidgets('tied works share the place the server gives, on each side', (
    tester,
  ) async {
    final service = serviceWith(rankingWorks());
    addTearDown(service.dispose);
    expect(await shownPlaces(tester, service, CommunityOrientation.landscape), {
      'L1': 1,
      'L2': 2,
      'L3': 2,
      'L4': 4,
    });
    expect(service.rankingPlaces['P2'], 2);
    // The badges say the same places.
    expect(
      find.byKey(const ValueKey('communityRankMedal-2')),
      findsNWidgets(2),
    );
    expect(find.byKey(const ValueKey('communityRankNumber-4')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the portrait side shows its own places', (tester) async {
    final service = serviceWith(rankingWorks());
    addTearDown(service.dispose);
    expect(await shownPlaces(tester, service, CommunityOrientation.portrait), {
      'P1': 1,
      'P2': 2,
    });
  });

  testWidgets('a work the server leaves out does not move the others', (
    tester,
  ) async {
    // The viewer blocked L2's author: the server leaves it out, the places
    // of the others stay.
    final service = serviceWith(rankingWorks(leaveOutL2: true));
    addTearDown(service.dispose);
    expect(await shownPlaces(tester, service, CommunityOrientation.landscape), {
      'L1': 1,
      'L3': 2,
      'L4': 4,
    });
  });

  testWidgets(
    'without places from the server the works are numbered in order',
    (tester) async {
      final service = serviceWith(rankingWorks(places: false));
      addTearDown(service.dispose);
      expect(service.rankingPlaces, isEmpty);
      expect(
        await shownPlaces(tester, service, CommunityOrientation.landscape),
        {'L1': 1, 'L2': 2, 'L3': 3, 'L4': 4},
      );
    },
  );
}
