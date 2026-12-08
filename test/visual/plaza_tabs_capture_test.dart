// 広場の5タブを7言語で撮る、紹介PV v7用のキャプチャ取得テスト。
//
// 依頼：作品広場の各タブを紹介する時、タブを切り替えても画面が変わらない
// のは変だという指摘（2026-12-08）。v6は新着タブの1枚
// （plaza-v7-<lang>.webp）を5タブ全部に使い回し、ピンクの下線だけを
// 動かしていた。
//
// 対応：タブごとに実際のFlutterの広場画面を撮る。フォロー中・ブックマーク
// のタブが空にならないよう、見本作品の作者をフォローし、作品をブックマーク
// してから撮る（バックエンド無しでは見本作品が並ぶ）。
//
// 出力は build/plaza-tabs-capture/<lang>-<tab>.png（720×1520、35枚）と
// manifest.txt。lang は ja/en/ko/zh-Hans/zh-Hant/fr/es、
// tab は new/ranking/following/search/bookmarks。
// 画面は 360×760 logical at 2x（plaza-v7-<lang>.webp と同じ大きさ）。
//
// 2026-12-08 追加（所有者の指示）：広場パートで横画面の作品詳細画面と
// 縦画面モードも紹介するため、言語ごとに2枚足す。
// - <lang>-detail.png：横画面の見本作品の詳細画面を、端末を横向きにした
//   760×360 logical at 2x（1520×720）で撮る。
// - <lang>-vertical.png：縦画面モード（縦画面の作品を全画面で送る画面）を
//   360×760 logical at 2x（720×1520）で撮る。
// 合計49枚。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

/// ファイル名に使う言語スラグと、SharedPreferences の `language` に
/// 入れる値。簡体字中国語の保存値は 'zh'、繁体字中国語は 'zh_Hant'。
const _languages = <({String slug, String prefs})>[
  (slug: 'ja', prefs: 'ja'),
  (slug: 'en', prefs: 'en'),
  (slug: 'ko', prefs: 'ko'),
  (slug: 'zh-Hans', prefs: 'zh'),
  (slug: 'zh-Hant', prefs: 'zh_Hant'),
  (slug: 'fr', prefs: 'fr'),
  (slug: 'es', prefs: 'es'),
];

/// TabBar の並びと同じ順（新着／ランキング／フォロー中／検索／ブックマーク）。
const _tabs = <({int index, String slug})>[
  (index: 0, slug: 'new'),
  (index: 1, slug: 'ranking'),
  (index: 2, slug: 'following'),
  (index: 3, slug: 'search'),
  (index: 4, slug: 'bookmarks'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture every plaza tab in all seven languages', (tester) async {
    final temp = Directory.systemTemp.createTempSync('niarim_plaza_tabs_');
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(720, 1520);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = Directory('build/plaza-tabs-capture')
      ..createSync(recursive: true);
    final manifest = StringBuffer(
      'Plaza tab captures for the v7 introduction video\n'
      'Screen: 720x1520 PNG (360x760 logical at 2x), phone layout\n'
      'Tabs: new/ranking/following/search/bookmarks (communityTab0..4)\n'
      'Plus detail (1520x720, landscape work detail, device rotated) and '
      'vertical (720x1520, vertical mode) per language; 49 PNGs total\n'
      'Languages: ja/en/ko/zh-Hans/zh-Hant/fr/es\n'
      'Language prefs values: ja/en/ko/zh/zh_Hant/fr/es\n',
    );

    for (final language in _languages) {
      await tester.pumpWidget(const SizedBox.shrink());
      SharedPreferences.setMockInitialValues({
        'first_launch': false,
        'language': language.prefs,
        'force_pc_mode': 0,
        firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      });
      final boundary = GlobalKey();
      appRouter.go('/community');
      final providers = await tester.runAsync(buildAppProviders);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MultiProvider(providers: providers!, child: const NiarimApp()),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(CommunityScreen));
      final community = context.read<CommunityService>();
      // フォロー中・ブックマークのタブが空にならないよう、見本作品の
      // 作者をフォローし、作品をブックマークしてから撮る。
      final sample = community.works.first;
      expect(
        await tester.runAsync(
          () => community.toggleFavoriteAuthor(sample.authorId),
        ),
        isTrue,
        reason: '${language.slug} follow ${sample.authorId}',
      );
      expect(
        await tester.runAsync(() => community.toggleBookmark(sample.id)),
        isTrue,
        reason: '${language.slug} bookmark ${sample.id}',
      );
      await tester.pumpAndSettle();
      expect(
        community.favoriteAuthorFeed,
        isNotEmpty,
        reason: '${language.slug} following feed has works',
      );
      expect(
        community.bookmarkedWorksForViewer,
        isNotEmpty,
        reason: '${language.slug} bookmarks have works',
      );

      Future<void> capture(String slug, {String size = '720x1520'}) async {
        expect(
          tester.takeException(),
          isNull,
          reason: '${language.slug} $slug',
        );
        final render =
            boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
        final bytes = await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 2.0);
          final encoded = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          image.dispose();
          return encoded!.buffer.asUint8List();
        });
        final name = '${language.slug}-$slug.png';
        await tester.runAsync(
          () => File('${output.path}/$name').writeAsBytes(bytes!),
        );
        manifest.writeln('$name $size');
      }

      for (final tab in _tabs) {
        await tester.tap(find.byKey(Key('communityTab${tab.index}')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
          tab.index,
          reason: '${language.slug} ${tab.slug} tab selected',
        );
        if (tab.slug == 'search') {
          // 検索タブは検索欄があること。隣のタブの検索欄も
          // PageView のキャッシュで木に残ることがあるため、個数は問わない。
          expect(
            find.byKey(const Key('communitySearchInput')),
            findsWidgets,
            reason: '${language.slug} search tab shows the search field',
          );
        } else if (tab.slug == 'ranking') {
          // ランキングタブは横画面の並び（CommunityRankingWorkList）で、
          // 作品は CommunityRankingWorkCard として出る。CommunityWorkCard
          // ではないので、そちらで作品があることを確かめる。空なら
          // ランキングカードが無く、ここで落ちる。
          expect(
            find.byType(CommunityRankingWorkCard),
            findsWidgets,
            reason: '${language.slug} ranking tab shows works',
          );
        } else {
          expect(
            find.byType(CommunityWorkCard),
            findsWidgets,
            reason: '${language.slug} ${tab.slug} tab shows works',
          );
        }
        await capture(tab.slug);
      }

      // detail（横画面の作品詳細画面）：横画面の見本作品の詳細を、端末を
      // 横向きにした大きさで撮る。PVでは横向きの端末フレームに全体を
      // 収めて見せる。
      final landscapeWorks = [
        for (final work in community.works)
          if (!work.isShort) work,
      ];
      final portraitWorks = [
        for (final work in community.works)
          if (work.isShort) work,
      ];
      expect(
        landscapeWorks,
        isNotEmpty,
        reason: '${language.slug} sample has landscape works',
      );
      expect(
        portraitWorks,
        isNotEmpty,
        reason: '${language.slug} sample has portrait works',
      );
      tester.view.physicalSize = const Size(1520, 720);
      appRouter.go('/community/work/${landscapeWorks.first.id}');
      await tester.pumpAndSettle();
      expect(
        find.byType(CommunityWorkDetailScreen),
        findsOneWidget,
        reason: '${language.slug} detail shows the work detail screen',
      );
      await capture('detail', size: '1520x720');

      // vertical（縦画面モード）：縦画面の作品を全画面で送る画面。広場の
      // 縦画面側で作品を押したときと同じ開き方（openCommunityVerticalMode）
      // で、縦画面の見本作品の先頭から始める。
      tester.view.physicalSize = const Size(720, 1520);
      appRouter.go('/community');
      await tester.pumpAndSettle();
      openCommunityVerticalMode(
        tester.element(find.byType(CommunityScreen)),
        works: portraitWorks,
        start: portraitWorks.first,
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(CommunityShortsScreen),
        findsOneWidget,
        reason: '${language.slug} vertical shows the vertical mode',
      );
      await capture('vertical');

      debugPrint('PLAZA_TABS_CAPTURE ${language.slug} done');
    }

    File('${output.path}/manifest.txt').writeAsStringSync(manifest.toString());
    expect(tester.takeException(), isNull);
    debugPrint('PLAZA_TABS_CAPTURE_PASS');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 8)));
}
