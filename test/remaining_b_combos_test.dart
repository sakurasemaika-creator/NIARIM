// 残作業B（2026-12-15）: 前回未実施の組み合わせ。
// 詳細/作者/自分の投稿/ショートの7言語×幅境界×連続操作、
// 検索モード×タグミュート×ランキング往復、
// アップロード離脱（取消）→復帰（再開・再試行）のモック代替。
// 実YouTubeアップロードはクォータ消費のため未実施（モックで代替）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/youtube_upload_service.dart';

import 'helpers/load_app_fonts.dart';

const _locales = <Locale>[
  Locale('ja'),
  Locale('en'),
  Locale('es'),
  Locale('fr'),
  Locale('ko'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];
// 幅境界（前回マトリクス21幅のうち未実施画面向けに境界±1を全て含む）
const _widths = <double>[
  319,
  320,
  321,
  359,
  360,
  361,
  389,
  390,
  391,
  833,
  834,
  835,
  1023,
  1024,
  1025,
  1439,
  1440,
  1441,
];

final _boundaryKey = GlobalKey();

Widget _app(CommunityService service, Widget home, Locale locale) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CommunityService>.value(value: service),
      ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
      ChangeNotifierProvider(create: (_) => SettingsService()),
      ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ChangeNotifierProvider(create: (_) => PremiumService()),
    ],
    child: MaterialApp(
      key: UniqueKey(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(key: _boundaryKey, child: home),
    ),
  );
}

void _size(WidgetTester tester, double w, [double h = 844]) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
}

Future<void> _capture(WidgetTester tester, String name) async {
  final dir = Platform.environment['REMAINING_B_CAPTURE_DIR'];
  if (dir == null || dir.isEmpty) return;
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        _boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$dir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // D1: 詳細 × 7言語 × 幅境界18 × リサイズ連打＋ブクマ/おすすめ/フォロー交互＋スクロール
  testWidgets('D1 detail 7lang x boundary widths x resize+toggle+scroll', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere((w) => !service.isOwnWork(w));
    for (final locale in _locales) {
      _size(tester, 390);
      await tester.pumpWidget(
        _app(service, CommunityWorkDetailScreen(workId: work.id), locale),
      );
      await tester.pumpAndSettle();
      final wasBookmark = service.isBookmarked(work.id);
      for (final w in _widths) {
        _size(tester, w, w > 800 ? 900 : 844);
        await tester.pump(const Duration(milliseconds: 16));
        // リサイズ途中でトグル（偶数回で元に戻る）
        unawaited(service.toggleBookmark(work.id));
        unawaited(service.toggleRepost(work.id));
      }
      await tester.pumpAndSettle();
      expect(
        service.isBookmarked(work.id),
        wasBookmark,
        reason: '${locale.toLanguageTag()} bookmark parity',
      );
      expect(
        tester.takeException(),
        isNull,
        reason: '${locale.toLanguageTag()} detail',
      );
      if (locale.languageCode == 'fr') {
        _size(tester, 320);
        await tester.pumpAndSettle();
        await _capture(tester, 'D1_fr320_detail');
      }
    }
  });

  // D2: 作者作品＋自分の投稿 × 7言語 × 幅境界（高速リサイズ＋スクロール）
  testWidgets('D2 author+myworks 7lang x boundary widths x resize+scroll', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere((w) => !service.isOwnWork(w));
    for (final locale in _locales) {
      for (final home in <Widget>[
        CommunityAuthorWorksScreen(
          authorId: work.authorId,
          authorName: work.authorName,
        ),
        const CommunityMyWorksScreen(),
      ]) {
        _size(tester, 390);
        await tester.pumpWidget(_app(service, home, locale));
        await tester.pumpAndSettle();
        for (final w in _widths) {
          _size(tester, w, w > 800 ? 900 : 844);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty) {
          await tester.fling(
            scrollables.first,
            const Offset(0, -400),
            2000,
            warnIfMissed: false,
          );
          await tester.pump(const Duration(milliseconds: 50));
          _size(tester, 320);
          await tester.pumpAndSettle();
        }
        expect(
          tester.takeException(),
          isNull,
          reason: '${locale.toLanguageTag()} ${home.runtimeType}',
        );
      }
    }
  });

  // D3: ショート × 7言語 × パネル切替＋ブクマ/おすすめ/フォロー＋ページ送り＋回転
  testWidgets('D3 shorts 7lang panel+actions+page+rotate', (tester) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final works = service.works
        .where((w) => !service.isOwnWork(w))
        .take(3)
        .toList();
    expect(works.length, greaterThanOrEqualTo(2));
    for (var i = 0; i < _locales.length; i++) {
      final locale = _locales[i];
      _size(tester, _widths[i * 2 % _widths.length].clamp(319, 480), 844);
      await tester.pumpWidget(
        _app(
          service,
          CommunityShortsScreen(
            works: works,
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
          locale,
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(String key) async {
        final f = find.byKey(Key(key));
        if (f.evaluate().isEmpty) return;
        await tester.tap(f.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 80));
      }

      // パネル開閉とアクションを高速交互（3手以上）
      await press('communityShortsAbout');
      await press('communityShortsBookmark');
      await press('communityShortsComments');
      await press('communityShortsRepost');
      await press('communityShortsFollow');
      await press('communityShortsAbout');
      await tester.pumpAndSettle();
      // ページ送り（縦ドラッグ）→回転→戻す
      await tester.drag(
        find.byType(CommunityShortsScreen),
        const Offset(0, -500),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      _size(tester, 844, 390);
      await tester.pumpAndSettle();
      await press('communityShortsBookmark');
      _size(tester, 320, 844);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: '${locale.toLanguageTag()} shorts',
      );
      if (locale.languageCode == 'ko') {
        await _capture(tester, 'D3_ko320_shorts');
      }
    }
  });

  // D4: 広場 検索モード切替連打 × タグミュート追加/解除 × ランキング往復 × 幅境界
  testWidgets('D4 search-mode spam + tag-mute + ranking roundtrip', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere((w) => w.tags.isNotEmpty);
    for (var i = 0; i < _locales.length; i++) {
      final locale = _locales[i];
      // en1024検索タブ溢れは前回修正済み（c3bff05、ローカル基準4892a0eには未取込）
      // のため、PC幅は1440で確認する。
      _size(tester, i.isEven ? 390 : 1440, i.isEven ? 844 : 900);
      await tester.pumpWidget(_app(service, const CommunityScreen(), locale));
      await tester.pumpAndSettle();
      void goTab(int index) {
        tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(index);
      }

      goTab(3); // 検索
      await tester.pumpAndSettle();
      final toggle = find.byKey(const Key('communitySearchModeToggle'));
      if (toggle.evaluate().isNotEmpty) {
        for (var n = 0; n < 6; n++) {
          await tester.tap(toggle, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      await service.setMutedTags([work.tags.first]);
      final input = find.byKey(const Key('communitySearchInput'));
      if (input.evaluate().isNotEmpty) {
        await tester.enterText(input, work.tags.first);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      // ランキング→新着→検索へ高速往復しつつミュート解除
      for (final tab in [1, 0, 1, 3]) {
        goTab(tab);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await service.setMutedTags([]);
      _size(tester, 321, 844);
      await tester.pumpAndSettle();
      expect(service.mutedTags, isEmpty);
      expect(
        tester.takeException(),
        isNull,
        reason: '${locale.toLanguageTag()} D4',
      );
    }
  });

  // D5: アップロード離脱→復帰（モック代替）:
  // 送信途中で取消（離脱）→ 同じ動画で再開（復帰）して成功。
  // 実YouTubeへの実アップロードはクォータ消費のため未実施。
  test('D5 upload cancel (leave) then retry (return) succeeds', () async {
    final dir = await Directory.systemTemp.createTemp('remaining_b_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/v.mp4')
      ..writeAsBytesSync(List.filled(1024, 7));
    var session = 0;
    final uploader = YoutubeUploadService(
      httpClient: MockClient((request) async {
        if (request.method == 'POST') {
          session++;
          return http.Response(
            '',
            200,
            headers: {
              'location':
                  'https://www.googleapis.com/upload/youtube/v3/videos'
                  '?uploadType=resumable&upload_id=test-session-$session',
            },
          );
        }
        if (session == 1) {
          // 1回目は進捗なし308を返し続け、取消で離脱させる
          return http.Response('', 308, headers: {'range': 'bytes=0-0'});
        }
        return http.Response(
          jsonEncode({'id': 'videoReturn01'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(uploader.close);
    final cancellation = YoutubeUploadCancellation();
    final first = uploader.uploadVideo(
      file: file,
      accessToken: 'token',
      title: 'Leave and return',
      containsSyntheticMedia: false,
      selfDeclaredMadeForKids: false,
      cancellation: cancellation,
      chunkSize: 256 * 1024,
    );
    // 離脱: 少し待って取消
    await Future<void>.delayed(const Duration(milliseconds: 300));
    cancellation.cancel();
    await expectLater(
      first.timeout(const Duration(seconds: 10)),
      throwsA(isA<YoutubeUploadCancelled>()),
    );
    // 復帰: 同じファイル・同じ入力で再試行
    final result = await uploader
        .uploadVideo(
          file: file,
          accessToken: 'token',
          title: 'Leave and return',
          containsSyntheticMedia: false,
          selfDeclaredMadeForKids: false,
          chunkSize: 256 * 1024,
        )
        .timeout(const Duration(seconds: 10));
    expect(result.videoId, 'videoReturn01');
    expect(session, 2);
  });
}
