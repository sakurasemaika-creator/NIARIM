import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The work plaza's viewer filters (「AI画像・AI動画使用」 works hidden, muted
/// titles, muted tags) give the same answer on every surface: new, ranking,
/// following (the followed author's own works and the reposts they made),
/// other authors' pages, bookmarks and Shorts. A tag added or removed after
/// posting moves the work in or out of them at once.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  CommunityWork work(
    String id, {
    required String author,
    String? title,
    List<String> tags = const ['手描き'],
    bool ai = false,
  }) => CommunityWork(
    id: id,
    title: title ?? '作品 $id',
    authorId: author,
    authorName: '作者 $author',
    likeCount: 0,
    bookmarkCount: 0,
    postedAt: DateTime(2026, 9, 1),
    durationSeconds: 10,
    thumbnailColorIndex: 0,
    tags: tags,
    isShort: true,
    containsGenerativeAiImageOrVideo: ai,
  );

  // author_a (followed) posts two works; author_b posts two more, which the
  // followed author_c reposts, so they reach the following tab only as
  // reposts.
  final plain = work('plain', author: 'author_a');
  final spoiler = work('spoiler', author: 'author_a', title: '最終回ネタバレ注意');
  final gore = work('gore', author: 'author_b', tags: const ['手描き', 'グロ']);
  final ai = work('ai', author: 'author_b', ai: true);
  final reposter = work('c_own', author: 'author_c');

  Future<CommunityService> plaza() async {
    final service = CommunityService();
    await service.contentFiltersReady;
    service.replaceWorksForTest([plain, spoiler, gore, ai, reposter]);
    await service.toggleFavoriteAuthor('author_a');
    await service.toggleFavoriteAuthor('author_c');
    await service.toggleRepost('gore', authorId: 'author_c');
    await service.toggleRepost('ai', authorId: 'author_c');
    for (final w in [plain, spoiler, gore, ai]) {
      await service.toggleBookmark(w.id);
    }
    return service;
  }

  /// Every surface's ids, by surface.
  Map<String, Set<String>> surfaces(CommunityService s) => {
    'new / ranking': s.discoverableWorks.map((w) => w.id).toSet(),
    'following': s.favoriteAuthorFeed
        .where((e) => !e.isRepost)
        .map((e) => e.work.id)
        .toSet(),
    'reposts': s.favoriteAuthorFeed
        .where((e) => e.isRepost)
        .map((e) => e.work.id)
        .toSet(),
    'author_a page': s.worksByAuthor('author_a').map((w) => w.id).toSet(),
    'author_b page': s.worksByAuthor('author_b').map((w) => w.id).toSet(),
    'bookmarks': s.bookmarkedWorksForViewer.map((w) => w.id).toSet(),
  };

  void expectHiddenEverywhere(CommunityService s, String id) {
    // The work stays in exactly those feeds where it belonged before being
    // muted. It must never create entries in unrelated author/other feeds.
    // New/ranking keep an inaccessible masked slot, preserving ranking
    // positions. Bookmarks retain a removable placeholder. Author and
    // following feeds remove muted items entirely.
    const memberships = <String, Set<String>>{
      'ai': {'new / ranking', 'bookmarks'},
      'gore': {'new / ranking', 'bookmarks'},
      'spoiler': {'new / ranking', 'bookmarks'},
      'plain': {'new / ranking', 'bookmarks'},
    };
    final expected = memberships[id]!;
    for (final MapEntry(:key, :value) in surfaces(s).entries) {
      if (expected.contains(key)) {
        expect(value, contains(id), reason: '$id lost its masked slot on $key');
      } else {
        expect(value, isNot(contains(id)), reason: '$id leaked into $key');
      }
    }
    expect(s.isWorkMuted(s.byId(id)!), isTrue, reason: 'masked card');
    expect(s.isDiscoverableForViewer(s.byId(id)!), isFalse, reason: 'detail');
  }

  test('with no filter every surface shows its works', () async {
    final s = await plaza();
    final all = surfaces(s);
    expect(
      all['new / ranking'],
      containsAll(['plain', 'spoiler', 'gore', 'ai']),
    );
    expect(all['following'], {'plain', 'spoiler', 'c_own'});
    expect(all['reposts'], {'gore', 'ai'});
    expect(all['author_b page'], {'gore', 'ai'});
    expect(all['bookmarks'], {'plain', 'spoiler', 'gore', 'ai'});
  });

  test('「AI画像・AI動画使用」 works are hidden on every surface', () async {
    final s = await plaza();
    await s.setHideGenerativeAiImageVideo(true);
    expectHiddenEverywhere(s, 'ai');
    expect(surfaces(s)['reposts'], {'gore'});
  });

  test('a muted title hides the work on every surface', () async {
    final s = await plaza();
    await s.setMutedWords(CommunityService.parseFilterInput('ネタバレ'));
    expectHiddenEverywhere(s, 'spoiler');
    expect(surfaces(s)['following'], {'plain', 'c_own'});
  });

  test('a muted tag hides the work on every surface', () async {
    final s = await plaza();
    await s.setMutedTags(CommunityService.parseFilterInput('#グロ'));
    expectHiddenEverywhere(s, 'gore');
    expect(surfaces(s)['reposts'], {'ai'});
  });

  test('a tag added or removed after posting moves the work at once', () async {
    final s = await plaza();
    await s.setMutedTags(['ホラー']);
    expect(surfaces(s)['following'], contains('plain'));
    expect(await s.addTag('plain', 'ホラー'), isTrue);
    expectHiddenEverywhere(s, 'plain');
    expect(await s.removeTag('plain', 'ホラー'), isTrue);
    for (final MapEntry(:key, :value) in surfaces(s).entries) {
      if (key == 'author_b page' || key == 'reposts') continue;
      expect(value, contains('plain'), reason: 'back on $key');
    }
  });

  test('the poster\'s own management keeps their filtered works', () async {
    final s = CommunityService();
    await s.contentFiltersReady;
    final own = work('own', author: kDummySelfAuthorId, ai: true);
    s.replaceWorksForTest([own]);
    await s.setHideGenerativeAiImageVideo(true);
    expect(s.discoverableWorks, hasLength(1));
    expect(s.isWorkMuted(own), isTrue);
    expect(
      s.worksByAuthor(kDummySelfAuthorId, includeHidden: true).single.id,
      'own',
    );
  });

  testWidgets('Shorts drop a work as soon as its title or tag is muted', (
    tester,
  ) async {
    final s = await tester.runAsync(plaza);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: s!),
          ChangeNotifierProvider<SettingsService>.value(
            value: SettingsService(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityShortsScreen(
            works: [spoiler, gore, plain],
            bookmarkedIds: const <String>{},
            onToggleBookmark: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(spoiler.title), findsOneWidget);

    await tester.runAsync(() => s.setMutedWords(['ネタバレ']));
    await tester.pumpAndSettle();
    expect(find.text(spoiler.title), findsNothing);
    expect(find.text(gore.title), findsOneWidget);

    await tester.runAsync(() => s.setMutedTags(['グロ']));
    await tester.pumpAndSettle();
    expect(find.text(gore.title), findsNothing);
    expect(find.text(plain.title), findsOneWidget);
  });

  Widget postFixture() => MultiProvider(
    providers: [
      ChangeNotifierProvider<CommunityService>(
        create: (_) => CommunityService(),
      ),
      ChangeNotifierProvider<GoogleAuthService>(
        create: (_) => GoogleAuthService(),
      ),
      ChangeNotifierProvider<SettingsService>(create: (_) => SettingsService()),
      ChangeNotifierProvider<PremiumService>(create: (_) => PremiumService()),
    ],
    child: MaterialApp(
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const CommunityPostScreen(),
    ),
  );

  Future<void> pumpPostFixture(WidgetTester tester) async {
    // These are form-interaction tests, not scroll-layout tests. Use a
    // realistic phone width with enough vertical room for every control so
    // hit testing is not affected by desktopCentered's loose constraints or
    // an artificial short test viewport.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(postFixture());
    // CommunityPostScreen restores the pending upload from the same cached
    // SharedPreferences future. Await it, then pump the state update. A
    // kept resumable session also stats its source file (real I/O), and
    // the restoring progress bar animates until that lands, so give the
    // real event loop turns before settling.
    await tester.runAsync(() => SharedPreferences.getInstance());
    for (var i = 0; i < 100; i++) {
      await tester.pump();
      if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pumpAndSettle();
    final formViewport = tester.renderObject<RenderBox>(
      find.byType(SingleChildScrollView),
    );
    expect(
      formViewport.size.height,
      greaterThan(0),
      reason: 'the persistent submit bar must not collapse the post form body',
    );
  }

  Future<void> revealForTap(WidgetTester tester, Finder target) async {
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(target, findsOneWidget);
  }

  testWidgets('discard confirmation preserves a pending upload on cancel', (
    tester,
  ) async {
    const videoKey = 'community.pendingUpload.videoId';
    const titleKey = 'community.pendingUpload.title';
    SharedPreferences.setMockInitialValues({
      videoKey: 'abcde123456',
      titleKey: 'Pending artwork title',
    });
    await pumpPostFixture(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final prefs = await SharedPreferences.getInstance();
    final discard = find.widgetWithText(
      TextButton,
      l10n.communityPostDiscardPending,
    );
    await revealForTap(tester, discard);
    await tester.tap(discard);
    await tester.pumpAndSettle();
    expect(find.text(l10n.communityPostDiscardPendingConfirm), findsOneWidget);
    expect(prefs.getString(videoKey), 'abcde123456');
    await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(prefs.getString(videoKey), 'abcde123456');
    expect(prefs.getString(titleKey), 'Pending artwork title');
    expect(discard, findsOneWidget);

    await tester.tap(discard);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, l10n.communityPostDiscardPending),
    );
    await tester.pumpAndSettle();
    expect(prefs.getString(videoKey), isNull);
    expect(prefs.getString(titleKey), isNull);
    final declarations = tester.widgetList<RadioGroup<bool>>(
      find.byType(RadioGroup<bool>),
    );
    expect(declarations.map((group) => group.groupValue), [null, null]);
    expect(discard, findsNothing);
    expect(find.text(l10n.communityPostPendingDiscarded), findsOneWidget);
  });

  testWidgets('YouTube privacy defaults to unlisted and changes by tap', (
    tester,
  ) async {
    await pumpPostFixture(tester);
    final group = find.byType(RadioGroup<String>);
    expect(tester.widget<RadioGroup<String>>(group).groupValue, 'unlisted');
    for (final (key, value) in [
      ('communityPostYouTubePublic', 'public'),
      ('communityPostYouTubeUnlisted', 'unlisted'),
    ]) {
      final choice = find.byKey(Key(key));
      await revealForTap(tester, choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(tester.widget<RadioGroup<String>>(group).groupValue, value);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a retained upload keeps its 「AI画像・AI動画使用」 choice across restarts',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'community.pendingUpload.videoId': 'abcdefghijk',
        'community.pendingUpload.title': '保留中の作品',
        'community.pendingUpload.youtubePrivacyStatus': 'public',
        'community.pendingUpload.containsGenerativeAiImageOrVideo': true,
      });
      await pumpPostFixture(tester);
      final privacy = find.byType(RadioGroup<String>);
      final unlisted = find.byKey(const Key('communityPostYouTubeUnlisted'));
      expect(tester.widget<RadioGroup<String>>(privacy).groupValue, 'public');
      final lockedChoice = tester.widget<RadioListTile<String>>(unlisted);
      expect(lockedChoice.enabled, isFalse);
      // This choice is intentionally disabled while a video is retained.
      expect(tester.widget<RadioGroup<String>>(privacy).groupValue, 'public');
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CommunityPostScreen)),
      )!;
      expect(find.byType(RadioGroup<bool>), findsNothing);
      expect(
        find.text(l10n.communityPostYoutubeDeclarationsStudio),
        findsOneWidget,
      );
      final aiSwitch = find.widgetWithText(
        SwitchListTile,
        l10n.communityContainsGenerativeAiImageVideo,
      );
      await revealForTap(tester, aiSwitch);
      expect(tester.widget<SwitchListTile>(aiSwitch).value, isTrue);

      // Changing it while the upload is retained is remembered too.
      expect(tester.widget<SwitchListTile>(aiSwitch).onChanged, isNotNull);
      final prefs = await SharedPreferences.getInstance();
      await tester.tap(aiSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(aiSwitch).value, isFalse);
      // The switch callback persists asynchronously; wait for the plugin
      // write to finish before checking the durable preference.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await prefs.reload();
      expect(
        prefs.getBool(
          'community.pendingUpload.containsGenerativeAiImageOrVideo',
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'a pending resumable upload is restored when the source file still matches',
    (tester) async {
      // Synchronous file work: awaiting real I/O inside testWidgets'
      // fake-async zone never completes.
      final directory = Directory.systemTemp.createTempSync(
        'niarim_upload_resume_valid_',
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final file = File('${directory.path}/source.mp4');
      file.writeAsBytesSync([1, 2, 3, 4]);
      file.setLastModifiedSync(DateTime.utc(2026, 12, 1));
      final stat = file.statSync();
      const sessionUri =
          'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=test';

      SharedPreferences.setMockInitialValues({
        'community.pendingUpload.sessionUri': sessionUri,
        'community.pendingUpload.sessionFileSize': stat.size,
        'community.pendingUpload.sessionFileModifiedMicros':
            stat.modified.microsecondsSinceEpoch,
        'community.pendingUpload.videoPath': file.path,
        'community.pendingUpload.googleAccountId': 'resume-test-account',
        'community.pendingUpload.googleAccountEmail': 'resume@example.invalid',
        'community.pendingUpload.title': '再開する作品',
        'community.pendingUpload.youtubeTitle': 'YouTube title',
        'community.pendingUpload.containsSyntheticMedia': false,
        'community.pendingUpload.selfDeclaredMadeForKids': false,
      });

      await pumpPostFixture(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('ja'));
      expect(
        find.text(l10n.communityPostStatusPendingRestored),
        findsOneWidget,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('community.pendingUpload.sessionUri'), sessionUri);
      expect(
        prefs.getInt('community.pendingUpload.sessionFileModifiedMicros'),
        stat.modified.microsecondsSinceEpoch,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a same-size replacement file discards the old resumable session', (
    tester,
  ) async {
    // Synchronous file work: awaiting real I/O inside testWidgets'
    // fake-async zone never completes.
    final directory = Directory.systemTemp.createTempSync(
      'niarim_upload_resume_changed_',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/source.mp4');
    file.writeAsBytesSync([1, 2, 3, 4]);
    file.setLastModifiedSync(DateTime.utc(2026, 12, 1));
    final originalStat = file.statSync();

    // Replace the file in place without changing its byte length.
    file.writeAsBytesSync([9, 8, 7, 6]);
    file.setLastModifiedSync(DateTime.utc(2026, 12, 2));
    final replacementStat = file.statSync();
    expect(replacementStat.size, originalStat.size);
    expect(
      replacementStat.modified.microsecondsSinceEpoch,
      isNot(originalStat.modified.microsecondsSinceEpoch),
    );

    SharedPreferences.setMockInitialValues({
      'community.pendingUpload.sessionUri':
          'https://www.googleapis.com/upload/youtube/v3/videos?upload_id=stale',
      'community.pendingUpload.sessionFileSize': originalStat.size,
      'community.pendingUpload.sessionFileModifiedMicros':
          originalStat.modified.microsecondsSinceEpoch,
      'community.pendingUpload.videoPath': file.path,
      'community.pendingUpload.googleAccountId': 'resume-test-account',
      'community.pendingUpload.googleAccountEmail': 'resume@example.invalid',
      'community.pendingUpload.title': '差し替えられた作品',
      'community.pendingUpload.youtubeTitle': 'YouTube title',
    });

    await pumpPostFixture(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.communityPostStatusPendingRestored), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(prefs.getString('community.pendingUpload.sessionUri'), isNull);
    expect(prefs.getInt('community.pendingUpload.sessionFileSize'), isNull);
    expect(
      prefs.getInt('community.pendingUpload.sessionFileModifiedMicros'),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  test('recovery and idempotent replies re-send the chosen AI flag', () {
    final source = File(
      'lib/screens/community/community_post_screen.dart',
    ).readAsStringSync();
    // An already registered work whose stored flag differs is patched
    // before the recovered registration finishes…
    final recovered = source.indexOf('if (work.workId != videoId) continue;');
    final recoveredPatch = source.indexOf(
      'await api.updateWorkAiImageVideoDisclosure(',
      recovered,
    );
    final recoveredFinish = source.indexOf(
      'await _finishRegistration(',
      recovered,
    );
    expect(recovered, greaterThanOrEqualTo(0));
    expect(recoveredPatch, greaterThan(recovered));
    expect(recoveredFinish, greaterThan(recoveredPatch));
    // …and so is a POST /works reply carrying an earlier attempt's flag.
    // (POST /works is sent through a small helper that adds the post
    // reservation, owner's decision 2026-11-30.)
    final post = source.indexOf('api.createWork(');
    final postPatch = source.indexOf(
      'await api.updateWorkAiImageVideoDisclosure(',
      post,
    );
    expect(post, greaterThan(recoveredFinish));
    expect(postPatch, greaterThan(post));
    expect(
      source,
      contains(
        'registeredWork.containsGenerativeAiImageOrVideo !=\n'
        '          _containsGenerativeAiImageOrVideo',
      ),
    );
  });
}
