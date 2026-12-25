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
//
// 2026-12-08 修正（所有者の意図の確認）：「横画面」は端末を横向きにする
// のではなく、端末は縦向きのまま、横に長い動画の作品の詳細画面を開いた
// 状態のこと。detail も 360×760 logical at 2x（720×1520）で撮る。
// vertical はスマホでは概要欄・コメントの欄を開かず、動画が一番大きく
// 見える通常表示で撮る（欄が閉じていることを assert）。PCでは右側に
// 作品詳細情報（概要欄）が常に出ている状態で撮る（所有者の指定、
// 2026-12-09。PCはスペースが余るので情報を常に出しておく）。
//
// 2026-12-08 追加（所有者の指示）：detail・vertical の再生欄が
// 「YouTube動画が連携されていません」の空の領域になっていたため、
// 見本作品にポスター絵を持たせて撮り直す。詳細・縦画面の再生欄は
// 作品IDをYouTube動画IDとしてプレーヤーを出す経路しか無く、
// thumbnailUrl は一覧の表紙にしか使われない。そのため見本作品のIDを
// 動画IDの形（11文字）にし、テスト用の差し替え口
// CommunityYoutubePlayer.debugPlayerBuilder で、再生欄に作品の
// ポスター絵（夜の列車・風車・灯台をコードで描く）を出す。
// thumbnailUrl は空のままなので、タブ一覧の見た目は変わらない。
//
// 2026-12-08 追加（所有者の指示）：PVの左側にPC版UIも載せるため、同じ
// 場面をPC幅（1280×800 logical at 2x、2560×1600、force_pc_mode=1）でも
// 撮り、<lang>-<tab>-pc.png として足す（計98枚）。広場・詳細・縦画面は
// 幅だけでレイアウトが決まる（タブは全幅グリッド、詳細は中央720px
// カラム、縦画面は動画＋操作レール＋情報列の横並び）。
//
// 2026-12-09 追加：概要欄の説明文はサーバーから別に読むため、見本作品
// （バックエンド無し）では空になっていた。テスト用の差し替え口
// CommunityWorkDescription.debugDescriptionBuilder で言語ごとの見本の
// 説明文を入れ、詳細・PC縦画面の概要欄に出ることを assert する。
//
// 2026-12-09 追加（所有者の指示）：広場紹介の後に「テーマカラーは自由に
// 変えられる」場面を差し込むため、テーマ設定画面（/settings/theme）を
// 組み込みプリセット6色（赤・オレンジ・イエロー・グリーン・ブルー・
// パープル、いずれもライト）で順に撮り、<lang>-theme-0.png〜
// <lang>-theme-5.png（PC版は -pc 接尾辞）として足す。PVではスマホ・PC
// とも同じ順で切り替え、色が順に変わっていく表現にする。配色の取り込み
// はテーマ一覧の行タップと同じ ThemeService.adoptPresetColors を直接
// 呼ぶ（知らせの帯が画面に残らないようにするため）。計182枚。
// 2026-12-09 追加（所有者の指示）：作品詳細画面の全体（投稿者名より下の
// 制作情報・タグ・概要欄、左カラムのボタン類、右カラムのコメントまで）を確認できる
// よう、日本語・PC幅のみ縦長ビューポート（1280×1600 logical at 2x、
// 2560×3200）で ja-detail-full-pc.png（閲覧者視点）と
// ja-detail-owner-full-pc.png（投稿者視点）を足す。計212枚。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/screens/community/widgets/community_work_description.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_banner.dart';
import 'package:niarim/screens/settings/theme_settings_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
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

/// テーマカラー場面で順に取り込む組み込みプリセット（虹の順に6色）。
/// PVでは theme-0 から theme-5 へ切り替えて色の変化を見せる。
const _themePresetIds = <String>[
  'default_light',
  'orange_light',
  'yellow_light',
  'green_light',
  'blue_light',
  'purple_light',
];

/// TabBar の並びと同じ順（新着／ランキング／フォロー中／検索／ブックマーク）。
const _tabs = <({int index, String slug})>[
  (index: 0, slug: 'new'),
  (index: 1, slug: 'ranking'),
  (index: 2, slug: 'following'),
  (index: 3, slug: 'search'),
  (index: 4, slug: 'bookmarks'),
];

/// 見本作品の概要欄の説明文（言語ごと）。実作品ではサーバーから読む。
const _sampleDescriptions = <String, String>{
  'ja': '静かな海辺の朝を、1コマずつ手で描きました。光と波の移り変わりを楽しんでください。',
  'en':
      'A quiet morning by the sea, drawn frame by frame by hand. '
      'Enjoy the shifting light and waves.',
  'ko': '고요한 바닷가의 아침을 한 프레임씩 손으로 그렸습니다. 빛과 파도의 변화를 즐겨 주세요.',
  'zh-Hans': '静静的海边清晨，一帧一帧亲手绘制。请欣赏光影与海浪的变化。',
  'zh-Hant': '靜靜的海邊清晨，一格一格親手繪製。請欣賞光影與海浪的變化。',
  'fr':
      'Un matin calme au bord de la mer, dessiné image par image à la '
      'main. Profitez de la lumière et des vagues.',
  'es':
      'Una mañana tranquila junto al mar, dibujada a mano fotograma a '
      'fotograma. Disfruta de la luz y las olas.',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture every plaza tab in all seven languages', (tester) async {
    // 詳細・縦画面の再生欄に、作品のポスター絵を出す（冒頭の説明参照）。
    CommunityYoutubePlayer.debugPlayerBuilder = _posterSurface;
    addTearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);
    // 概要欄の説明文（見本作品にはサーバーが無いため差し替え口から入れる）。
    var currentSlug = 'ja';
    CommunityWorkDescription.debugDescriptionBuilder = (_) =>
        _sampleDescriptions[currentSlug];
    addTearDown(() => CommunityWorkDescription.debugDescriptionBuilder = null);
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
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = Directory('build/plaza-tabs-capture')
      ..createSync(recursive: true);
    final manifest = StringBuffer(
      'Plaza tab captures for the v7 introduction video\n'
      'Screen: 720x1520 PNG (360x760 logical at 2x), phone layout\n'
      'Tabs: new/ranking/following/search/bookmarks (communityTab0..4)\n'
      'Plus detail (720x1520, landscape-aspect work detail on a portrait '
      'device) and vertical (720x1520, vertical mode, panel closed on '
      'phone / about panel open on PC) per '
      'language; 49 PNGs total\n'
      'Plus PC width: 2560x1600 PNG (1280x800 logical at 2x, '
      'force_pc_mode=1), files suffixed -pc; 98 PNGs total\n'
      'Plus theme colors: theme-0..theme-5 (theme settings screen in '
      'six built-in presets, red/orange/yellow/green/blue/purple, '
      'all light) per language and width; 182 PNGs total\n'
      'Plus store-screenshot scenes (phone only): ranking-loggedin '
      '(ranking tab without the sign-in banner, via '
      'LoginBonusSignInBanner.debugForceSignedIn) and detail-viewer '
      '(work detail as a non-owner viewer, no owner switches); '
      '196 PNGs total\n'
      'Plus detail full page (ja PC only): ja-detail-full-pc.png '
      '(viewer) and ja-detail-owner-full-pc.png (owner) at '
      '2560x3200 PNG (1280x1600 logical at 2x); 212 PNGs total\n'
      'Languages: ja/en/ko/zh-Hans/zh-Hant/fr/es\n'
      'Language prefs values: ja/en/ko/zh/zh_Hant/fr/es\n',
    );

    for (final pc in const [false, true]) {
      tester.view.physicalSize = pc
          ? const Size(2560, 1600)
          : const Size(720, 1520);
      tester.view.devicePixelRatio = 2.0;
      for (final language in _languages) {
        currentSlug = language.slug;
        await tester.pumpWidget(const SizedBox.shrink());
        SharedPreferences.setMockInitialValues({
          'first_launch': false,
          'language': language.prefs,
          'force_pc_mode': pc ? 1 : 0,
          firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
        });
        final boundary = GlobalKey();
        appRouter.go('/community');
        final providers = await tester.runAsync(buildAppProviders);
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MultiProvider(
              providers: providers!,
              child: const NiarimApp(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(CommunityScreen));
        final community = context.read<CommunityService>();
        // 見本作品のIDを動画IDの形に替える（冒頭の説明参照）。並び・題名・
        // 作者・統計はそのままなので、タブ一覧の見た目は変わらない。
        community.replaceWorksForTest([
          for (final (index, work) in community.works.indexed)
            _withPosterId(work, index),
        ]);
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

        Future<void> capture(String slug, {String? sizeLabel}) async {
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
          final name = '${language.slug}-$slug${pc ? '-pc' : ''}.png';
          await tester.runAsync(
            () => File('${output.path}/$name').writeAsBytes(bytes!),
          );
          manifest.writeln(
            '$name ${sizeLabel ?? (pc ? '2560x1600' : '720x1520')}',
          );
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
          } else if (tab.slug == 'ranking' || tab.slug == 'following') {
            // ランキングとフォロー中は横幅いっぱいのカードの並びで、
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

        // ranking-loggedin（ストア紹介画像用）：ランキングタブを、未ログイン
        // 案内バナーの無いログイン済みの見た目で撮る（スマホ・PC両方）。
        // 実ログインは使わず、テスト用seamでバナーだけ消す。既存の
        // ranking.png（バナー有り）の見た目は変えない。
        {
          await tester.tap(find.byKey(const Key('communityTab1')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('loginBonusSignInBanner')),
            findsOneWidget,
            reason: '${language.slug} ranking shows the sign-in banner',
          );
          LoginBonusSignInBanner.debugForceSignedIn.value = true;
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('loginBonusSignInBanner')),
            findsNothing,
            reason:
                '${language.slug} ranking-loggedin hides the sign-in banner',
          );
          expect(
            find.byType(CommunityRankingWorkCard),
            findsWidgets,
            reason: '${language.slug} ranking-loggedin shows works',
          );
          await capture('ranking-loggedin');
          LoginBonusSignInBanner.debugForceSignedIn.value = false;
          await tester.pumpAndSettle();
        }

        // detail（横画面の作品詳細画面）：端末は縦向きのまま、横に長い
        // 動画の見本作品の詳細画面を開いた状態で撮る（所有者の意図）。
        // PVではほかの場面と同じ縦向きの端末フレームに全体を収める。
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
        expect(
          tester.view.physicalSize,
          pc ? const Size(2560, 1600) : const Size(720, 1520),
          reason: '${language.slug} detail keeps the device size',
        );
        appRouter.go('/community/work/${landscapeWorks.first.id}');
        await tester.pumpAndSettle();
        expect(
          find.byType(CommunityWorkDetailScreen),
          findsOneWidget,
          reason: '${language.slug} detail shows the work detail screen',
        );
        // 詳細の初期表示はサムネイル＋大きな再生ボタンだけで、プレーヤーは
        // まだ読み込まない（2026-12-25）。ポスター絵は再生ボタンを押して
        // プレーヤーが出てから現れるので、押してから確かめる。
        expect(
          find.byKey(const Key('communityDetailPlayButton')),
          findsOneWidget,
          reason: '${language.slug} detail shows the play button first',
        );
        expect(
          find.byKey(const Key('plazaCapturePoster')),
          findsNothing,
          reason: '${language.slug} detail loads no player before play',
        );
        await tester.tap(find.byKey(const Key('communityDetailPlayButton')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('plazaCapturePoster')),
          findsOneWidget,
          reason: '${language.slug} detail shows the work poster',
        );
        final detailPoster = tester.getRect(
          find.byKey(const Key('plazaCapturePoster')),
        );
        expect(
          detailPoster.width,
          greaterThan(detailPoster.height),
          reason: '${language.slug} detail video is wider than tall',
        );
        expect(
          find.text(_sampleDescriptions[language.slug]!),
          findsOneWidget,
          reason: '${language.slug} detail shows the description',
        );
        await capture('detail');

        // detail-viewer（ストア紹介画像用）：同じ詳細画面を、所有者ではない
        // 閲覧者として開いた見た目で撮る（スマホ・PC両方）。見本作品の作者は
        // バックエンド無しのダミー自分なので、そのままだと所有者用の
        // 設定スイッチ（公開設定・AI開示）が出る。現在のユーザーIDを
        // 別の閲覧者に差し替えると所有者判定が外れる。
        {
          community.setCurrentUserId('capture-viewer');
          await tester.pumpAndSettle();
          expect(
            community.isOwnWork(landscapeWorks.first),
            isFalse,
            reason: '${language.slug} detail-viewer is not the owner',
          );
          expect(
            find.byType(Switch),
            findsNothing,
            reason: '${language.slug} detail-viewer has no owner switches',
          );
          expect(
            find.text(_sampleDescriptions[language.slug]!),
            findsOneWidget,
            reason: '${language.slug} detail-viewer shows the description',
          );
          await capture('detail-viewer');
          community.setCurrentUserId(null);
          await tester.pumpAndSettle();
        }

        // detail-full / detail-owner-full（所有者の確認用、日本語・PCのみ）：
        // 動画より下（制作情報・タグ・概要欄、左カラムのボタン類、
        // 右カラムのコメント）まで含めた詳細画面全体を、縦長ビューポートで撮る。
        // 既存の detail / detail-viewer の撮影条件は変えない。
        if (pc && language.slug == 'ja') {
          tester.view.physicalSize = const Size(2560, 3200);
          await tester.pumpAndSettle();
          expect(
            find.byType(CommunityWorkDetailScreen),
            findsOneWidget,
            reason: 'ja detail-owner-full shows the work detail screen',
          );
          expect(
            find.byKey(const Key('plazaCapturePoster')),
            findsOneWidget,
            reason: 'ja detail-owner-full shows the work poster',
          );
          expect(
            find.byType(Switch),
            findsWidgets,
            reason: 'ja detail-owner-full shows the owner switches',
          );
          expect(
            find.text(_sampleDescriptions[language.slug]!),
            findsOneWidget,
            reason: 'ja detail-owner-full shows the description',
          );
          await capture('detail-owner-full', sizeLabel: '2560x3200');
          community.setCurrentUserId('capture-viewer');
          await tester.pumpAndSettle();
          expect(
            community.isOwnWork(landscapeWorks.first),
            isFalse,
            reason: 'ja detail-full is not the owner',
          );
          expect(
            find.byType(Switch),
            findsNothing,
            reason: 'ja detail-full has no owner switches',
          );
          expect(
            find.text(_sampleDescriptions[language.slug]!),
            findsOneWidget,
            reason: 'ja detail-full shows the description',
          );
          await capture('detail-full', sizeLabel: '2560x3200');
          community.setCurrentUserId(null);
          tester.view.physicalSize = const Size(2560, 1600);
          await tester.pumpAndSettle();
        }

        // vertical（縦画面モード）：広場の縦画面側で作品を押したときと
        // 同じ開き方（openCommunityVerticalMode）で、縦画面の見本作品の
        // 先頭から始める。スマホでは概要欄・コメントの欄は開かず、動画が
        // 横幅いっぱいに見え、下部3行（タイトル／投稿者・フォロー／操作）の
        // 通常表示で撮る。PCでは右側に作品詳細情報（概要欄）が常に出ている
        // 状態で撮る（所有者の指定、2026-12-09）。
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
        expect(
          find.byKey(const Key('plazaCapturePoster')),
          findsWidgets,
          reason: '${language.slug} vertical shows the work poster',
        );
        // スマホでは概要欄・コメントの欄が開いていないこと（開くと動画が
        // 小さくなる）。PCでは右側に作品詳細情報（概要欄）が常に出ている
        // こと（所有者の指定、2026-12-09）。
        expect(
          find.byKey(const Key('communityShortsPanel-about')),
          pc ? findsOneWidget : findsNothing,
          reason: pc
              ? '${language.slug} vertical about panel is open on PC'
              : '${language.slug} vertical about panel is closed',
        );
        if (pc) {
          expect(
            find.text(_sampleDescriptions[language.slug]!),
            findsOneWidget,
            reason:
                '${language.slug} vertical about panel shows the description',
          );
        }
        expect(
          find.byKey(const Key('communityShortsPanel-comments')),
          findsNothing,
          reason: '${language.slug} vertical comments panel is closed',
        );
        // 動画の枠が縦長で、画面の高さいっぱいに近いこと（欄を閉じた
        // ときの最大表示。360×760 では幅360・高さ640 logical）。
        final playerBox = tester.getRect(
          find.byKey(const Key('communityShortsPlayerBox')),
        );
        expect(
          playerBox.height,
          greaterThan(playerBox.width),
          reason: '${language.slug} vertical video box is taller than wide',
        );
        expect(
          playerBox.height,
          greaterThan(600),
          reason: '${language.slug} vertical video is at its largest',
        );
        // 下部の操作（何本目かの表示は投稿者の行の右端）。
        expect(
          find.textContaining('1 / '),
          findsOneWidget,
          reason: '${language.slug} vertical shows the bottom actions',
        );
        await capture('vertical');

        // theme（テーマカラー）：テーマ設定画面の先頭（画面プレビューと
        // カラーカスタマイズ）が見える位置で、組み込みプリセット6色を
        // 順に取り込んで撮る。画面全体の色が変わるので、PVで切り替えると
        // 「色んな色に変えられる」ことが伝わる。行タップと同じ
        // adoptPresetColors を直接呼び、知らせの帯は出さない。
        appRouter.go('/settings/theme');
        await tester.pumpAndSettle();
        expect(
          find.byType(ThemeSettingsScreen),
          findsOneWidget,
          reason: '${language.slug} theme shows the theme settings screen',
        );
        expect(
          find.byKey(const Key('themeInlinePreview')),
          findsOneWidget,
          reason: '${language.slug} theme shows the inline preview',
        );
        final themeService = tester
            .element(find.byType(ThemeSettingsScreen))
            .read<ThemeService>();
        for (final (index, presetId) in _themePresetIds.indexed) {
          themeService.adoptPresetColors(presetId);
          await tester.pumpAndSettle();
          final preset = themeService.presets.firstWhere(
            (preset) => preset.id == presetId,
          );
          expect(
            themeService.current.accentColor,
            preset.accentColor,
            reason: '${language.slug} theme-$index applies $presetId',
          );
          await capture('theme-$index');
        }

        debugPrint(
          'PLAZA_TABS_CAPTURE ${language.slug}${pc ? '-pc' : ''} done',
        );
      }
    }

    File('${output.path}/manifest.txt').writeAsStringSync(manifest.toString());
    expect(tester.takeException(), isNull);
    debugPrint('PLAZA_TABS_CAPTURE_PASS');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 24)));
}

/// 見本作品を、IDだけ動画IDの形（11文字）に替えた複製にする。
/// 詳細・縦画面の再生欄は作品IDをYouTube動画IDとして扱い、形が
/// 合わないと「連携されていません」の表示になるため。
CommunityWork _withPosterId(CommunityWork work, int index) {
  return CommunityWork(
    id: 'niarim${index.toString().padLeft(5, '0')}',
    title: work.title,
    authorId: work.authorId,
    authorName: work.authorName,
    viewCount: work.viewCount,
    likeCount: work.likeCount,
    commentCount: work.commentCount,
    bookmarkCount: work.bookmarkCount,
    repostCount: work.repostCount,
    postedAt: work.postedAt,
    durationSeconds: work.durationSeconds,
    thumbnailColorIndex: work.thumbnailColorIndex,
    thumbnailUrl: work.thumbnailUrl,
    projectFps: work.projectFps,
    projectFrameCount: work.projectFrameCount,
    projectWorkSeconds: work.projectWorkSeconds,
    projectCreatedAt: work.projectCreatedAt,
    projectCanvasWidth: work.projectCanvasWidth,
    projectCanvasHeight: work.projectCanvasHeight,
    tags: work.tags,
    lockedTags: work.lockedTags,
    isNiarimPublished: work.isNiarimPublished,
    isUnavailable: work.isUnavailable,
    isShort: work.isShort,
    containsGenerativeAiImageOrVideo: work.containsGenerativeAiImageOrVideo,
    youtubeMadeForKids: work.youtubeMadeForKids,
    youtubeAgeRestricted: work.youtubeAgeRestricted,
  );
}

/// 再生欄の差し替え表示：作品のポスター絵。実アプリではYouTubeの
/// 動画が流れる場所で、キャプチャでは外部ネットワークに頼らず
/// コードで描いた絵（夜の列車・風車の丘・灯台）を作品ごとに替えて出す。
Widget _posterSurface(BuildContext context, String videoId, bool playing) {
  final index = int.tryParse(videoId.substring(6)) ?? 0;
  return CustomPaint(
    key: const Key('plazaCapturePoster'),
    painter: _PosterPainter(index % 3),
    size: Size.infinite,
  );
}

class _PosterPainter extends CustomPainter {
  const _PosterPainter(this.variant);

  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    switch (variant) {
      case 0:
        _nightTrain(canvas, size);
      case 1:
        _windmill(canvas, size);
      default:
        _lighthouse(canvas, size);
    }
  }

  @override
  bool shouldRepaint(_PosterPainter oldDelegate) =>
      oldDelegate.variant != variant;

  void _sky(Canvas canvas, Size size, List<Color> colors) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
    );
  }

  /// 決定的な疑似乱数（0..1）。星や花の散らしに使う。
  double _rand(int seed) {
    final value = math.sin(seed * 127.1) * 43758.5453;
    return value - value.floorToDouble();
  }

  void _hill(
    Canvas canvas,
    Size size,
    Color color,
    double baseY,
    double rise,
    double phase,
  ) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h)
      ..lineTo(0, baseY)
      ..quadraticBezierTo(w * 0.3, baseY - rise, w * (0.55 + phase), baseY)
      ..quadraticBezierTo(w * 0.8, baseY + rise * 0.6, w, baseY - rise * 0.4)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _nightTrain(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    _sky(canvas, size, const [
      Color(0xFF16224F),
      Color(0xFF2E3E7E),
      Color(0xFF6E5F9E),
    ]);
    // 星。
    final star = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (var i = 0; i < 90; i++) {
      final x = _rand(i + 1) * w;
      final y = _rand(i + 101) * h * 0.55;
      canvas.drawCircle(Offset(x, y), 0.8 + _rand(i + 201) * 1.4, star);
    }
    // 三日月。
    final moon = Offset(w * 0.8, h * 0.18);
    final moonR = math.min(w, h) * 0.07;
    canvas.drawCircle(moon, moonR, Paint()..color = const Color(0xFFF6E7B8));
    canvas.drawCircle(
      moon.translate(moonR * 0.45, -moonR * 0.25),
      moonR * 0.85,
      Paint()..color = const Color(0xFF1D2A5C),
    );
    _hill(canvas, size, const Color(0xFF24315E), h * 0.62, h * 0.1, 0);
    // 川。
    final riverTop = h * 0.8;
    canvas.drawRect(
      Rect.fromLTRB(0, riverTop, w, h),
      Paint()..color = const Color(0xFF1B2B4A),
    );
    final ripple = Paint()
      ..color = const Color(0xFFBFD4FF).withValues(alpha: 0.35)
      ..strokeWidth = 1.6;
    for (var i = 0; i < 26; i++) {
      final x = _rand(i + 301) * w;
      final y = riverTop + _rand(i + 401) * (h - riverTop) * 0.85;
      final len = w * (0.02 + _rand(i + 501) * 0.05);
      canvas.drawLine(Offset(x, y), Offset(x + len, y), ripple);
    }
    // 石橋：橋げたのアーチと橋床。
    final deckY = h * 0.68;
    final stone = Paint()..color = const Color(0xFF3A4468);
    canvas.drawRect(Rect.fromLTRB(0, deckY, w, deckY + h * 0.035), stone);
    for (var i = 0; i < 5; i++) {
      final x = w * (0.08 + i * 0.21);
      canvas.drawRect(
        Rect.fromLTRB(x, deckY, x + w * 0.045, riverTop + h * 0.04),
        stone,
      );
    }
    // 列車：機関車と客車、窓の明かり、煙。
    final trainH = h * 0.075;
    final carW = w * 0.13;
    final body = Paint()..color = const Color(0xFF141C33);
    final window = Paint()..color = const Color(0xFFFFD97A);
    final startX = w * 0.16;
    for (var car = 0; car < 4; car++) {
      final x = startX + car * (carW + w * 0.012);
      final top = deckY - trainH;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x, top, x + carW, deckY),
          Radius.circular(trainH * 0.18),
        ),
        body,
      );
      for (var win = 0; win < 4; win++) {
        final wx = x + carW * (0.12 + win * 0.22);
        canvas.drawRect(
          Rect.fromLTRB(
            wx,
            top + trainH * 0.28,
            wx + carW * 0.13,
            top + trainH * 0.62,
          ),
          window,
        );
      }
    }
    final smoke = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(
          startX + carW * 0.85 + i * w * 0.028,
          deckY - trainH - h * (0.03 + i * 0.022),
        ),
        trainH * (0.22 + i * 0.09),
        smoke,
      );
    }
    _hill(canvas, size, const Color(0xFF131E3D), h * 0.94, h * 0.05, 0.08);
  }

  void _windmill(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    _sky(canvas, size, const [
      Color(0xFFFFF3D6),
      Color(0xFFFFD9A0),
      Color(0xFFFFC08A),
    ]);
    // 太陽と雲。
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.2),
      math.min(w, h) * 0.08,
      Paint()..color = const Color(0xFFFFDF8E),
    );
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.75);
    for (final (cx, cy, s) in [
      (0.55, 0.16, 1.0),
      (0.82, 0.3, 0.7),
      (0.3, 0.38, 0.55),
    ]) {
      for (var i = 0; i < 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * cx + (i - 1) * w * 0.05 * s, h * cy),
            width: w * 0.16 * s,
            height: h * 0.055 * s,
          ),
          cloud,
        );
      }
    }
    _hill(canvas, size, const Color(0xFF8FBC7A), h * 0.6, h * 0.12, 0);
    _hill(canvas, size, const Color(0xFF5E9464), h * 0.74, h * 0.1, 0.06);
    // 風車。
    final base = Offset(w * 0.66, h * 0.72);
    final towerH = h * 0.34;
    final towerW = w * 0.075;
    final tower = Path()
      ..moveTo(base.dx - towerW, base.dy)
      ..lineTo(base.dx - towerW * 0.55, base.dy - towerH)
      ..lineTo(base.dx + towerW * 0.55, base.dy - towerH)
      ..lineTo(base.dx + towerW, base.dy)
      ..close();
    canvas.drawPath(tower, Paint()..color = const Color(0xFFFFF8EC));
    final roof = Path()
      ..moveTo(base.dx - towerW * 0.75, base.dy - towerH)
      ..lineTo(base.dx, base.dy - towerH - h * 0.07)
      ..lineTo(base.dx + towerW * 0.75, base.dy - towerH)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFC96F4A));
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(base.dx, base.dy - h * 0.045),
        width: towerW * 0.7,
        height: h * 0.09,
      ),
      Paint()..color = const Color(0xFF8A5A3B),
    );
    final hub = Offset(base.dx, base.dy - towerH - h * 0.015);
    final bladeLen = math.min(w, h) * 0.21;
    final blade = Paint()
      ..color = const Color(0xFFFFF8EC)
      ..strokeWidth = math.min(w, h) * 0.016
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final angle = math.pi / 4 + i * math.pi / 2;
      canvas.drawLine(
        hub,
        hub + Offset(math.cos(angle), math.sin(angle)) * bladeLen,
        blade,
      );
    }
    canvas.drawCircle(
      hub,
      math.min(w, h) * 0.018,
      Paint()..color = const Color(0xFF8A5A3B),
    );
    _hill(canvas, size, const Color(0xFF3E6B4F), h * 0.9, h * 0.06, -0.04);
    // 花。
    const flowerColors = [
      Color(0xFFFF8FA3),
      Color(0xFFFFFFFF),
      Color(0xFFFFD97A),
    ];
    for (var i = 0; i < 70; i++) {
      final x = _rand(i + 601) * w;
      final y = h * (0.8 + _rand(i + 701) * 0.18);
      canvas.drawCircle(
        Offset(x, y),
        1.6 + _rand(i + 801) * 2.2,
        Paint()..color = flowerColors[i % flowerColors.length],
      );
    }
  }

  void _lighthouse(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    _sky(canvas, size, const [
      Color(0xFFBFE3F0),
      Color(0xFFE8F6F9),
      Color(0xFFFFE8C9),
    ]);
    canvas.drawCircle(
      Offset(w * 0.84, h * 0.16),
      math.min(w, h) * 0.065,
      Paint()..color = const Color(0xFFFFDF8E),
    );
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.8);
    for (final (cx, cy, s) in [(0.3, 0.18, 1.0), (0.62, 0.32, 0.65)]) {
      for (var i = 0; i < 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * cx + (i - 1) * w * 0.05 * s, h * cy),
            width: w * 0.17 * s,
            height: h * 0.05 * s,
          ),
          cloud,
        );
      }
    }
    // 海。
    final seaTop = h * 0.58;
    final seaRect = Rect.fromLTRB(0, seaTop, w, h);
    canvas.drawRect(
      seaRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5FA8B8), Color(0xFF2E6E8E)],
        ).createShader(seaRect),
    );
    final wave = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    for (var i = 0; i < 22; i++) {
      final x = _rand(i + 901) * w;
      final y = seaTop + _rand(i + 1001) * (h - seaTop) * 0.9;
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(x, y),
          width: w * 0.07,
          height: h * 0.02,
        ),
        math.pi,
        math.pi,
        false,
        wave,
      );
    }
    // 岩と灯台。
    final rockBase = Offset(w * 0.24, seaTop + h * 0.1);
    final rock = Path()
      ..moveTo(rockBase.dx - w * 0.14, rockBase.dy)
      ..lineTo(rockBase.dx - w * 0.05, rockBase.dy - h * 0.09)
      ..lineTo(rockBase.dx + w * 0.06, rockBase.dy - h * 0.09)
      ..lineTo(rockBase.dx + w * 0.15, rockBase.dy)
      ..close();
    canvas.drawPath(rock, Paint()..color = const Color(0xFF6B7280));
    final towerTop = rockBase.dy - h * 0.42;
    final towerW = w * 0.045;
    for (var i = 0; i < 4; i++) {
      final y0 = towerTop + i * h * 0.0825;
      canvas.drawRect(
        Rect.fromLTRB(
          rockBase.dx - towerW,
          y0,
          rockBase.dx + towerW,
          y0 + h * 0.0825,
        ),
        Paint()
          ..color = i.isEven
              ? const Color(0xFFE4572E)
              : const Color(0xFFFFF8EC),
      );
    }
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(rockBase.dx, towerTop - h * 0.03),
        width: towerW * 1.5,
        height: h * 0.06,
      ),
      Paint()..color = const Color(0xFFFFD97A),
    );
    final cap = Path()
      ..moveTo(rockBase.dx - towerW * 1.1, towerTop - h * 0.06)
      ..lineTo(rockBase.dx, towerTop - h * 0.12)
      ..lineTo(rockBase.dx + towerW * 1.1, towerTop - h * 0.06)
      ..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFF374151));
    // 帆船。
    final boat = Offset(w * 0.68, seaTop + h * 0.16);
    final sail = Path()
      ..moveTo(boat.dx, boat.dy - h * 0.16)
      ..lineTo(boat.dx, boat.dy)
      ..lineTo(boat.dx + w * 0.09, boat.dy)
      ..close();
    canvas.drawPath(sail, Paint()..color = Colors.white);
    final hull = Path()
      ..moveTo(boat.dx - w * 0.06, boat.dy + h * 0.012)
      ..lineTo(boat.dx + w * 0.11, boat.dy + h * 0.012)
      ..lineTo(boat.dx + w * 0.07, boat.dy + h * 0.05)
      ..lineTo(boat.dx - w * 0.03, boat.dy + h * 0.05)
      ..close();
    canvas.drawPath(hull, Paint()..color = const Color(0xFF8A5A3B));
  }
}
