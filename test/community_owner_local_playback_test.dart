import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_floating_preview.dart';
import 'package:niarim/screens/community/widgets/community_local_video_player.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_local_video_store.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';

const _id = 'abcdefghijk';

CommunityWork _work(String authorId) => CommunityWork(
  id: _id,
  title: 'Scheduled work',
  authorId: authorId,
  authorName: 'Poster',
  likeCount: 0,
  bookmarkCount: 0,
  durationSeconds: 40,
  postedAt: DateTime.utc(2026, 12, 8),
  thumbnailColorIndex: 0,
  isNiarimPublished: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommunityLocalVideoStore', () {
    late Directory root;
    late Directory support;
    late Directory documents;
    late Directory outside;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      root = await Directory.systemTemp.createTemp('local-video-store-');
      support = Directory('${root.path}/support');
      documents = Directory('${root.path}/documents');
      outside = Directory('${root.path}/outside');
      await support.create(recursive: true);
      await documents.create(recursive: true);
      await outside.create(recursive: true);
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    CommunityLocalVideoStore store({int maxCopiedBytes = 1024}) =>
        CommunityLocalVideoStore(
          supportDirectory: () async => support,
          documentsDirectory: () async => documents,
          maxCopiedBytes: maxCopiedBytes,
        );

    test('copies a private post video into the support area', () async {
      final source = File('${outside.path}/movie.mp4');
      await source.writeAsBytes([1, 2, 3]);

      await store().remember(_id, source.path, copy: true);
      await source.delete();

      final kept = await store().fileFor(_id);
      expect(kept, isNotNull);
      expect(kept!.path, startsWith('${support.path}/posted_videos/'));
      expect(await kept.readAsBytes(), [1, 2, 3]);
    });

    test(
      'remembers only the path of a persistent file for a public post',
      () async {
        final exported = File('${documents.path}/niarim/exports/movie.mp4');
        await exported.parent.create(recursive: true);
        await exported.writeAsBytes([4, 5]);

        await store().remember(_id, exported.path, copy: false);

        expect((await store().fileFor(_id))?.path, exported.path);
        // forget must not delete the user's exported file.
        await store().forget(_id);
        expect(await exported.exists(), isTrue);
        expect(await store().fileFor(_id), isNull);
      },
    );

    test('does not remember an outside file without copying', () async {
      final source = File('${outside.path}/movie.mp4');
      await source.writeAsBytes([1]);

      await store().remember(_id, source.path, copy: false);

      expect(await store().fileFor(_id), isNull);
    });

    test('a missing kept file is forgotten', () async {
      final source = File('${outside.path}/movie.mp4');
      await source.writeAsBytes([1, 2]);
      await store().remember(_id, source.path, copy: true);
      final kept = await store().fileFor(_id);
      await kept!.delete();

      expect(await store().fileFor(_id), isNull);
    });

    test('prunes the oldest copies over the size cap', () async {
      final small = store(maxCopiedBytes: 4);
      for (final id in ['aaaaaaaaaaa', 'bbbbbbbbbbb']) {
        final source = File('${outside.path}/$id.mp4');
        await source.writeAsBytes([1, 2, 3]);
        await small.remember(id, source.path, copy: true);
        // savedAt has millisecond resolution; keep the order unambiguous.
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }

      expect(await small.fileFor('aaaaaaaaaaa'), isNull);
      expect(await small.fileFor('bbbbbbbbbbb'), isNotNull);
    });
  });

  group('floating preview local playback', () {
    late Directory root;
    late File localFile;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('local-preview-');
      localFile = File('${root.path}/movie.mp4');
      await localFile.writeAsBytes([1, 2, 3]);
      SharedPreferences.setMockInitialValues({
        'community.localVideo.$_id': jsonEncode({
          'path': localFile.path,
          'copied': true,
          'savedAt': 1,
        }),
      });
      CommunityLocalVideoPlayer.debugPlayerBuilder = (context, file, playing) =>
          Container(
            key: Key('mockLocal-${file.path}-$playing'),
            color: Colors.black,
          );
    });

    tearDown(() async {
      CommunityLocalVideoPlayer.debugPlayerBuilder = null;
      if (await root.exists()) await root.delete(recursive: true);
    });

    Future<void> pumpPreview(
      WidgetTester tester, {
      required String authorId,
      required String? currentUserId,
    }) async {
      final client = MockClient((request) async {
        if (request.url.path == '/works/$_id/playback-status') {
          return http.Response(
            jsonEncode({'status': 'private'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });
      final community = CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://example.invalid',
            httpClient: client,
            maxGetRetries: 0,
            retryBackoff: Duration.zero,
          ),
        ),
      );
      community.setCurrentUserId(currentUserId);
      final preview = CommunityPreviewService();
      final work = _work(authorId);
      community.applyServerWork(work);
      preview.show(work);
      addTearDown(() {
        preview.dispose();
        community.dispose();
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<CommunityPreviewService>.value(
              value: preview,
            ),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
            ChangeNotifierProvider(create: (_) => SettingsService()),
          ],
          child: const MaterialApp(
            locale: Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: Stack(children: [CommunityFloatingPreview()])),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the poster plays the kept copy of a private work', (
      tester,
    ) async {
      await pumpPreview(tester, authorId: 'me', currentUserId: 'me');

      expect(
        find.byKey(Key('mockLocal-${localFile.path}-true')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('communityPlaybackStatusPanel')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the poster without a kept copy is told the device video is gone',
      (tester) async {
        // 既存の投稿済み作品のように、控えが保持されていない状態。
        SharedPreferences.setMockInitialValues({});
        await pumpPreview(tester, authorId: 'me', currentUserId: 'me');

        expect(find.text('端末内の元の動画がありません'), findsOneWidget);
        expect(find.textContaining('この端末に残っていないため'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('another viewer never gets the kept copy', (tester) async {
      await pumpPreview(tester, authorId: 'someone', currentUserId: 'me');

      expect(find.byKey(Key('mockLocal-${localFile.path}-true')), findsNothing);
      expect(
        find.byKey(const Key('communityPlaybackStatusPanel')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
