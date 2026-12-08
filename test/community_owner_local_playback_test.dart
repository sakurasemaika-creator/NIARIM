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

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      root = await Directory.systemTemp.createTemp('local-video-store-');
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    test('remembers the full path without copying the file', () async {
      final source = File('${root.path}/movie.mp4');
      await source.writeAsBytes([1, 2, 3]);

      await CommunityLocalVideoStore().remember(_id, source.path);

      // The remembered file is the original itself, not a copy elsewhere.
      final kept = await CommunityLocalVideoStore().fileFor(_id);
      expect(kept?.path, source.path);
      expect(await kept!.readAsBytes(), [1, 2, 3]);
    });

    test('a moved or deleted original is forgotten', () async {
      final source = File('${root.path}/movie.mp4');
      await source.writeAsBytes([1, 2]);
      await CommunityLocalVideoStore().remember(_id, source.path);
      await source.delete();

      // No copy exists, so playback falls back to the reason message.
      expect(await CommunityLocalVideoStore().fileFor(_id), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('community.localVideo.$_id'), isNull);
    });

    test('does not remember a missing or empty file', () async {
      await CommunityLocalVideoStore().remember(
        _id,
        '${root.path}/missing.mp4',
      );
      expect(await CommunityLocalVideoStore().fileFor(_id), isNull);

      final empty = File('${root.path}/empty.mp4');
      await empty.writeAsBytes([]);
      await CommunityLocalVideoStore().remember(_id, empty.path);
      expect(await CommunityLocalVideoStore().fileFor(_id), isNull);
    });

    test('forget drops the path but never deletes the original', () async {
      final source = File('${root.path}/movie.mp4');
      await source.writeAsBytes([4, 5]);
      await CommunityLocalVideoStore().remember(_id, source.path);

      await CommunityLocalVideoStore().forget(_id);

      expect(await source.exists(), isTrue);
      expect(await CommunityLocalVideoStore().fileFor(_id), isNull);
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
      // 再生可否の確認は、覚えた動画ファイルの実在確認（実ファイルI/O）を
      // 待つ。testWidgetsのFakeAsyncでは実I/Oの完了が届かず、確認中の
      // スピナー（無限アニメーション）が回り続けてpumpAndSettleが
      // タイムアウトする。実時間で少し待ってI/Oを完了させ、pumpで
      // その完了を取り込むのを、スピナーが消えるまで繰り返す。
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }
      await tester.pump();
    }

    testWidgets('the poster plays the remembered file of a private work', (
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
      'the poster without a remembered file is told the device video is gone',
      (tester) async {
        // 既存の投稿済み作品のように、パスが保持されていない状態。
        SharedPreferences.setMockInitialValues({});
        await pumpPreview(tester, authorId: 'me', currentUserId: 'me');

        expect(find.text('端末内の元の動画がありません'), findsOneWidget);
        expect(find.textContaining('この端末に残っていないため'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('another viewer never gets the remembered file', (
      tester,
    ) async {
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
