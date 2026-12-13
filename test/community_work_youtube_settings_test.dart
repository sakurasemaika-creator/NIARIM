// 作品管理の作品ごとの設定から、投稿した動画のYouTubeの設定（YouTubeの
// タイトル・説明・公開範囲・予約公開・改変コンテンツとキッズ向けの申告・
// サムネイル）を変えられる（所有者の判断、2026-12-06「権限を広げて全部変更可」）。
// 以前は「YouTube Studioで動画を管理する」のボタンだけで、投稿の後にアプリで
// 変えられるのはNIARIMの中の設定だけだった。
//
// 保存は (1) サーバーでその日のYouTubeの割り当てを取る
// （POST /me/works/{id}/youtube-edit）→ (2) 投稿者のログインでYouTubeの
// videos.updateを呼ぶ（読んだ snippet・status の書ける項目は全部送り返す。
// 送らない項目はYouTubeで消える）→ (3) サーバーに動画を読み直してもらい
// （POST /me/works/{id}/youtube-sync）作品広場の載せ方をすぐ合わせる。
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/youtube_video_edit_service.dart';
import 'package:niarim/widgets/legal_consent.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump_real_async.dart';

class _Account implements GoogleSignInAccount {
  _Account(this.id);
  @override
  final String id;
  @override
  String get email => '$id@example.invalid';
  @override
  String get displayName => 'Owner $id';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends GoogleAuthService {
  final GoogleSignInAccount _current = _Account('owner');
  int manageTokenRequests = 0;
  String? manageToken = 'manage-token';
  @override
  GoogleSignInAccount? get account => _current;
  @override
  bool get isConfigured => true;
  @override
  bool get isSignedIn => true;
  @override
  Future<String?> youtubeManageAccessToken({
    bool promptIfNecessary = false,
  }) async {
    manageTokenRequests++;
    return manageToken;
  }
}

const _videoId = 'videoAbc012';

Map<String, Object?> _ownerWork({String privacy = 'public'}) => {
  'workId': _videoId,
  'authorId': 'owner',
  'channelName': 'Owner',
  'title': 'Work on NIARIM',
  'postedAt': '2027-01-01T00:00:00.000Z',
  'youtubeUrl': 'https://www.youtube.com/watch?v=$_videoId',
  'thumbnailUrl': '',
  'bookmarkCount': 0,
  'repostCount': 0,
  'isShort': false,
  'tags': <String>[],
  'lockedTags': <String>[],
  'isNiarimPublished': true,
  'containsGenerativeAiImageOrVideo': false,
  'youtubePrivacyStatus': privacy,
};

Map<String, Object?> _youtubeVideo({
  String privacy = 'public',
  String? publishAt,
}) => {
  'id': _videoId,
  'snippet': {
    'title': 'Title on YouTube',
    'description': 'Made with NIARIM',
    'tags': ['anime', 'niarim'],
    'categoryId': '1',
    'defaultLanguage': 'ja',
    'channelId': 'UCchannel',
    'publishedAt': '2027-01-01T00:00:00Z',
    'thumbnails': {
      'high': {'url': 'https://i.ytimg.com/vi/$_videoId/hqdefault.jpg'},
    },
  },
  'status': {
    'privacyStatus': privacy,
    'publishAt': ?publishAt,
    'uploadStatus': 'processed',
    'embeddable': true,
    'license': 'youtube',
    'publicStatsViewable': false,
    'madeForKids': false,
    'selfDeclaredMadeForKids': false,
    'containsSyntheticMedia': false,
  },
};

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.path);
  final String path;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(name: 'thumb.png', size: 4, path: path)]);
}

/// Answers for the NIARIM API and YouTube, and what the app sent them.
class _Backends {
  _Backends({this.privacy = 'public', this.publishAt});

  String privacy;
  String? publishAt;
  final requests = <http.Request>[];

  /// Overrides for the reply to the reservation and to `videos.update`.
  http.Response? reserveReply;
  http.Response? updateReply;

  static const _json = {'content-type': 'application/json; charset=utf-8'};

  List<http.Request> sent(String method, String pathEnd) => [
    for (final request in requests)
      if (request.method == method && request.url.path.endsWith(pathEnd))
        request,
  ];

  late final MockClient client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (request.url.host == 'www.googleapis.com') {
      if (request.method == 'GET' && path == '/youtube/v3/videos') {
        return http.Response(
          jsonEncode({
            'items': [_youtubeVideo(privacy: privacy, publishAt: publishAt)],
          }),
          200,
          headers: _json,
        );
      }
      if (path == '/upload/youtube/v3/thumbnails/set') {
        return http.Response('{}', 200, headers: _json);
      }
      if (request.method == 'PUT' && path == '/youtube/v3/videos') {
        return updateReply ?? http.Response('{}', 200, headers: _json);
      }
      return http.Response('{}', 404, headers: _json);
    }
    if (path.endsWith('/youtube-edit')) {
      return reserveReply ??
          http.Response(jsonEncode({'reservedUnits': 51}), 200, headers: _json);
    }
    if (path.endsWith('/youtube-sync')) {
      return http.Response(
        jsonEncode({'work': _ownerWork(privacy: 'private')}),
        200,
        headers: _json,
      );
    }
    return http.Response(
      jsonEncode({
        'authorId': 'owner',
        'works': [_ownerWork(privacy: privacy)],
        'nextCursor': null,
      }),
      200,
      headers: _json,
    );
  });
}

Future<void> _openEditor(
  WidgetTester tester,
  _Backends backends,
  _Auth auth, {
  String lang = 'ja',
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final settings = SettingsService();
  final community = CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://example.invalid',
        maxGetRetries: 0,
        retryBackoff: Duration.zero,
        tokenProvider: () async => 'owner',
        httpClient: backends.client,
      ),
    ),
  );
  await community.contentFiltersReady;
  addTearDown(auth.dispose);
  addTearDown(settings.dispose);
  addTearDown(community.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
        ChangeNotifierProvider<CommunityService>.value(value: community),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider(create: (_) => PremiumService()),
      ],
      child: MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CommunityMyWorksScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final settingsButton = find.byKey(
    const ValueKey('communityMyWorksSettings-$_videoId'),
  );
  await tester.ensureVisible(settingsButton);
  await tester.tap(settingsButton);
  await tester.pumpAndSettle();
  final row = find.byKey(const Key('communityWorkSettingsYoutubeSettings'));
  await tester.ensureVisible(row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Map<String, Object?> _body(http.Request request) =>
    (jsonDecode(request.body) as Map).cast<String, Object?>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({
      kLegalConsentVersionKey: kLegalDocumentsVersion,
      kLegalConsentAgreedAtKey: '2026-11-23T00:00:00.000Z',
    }),
  );

  group('YoutubeVideoSettings', () {
    test('reads the visibility, a release time and the best thumbnail', () {
      final scheduled = YoutubeVideoSettings.fromJson(
        _youtubeVideo(privacy: 'private', publishAt: '2027-02-01T03:00:00Z'),
      );
      expect(scheduled.visibility, 'scheduled');
      expect(
        scheduled.publishAt!.isAtSameMomentAs(DateTime.utc(2027, 2, 1, 3)),
        isTrue,
      );
      expect(scheduled.thumbnailUrl, contains('hqdefault'));
      final public = YoutubeVideoSettings.fromJson(_youtubeVideo());
      expect(public.visibility, 'public');
      expect(public.publishAt, isNull);
      expect(public.containsSyntheticMedia, isFalse);
      expect(public.madeForKids, isFalse);
    });

    test('the update keeps every writable property and only those', () {
      final settings = YoutubeVideoSettings.fromJson(_youtubeVideo());
      final body = settings.updateBody(
        title: 'New title',
        description: 'New description',
        visibility: 'unlisted',
        containsSyntheticMedia: true,
        madeForKids: false,
      );
      final snippet = body['snippet']! as Map<String, Object?>;
      final status = body['status']! as Map<String, Object?>;
      expect(snippet, {
        'title': 'New title',
        'description': 'New description',
        'tags': ['anime', 'niarim'],
        'categoryId': '1',
        'defaultLanguage': 'ja',
      });
      expect(status, {
        'privacyStatus': 'unlisted',
        'embeddable': true,
        'license': 'youtube',
        'publicStatsViewable': false,
        'selfDeclaredMadeForKids': false,
        'containsSyntheticMedia': true,
      });
    });

    test('a release time goes only with a scheduled video', () {
      final settings = YoutubeVideoSettings.fromJson(
        _youtubeVideo(privacy: 'private', publishAt: '2027-02-01T03:00:00Z'),
      );
      Map<String, Object?> status(String visibility, {DateTime? at}) =>
          settings.updateBody(
                title: 't',
                description: '',
                visibility: visibility,
                publishAt: at,
                containsSyntheticMedia: null,
                madeForKids: false,
              )['status']!
              as Map<String, Object?>;
      final scheduled = status('scheduled', at: DateTime.utc(2027, 3, 4, 5, 6));
      expect(scheduled['privacyStatus'], 'private');
      expect(scheduled['publishAt'], '2027-03-04T05:06:00.000Z');
      // Turning the schedule off leaves the release time out, which clears
      // it on YouTube.
      expect(status('private').containsKey('publishAt'), isFalse);
      expect(status('public').containsKey('publishAt'), isFalse);
      expect(() => status('scheduled'), throwsArgumentError);
    });

    test('YouTube refusals become the problem the owner can act on', () async {
      Future<YoutubeVideoEditProblem> problemFor(
        int code, [
        String? reason,
      ]) async {
        final service = YoutubeVideoEditService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {
                  'code': code,
                  'errors': [
                    if (reason != null) {'reason': reason},
                  ],
                },
              }),
              code,
            ),
          ),
        );
        try {
          await service.read(videoId: _videoId, accessToken: 'token');
          fail('expected a refusal');
        } on YoutubeVideoEditException catch (error) {
          return error.problem;
        }
      }

      expect(
        await problemFor(403, 'quotaExceeded'),
        YoutubeVideoEditProblem.quota,
      );
      expect(
        await problemFor(403, 'forbidden'),
        YoutubeVideoEditProblem.permission,
      );
      expect(
        await problemFor(403, 'insufficientPermissions'),
        YoutubeVideoEditProblem.permission,
      );
      expect(await problemFor(401), YoutubeVideoEditProblem.permission);
      expect(
        await problemFor(404, 'videoNotFound'),
        YoutubeVideoEditProblem.notFound,
      );
      expect(
        await problemFor(400, 'invalidPublishAt'),
        YoutubeVideoEditProblem.rejected,
      );
      expect(await problemFor(500), YoutubeVideoEditProblem.unexpected);
      final empty = YoutubeVideoEditService(
        client: MockClient(
          (_) async => http.Response(jsonEncode({'items': []}), 200),
        ),
      );
      await expectLater(
        empty.read(videoId: _videoId, accessToken: 'token'),
        throwsA(
          isA<YoutubeVideoEditException>().having(
            (e) => e.problem,
            'problem',
            YoutubeVideoEditProblem.notFound,
          ),
        ),
      );
    });
  });

  for (final lang in ['ja', 'fr']) {
    testWidgets('the owner changes the YouTube settings from 作品管理 and the '
        'plaza follows at once ($lang)', (tester) async {
      final l10n = lookupAppLocalizations(Locale(lang));
      final backends = _Backends();
      final auth = _Auth();
      await http.runWithClient(() async {
        await _openEditor(tester, backends, auth, lang: lang);

        // The editor read the video with the owner's sign-in.
        expect(auth.manageTokenRequests, 1);
        final read = backends.sent('GET', '/youtube/v3/videos').single;
        expect(read.headers['authorization'], 'Bearer manage-token');
        expect(read.url.queryParameters['id'], _videoId);
        final title = find.byKey(
          const Key('communityYoutubeSettingsTitleInput'),
        );
        expect(
          tester
              .widget<EditableText>(
                find.descendant(of: title, matching: find.byType(EditableText)),
              )
              .controller
              .text,
          'Title on YouTube',
        );
        // Nothing changed yet: saving is off.
        final save = find.byKey(const Key('communityYoutubeSettingsSave'));
        expect(tester.widget<FilledButton>(save).onPressed, isNull);
        // A public video cannot be given a release time.
        expect(
          find.byKey(const Key('communityYoutubeSettingsScheduled')),
          findsNothing,
        );
        expect(
          find.textContaining(
            l10n.communityWorkYoutubeSettingsScheduleOnlyPrivate,
          ),
          findsOneWidget,
        );

        await tester.enterText(title, '  New title  ');
        await tester.pump();
        await _tapVisible(
          tester,
          find.byKey(const Key('communityYoutubeSettingsPrivate')),
        );
        await _tapVisible(tester, save);

        // 1. The quota was taken, without a thumbnail.
        final reserve = backends.sent('POST', '/youtube-edit').single;
        expect(_body(reserve), {'thumbnail': false});
        // 2. YouTube got the whole writable parts with the new settings.
        final update = backends.sent('PUT', '/youtube/v3/videos').single;
        expect(update.url.queryParameters['part'], 'snippet,status');
        final sent = _body(update);
        expect(sent['id'], _videoId);
        final snippet = sent['snippet']! as Map;
        final status = sent['status']! as Map;
        expect(snippet['title'], 'New title');
        expect(snippet['tags'], ['anime', 'niarim']);
        expect(snippet['categoryId'], '1');
        expect(status['privacyStatus'], 'private');
        expect(status.containsKey('publishAt'), isFalse);
        expect(status['embeddable'], isTrue);
        // 3. The server read the video again with the same sign-in.
        final sync = backends.sent('POST', '/youtube-sync').single;
        expect(_body(sync), {'youtubeAccessToken': 'manage-token'});
        // The order was reserve → YouTube → read-back.
        expect(
          backends.requests.indexOf(reserve) <
                  backends.requests.indexOf(update) &&
              backends.requests.indexOf(update) <
                  backends.requests.indexOf(sync),
          isTrue,
        );

        // Back on the work's settings, with the result.
        expect(
          find.byKey(const Key('communityYoutubeSettingsTitleInput')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('communityWorkSettingsYoutubeSettings')),
          findsOneWidget,
        );
        expect(
          find.textContaining(l10n.communityWorkYoutubeSettingsSaved),
          findsOneWidget,
        );
      }, () => backends.client);
    });
  }

  testWidgets('a private video can be scheduled, and the release time is '
      'sent in UTC', (tester) async {
    final backends = _Backends(privacy: 'private');
    final auth = _Auth();
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      final scheduled = find.byKey(
        const Key('communityYoutubeSettingsScheduled'),
      );
      expect(scheduled, findsOneWidget);
      await _tapVisible(tester, scheduled);
      // Choosing "scheduled" asks for the date and the time.
      final picker = find.byType(DatePickerDialog);
      expect(picker, findsOneWidget);
      await tester.tap(
        find.descendant(of: picker, matching: find.byType(TextButton)).last,
      );
      await tester.pumpAndSettle();
      final timePicker = find.byType(TimePickerDialog);
      expect(timePicker, findsOneWidget);
      // The default date is in an hour; keep the shown time.
      await tester.tap(
        find.descendant(of: timePicker, matching: find.byType(TextButton)).last,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('communityYoutubeSettingsScheduleAt')),
        findsOneWidget,
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsSave')),
      );
      final update = backends.sent('PUT', '/youtube/v3/videos').single;
      final status = _body(update)['status']! as Map;
      expect(status['privacyStatus'], 'private');
      final at = DateTime.parse(status['publishAt']! as String);
      expect(at.isUtc, isTrue);
      expect(at.isAfter(DateTime.now()), isTrue);
    }, () => backends.client);
  });

  testWidgets('a scheduled video opens as scheduled, and making it public '
      'clears the release time', (tester) async {
    final backends = _Backends(
      privacy: 'private',
      publishAt: '2099-02-01T03:00:00Z',
    );
    final auth = _Auth();
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      final scheduled = tester.widget<RadioListTile<String>>(
        find.byKey(const Key('communityYoutubeSettingsScheduled')),
      );
      expect(
        RadioGroup.maybeOf<String>(
          tester.element(
            find.byKey(const Key('communityYoutubeSettingsScheduled')),
          ),
        )?.groupValue,
        scheduled.value,
      );
      expect(
        find.byKey(const Key('communityYoutubeSettingsScheduleAt')),
        findsOneWidget,
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsPublic')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsSave')),
      );
      final update = backends.sent('PUT', '/youtube/v3/videos').single;
      final status = _body(update)['status']! as Map;
      expect(status['privacyStatus'], 'public');
      expect(status.containsKey('publishAt'), isFalse);
    }, () => backends.client);
  });

  testWidgets('a refused change keeps the editor open and says why; the '
      'read-back is not asked for', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final backends = _Backends()
      ..updateReply = http.Response(
        jsonEncode({
          'error': {
            'code': 400,
            'errors': [
              {'reason': 'invalidTitle'},
            ],
          },
        }),
        400,
      );
    final auth = _Auth();
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      await tester.enterText(
        find.byKey(const Key('communityYoutubeSettingsTitleInput')),
        'Another title',
      );
      await tester.pump();
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsSave')),
      );
      expect(
        find.byKey(const Key('communityYoutubeSettingsSaveProblem')),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          l10n.communityWorkYoutubeSettingsRejected.split('。').first,
        ),
        findsWidgets,
      );
      expect(backends.sent('POST', '/youtube-sync'), isEmpty);
      // The typed title is still there to correct.
      expect(find.text('Another title'), findsOneWidget);
    }, () => backends.client);
  });

  testWidgets('when the day\'s YouTube share is used up, YouTube is not '
      'called', (tester) async {
    final backends = _Backends()
      ..reserveReply = http.Response(
        jsonEncode({
          'error': 'YouTubeの確認を一時的に止めています',
          'code': 'YOUTUBE_CHECK_PAUSED',
        }),
        429,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    final auth = _Auth();
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsUnlisted')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsSave')),
      );
      expect(
        find.byKey(const Key('communityYoutubeSettingsSaveProblem')),
        findsOneWidget,
      );
      expect(backends.sent('PUT', '/youtube/v3/videos'), isEmpty);
    }, () => backends.client);
  });

  testWidgets('a server from before this screen (no reservation route) '
      'still saves the change', (tester) async {
    final backends = _Backends()
      ..reserveReply = http.Response(
        jsonEncode({'error': '該当するルートがありません'}),
        404,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    final auth = _Auth();
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsUnlisted')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsSave')),
      );
      expect(backends.sent('PUT', '/youtube/v3/videos'), hasLength(1));
    }, () => backends.client);
  });

  testWidgets('without the permission, the editor says what to do and can '
      'ask again', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final backends = _Backends();
    final auth = _Auth()..manageToken = null;
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      expect(
        find.byKey(const Key('communityYoutubeSettingsLoadProblem')),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          l10n.communityWorkYoutubeSettingsNoPermission.split('。').first,
        ),
        findsWidgets,
      );
      expect(backends.sent('GET', '/youtube/v3/videos'), isEmpty);
      auth.manageToken = 'manage-token';
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsRetry')),
      );
      expect(auth.manageTokenRequests, 2);
      expect(
        find.byKey(const Key('communityYoutubeSettingsTitleInput')),
        findsOneWidget,
      );
    }, () => backends.client);
  });

  testWidgets('changing only the thumbnail does not send videos.update, '
      'which would overwrite edits made on YouTube since opening', (
    tester,
  ) async {
    final backends = _Backends();
    final auth = _Auth();
    final directory = Directory.systemTemp.createTempSync('yt_thumb_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final thumb = File('${directory.path}/thumb.png')
      ..writeAsBytesSync([0x89, 0x50, 0x4e, 0x47]);
    FilePicker.platform = _FakeFilePicker(thumb.path);
    await http.runWithClient(() async {
      await _openEditor(tester, backends, auth);
      await tester.scrollUntilVisible(
        find.byKey(const Key('communityYoutubeSettingsPickThumbnail')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('communityYoutubeSettingsPickThumbnail')),
      );
      // Reading the picked file's length is real IO.
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      final save = find.byKey(const Key('communityYoutubeSettingsSave'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      // Sending the thumbnail file is real IO; the save spinner would
      // keep pumpAndSettle waiting in the fake zone.
      await pumpRealAsync(tester, const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(backends.sent('PUT', '/youtube/v3/videos'), isEmpty);
      expect(
        backends.sent('POST', '/upload/youtube/v3/thumbnails/set'),
        hasLength(1),
      );
      final reserve = backends.sent('POST', '/youtube-edit').single;
      expect(_body(reserve), {'thumbnail': true});
      expect(backends.sent('POST', '/youtube-sync'), hasLength(1));
    }, () => backends.client);
  });
}
