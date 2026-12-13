import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

/// Muted words and tags are managed as independent rows. Draft edits are
/// persisted together on Save and discarded on Cancel.
void main() {
  Widget host(
    CommunityService service, {
    Locale locale = const Locale('ja'),
    Widget? home,
    ThemeData? theme,
  }) => MultiProvider(
    providers: [
      ChangeNotifierProvider<CommunityService>.value(value: service),
      ChangeNotifierProvider<SettingsService>(create: (_) => SettingsService()),
      ChangeNotifierProvider<PremiumService>(create: (_) => PremiumService()),
      ChangeNotifierProvider(create: (_) => GoogleAuthService()),
      ChangeNotifierProvider<CommunityPreviewService>(
        create: (_) => CommunityPreviewService(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      theme: theme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home ?? const CommunityScreen(),
    ),
  );

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(CommunityScreen)))!;

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openDialog(WidgetTester tester, {bool mute = true}) async {
    await tapVisible(
      tester,
      find.byKey(
        Key(
          mute ? 'communityMuteSettingsButton' : 'communityContentFilterButton',
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  }

  Future<void> selectSearch(WidgetTester tester) async {
    tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(3);
    await tester.pumpAndSettle();
  }

  Future<void> expandMuteSections(WidgetTester tester) async {
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsAccordion')),
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedTagsAccordion')),
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('sample community feed is labeled at large text ($locale)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final sample = CommunityService();
      addTearDown(sample.dispose);
      await loadAppFonts(tester);
      final theme = ThemeService();
      addTearDown(theme.dispose);
      await tester.pumpWidget(
        host(sample, locale: locale, theme: theme.themeDataFor(locale)),
      );
      await tester.pumpAndSettle();

      final label = l10nOf(tester).communitySampleBadge;
      final header = find.byKey(const Key('communitySampleNotice'));
      expect(header, findsOneWidget);
      expect(tester.widget<Text>(header).data, label);
      expect(
        tester.getRect(header).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
      );
      final toolbar = tester.getRect(find.byType(AppBar));
      final back = find.byKey(const Key('communityBackToSplashButton'));
      final filters = find.byKey(const Key('communityMuteSettingsButton'));
      for (final action in [back, filters]) {
        expect(action.hitTestable(), findsOneWidget);
        expect(tester.getRect(action).top, greaterThanOrEqualTo(toolbar.top));
      }
      expect(find.text(label), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'following tab shows own works even when no authors are followed',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      final ownWork = service.favoriteAuthorFeed.first.work;
      await tester.pumpWidget(host(service));
      await tester.pumpAndSettle();

      tester.widget<TabBar>(find.byType(TabBar)).controller!.animateTo(2);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('communityFollowEmptyBrowseNew')),
        findsNothing,
      );
      expect(find.text(ownWork.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reporting a sample explains why no report can be sent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sample = CommunityService();
    addTearDown(sample.dispose);
    final work = sample.works.firstWhere((work) => !sample.isOwnWork(work));
    await tester.pumpWidget(
      host(sample, home: CommunityWorkDetailScreen(workId: work.id)),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    await tapVisible(tester, find.text(l10n.communityWorkDetailReportButton));
    expect(find.text(l10n.communitySampleReportUnavailable), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('French filter selections display on one line at 200%', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final sample = CommunityService();
    addTearDown(sample.dispose);
    const locale = Locale('fr');
    final theme = ThemeService();
    addTearDown(theme.dispose);
    await loadAppFonts(tester);
    await tester.pumpWidget(
      host(sample, locale: locale, theme: theme.themeDataFor(locale)),
    );
    await tester.pumpAndSettle();
    await openDialog(tester, mute: false);
    final words = l10nOf(tester);
    for (final (key, label) in [
      ('communityPostDateFilter', words.communityPostPeriodAll),
      ('communityDurationMode', words.communityDurationAny),
    ]) {
      final selected = find
          .descendant(of: find.byKey(Key(key)), matching: find.text(label))
          .hitTestable();
      expect(selected, findsOneWidget);
      final text = tester.widget<Text>(selected);
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
    }
  });

  testWidgets('connected community does not label its results as samples', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          httpClient: MockClient(
            (_) async => http.Response('{"works":[]}', 200),
          ),
        ),
      ),
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    expect(find.text(l10nOf(tester).communitySampleBadge), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mute settings has an independent generative-AI hide toggle, off by default',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      addTearDown(service.dispose);
      await tester.pumpWidget(host(service));
      await tester.pumpAndSettle();
      expect(service.hideGenerativeAiImageVideo, isFalse);

      await openDialog(tester);
      final toggle = find.byKey(const Key('communityHideGenerativeAiToggle'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(toggle).value,
        isFalse,
        reason: 'default is OFF',
      );
      expect(
        find.descendant(
          of: toggle,
          matching: find.text(
            l10nOf(tester).communityHideGenerativeAiImageVideo,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      // Draft only: nothing is saved until Save.
      expect(service.hideGenerativeAiImageVideo, isFalse);

      await tapVisible(
        tester,
        find.byKey(const Key('communityContentFilterSaveButton')),
      );
      expect(service.hideGenerativeAiImageVideo, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('community.hideGenerativeAiImageVideo'), isTrue);

      // Reopening the mute settings shows the saved state.
      await openDialog(tester);
      final reopened = find.byKey(const Key('communityHideGenerativeAiToggle'));
      await tester.ensureVisible(reopened);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(reopened).value, isTrue);
    },
  );

  testWidgets('pre-fills each row, edits with pencil and adds without commas', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'community.mutedWords': ['既存の語'],
      'community.mutedTags': ['既存タグ'],
    });
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);

    final words0 = find.byKey(const Key('communityMutedWordsDisplay_0'));
    final tags0 = find.byKey(const Key('communityMutedTagsDisplay_0'));
    expect(
      find.descendant(of: words0, matching: find.text('既存の語')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tags0, matching: find.text('既存タグ')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('communityMutedWordsEntry_0')), findsNothing);
    expect(find.byKey(const Key('communityMutedTagsEntry_0')), findsNothing);
    expect(tester.getTopLeft(words0).dy, lessThan(tester.getTopLeft(tags0).dy));
    expect(tester.getTopLeft(tags0).dy, greaterThanOrEqualTo(0));

    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsEdit_0')),
    );
    await tester.enterText(
      find.byKey(const Key('communityMutedWordsEntry_0')),
      'ネタバレ',
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsAddButton')),
    );
    expect(
      find.byKey(const Key('communityMutedWordsDisplay_0')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('communityMutedWordsEntry_1')),
      'ホラー',
    );
    await tapVisible(tester, find.byKey(const Key('communityMutedTagsEdit_0')));
    await tester.enterText(
      find.byKey(const Key('communityMutedTagsEntry_0')),
      '風景',
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedTagsAddButton')),
    );
    await tester.enterText(
      find.byKey(const Key('communityMutedTagsEntry_1')),
      '手描き',
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityContentFilterSaveButton')),
    );

    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
    expect(service.mutedWords, {'ネタバレ', 'ホラー'});
    expect(service.mutedTags, {'風景', '手描き'});
  });

  testWidgets('trash removes one row; Cancel keeps the original settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'community.mutedWords': ['残す', '消す'],
      'community.mutedTags': ['タグ'],
    });
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);

    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsDelete_1')),
    );
    expect(find.byKey(const Key('communityMutedWordsDisplay_1')), findsNothing);
    expect(find.text('残す'), findsOneWidget);
    await tapVisible(tester, find.text(l10nOf(tester).commonCancel));
    expect(service.mutedWords, {'残す', '消す'});
    await openDialog(tester);
    await expandMuteSections(tester);
    expect(
      find.byKey(const Key('communityMutedWordsDisplay_1')),
      findsOneWidget,
    );
    await tapVisible(tester, find.text(l10nOf(tester).commonCancel));
    expect(tester.takeException(), isNull);
  });

  testWidgets('blank additions do not save and tags need no #', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);

    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsAddButton')),
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedTagsAddButton')),
    );
    await tester.enterText(
      find.byKey(const Key('communityMutedTagsEntry_0')),
      '作画',
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityContentFilterSaveButton')),
    );
    expect(service.mutedWords, isEmpty);
    expect(service.mutedTags, {'作画'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('pencil enables editing; tapping outside returns to plain text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'community.mutedWords': ['初期値'],
      'community.mutedTags': ['初期タグ'],
    });
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);
    expect(find.byKey(const Key('communityMutedWordsEntry_0')), findsNothing);
    expect(find.byKey(const Key('communityMutedTagsEntry_0')), findsNothing);

    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsEdit_0')),
    );
    final editor = find.byKey(const Key('communityMutedWordsEntry_0'));
    expect(editor, findsOneWidget);
    await tester.enterText(editor, '修正済み');
    await tester.tap(find.text('非表示設定'));
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(find.text('修正済み'), findsOneWidget);
    expect(find.byKey(const Key('communityMutedWordsEntry_0')), findsNothing);
    expect(find.byKey(const Key('communityMutedTagsEntry_0')), findsNothing);

    await tapVisible(tester, find.byKey(const Key('communityMutedTagsEdit_0')));
    await tester.enterText(
      find.byKey(const Key('communityMutedTagsEntry_0')),
      '新しいタグ',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communityMutedTagsEntry_0')), findsNothing);
    expect(find.text('新しいタグ'), findsOneWidget);
    await tapVisible(tester, find.text(l10nOf(tester).commonCancel));
    expect(service.mutedWords, {'初期値'});
    expect(service.mutedTags, {'初期タグ'});
  });

  testWidgets('tapping a mute word itself opens the editor', (tester) async {
    SharedPreferences.setMockInitialValues({
      'community.mutedWords': ['誤字'],
    });
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedWordsDisplay_0')),
    );
    final editor = find.byKey(const Key('communityMutedWordsEntry_0'));
    expect(editor, findsOneWidget);
    await tester.enterText(editor, '修正した単語');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('修正した単語'), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const Key('communityContentFilterSaveButton')),
    );
    expect(service.mutedWords, {'修正した単語'});
  });

  testWidgets('mute authors hides their works without requesting login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.runAsync(() => service.contentFiltersReady);
    final work = service.discoverableWorks.first;
    await service.setAuthorMuted(work.authorId, true);
    expect(service.isAuthorMuted(work.authorId), isTrue);
    expect(
      service.discoverableWorks.any((w) => w.authorId == work.authorId),
      isTrue,
      reason: 'muted work keeps its card slot for ranking',
    );
    expect(service.isWorkMuted(work), isTrue);
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    await openDialog(tester);
    await tapVisible(
      tester,
      find.byKey(const Key('communityMutedAuthorsAccordion')),
    );
    expect(
      find.byKey(const Key('communityMutePrivacyNoticeSettings')),
      findsOneWidget,
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communityManageMutedAuthors')),
    );
    expect(
      find.byKey(ValueKey('communityMutedAuthor-${work.authorId}')),
      findsOneWidget,
    );
    await tapVisible(
      tester,
      find.byKey(ValueKey('communityUnmuteAuthor-${work.authorId}')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(l10nOf(tester).communityUnmuteConfirmTitle),
      findsOneWidget,
    );
    await tapVisible(
      tester,
      find.text(l10nOf(tester).communityUnmuteConfirmAction),
    );
    await tester.pumpAndSettle();
    expect(service.isAuthorMuted(work.authorId), isFalse);
  });

  testWidgets('author page mute switch works both ways', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.runAsync(() => service.contentFiltersReady);
    final authorWork = service.discoverableWorks.firstWhere(
      (work) => !service.isOwnWork(work),
    );
    await tester.pumpWidget(
      host(
        service,
        home: CommunityAuthorWorksScreen(
          authorId: authorWork.authorId,
          authorName: authorWork.authorName,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('communityAuthorMuteToggle'));
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(service.isAuthorMuted(authorWork.authorId), isFalse);
    final l10n = AppLocalizations.of(tester.element(toggle))!;
    expect(find.text(l10n.communityMuteConfirmTitle), findsOneWidget);
    expect(
      find.byKey(const Key('communityMutePrivacyNoticeDialog')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.communityMuteNo));
    await tester.pumpAndSettle();
    expect(service.isAuthorMuted(authorWork.authorId), isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.communityMuteConfirmAction));
    await tester.pumpAndSettle();
    expect(service.isAuthorMuted(authorWork.authorId), isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.communityUnmuteConfirmAction));
    await tester.pumpAndSettle();
    expect(service.isAuthorMuted(authorWork.authorId), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every author page has reposts; own page also keeps bookmarks', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final other = service.discoverableWorks.firstWhere(
      (work) => !service.isOwnWork(work),
    );
    await tester.pumpWidget(
      host(
        service,
        home: CommunityAuthorWorksScreen(
          authorId: other.authorId,
          authorName: other.authorName,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsOneWidget);
    final otherL10n = AppLocalizations.of(
      tester.element(find.byType(CommunityAuthorWorksScreen)),
    )!;
    expect(find.text(otherL10n.communityAuthorTabReposts), findsOneWidget);
    expect(find.text(otherL10n.communityAuthorTabBookmarks), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      host(
        service,
        home: const CommunityAuthorWorksScreen(
          authorId: kDummySelfAuthorId,
          authorName: '自分',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsOneWidget);
    final ownL10n = AppLocalizations.of(
      tester.element(find.byType(CommunityAuthorWorksScreen)),
    )!;
    expect(find.text(ownL10n.communityAuthorTabReposts), findsOneWidget);
    expect(find.text(ownL10n.communityAuthorTabWorks), findsOneWidget);
  });

  testWidgets(
    'duration and bookmark thresholds are editable without search exactness',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      await tester.pumpWidget(host(service));
      await tester.pumpAndSettle();
      await openDialog(tester, mute: false);
      final l10n = l10nOf(tester);
      await tapVisible(tester, find.byKey(const Key('communityDurationMode')));
      await tapVisible(tester, find.text(l10n.communityDurationUpTo).last);
      expect(find.byKey(const Key('communityDurationSlider')), findsOneWidget);
      expect(find.byKey(const Key('communityTagExactMatch')), findsNothing);
      // View-count metrics are intentionally not offered as a filter: NIARIM's
      // current community feed uses independently tracked bookmark counts.
      expect(find.byKey(const Key('communityMinimumViews')), findsNothing);
      await tapVisible(
        tester,
        find.byKey(const Key('communityMinimumBookmarks')),
      );
      await tapVisible(
        tester,
        find.text(l10n.communityMinimumBookmarksOption('50')).last,
      );
      expect(find.byKey(const Key('communityTileSizeSlider')), findsNothing);
      expect(
        find.byKey(const Key('communityMutedWordsAccordion')),
        findsNothing,
      );
      await tapVisible(
        tester,
        find.byKey(const Key('communityContentFilterSaveButton')),
      );
      await openDialog(tester, mute: false);
      expect(find.byKey(const Key('communityTagExactMatch')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('communityDurationMode')));
      await tapVisible(tester, find.text(l10n.communityDurationRange).last);
      expect(find.byKey(const Key('communityDurationMinimum')), findsOneWidget);
      expect(find.byKey(const Key('communityDurationMaximum')), findsOneWidget);
    },
  );

  testWidgets('saved searches can be named, recalled and kept on device', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    await selectSearch(tester);
    final l10n = l10nOf(tester);
    await tapVisible(
      tester,
      find.byKey(const Key('communitySavedSearchAccordion')),
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communitySaveCurrentSearchButton')),
    );
    await tester.enterText(
      find.byKey(const Key('communitySavedSearchName')),
      'お気に入りの条件',
    );
    // 空の名前では保存ボタンが押せない（ListenableBuilderで無効化される）
    // ため、入力をボタンへ反映させる1フレームを描いてから押す。
    await tester.pump();
    await tapVisible(tester, find.text(l10n.commonSave));
    await tester.pump(const Duration(milliseconds: 400));
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('community.savedSearches.v1.guest'),
      contains('お気に入りの条件'),
    );
    expect(find.text('お気に入りの条件'), findsOneWidget);
    await tapVisible(tester, find.text('お気に入りの条件'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved search cannot be saved with an empty name', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pumpAndSettle();
    await selectSearch(tester);
    final l10n = l10nOf(tester);
    await tapVisible(
      tester,
      find.byKey(const Key('communitySavedSearchAccordion')),
    );
    await tapVisible(
      tester,
      find.byKey(const Key('communitySaveCurrentSearchButton')),
    );
    final saveButton = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, l10n.commonSave),
    );
    await tester.enterText(
      find.byKey(const Key('communitySavedSearchName')),
      '',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('communitySavedSearchName')),
      'あとで見る',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
    await tapVisible(tester, saveButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('あとで見る'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search history saves criteria, restores draft and confirms deletion',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      await tester.pumpWidget(host(service));
      await tester.pumpAndSettle();
      await selectSearch(tester);
      final l10n = l10nOf(tester);
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        '夜明け',
      );
      await tapVisible(tester, find.byKey(const Key('communitySearchButton')));
      await tapVisible(
        tester,
        find.byKey(const Key('communitySearchHistoryAccordion')),
      );
      expect(find.byKey(const Key('communitySearchHistory-0')), findsOneWidget);
      expect(find.text('(1/10)'), findsWidgets);
      expect(find.byKey(const Key('communityDeleteHistory-0')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('communitySaveHistory-0')));
      await tapVisible(
        tester,
        find.byKey(const Key('communitySavedSearchAccordion')),
      );
      expect(find.byKey(const Key('communitySavedSearch-0')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        '別の語',
      );
      await tapVisible(tester, find.byKey(const Key('communitySavedSearch-0')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('communitySearchInput')))
            .controller!
            .text,
        '夜明け',
      );
      await tapVisible(
        tester,
        find.byKey(const Key('communityDeleteSavedSearch-0')),
      );
      expect(find.text(l10n.communityDeleteSavedSearchConfirm), findsOneWidget);
      await tapVisible(tester, find.text(l10n.commonCancel).last);
      expect(find.byKey(const Key('communitySavedSearch-0')), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const Key('communityDeleteSavedSearch-0')),
      );
      await tapVisible(tester, find.text(l10n.commonDelete).last);
      expect(find.byKey(const Key('communitySavedSearch-0')), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('community.searchHistory.v1.guest'),
        contains('夜明け'),
      );
      await tapVisible(
        tester,
        find.byKey(const Key('communityDeleteHistory-0')),
      );
      expect(find.text('この検索履歴を削除しますか？'), findsOneWidget);
      await tapVisible(tester, find.text(l10n.commonDelete).last);
      expect(find.byKey(const Key('communitySearchHistory-0')), findsNothing);
    },
  );

  testWidgets(
    'search history stores at most 10 recent searches per device account',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      await tester.pumpWidget(host(service));
      await tester.pumpAndSettle();
      await selectSearch(tester);
      for (var n = 0; n < 12; n++) {
        await tester.enterText(
          find.byKey(const Key('communitySearchInput')),
          '検索$n',
        );
        await tester.tap(find.byKey(const Key('communitySearchButton')));
        await tester.pumpAndSettle();
      }
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString('community.searchHistory.v1.guest')!;
      expect('検索11', isIn(value));
      expect('検索0', isNot(isIn(value)));
      expect(RegExp('"query"').allMatches(value).length, 10);
    },
  );

  testWidgets('mute preferences survive a service recreation without login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final beforeLogin = CommunityService();
    await tester.runAsync(() => beforeLogin.contentFiltersReady);
    await beforeLogin.setMutedWords(['秘密']);
    await beforeLogin.setMutedTags(['作画']);
    await beforeLogin.setAuthorMuted('author_02', true);
    final afterLogin = CommunityService();
    await tester.runAsync(() => afterLogin.contentFiltersReady);
    expect(afterLogin.mutedWords, contains('秘密'));
    expect(afterLogin.mutedTags, contains('作画'));
    expect(afterLogin.mutedAuthorIds, contains('author_02'));
  });

  testWidgets('localized section headings use the Kuramubon font', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.pumpWidget(host(service, locale: const Locale('en')));
    await tester.pump();
    await openDialog(tester);
    await expandMuteSections(tester);

    final l10n = l10nOf(tester);
    expect(find.text(l10n.commonCancel), findsOneWidget);
    expect(find.text(l10n.commonSave), findsOneWidget);
    for (final label in [l10n.communityMutedWords, l10n.communityMutedTags]) {
      expect(
        tester.widget<Text>(find.text(label)).style?.fontFamily,
        'Kuramubon',
      );
    }
    expect(find.text(l10n.communityMuteAddNew), findsNWidgets(2));
    expect(find.textContaining('キャンセル'), findsNothing);
    await tapVisible(tester, find.text(l10n.commonCancel));
    expect(tester.takeException(), isNull);
  });
  testWidgets('plaza hamburger menu holds my works and account pages', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    await tester.pumpWidget(host(service));
    await tester.pump();

    // 右下の投稿ボタンは無い（誤タップ防止）。ヘルプもヘッダーに無い。
    expect(find.byKey(const Key('communityMyWorksButton')), findsNothing);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    await tester.tap(find.byKey(const Key('communityPlazaMenuButton')));
    await tester.pumpAndSettle();
    for (final key in [
      'communityPlazaMenuAccount',
      'communityPlazaMenuMyWorks',
      'communityPlazaMenuRewards',
      'communityPlazaMenuPremium',
      'communityPlazaMenuMembership',
      'communityPlazaMenuMuteSettings',
      'communityPlazaMenuBlockedUsers',
      'communityPlazaMenuHelp',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(tester.takeException(), isNull);
  });
}
