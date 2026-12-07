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

  testWidgets('縦画面はブックマーク・詳細情報・作者導線・制作情報を即時反映する', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final settings = SettingsService();
    final work = service.works.first;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          // The author page it opens frames itself with the ad banner.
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

    // 概要欄（作品の詳細と同じ中身）・その他の操作と、NIARIMの制作情報は
    // 動画の外にある。
    expect(find.byKey(const Key('communityShortsAbout')), findsOneWidget);
    expect(find.byKey(const Key('communityShortsMore')), findsOneWidget);
    expect(find.text('${work.projectFrameCount}f'), findsOneWidget);
    // The frame rate uses the language's unit (French: i/s), not a
    // hand-written "fps".
    expect(
      find.text(
        AppLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        )!.pcStatusFps(work.projectFps),
      ),
      findsOneWidget,
    );
    expect(
      find.text('${work.projectCanvasWidth}×${work.projectCanvasHeight}'),
      findsOneWidget,
    );

    // bookmark_outlineは制作情報の件数アイコンにも使われ、Flutterでは
    // bookmark_borderと同じIconData alias。操作の列のボタンだけを対象にする。
    final bookmarkBorderButton = find.descendant(
      of: find.byKey(const Key('communityShortsBookmark')),
      matching: find.byIcon(Icons.bookmark_border),
    );
    expect(bookmarkBorderButton, findsOneWidget);
    expect(service.isBookmarked(work.id), isFalse);

    await tester.tap(bookmarkBorderButton);
    await tester.pump();

    expect(service.isBookmarked(work.id), isTrue);
    final bookmarkedButton = find.descendant(
      of: find.byKey(const Key('communityShortsBookmark')),
      matching: find.byIcon(Icons.bookmark),
    );
    expect(bookmarkedButton, findsOneWidget);
    expect(bookmarkBorderButton, findsNothing);

    await tester.tap(bookmarkedButton);
    await tester.pump();

    expect(service.isBookmarked(work.id), isFalse);
    expect(bookmarkBorderButton, findsOneWidget);

    // 作者アイコン/作者名の領域から作者作品一覧へ遷移できる。
    await tester.tap(find.text(work.authorName));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAuthorWorksScreen), findsOneWidget);
  });

  testWidgets('縦画面は表示中でもコンテンツフィルター変更を即時反映する', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final settings = SettingsService();
    final aiWork = service.works.first.copyWith(
      containsGenerativeAiImageOrVideo: true,
    );
    // The viewer shows the service's copy of each work, as the server sent it.
    service.applyServerWork(aiWork);
    final normalWork = service.works[1];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<SettingsService>.value(value: settings),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityShortsScreen(
            works: [aiWork, normalWork],
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(aiWork.title), findsOneWidget);

    await service.setHideGenerativeAiImageVideo(true);
    await tester.pumpAndSettle();

    expect(find.text(aiWork.title), findsNothing);
    expect(find.text(normalWork.title), findsOneWidget);
  });
}
