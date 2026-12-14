// ブックマーク／おすすめをしたとき・解除したときの通知文言。
//
// 「この作品をブックマークしました」「この作品をおすすめしました」の
// ように言葉で出ること（色の反転だけではない）を、作品詳細・タイル・
// ランキングで実際に押して見る。失敗時は成功文言ではなく失敗文言。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_edit_feedback.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/app_toast_messenger.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

class _RefusingApi extends CommunityApi {
  _RefusingApi() : super(NiarimApiClient(baseUrl: 'https://example.invalid'));

  @override
  Future<bool> toggleBookmark(String workId) async =>
      throw const NiarimApiException.network('offline');

  @override
  Future<bool> toggleRepost(String workId) async =>
      throw const NiarimApiException.network('offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  final captureDir = Directory('build/bookmark-recommend-toast-captures');

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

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

  Future<CommunityService> pumpDetail(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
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
            builder: (context, child) => AppToastMessenger(child: child!),
            home: const _DetailHome(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return community;
  }

  testWidgets('detail: bookmark/recommend on and off say so in words', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpDetail(tester);

    await tester.ensureVisible(find.byTooltip('ブックマーク'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ブックマーク'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('この作品をブックマークしました'), findsOneWidget);
    await capture(tester, 'detail_bookmarked_ja');

    await tester.tap(find.byTooltip('おすすめ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('この作品をおすすめしました'), findsOneWidget);
    expect(find.text('この作品をブックマークしました'), findsNothing);
    await capture(tester, 'detail_recommended_ja');

    await tester.tap(find.byTooltip('ブックマーク済'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('ブックマークを解除しました'), findsOneWidget);

    await tester.tap(find.byTooltip('おすすめ済'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('おすすめを解除しました'), findsOneWidget);
    await capture(tester, 'detail_unrecommended_ja');
    // SnackBarのタイマーを残さない。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('tile recommend and ranking bookmark say so in words', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final community = CommunityService();
    addTearDown(community.dispose);
    final works = community.works.take(2).toList();

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: ChangeNotifierProvider<CommunityService>.value(
          value: community,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => AppToastMessenger(child: child!),
            home: Scaffold(
              body: Builder(
                builder: (context) => SingleChildScrollView(
                  child: Column(
                    children: [
                      CommunityWorkGrid(
                        works: [works.first],
                        bookmarkedIds: community.bookmarkedIds,
                        onTapWork: (_) {},
                        onToggleBookmark: (work) =>
                            reportCommunityBookmarkToggle(
                              context,
                              community,
                              work.id,
                            ),
                      ),
                      CommunityRankingWorkList(
                        works: [works.last],
                        layout: CommunityRankingLayout.horizontal,
                        bookmarkedIds: community.bookmarkedIds,
                        onTapWork: (_) {},
                        onToggleBookmark: (work) =>
                            reportCommunityBookmarkToggle(
                              context,
                              community,
                              work.id,
                            ),
                        onTapAuthor: (_) {},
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

    await tester.tap(
      find.byKey(ValueKey('community-repost-${works.first.id}')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('この作品をおすすめしました'), findsOneWidget);
    await capture(tester, 'tile_recommended_ja');

    await tester.tap(
      find.byKey(ValueKey('community-bookmark-${works.last.id}')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('この作品をブックマークしました'), findsOneWidget);
    await capture(tester, 'ranking_bookmarked_ja');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a refused toggle shows the failure wording, not success', (
    tester,
  ) async {
    final community = CommunityService(api: _RefusingApi());
    addTearDown(community.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AppToastMessenger(child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () => reportCommunityBookmarkToggle(
                    context,
                    community,
                    'work-1',
                  ),
                  child: const Text('bookmark'),
                ),
                ElevatedButton(
                  onPressed: () => reportCommunityRecommendToggle(
                    context,
                    community,
                    'work-1',
                  ),
                  child: const Text('recommend'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('bookmark'));
    await tester.pumpAndSettle();
    expect(find.text('この作品をブックマークしました'), findsNothing);
    expect(find.text('変更を保存できませんでした。通信状態を確認して、もう一度お試しください。'), findsOneWidget);
    await tester.tap(find.text('recommend'));
    await tester.pumpAndSettle();
    expect(find.text('この作品をおすすめしました'), findsNothing);
    expect(find.text('変更を保存できませんでした。通信状態を確認して、もう一度お試しください。'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the toast fades in and out instead of popping', (tester) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpDetail(tester);

    double? opacityOf(String text) {
      final finder = find.text(text);
      if (finder.evaluate().isEmpty) return null;
      var opacity = 1.0;
      tester.element(finder.first).visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        if (widget is Opacity) opacity *= widget.opacity;
        return true;
      });
      return opacity;
    }

    await tester.ensureVisible(find.byTooltip('ブックマーク'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ブックマーク'));
    // 出てくる途中：突然1.0にならず、中間の濃さを何フレームか通る。
    final fadingIn = <double>[];
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final opacity = opacityOf('この作品をブックマークしました');
      if (opacity != null) fadingIn.add(opacity);
      if (frame == 6) await capture(tester, 'detail_bookmarked_fade_in_ja');
      if (opacity == 1.0) break;
    }
    expect(fadingIn.last, 1.0, reason: '$fadingIn');
    expect(
      fadingIn.where((o) => o > 0.05 && o < 0.95).length,
      greaterThanOrEqualTo(3),
      reason: 'fade-in frames: $fadingIn',
    );
    for (var i = 1; i < fadingIn.length; i++) {
      expect(fadingIn[i], greaterThanOrEqualTo(fadingIn[i - 1] - 1e-9));
      expect(
        fadingIn[i] - fadingIn[i - 1],
        lessThan(0.5),
        reason: 'opacity jumped at frame $i: $fadingIn',
      );
    }

    // 2秒表示の後、消えるときも中間の濃さを通って薄くなる。
    // マウスが知らせの上に残っていると保持されるので、離しておく。
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.moveTo(const Offset(10, 10));
    for (var step = 0; step < 20; step++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final fadingOut = <double>[];
    for (var frame = 0; frame < 100; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final opacity = opacityOf('この作品をブックマークしました');
      if (opacity == null) break;
      fadingOut.add(opacity);
      if (opacity < 0.7 && opacity > 0.3) {
        await capture(tester, 'detail_bookmarked_fade_out_ja');
      }
    }
    expect(
      fadingOut.where((o) => o > 0.05 && o < 0.95).length,
      greaterThanOrEqualTo(3),
      reason: 'fade-out frames: $fadingOut',
    );
    expect(
      find.text('この作品をブックマークしました'),
      findsNothing,
      reason: 'fade-out frames: $fadingOut',
    );
    for (var i = 1; i < fadingOut.length; i++) {
      expect(fadingOut[i], lessThanOrEqualTo(fadingOut[i - 1] + 1e-9));
      expect(
        fadingOut[i - 1] - fadingOut[i],
        lessThan(0.5),
        reason: 'opacity dropped at frame $i: $fadingOut',
      );
    }
    await tester.pumpAndSettle();
  });

  test('the four messages exist in all seven languages', () async {
    final expected = <Locale, List<String>>{
      const Locale('ja'): [
        'この作品をブックマークしました',
        'ブックマークを解除しました',
        'この作品をおすすめしました',
        'おすすめを解除しました',
      ],
      const Locale('en'): [
        'You bookmarked this work',
        'You removed this work from your bookmarks',
        'You recommended this work',
        'You removed your recommendation',
      ],
      const Locale('ko'): [
        '이 작품을 북마크했습니다',
        '북마크를 해제했습니다',
        '이 작품을 추천했습니다',
        '추천을 해제했습니다',
      ],
      const Locale('zh'): ['已收藏这部作品', '已取消收藏这部作品', '已推荐这部作品', '已取消推荐这部作品'],
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'): [
        '已收藏這部作品',
        '已取消收藏這部作品',
        '已推薦這部作品',
        '已取消推薦這部作品',
      ],
      const Locale('fr'): [
        'Vous avez ajouté cette œuvre à vos favoris',
        'Vous avez retiré cette œuvre de vos favoris',
        'Vous avez recommandé cette œuvre',
        'Vous avez retiré votre recommandation',
      ],
      const Locale('es'): [
        'Marcaste esta obra',
        'Quitaste esta obra de tus marcadores',
        'Recomendaste esta obra',
        'Retiraste tu recomendación',
      ],
    };
    for (final entry in expected.entries) {
      final l10n = await AppLocalizations.delegate.load(entry.key);
      expect(
        [
          l10n.communityBookmarkAddedMessage,
          l10n.communityBookmarkRemovedMessage,
          l10n.communityRecommendAddedMessage,
          l10n.communityRecommendRemovedMessage,
        ],
        entry.value,
        reason: '${entry.key}',
      );
    }
  });
}

class _DetailHome extends StatelessWidget {
  const _DetailHome();

  @override
  Widget build(BuildContext context) {
    final community = context.read<CommunityService>();
    return CommunityWorkDetailScreen(workId: community.works.first.id);
  }
}
