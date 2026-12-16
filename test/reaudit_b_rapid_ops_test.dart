// 再監査・領域B: 投稿×広場/検索/ミュート/ランキング/おすすめの
// 連続操作（タブ高速切替、スクロール中タップ、検索連打、
// ミュート切替直後検索、投稿中離脱復帰、ブックマーク/おすすめ/
// フォロー高速交互）と、7言語×境界幅での広場5タブの溢れ確認。
// キャプチャは REAUDIT_B_CAPTURE_DIR が指す先へ書く（未指定なら書かない）。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

const _locales = <Locale>[
  Locale('ja'),
  Locale('en'),
  Locale('es'),
  Locale('fr'),
  Locale('ko'),
  Locale('zh'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];

const _widths = <Size>[
  Size(319, 700),
  Size(320, 700),
  Size(321, 700),
  Size(359, 760),
  Size(360, 760),
  Size(361, 760),
  Size(389, 844),
  Size(390, 844),
  Size(391, 844),
  Size(833, 1112),
  Size(834, 1112),
  Size(835, 1112),
  Size(843, 390),
  Size(844, 390),
  Size(845, 390),
  Size(1023, 768),
  Size(1024, 768),
  Size(1025, 768),
  Size(1439, 900),
  Size(1440, 900),
  Size(1441, 900),
];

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

  for (final locale in _locales) {
    testWidgets(
      'B-matrix ${locale.toLanguageTag()} x 21 widths x 5 tabs rapid switch, no overflow',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final size in _widths) {
          SharedPreferences.setMockInitialValues({});
          _setSize(tester, size);
          await tester.pumpWidget(_app(CommunityService(), locale: locale));
          await tester.pumpAndSettle();
          // 高速切替: アニメーション途中で次のタブへ。
          for (final tab in [1, 3, 2, 4, 0, 3, 1, 4, 2, 0]) {
            tester
                .widget<TabBar>(find.byType(TabBar))
                .controller!
                .animateTo(tab);
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${locale.toLanguageTag()} ${size.width}x${size.height}',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      },
    );
  }

  testWidgets('B ja390: scroll fling then bookmark tap mid-scroll', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    final service = CommunityService();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.fling(scrollable, const Offset(0, -600), 3000);
    await tester.pump(const Duration(milliseconds: 80));
    // スクロール中に見えているブックマークをタップ（外れても例外なし）。
    final bookmarks = find.byWidgetPredicate(
      (w) => w.key.toString().contains('community-bookmark-'),
    );
    if (bookmarks.evaluate().isNotEmpty) {
      await tester.tap(bookmarks.first, warnIfMissed: false);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, 'ja390_scroll_bookmark');
  });

  testWidgets('B ja390: search spam keeps one history entry', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    final service = CommunityService();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await _goTab(tester, 3);
    final title = service.works.first.title;
    final query = title.characters.take(2).toString();
    await tester.enterText(
      find.byKey(const Key('communitySearchInput')),
      query,
    );
    final button = find.byKey(const Key('communitySearchButton'));
    for (var i = 0; i < 10; i++) {
      await tester.tap(button, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final prefs = await SharedPreferences.getInstance();
    final historyKeys = prefs.getKeys().where((k) => k.contains('history'));
    var entries = 0;
    for (final key in historyKeys) {
      final raw = prefs.getString(key);
      if (raw == null) continue;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        entries += decoded.where((e) => e is Map && e['query'] == query).length;
      }
    }
    expect(entries, lessThanOrEqualTo(1), reason: 'history keys=$historyKeys');
    await _capture(tester, 'ja390_search_spam');
  });

  testWidgets(
    'B ja390: mute author then immediate search hides, unmute shows',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      _setSize(tester, const Size(390, 844));
      final service = CommunityService();
      await tester.pumpWidget(_app(service));
      await tester.pumpAndSettle();
      final work = service.works.first;
      await service.setAuthorMuted(work.authorId, true);
      await _goTab(tester, 3);
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        work.title,
      );
      await tester.tap(find.byKey(const Key('communitySearchButton')));
      await tester.pumpAndSettle();
      expect(service.isWorkMuted(work), isTrue);
      expect(
        find.byKey(ValueKey('community-veil-words-${work.id}')),
        findsWidgets,
      );
      await _capture(tester, 'ja390_mute_then_search');
      await service.setAuthorMuted(work.authorId, false);
      await tester.tap(find.byKey(const Key('communitySearchButton')));
      await tester.pumpAndSettle();
      expect(service.isWorkMuted(work), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('B: bookmark/repost/follow fast alternate parity', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.first;
    final wasBookmarked = service.isBookmarked(work.id);
    final wasFollowing = service.isFavoriteAuthor(work.authorId);
    // 高速交互: awaitせずに交互に投げる。
    final futures = <Future<Object?>>[];
    for (var i = 0; i < 6; i++) {
      futures.add(service.toggleBookmark(work.id));
      futures.add(service.toggleRepost(work.id));
      futures.add(service.toggleFavoriteAuthor(work.authorId));
    }
    await Future.wait(futures);
    // 6回ずつ = 元に戻る。
    expect(service.isBookmarked(work.id), wasBookmarked);
    expect(service.isFavoriteAuthor(work.authorId), wasFollowing);
    expect(service.byId(work.id)!.bookmarkCount, greaterThanOrEqualTo(0));
    expect(service.byId(work.id)!.repostCount, greaterThanOrEqualTo(0));
    // 奇数回で反転。
    await service.toggleBookmark(work.id);
    expect(service.isBookmarked(work.id), !wasBookmarked);
  });

  testWidgets('B ja390: ranking period/sort rapid switch', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(_app(CommunityService()));
    await tester.pumpAndSettle();
    await _goTab(tester, 1);
    final segments = find.byType(SpacedSegmentedButton<dynamic>);
    for (var round = 0; round < 3; round++) {
      for (final segment in segments.evaluate()) {
        final buttons = find.descendant(
          of: find.byWidget(segment.widget),
          matching: find.byType(InkWell),
        );
        for (final b in buttons.evaluate()) {
          await tester.tap(find.byWidget(b.widget), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, 'ja390_ranking_rapid');
  });

  testWidgets('B ja390: post leave/return, back spam one discard dialog', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    _setSize(tester, const Size(390, 844));
    Widget postApp() => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CommunityService()),
        ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ],
      child: RepaintBoundary(
        key: _boundaryKey,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  key: const Key('openPost'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CommunityPostScreen(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(postApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openPost')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communityPostTitle')),
      '再監査タイトル',
    );
    await tester.pumpAndSettle();
    // 戻る連打: 破棄確認は1つだけ。
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.maybePop();
    navigator.maybePop();
    navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await _capture(tester, 'ja390_post_discard_dialog');
    // 取消（最初のTextButton）で入力保持。
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('communityPostTitle')),
    );
    expect(field.controller?.text, '再監査タイトル');
    // 破棄して離脱、再入で空。
    navigator.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('openPost')), findsOneWidget);
    await tester.tap(find.byKey(const Key('openPost')));
    await tester.pumpAndSettle();
    final field2 = tester.widget<TextField>(
      find.byKey(const Key('communityPostTitle')),
    );
    expect(
      field2.controller?.text,
      isEmpty,
      reason: 'reentered title=\'${field2.controller?.text}\'',
    );
    expect(tester.takeException(), isNull);
    await _capture(tester, 'ja390_post_reenter_empty');
  });
}
// (combos appended below in main2 via separate entry is not possible; see
// reaudit_b_combos_test.dart)
