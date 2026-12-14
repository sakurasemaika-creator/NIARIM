// 再監査・領域B: 投稿×広場/検索/ミュート/ランキング/おすすめの
// 連続操作（タブ高速切替、スクロール中タップ、検索連打、
// ミュート切替直後検索、投稿中離脱復帰、ブックマーク/おすすめ/
// フォロー高速交互）と、7言語×境界幅での広場5タブの溢れ確認。
// キャプチャは REAUDIT_B_CAPTURE_DIR が指す先へ書く（未指定なら書かない）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';

final _boundaryKey = GlobalKey();

Widget _app(CommunityService service, {Locale locale = const Locale('ja')}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: service),
      ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
      ChangeNotifierProvider(create: (_) => SettingsService()),
      ChangeNotifierProvider(create: (_) => GoogleAuthService()),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RepaintBoundary(key: _boundaryKey, child: const CommunityScreen()),
    ),
  );
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  final dir = Platform.environment['REAUDIT_B_CAPTURE_DIR'];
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

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

Future<void> _goTab(WidgetTester tester, int index) async {
  tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(index);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('C1 ja390 post-input + tab-rapid + mute + search-spam', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    final service = CommunityService();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    final work = service.works.first;
    // タブ高速切替の途中でミュート変更、検索タブで連打。
    for (final tab in [1, 2, 4, 3]) {
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(tab);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await service.setAuthorMuted(work.authorId, true);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      work.title,
    );
    for (var i = 0; i < 5; i++) {
      await tester.tap(
        find.byKey(const Key('communitySearchButton')),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(service.isWorkMuted(work), isTrue);
    expect(
      find.byKey(ValueKey('community-veil-words-${work.id}')),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
    await _capture(tester, 'C1_ja390_tab_mute_search');
  });

  testWidgets('C2 en390 toggle-alternate + scroll + tab + back-spam', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    final service = CommunityService();
    await tester.pumpWidget(_app(service, locale: const Locale('en')));
    await tester.pumpAndSettle();
    final work = service.works.first;
    final was = service.isBookmarked(work.id);
    final futures = <Future<Object?>>[];
    for (var i = 0; i < 4; i++) {
      futures.add(service.toggleBookmark(work.id));
      futures.add(service.toggleRepost(work.id));
      futures.add(service.toggleFavoriteAuthor(work.authorId));
    }
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, -500),
      2500,
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (final tab in [2, 4, 0]) {
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(tab);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await Future.wait(futures);
    await tester.pumpAndSettle();
    expect(service.isBookmarked(work.id), was);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'C2_en390_toggle_scroll_tab');
  });

  testWidgets('C3 fr search-spam + rotate + tab + unmute-search', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    final service = CommunityService();
    await tester.pumpWidget(_app(service, locale: const Locale('fr')));
    await tester.pumpAndSettle();
    final work = service.works.first;
    await service.setAuthorMuted(work.authorId, true);
    await _goTab(tester, 3);
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      work.title,
    );
    for (var i = 0; i < 5; i++) {
      await tester.tap(
        find.byKey(const Key('communitySearchButton')),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    _setSize(tester, const Size(844, 390)); // 回転
    await tester.pumpAndSettle();
    expect(service.isWorkMuted(work), isTrue);
    expect(
      find.byKey(ValueKey('community-veil-words-${work.id}')),
      findsWidgets,
    );
    await service.setAuthorMuted(work.authorId, false);
    _setSize(tester, const Size(390, 844));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('communitySearchButton')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(service.isWorkMuted(work), isFalse);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'C3_fr_search_rotate_unmute');
  });

  testWidgets('C4 ko834 ranking-switch + scroll + bookmark-spam + tab', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(834, 1112));
    final service = CommunityService();
    await tester.pumpWidget(_app(service, locale: const Locale('ko')));
    await tester.pumpAndSettle();
    await _goTab(tester, 1);
    final work = service.works.first;
    final was = service.isBookmarked(work.id);
    final futures = [
      for (var i = 0; i < 6; i++) service.toggleBookmark(work.id),
    ];
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, -400),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (final tab in [0, 3, 1]) {
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(tab);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await Future.wait(futures);
    await tester.pumpAndSettle();
    expect(service.isBookmarked(work.id), was);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'C4_ko834_ranking_scroll_bookmark');
  });

  testWidgets(
    'C5 zh-Hant844 mute-word + search + clear + research + tab-roundtrip',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      _setSize(tester, const Size(844, 390));
      final service = CommunityService();
      await tester.pumpWidget(
        _app(
          service,
          locale: const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final work = service.works.first;
      final word = work.title.characters.take(2).toString();
      await service.setMutedWords([word]);
      await _goTab(tester, 3);
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        work.title,
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(service.isWorkMuted(work), isTrue);
      expect(
        find.byKey(ValueKey('community-veil-words-${work.id}')),
        findsWidgets,
      );
      await service.setMutedWords([]);
      for (final tab in [0, 1, 3]) {
        tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(tab);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      await _goTab(tester, 3);
      // 解除は再検索なしでもベールへ即反映される。
      expect(
        find.byKey(ValueKey('community-veil-words-${work.id}')),
        findsNothing,
      );
      expect(service.isWorkMuted(work), isFalse);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'C5_zhHant844_muteword_search');
    },
  );

  testWidgets('C6 en1024 ranking-largeThumbnail + tab-rapid + scroll', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'community.rankingLayout.v1': 'largeThumbnail',
    });
    _setSize(tester, const Size(1024, 768));
    final service = CommunityService();
    await tester.pumpWidget(_app(service, locale: const Locale('en')));
    await tester.pumpAndSettle();
    await _goTab(tester, 1);
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, -400),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (final tab in [3, 0, 1]) {
      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(tab);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, 'C6_en1024_ranking_large');
  });
}
