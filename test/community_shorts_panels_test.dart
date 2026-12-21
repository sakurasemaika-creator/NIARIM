// 縦画面モードの下部の操作（所有者の指定、2026-12-01／2026-12-08）：印を押すとその操作をする・欄を
// 開く。開いたままほかの印を押してよく、操作（フォロー・ブックマーク・リポスト）は
// 開いている欄に触れない。欄を開く印の次に別の欄の印を押したときは、欄を重ねず、
// 前の欄を閉じて新しい欄だけを開く。同じ印をもう一度押すと閉じる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('one panel at a time; actions leave the open panel alone', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = CommunityService();
    final settings = SettingsService();
    // Another creator's work, so the bottom bar has a follow button.
    final work = service.works.firstWhere((w) => !service.isOwnWork(w));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>(
            create: (_) => PremiumService(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityShortsScreen(
            works: [work],
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final about = find.byKey(const Key('communityShortsPanel-about'));
    final comments = find.byKey(const Key('communityShortsPanel-comments'));
    Future<void> press(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    expect(about, findsNothing);
    expect(comments, findsNothing);

    // A page, then another page: the first closes, only the second is open.
    await press('communityShortsAbout');
    expect(about, findsOneWidget);
    await press('communityShortsComments');
    expect(about, findsNothing);
    expect(comments, findsOneWidget);
    await press('communityShortsAbout');
    expect(about, findsOneWidget);
    expect(comments, findsNothing);

    // An action while a page is open leaves the page open.
    expect(service.isBookmarked(work.id), isFalse);
    await press('communityShortsBookmark');
    expect(service.isBookmarked(work.id), isTrue);
    expect(about, findsOneWidget);
    await press('communityShortsFollow');
    expect(service.isFavoriteAuthor(work.authorId), isTrue);
    expect(about, findsOneWidget);

    // The same page's button again closes it.
    await press('communityShortsAbout');
    expect(about, findsNothing);
    expect(comments, findsNothing);

    // An action, then a page, then an action: both still work.
    await press('communityShortsBookmark');
    expect(service.isBookmarked(work.id), isFalse);
    await press('communityShortsComments');
    expect(comments, findsOneWidget);
    await press('communityShortsFollow');
    expect(service.isFavoriteAuthor(work.authorId), isFalse);
    expect(comments, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // 下部2行目は投稿者アイコンからフォローボタンのすぐ手前までが1つの
  // ボタンで、文字の無い所を押しても投稿者ページへ飛ぶ
  // （所有者の指定、2026-12-08）。
  testWidgets('author row tap area reaches just before the follow button', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = CommunityService();
    final settings = SettingsService();
    final work = service.works.firstWhere((w) => !service.isOwnWork(w));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>(
            create: (_) => PremiumService(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityShortsScreen(
            works: [work],
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final author = find.byKey(const Key('communityShortsAuthor'));
    final follow = find.byKey(const Key('communityShortsFollow'));
    expect(author, findsOneWidget);
    expect(follow, findsOneWidget);
    final authorRect = tester.getRect(author);
    final followRect = tester.getRect(follow);
    expect(authorRect.left, 12);
    expect(authorRect.height, 36);
    expect(authorRect.right, followRect.left - 8);

    await tester.tapAt(Offset(authorRect.right - 2, authorRect.center.dy));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAuthorWorksScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // PC・横向き（beside配置）では、終了の左矢印はプレビューの右上
  // （操作の列の上）ではなく、他の画面の戻るボタンと同じ画面内左上に
  // ある（所有者の指定、2026-12-08）。動画には重ならない。
  testWidgets('beside layout close button sits at the screen top-left', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = CommunityService();
    final settings = SettingsService();
    final work = service.works.firstWhere((w) => !service.isOwnWork(w));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<PremiumService>(
            create: (_) => PremiumService(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityShortsScreen(
            works: [work],
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final close = find.byKey(const Key('communityShortsClose'));
    expect(close, findsOneWidget);
    final closeRect = tester.getRect(close);
    // AppBarのleading（幅56・高さ56の中央に48pxのボタン）と同じ位置。
    expect(closeRect.left, 4);
    expect(closeRect.top, 4);
    expect(closeRect.width, 48);
    expect(closeRect.height, 48);

    final playerRect = tester.getRect(
      find.byKey(const Key('communityShortsPlayerBox')),
    );
    expect(closeRect.right, lessThanOrEqualTo(playerRect.left));

    // アイコン群は動画の右ではなく左に並び、左矢印の下には入らない
    // （所有者の指定、2026-12-09）。1280×800では動画は450px幅で
    // 左64pxから始まる（2026-12-21に操作列を64pxへ）。
    final railRect = tester.getRect(
      find.byKey(const Key('communityShortsRailItems')),
    );
    expect(railRect.right, lessThanOrEqualTo(playerRect.left));
    expect(railRect.top, greaterThanOrEqualTo(closeRect.bottom));
    expect(playerRect.left, 64);
    expect(playerRect.width, 450);
    // PC・横向きではタイトルと作者名だけの状態はなく、最初から作品詳細
    // 情報（概要欄）が右側に出ている（所有者の指定、2026-12-09）。
    // 欄は動画の右側に出て（幅は520px上限。2026-12-21）、右側共通の
    // 上余白24pxから始まる。
    final about = find.byKey(const Key('communityShortsPanel-about'));
    final comments = find.byKey(const Key('communityShortsPanel-comments'));
    expect(about, findsOneWidget);
    expect(comments, findsNothing);
    final panelRect = tester.getRect(about);
    expect(panelRect.left, greaterThanOrEqualTo(playerRect.right));
    expect(panelRect.width, closeTo(520, 0.5));
    expect(panelRect.top, 24);

    // 同じ印をもう一度押しても閉じず、別の印で切り替わるだけ。
    await tester.tap(find.byKey(const Key('communityShortsAbout')));
    await tester.pumpAndSettle();
    expect(about, findsOneWidget);
    expect(comments, findsNothing);
    await tester.tap(find.byKey(const Key('communityShortsComments')));
    await tester.pumpAndSettle();
    expect(about, findsNothing);
    expect(comments, findsOneWidget);
    expect(tester.getRect(comments).top, 24);
    await tester.tap(find.byKey(const Key('communityShortsComments')));
    await tester.pumpAndSettle();
    expect(comments, findsOneWidget);
    await tester.tap(find.byKey(const Key('communityShortsAbout')));
    await tester.pumpAndSettle();
    expect(about, findsOneWidget);
    expect(comments, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
