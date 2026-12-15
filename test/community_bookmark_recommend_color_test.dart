// ブックマーク／おすすめ（リポスト）の済・未の色反転。
//
// 未＝テーマのメニュー背景色（menuBgColor）＋アクセントの文字・アイコン色
// （effectiveAccentTextColor、未指定ならaccentColor）の文字・アイコン・枠、
// 済＝アクセント色（accentColor）背景＋ボタンの文字色（buttonTextColor）。
// 固定ピンク直書きではないことを、ライト／ダーク／カスタム（ブルー、
// アクセント文字色とボタン文字色を別にしたもの）で見る。
//
// 対象は作品詳細の3段階（フル／短縮／アイコンのみ）×スマホ横並び・大きな
// 画面縦積みと、タイル（CommunityWorkCard）・ランキングの丸アイコン。
// タイルの三点リーダは数の表示と同じ onSurfaceVariant と通常のアクション枠。
// 実際にボタンを押して反転が入れ替わることも見る。撮影は
// build/bookmark-recommend-color-captures/ へ出す。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

const _customBlue = AppThemePreset(
  id: 'custom_blue_test',
  name: 'カスタム（ブルー）',
  accentColor: Color(0xFF2E7CF6),
  textColor: Color(0xFF1E2A38),
  buttonTextColor: Color(0xFFFFFFFF),
  menuTextColor: Color(0xFF1E2A38),
  selectionTextColor: Color(0xFFFFFFFF),
  panelBgColor: Color(0xFFF5F8FC),
  menuBgColor: Color(0xFFFFFFFF),
  selectionColor: Color(0xFF2E7CF6),
  updateMarkColor: Color(0xFFFFB020),
);

// アクセント文字色・ボタン文字色・メニュー背景を全部別にしたカスタム。
// 未の文字はaccentTextColor、済の文字はbuttonTextColor（白でもピンクでも
// ない）になることの確認用。
const _customSplit = AppThemePreset(
  id: 'custom_split_test',
  name: 'カスタム（色分け）',
  accentColor: Color(0xFFFF8A3D),
  accentTextColor: Color(0xFFB34A00),
  textColor: Color(0xFFF5F1F0),
  buttonTextColor: Color(0xFF17161C),
  menuTextColor: Color(0xFFF5F1F0),
  selectionTextColor: Color(0xFF17161C),
  panelBgColor: Color(0xFF17161C),
  menuBgColor: Color(0xFF2A2118),
  selectionColor: Color(0xFFFF8A3D),
  updateMarkColor: Color(0xFFFFB020),
);

({Color bg, Color fg, Color border}) _expected(
  AppThemePreset preset, {
  required bool done,
}) => done
    ? (
        bg: preset.accentColor,
        fg: preset.buttonTextColor,
        border: preset.accentColor,
      )
    : (
        bg: preset.menuBgColor,
        fg: preset.effectiveAccentTextColor,
        border: preset.effectiveAccentTextColor,
      );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ThemeService themes;
  final boundaryKey = GlobalKey();
  final captureDir = Directory('build/bookmark-recommend-color-captures');

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    themes = ThemeService();
    await themes.init();
  });
  tearDownAll(() => themes.dispose());

  Future<void> capture(WidgetTester tester, String name) async {
    captureDir.createSync(recursive: true);
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    await tester.runAsync(
      () => File('${captureDir.path}/$name.png').writeAsBytes(bytes!),
    );
  }

  void expectButtonColors(
    WidgetTester tester,
    String tooltip,
    AppThemePreset preset, {
    required bool done,
    required String reason,
  }) {
    final finder = find.descendant(
      of: find.byTooltip(tooltip),
      matching: find.byType(OutlinedButton),
    );
    expect(finder, findsOneWidget, reason: reason);
    final style = tester.widget<OutlinedButton>(finder).style!;
    const states = <WidgetState>{};
    final want = _expected(preset, done: done);
    expect(style.backgroundColor!.resolve(states), want.bg, reason: reason);
    expect(style.foregroundColor!.resolve(states), want.fg, reason: reason);
    expect(style.side!.resolve(states)!.color, want.border, reason: reason);
  }

  void expectCircleColors(
    WidgetTester tester,
    Finder button,
    AppThemePreset preset, {
    required bool done,
    required String reason,
  }) {
    final frame = find.ancestor(
      of: button,
      matching: find.byType(CollectionActionFrame),
    );
    expect(frame, findsOneWidget, reason: reason);
    final widget = tester.widget<CollectionActionFrame>(frame);
    final want = _expected(preset, done: done);
    expect(widget.fillColor, want.bg, reason: reason);
    expect(widget.borderColor, want.border, reason: reason);
    final icon = find.descendant(of: button, matching: find.byType(Icon));
    expect(icon, findsOneWidget, reason: reason);
    expect(tester.widget<Icon>(icon).color, want.fg, reason: reason);
  }

  void expectTileMenuRestored(
    WidgetTester tester,
    Finder menu, {
    required String reason,
  }) {
    final frame = find.ancestor(
      of: menu,
      matching: find.byType(CollectionActionFrame),
    );
    expect(frame, findsOneWidget, reason: reason);
    final frameWidget = tester.widget<CollectionActionFrame>(frame);
    expect(
      frameWidget.fillColor,
      isNull,
      reason: '$reason uses the default fill',
    );
    expect(
      frameWidget.borderColor,
      isNull,
      reason: '$reason uses the default outline',
    );

    final icon = find.descendant(of: menu, matching: find.byType(Icon));
    expect(icon, findsOneWidget, reason: reason);
    final countColor = Theme.of(
      tester.element(menu),
    ).colorScheme.onSurfaceVariant;
    expect(tester.widget<Icon>(icon).color, countColor, reason: reason);
  }

  Future<CommunityService> pumpDetail(
    WidgetTester tester,
    AppThemePreset preset, {
    required Size size,
    double textScale = 1,
  }) async {
    themes.previewCurrent(preset);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    final community = CommunityService();
    addTearDown(community.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider(create: (_) => SettingsService()),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: themes.themeDataFor(const Locale('ja')),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: CommunityWorkDetailScreen(workId: community.works.first.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return community;
  }

  testWidgets('detail: tap flips bookmark/recommend colours, SP and PC, '
      'light/dark/custom', (tester) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final (name, preset) in [
      ('light', AppThemePreset.defaultLight),
      ('dark', AppThemePreset.defaultDark),
      ('custom-blue', _customBlue),
      ('custom-split', _customSplit),
    ]) {
      // スマホ横並び・フル名。
      await pumpDetail(tester, preset, size: const Size(390, 844));
      await tester.ensureVisible(find.byTooltip('ブックマーク'));
      await tester.pumpAndSettle();
      expect(find.text('ブックマーク'), findsOneWidget, reason: name);
      expect(find.text('おすすめ'), findsOneWidget, reason: name);
      // 横並び：同じ高さで左右。
      final bookmarkRect = tester.getRect(
        find.descendant(
          of: find.byTooltip('ブックマーク'),
          matching: find.byType(OutlinedButton),
        ),
      );
      final repostRect = tester.getRect(
        find.descendant(
          of: find.byTooltip('おすすめ'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(bookmarkRect.top, repostRect.top, reason: name);
      expect(bookmarkRect.right, lessThan(repostRect.left), reason: name);
      expectButtonColors(
        tester,
        'ブックマーク',
        preset,
        done: false,
        reason: '$name SP 未ブックマーク',
      );
      expectButtonColors(
        tester,
        'おすすめ',
        preset,
        done: false,
        reason: '$name SP 未おすすめ',
      );
      await capture(tester, 'detail_sp_full_${name}_un');

      // 実際に押すと済の色に反転し、もう一度押すと未に戻る。
      await tester.tap(find.byTooltip('ブックマーク'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('おすすめ'));
      await tester.pumpAndSettle();
      expect(find.text('ブックマーク済'), findsOneWidget, reason: name);
      expect(find.text('おすすめ済'), findsOneWidget, reason: name);
      expectButtonColors(
        tester,
        'ブックマーク済',
        preset,
        done: true,
        reason: '$name SP ブックマーク済',
      );
      expectButtonColors(
        tester,
        'おすすめ済',
        preset,
        done: true,
        reason: '$name SP おすすめ済',
      );
      await capture(tester, 'detail_sp_full_${name}_done');
      await tester.tap(find.byTooltip('ブックマーク済'));
      await tester.pumpAndSettle();
      expectButtonColors(
        tester,
        'ブックマーク',
        preset,
        done: false,
        reason: '$name SP 戻した未ブックマーク',
      );
      expectButtonColors(
        tester,
        'おすすめ済',
        preset,
        done: true,
        reason: '$name SP 片方だけ済',
      );
      await capture(tester, 'detail_sp_full_${name}_mixed');

      // 大きな画面：縦積みでも同じ反転。
      await pumpDetail(tester, preset, size: const Size(1280, 900));
      final pcBookmark = tester.getRect(
        find.descendant(
          of: find.byTooltip('ブックマーク'),
          matching: find.byType(OutlinedButton),
        ),
      );
      final pcRepost = tester.getRect(
        find.descendant(
          of: find.byTooltip('おすすめ'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(pcBookmark.left, pcRepost.left, reason: name);
      expect(pcBookmark.bottom, lessThanOrEqualTo(pcRepost.top), reason: name);
      expectButtonColors(
        tester,
        'ブックマーク',
        preset,
        done: false,
        reason: '$name PC 未ブックマーク',
      );
      await tester.tap(find.byTooltip('おすすめ'));
      await tester.pumpAndSettle();
      expectButtonColors(
        tester,
        'おすすめ済',
        preset,
        done: true,
        reason: '$name PC おすすめ済',
      );
      await capture(tester, 'detail_pc_${name}_mixed');
    }
  });

  testWidgets('detail: short and icon-only stages keep the inversion', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const preset = AppThemePreset.defaultLight;

    // 短縮名（ブクマ／おすすめ）：狭い幅＋少し大きな文字。
    await pumpDetail(
      tester,
      preset,
      size: const Size(320, 844),
      textScale: 1.15,
    );
    await tester.ensureVisible(find.byTooltip('ブックマーク'));
    await tester.pumpAndSettle();
    if (find.text('ブクマ').evaluate().isEmpty) {
      // 段階の境界は書体で動く。入らなければ文字を大きくして短縮へ寄せる。
      await pumpDetail(
        tester,
        preset,
        size: const Size(320, 844),
        textScale: 1.3,
      );
      await tester.ensureVisible(find.byTooltip('ブックマーク'));
      await tester.pumpAndSettle();
    }
    expect(find.text('ブクマ'), findsOneWidget, reason: '短縮名の段階');
    expectButtonColors(
      tester,
      'ブックマーク',
      preset,
      done: false,
      reason: '短縮 未ブックマーク',
    );
    await tester.tap(find.byTooltip('ブックマーク'));
    await tester.pumpAndSettle();
    expect(find.text('ブクマ済'), findsOneWidget, reason: '短縮名の段階');
    expectButtonColors(
      tester,
      'ブックマーク済',
      preset,
      done: true,
      reason: '短縮 ブックマーク済',
    );
    await capture(tester, 'detail_sp_short_light_mixed');

    // アイコンのみ：さらに大きな文字。名前は吹き出し（tooltip）で分かる。
    await pumpDetail(tester, preset, size: const Size(320, 844), textScale: 2);
    await tester.ensureVisible(find.byTooltip('ブックマーク'));
    await tester.pumpAndSettle();
    expect(find.text('ブックマーク'), findsNothing, reason: 'アイコンのみ');
    expect(find.text('ブクマ'), findsNothing, reason: 'アイコンのみ');
    expectButtonColors(
      tester,
      'ブックマーク',
      preset,
      done: false,
      reason: 'アイコンのみ 未ブックマーク',
    );
    await tester.tap(find.byTooltip('おすすめ'));
    await tester.pumpAndSettle();
    expectButtonColors(
      tester,
      'おすすめ済',
      preset,
      done: true,
      reason: 'アイコンのみ おすすめ済',
    );
    await capture(tester, 'detail_sp_icon_light_mixed');
  });

  testWidgets('tile and ranking circles invert; the ⋮ matches un-bookmarked', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    CommunityWork workOf(String id) => CommunityWork(
      id: id,
      title: 'アニメーション作品',
      authorId: 'artist',
      authorName: 'アニメ作者',
      likeCount: 42,
      bookmarkCount: 18,
      postedAt: DateTime.utc(2026, 11, 10),
      durationSeconds: 120,
      thumbnailColorIndex: 1,
    );
    final work = workOf('sample');
    final community = CommunityService();
    addTearDown(community.dispose);

    Future<void> pumpCards(AppThemePreset preset) async {
      themes.previewCurrent(preset);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: themes.themeDataFor(const Locale('ja')),
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ChangeNotifierProvider<CommunityService>.value(
              value: community,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        // 未・未のタイルと済・済のタイルを並べる。
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: CommunityWorkCard(
                                work: work,
                                isBookmarked: false,
                                isReposted: false,
                                onTap: () {},
                                onBookmarkToggle: () {},
                                onRepostToggle: () {},
                                onMuteToggle: () {},
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: CommunityWorkCard(
                                work: workOf('sample2'),
                                isBookmarked: true,
                                isReposted: true,
                                onTap: () {},
                                onBookmarkToggle: () {},
                                onRepostToggle: () {},
                                onMuteToggle: () {},
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        CommunityRankingWorkCard(
                          work: workOf('sample3'),
                          rank: 1,
                          layout: CommunityRankingLayout.horizontal,
                          isBookmarked: true,
                          isReposted: false,
                          onTap: () {},
                          onBookmarkToggle: () {},
                          onRepostToggle: () {},
                          onAuthorTap: () {},
                          onVisibilityToggle: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final (name, preset) in [
      ('light', AppThemePreset.defaultLight),
      ('dark', AppThemePreset.defaultDark),
      ('custom-blue', _customBlue),
      ('custom-split', _customSplit),
    ]) {
      await pumpCards(preset);
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-bookmark-sample')),
        preset,
        done: false,
        reason: '$name タイル 未ブックマーク',
      );
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-repost-sample')),
        preset,
        done: false,
        reason: '$name タイル 未おすすめ',
      );
      // タイルの三点リーダは件数表示色に戻し、丸の枠も既定の中立色にする。
      expectTileMenuRestored(
        tester,
        find.byKey(const ValueKey('communityMuteMenu-sample')),
        reason: '$name タイル 三点リーダ',
      );
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-bookmark-sample2')),
        preset,
        done: true,
        reason: '$name タイル ブックマーク済',
      );
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-repost-sample2')),
        preset,
        done: true,
        reason: '$name タイル おすすめ済',
      );
      expectTileMenuRestored(
        tester,
        find.byKey(const ValueKey('communityMuteMenu-sample2')),
        reason: '$name タイル 済ブックマーク横の三点リーダ',
      );
      // ランキングの丸も同じ反転、三点リーダも未の色。
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-bookmark-sample3')),
        preset,
        done: true,
        reason: '$name ランキング ブックマーク済',
      );
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('community-repost-sample3')),
        preset,
        done: false,
        reason: '$name ランキング 未おすすめ',
      );
      expectCircleColors(
        tester,
        find.byKey(const ValueKey('communityRankingMenu-sample3')),
        preset,
        done: false,
        reason: '$name ランキング 三点リーダ',
      );
      await capture(tester, 'tile_ranking_$name');
    }
  });
}
