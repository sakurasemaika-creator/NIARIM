// The Work Plaza on the real app screens (Linux desktop), against the local
// backend: legal consent, Google sign-in, posting (reserve, YouTube upload,
// registration), the plaza tabs and the work detail, the owner's settings
// (visibility, orientation, AI disclosure, title, tags), bookmark, repost,
// follow, report, mute, notifications and deletion. Each step is checked on
// the backend too and captured as a PNG.
//
// Runs only when the local backend is up (backend/test/e2e/README.md):
//   flutter test integration_test/plaza_e2e_test.dart -d linux \
//     --dart-define=NIARIM_API_BASE_URL=https://127.0.0.1:8711 \
//     --dart-define=NIARIM_GOOGLE_CLIENT_ID=niarim-local-e2e.apps.googleusercontent.com \
//     --dart-define=NIARIM_PLAZA_E2E_DIR=<the directory serve.ts wrote>
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/main.dart' as app;
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/community_work_settings_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/first_use_tooltips.dart';
import 'plaza_e2e_support.dart';

const _directory = String.fromEnvironment('NIARIM_PLAZA_E2E_DIR');
const _apiBase = String.fromEnvironment('NIARIM_API_BASE_URL');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final info = LocalPlazaInfo.load(_directory);
  final runsLocally =
      info != null &&
      _apiBase == info.httpsUrl &&
      _apiBase.contains('127.0.0.1');

  testWidgets(
    'Work Plaza end to end on the real screens',
    (tester) async {
      final plaza = LocalPlazaClient(info!);
      HttpOverrides.global = LocalPlazaHttpOverrides(info);
      final user = LocalGoogleSignIn(
        plaza,
        sub: 'google-app-e2e',
        email: 'app.e2e@example.test',
      );
      GoogleSignInPlatform.instance = user;
      await plaza.control('/__local/youtube/channel', {
        'accessToken': user.youtubeToken,
        'channelId': 'UCappE2Echannel000000000',
        'title': 'E2E Animator',
      });
      final video = File('$_directory/e2e-walk-cycle.mp4')
        ..writeAsBytesSync(List<int>.generate(300 * 1024, (i) => i % 251));
      // 投稿動画は作品一覧に書き出した動画だけ選べる。fixtureを作品一覧
      // （アプリ管理下のexports）へ置いて、そこから選ぶ流れで投稿する。
      final exports = await ExportEngine.exportsDir();
      await video.copy('${exports.path}/e2e-walk-cycle.mp4');
      ExportStorage.invalidate();
      await ExportEngine.listExportedFileMetadata();
      // The Linux desktop has no WebView for the YouTube IFrame player.
      CommunityYoutubePlayer.debugPlayerBuilder = (context, id, playing) =>
          ColoredBox(
            color: const Color(0xFF202020),
            child: Center(
              child: Text(
                'YouTube $id',
                style: const TextStyle(color: Color(0xFFFFFFFF)),
              ),
            ),
          );
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.niarim.niarim/video_frame'),
        (call) async => call.method == 'getVideoSize'
            ? <String, int>{'width': 1920, 'height': 1080}
            : null,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('first_launch', false);
      await prefs.setString('language', 'ja');
      await prefs.setStringList(
        firstUseTooltipsSeenKey,
        kAllFirstUseTooltipKeys,
      );

      // Someone else's work is already in the plaza.
      final other = await plaza.postAs(
        'google-app-e2e-other',
        title: 'Rainy Street Loop',
        channelId: 'UCotherE2Echannel00000000',
        tags: const ['rain', 'loop'],
      );

      final shots = _Shots(tester, '$_directory/captures');
      // The app installs its own error screen and reporter; the test framework
      // checks they are back to what they were when the test body ends
      // (a tear-down would run after that check).
      final errorWidgetBuilder = ErrorWidget.builder;
      final flutterErrorHandler = FlutterError.onError;
      app.main();
      await _settle(tester);
      await shots.take('00-splash');

      // ---- Into the plaza.
      await _tap(tester, find.byKey(const Key('splashCommunityActionButton')));
      await _waitFor(tester, find.text('Rainy Street Loop'));
      await shots.take('01-plaza-latest-signed-out');

      // ---- My works -> post: open the current plaza menu, then My works.
      // The former standalone header button was moved into the overflow menu.
      await _tap(tester, find.byKey(const Key('communityPlazaMenuButton')));
      await _tap(tester, find.byKey(const Key('communityPlazaMenuMyWorks')));
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('communityMyWorksPostButton')));
      await _waitFor(
        tester,
        find.byKey(const Key('communityGoogleSignInPrompt')),
      );
      await shots.take('02-sign-in-prompt');
      await _tap(
        tester,
        find.byKey(const Key('communityGoogleSignInPromptConnect')),
      );
      await _waitFor(tester, find.byKey(const Key('legalConsentDialog')));
      await shots.take('03-legal-consent');
      await _tap(tester, find.byKey(const Key('legalConsentAgree')));
      await _waitFor(
        tester,
        find.byKey(const Key('communityPostSubmitButton')),
      );
      expect(user.signedIn, isTrue);
      await shots.take('04-post-form-empty');

      // ---- The post form.
      await _tap(tester, find.byIcon(Icons.video_file_outlined).first);
      // The sheet offers exported videos in Works or exporting a project;
      // the device's other videos cannot be chosen.
      await _waitFor(tester, find.byKey(const Key('communityPostVideoSheet')));
      expect(
        find.byKey(const Key('communityPostNoExportedVideos')),
        findsNothing,
      );
      expect(find.byKey(const Key('communityPostDeviceVideo')), findsNothing);
      await shots.take('04b-post-video-sheet');
      await _tap(
        tester,
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.endsWith(
                '/e2e-walk-cycle.mp4',
              ),
        ),
      );
      await _settle(tester);
      await tester.enterText(
        find.byKey(const Key('communityPostTitle')),
        'E2E Walk Cycle',
      );
      await tester.enterText(
        find.byKey(const Key('communityPostDescription')),
        'ローカルの作品広場で投稿した歩きのループ',
      );
      await _chooseNo(tester, const Key('communityYoutubeSyntheticMedia'));
      await _chooseNo(tester, const Key('communityYoutubeMadeForKids'));
      await _settle(tester);
      await shots.take('05-post-form-filled');
      await _tap(tester, find.byKey(const Key('communityPostSubmitButton')));
      await _waitUntil(tester, () async {
        final mine = await plaza.api(
          'GET',
          '/me/works',
          sub: user.sub,
          email: user.email,
        );
        return ((mine.json as Map)['works'] as List).isNotEmpty;
      });
      await _settle(tester, seconds: 3);
      await shots.take('06-after-post');

      final mine = await plaza.api(
        'GET',
        '/me/works',
        sub: user.sub,
        email: user.email,
      );
      final myWork = ((mine.json as Map)['works'] as List).single as Map;
      expect(myWork['title'], 'E2E Walk Cycle');
      expect(myWork['isNiarimPublished'], isTrue);
      expect(myWork['isShort'], isFalse);
      expect(myWork['youtubePrivacyStatus'], 'unlisted');
      final myWorkId = myWork['workId'] as String;
      final videos = await plaza.control('/__local/youtube/videos');
      expect(
        (videos['list'] as List).any(
          (v) => (v as Map)['id'] == myWorkId && v['bytes'] == 300 * 1024,
        ),
        isTrue,
        reason: 'the app uploaded the whole file to (the fake) YouTube',
      );

      Future<Map> ownWork() async =>
          ((await plaza.api(
                    'GET',
                    '/me/works/$myWorkId',
                    sub: user.sub,
                    email: user.email,
                  )).json
                  as Map)['work']
              as Map;
      Future<Set<String>> latestFor({String? sub}) async =>
          (((await plaza.api('GET', '/works/latest', sub: sub)).json
                      as Map)['works']
                  as List)
              .map((w) => (w as Map)['workId'] as String)
              .toSet();
      Future<void> backendSays(Future<bool> Function() check) =>
          _waitUntil(tester, check, timeout: const Duration(seconds: 20));

      // ---- My works shows the new work; open its settings.
      await _waitFor(tester, find.text('E2E Walk Cycle'));
      await shots.take('07-my-works-after-post');
      await _tap(
        tester,
        find.byKey(ValueKey('communityMyWorksSettings-$myWorkId')),
      );
      await _waitFor(
        tester,
        find.byKey(const Key('communityWorkSettingsVisibility')),
      );
      await shots.take('08-work-settings');

      // Visibility: off -> hidden for signed-out readers; on -> back.
      await _tap(
        tester,
        find.byKey(const Key('communityWorkSettingsVisibility')),
      );
      await backendSays(
        () async => (await ownWork())['isNiarimPublished'] == false,
      );
      expect(await latestFor(), isNot(contains(myWorkId)));
      await shots.take('09-visibility-off');
      await _tap(
        tester,
        find.byKey(const Key('communityWorkSettingsVisibility')),
      );
      await backendSays(
        () async => (await ownWork())['isNiarimPublished'] == true,
      );
      expect(await latestFor(), contains(myWorkId));

      // Orientation: portrait and back.
      await _tap(
        tester,
        find.byKey(const Key('communityWorkOrientation-portrait')),
      );
      await backendSays(() async => (await ownWork())['isShort'] == true);
      await shots.take('10-orientation-portrait');
      await _tap(
        tester,
        find.byKey(const Key('communityWorkOrientation-landscape')),
      );
      await backendSays(() async => (await ownWork())['isShort'] == false);

      // AI disclosure on.
      await _tap(tester, find.byKey(const Key('communityWorkSettingsAiFlag')));
      await backendSays(
        () async =>
            (await ownWork())['containsGenerativeAiImageOrVideo'] == true,
      );
      await shots.take('11-ai-flag-on');

      // Title and description.
      await _tap(
        tester,
        find.byKey(const Key('communityWorkSettingsEditMetadata')),
      );
      await _waitFor(
        tester,
        find.byKey(const Key('communityWorkSettingsTitleInput')),
      );
      await tester.enterText(
        find.byKey(const Key('communityWorkSettingsTitleInput')),
        'E2E Walk Cycle v2',
      );
      await tester.enterText(
        find.byKey(const Key('communityWorkSettingsDescriptionInput')),
        '説明を書き直した',
      );
      await shots.take('12-edit-metadata');
      await _tap(
        tester,
        find.byKey(const Key('communityWorkSettingsMetadataSave')),
      );
      await backendSays(
        () async => (await ownWork())['title'] == 'E2E Walk Cycle v2',
      );
      final metadata = await plaza.api('GET', '/works/$myWorkId/metadata');
      expect((metadata.json as Map)['description'], '説明を書き直した');

      // A tag, then lock it.
      await _tap(tester, find.byKey(const Key('communityWorkTagAdd')));
      await _waitFor(tester, find.byKey(const Key('communityWorkTagInput')));
      await tester.enterText(
        find.byKey(const Key('communityWorkTagInput')),
        'walkcycle',
      );
      await _tap(tester, find.byKey(const Key('communityWorkTagSave')));
      await backendSays(
        () async => ((await ownWork())['tags'] as List).contains('walkcycle'),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('communityWorkTagLock-walkcycle')),
      );
      await backendSays(
        () async =>
            ((await ownWork())['lockedTags'] as List).contains('walkcycle'),
      );
      await shots.take('13-tag-locked');
      final tagSearch = await plaza.api(
        'GET',
        '/works/latest?tagMode=true&exact=true&q=walkcycle',
      );
      expect(
        ((tagSearch.json as Map)['works'] as List).map((w) => w['workId']),
        contains(myWorkId),
      );
      await _back(tester);
      await _settle(tester);
      await _back(tester);
      await _settle(tester, seconds: 2);

      // ---- Claim the login bonus that is deliberately presented on the
      // first signed-in visit to the plaza. The dialog is non-dismissible:
      // a tap on a work card must never pass through and lose the claim.
      await _waitFor(tester, find.byKey(const Key('loginBonusEntryDialog')));
      await shots.take('14a-login-bonus-entry');
      await _tap(tester, find.byKey(const Key('loginBonusEntryClaim')));
      await _waitFor(tester, find.byKey(const Key('opalEarnedDialog')));
      await backendSays(() async {
        final status = await plaza.api(
          'GET',
          '/me/login-bonus',
          sub: user.sub,
          email: user.email,
        );
        return (status.json as Map)['dailyClaimed'] == true;
      });
      await shots.take('14b-login-bonus-earned');
      await _tap(tester, find.byKey(const Key('opalEarnedClose')));
      await _settle(tester);
      expect(
        find.byKey(const Key('loginBonusEntryDialog')),
        findsNothing,
        reason:
            'the login-bonus entry dialog must be dismissed before work actions',
      );

      // ---- The plaza as a signed-in reader: the other person's work.
      await _waitFor(tester, find.text('Rainy Street Loop'));
      await shots.take('14-plaza-latest-signed-in');
      await _tap(
        tester,
        find.byKey(ValueKey('community-thumbnail-${other.workId}')),
      );
      await _settle(tester, seconds: 2);
      if (find
          .byKey(const Key('communityPreviewDetails'))
          .evaluate()
          .isNotEmpty) {
        await shots.take('15-floating-preview');
        await _tap(tester, find.byKey(const Key('communityPreviewDetails')));
      }
      await _waitFor(tester, find.byIcon(Icons.flag_outlined));
      await shots.take('16-detail');
      await _tap(tester, _detailButton(Icons.bookmark_border));
      await _tap(tester, _detailButton(Icons.repeat));
      await _tap(tester, _detailButton(Icons.person_add_alt_1));
      final appUserId =
          (((await plaza.api(
                    'GET',
                    '/me/works',
                    sub: user.sub,
                    email: user.email,
                  )).json
                  as Map)['authorId'])
              as String;
      await backendSays(() async {
        // The API intentionally exposes only the authenticated owner's
        // saved works at /me/bookmarks; there is no public endpoint for
        // reading another user's bookmark collection.
        final bookmarks = await plaza.api(
          'GET',
          '/me/bookmarks',
          sub: user.sub,
          email: user.email,
        );
        final reposts = await plaza.api('GET', '/users/$appUserId/reposts');
        final following = await plaza.api(
          'GET',
          '/users/$appUserId/following',
          sub: user.sub,
          email: user.email,
        );
        return '${bookmarks.json}'.contains(other.workId) &&
            '${reposts.json}'.contains(other.workId) &&
            '${following.json}'.contains(other.userId);
      });
      await shots.take('17-detail-bookmarked-reposted-followed');

      // Report the work.
      await _tap(tester, _detailButton(Icons.flag_outlined));
      await _waitFor(tester, find.byType(TextField).last);
      await tester.enterText(find.byType(TextField).last, 'テストの通報です');
      await _settle(tester);
      await shots.take('18-report-dialog');
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await _settle(tester);
      await shots.take('19-report-sent');
      await backendSays(() async {
        final reports = await plaza.control('/__local/dynamo', {
          'action': 'Query',
          'body': {
            'TableName': (await plaza.tableName()),
            'KeyConditionExpression': 'pk = :pk AND begins_with(sk, :r)',
            'ExpressionAttributeValues': {
              ':pk': {'S': 'WORK#${other.workId}'},
              ':r': {'S': 'REPORT#'},
            },
          },
        });
        return '${reports['Items']}'.contains('テストの通報です');
      });

      await _back(tester);
      await _settle(tester, seconds: 2);

      // ---- Tabs: ranking, following, search, bookmarks.
      await _tap(tester, find.byKey(const Key('communityTab1')));
      await _settle(tester, seconds: 2);
      await shots.take('20-ranking');
      await _tap(tester, find.byKey(const Key('communityTab2')));
      await _settle(tester, seconds: 2);
      await shots.take('21-following');
      await _tap(tester, find.byKey(const Key('communityTab3')));
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('communitySearchInput')));
      await tester.enterText(
        find.byKey(const Key('communitySearchInput')),
        'rainy',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _waitFor(tester, find.text('Rainy Street Loop'));
      await shots.take('22-search-title');
      await _tap(tester, find.byKey(const Key('communityTab4')));
      await _waitFor(tester, find.text('Rainy Street Loop'));
      await shots.take('23-bookmarks');

      // ---- Notifications (the posting mission).
      await _tap(tester, find.byIcon(Icons.notifications_outlined));
      await _settle(tester, seconds: 2);
      await shots.take('24-notifications');
      await _back(tester);
      await _settle(tester);

      // ---- Mute the other author: the card stays but is hidden.
      await _tap(tester, find.byKey(const Key('communityTab0')));
      await _settle(tester, seconds: 2);
      await _tap(
        tester,
        find.byKey(ValueKey('community-thumbnail-${other.workId}')),
      );
      await _settle(tester, seconds: 2);
      if (find
          .byKey(const Key('communityPreviewDetails'))
          .evaluate()
          .isNotEmpty) {
        await _tap(tester, find.byKey(const Key('communityPreviewDetails')));
      }
      await _tap(tester, _detailButton(Icons.visibility_off_outlined));
      await _settle(tester);
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      if (confirm.evaluate().isNotEmpty) await _tap(tester, confirm);
      await _settle(tester, seconds: 2);
      await shots.take('25-author-muted');
      // Unmute again from the same screen: the work comes back.
      await _tap(tester, find.byKey(const Key('communityWorkHiddenUnmute')));
      final unmuteConfirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      if (unmuteConfirm.evaluate().isNotEmpty) {
        await _tap(tester, unmuteConfirm);
      }
      await _waitFor(tester, _detailButton(Icons.flag_outlined));
      await shots.take('25b-author-unmuted');

      // ---- Return to the plaza, then open My Works from its current menu.
      // The old standalone communityMyWorksButton was removed; My Works now
      // lives in the plaza overflow menu, just as in the initial posting flow.
      await _back(tester);
      await _waitFor(tester, find.byKey(const Key('communityPlazaMenuButton')));
      await _tap(tester, find.byKey(const Key('communityPlazaMenuButton')));
      await _tap(tester, find.byKey(const Key('communityPlazaMenuMyWorks')));
      await _waitFor(
        tester,
        find.byKey(const Key('communityMyWorksPostButton')),
      );
      await _settle(tester, seconds: 2);
      await _tap(
        tester,
        find.byKey(ValueKey('communityMyWorksSettings-$myWorkId')),
      );
      await _waitFor(
        tester,
        find.byKey(const Key('communityWorkSettingsVisibility')),
      );
      // A posted work cannot be deleted in NIARIM (owner decision
      // 2026-12-04): there is no delete button, the server refuses
      // DELETE /works/{id}, and the owner takes the work off the plaza by
      // turning off its visibility.
      await tester.scrollUntilVisible(
        find.byKey(const Key('communityWorkSettingsYoutubeStudio')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(CommunityWorkSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        find.byKey(const Key('communityWorkSettingsDelete')),
        findsNothing,
      );
      await shots.take('26-no-delete');
      final refused = await plaza.api(
        'DELETE',
        '/works/$myWorkId',
        sub: user.sub,
        email: user.email,
      );
      expect(refused.status, 403);
      expect((refused.json as Map)['code'], 'WORK_DELETION_DISABLED');
      await tester.scrollUntilVisible(
        find.byKey(const Key('communityWorkSettingsVisibility')),
        -300,
        scrollable: find
            .descendant(
              of: find.byType(CommunityWorkSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _tap(
        tester,
        find.byKey(const Key('communityWorkSettingsVisibility')),
      );
      await backendSays(
        () async => (await ownWork())['isNiarimPublished'] == false,
      );
      await _settle(tester, seconds: 2);
      await shots.take('27-made-private');
      expect(await latestFor(), isNot(contains(myWorkId)));
      // The work stays the owner's (private); it is not a tombstone.
      expect((await ownWork())['workId'], myWorkId);
      final captures = await plaza.control('/__local/captures');
      expect(captures['streamFailures'], isEmpty);
      debugPrint('plaza e2e: posted $myWorkId, other ${other.workId}');
      ErrorWidget.builder = errorWidgetBuilder;
      FlutterError.onError = flutterErrorHandler;
      CommunityYoutubePlayer.debugPlayerBuilder = null;
      HttpOverrides.global = null;
      plaza.close();
    },
    skip: !runsLocally,
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

class _Shots {
  _Shots(this.tester, this.directory) {
    Directory(directory).createSync(recursive: true);
  }

  final WidgetTester tester;
  final String directory;

  Future<void> take(String name) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Process.run('import', ['-window', 'root', '$directory/$name.png']),
    );
  }
}

/// A button with [icon] on the work detail screen (not the list behind it).
Finder _detailButton(IconData icon) => find.ancestor(
  of: find.descendant(
    of: find.byType(CommunityWorkDetailScreen),
    matching: find.byIcon(icon),
  ),
  matching: find.byWidgetPredicate(
    (w) => w is ButtonStyleButton || w is IconButton,
  ),
);

/// The system back (Android back button / Esc on the desktop route).
Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester, {int seconds = 1}) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Items in a lazy ListView are disposed once scrolled past (the work
  // settings screen's edit-metadata row sits above the switches the test
  // taps first), so scroll back up to reveal the target before waiting.
  if (finder.evaluate().isEmpty) {
    // The main vertical list (largest viewport), not a chip row: jump to
    // the top first, then step down until the lazy list builds the target.
    final states =
        <ScrollableState>[
          for (final e in find.byType(Scrollable).evaluate())
            if (e is StatefulElement &&
                e.state is ScrollableState &&
                (e.state as ScrollableState).position.axis == Axis.vertical &&
                (e.state as ScrollableState).position.hasContentDimensions)
              e.state as ScrollableState,
        ]..sort(
          (a, b) => b.position.viewportDimension.compareTo(
            a.position.viewportDimension,
          ),
        );
    for (final state in states) {
      final position = state.position;
      position.jumpTo(0);
      await tester.pump();
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        if (!position.hasContentDimensions ||
            position.pixels >= position.maxScrollExtent - 1) {
          break;
        }
        final next = position.pixels + position.viewportDimension * 0.75;
        position.jumpTo(
          next > position.maxScrollExtent ? position.maxScrollExtent : next,
        );
        await tester.pump();
      }
      if (finder.evaluate().isNotEmpty) break;
    }
  }
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first);
  await _settle(tester);
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      throw TestFailure('Timed out waiting for $finder');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _waitUntil(
  WidgetTester tester,
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (!(await tester.runAsync(condition) ?? false)) {
    if (DateTime.now().isAfter(end)) throw TestFailure('Timed out');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
  }
}

Future<void> _chooseNo(WidgetTester tester, Key declaration) async {
  final no = find.descendant(
    of: find.byKey(declaration),
    matching: find.byWidgetPredicate(
      (w) => w is RadioListTile<bool> && w.value == false,
    ),
  );
  bool chosen() {
    final group = find.descendant(
      of: find.byKey(declaration),
      matching: find.byWidgetPredicate((w) => w is RadioGroup<bool>),
    );
    return group.evaluate().isNotEmpty &&
        tester.widget<RadioGroup<bool>>(group.first).groupValue == false;
  }

  final tile = no.first;
  await tester.ensureVisible(tile);
  final tileRect = tester.getRect(tile);
  final direction = Directionality.of(tester.element(tile));
  // RadioListTile handles taps on its entire InkWell, while the nested Radio
  // itself is not independently hit-testable. Tap the actual leading radio
  // area rather than the centre of the row (which lands on its label).
  // Use a local offset so the tap is anchored to the radio icon even
  // when the form is laid out in two columns at a wide viewport.
  final radioOffset = Offset(
    direction == TextDirection.rtl ? tileRect.width - 24 : 24,
    tileRect.height / 2,
  );
  for (var attempt = 0; attempt < 4 && !chosen(); attempt++) {
    await tester.tapAt(tester.getTopLeft(tile) + radioOffset);
    await _settle(tester);
  }
  expect(chosen(), isTrue, reason: '$declaration: No');
}
