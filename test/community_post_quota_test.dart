import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/youtube_upload_service.dart';
import 'package:niarim/utils/youtube_quota_day.dart';
import 'package:niarim/widgets/legal_consent.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump_real_async.dart';

/// The day's post limit used to be checked only by POST /works, after the
/// video was already on YouTube: a second post the same day left the video
/// there and offered "Retry" for a registration that could never succeed
/// (found by walking the app against a local copy of the backend,
/// 2026-11-28). The app now asks GET /me/post-quota before uploading, and a
/// refusal that arrives after an upload closes the registration instead. A
/// video refused because it was not uploaded moments before (the server's
/// check against reusing old videos) said "no permission" and was offered for
/// retry too; it closes the registration the same way.
///
/// The day's posts come back at midnight US Pacific Time, with YouTube's
/// quota (owner, 2026-11-30: 「YouTubeのapiの投稿1日100本制限って0時区切り
/// でしたっけ？これに合わせて欲しいです。」), so the refusal says when, in
/// this device's time: the server's `resetsAt`, or the next Pacific midnight
/// from a server that does not say.
class _VideoPicker extends FilePicker {
  _VideoPicker(this.file);

  final File file;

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
  }) async => FilePickerResult([
    PlatformFile(name: 'film.mp4', path: file.path, size: file.lengthSync()),
  ]);
}

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'poster';

  @override
  String get email => 'poster@example.invalid';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _Account();

  @override
  bool get isConfigured => true;

  @override
  Future<String?> youtubeUploadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'upload-token';

  @override
  Future<String?> youtubeReadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'read-token';
}

const _videoId = 'abcdefghijk';
const _pendingVideoIdKey = 'community.pendingUpload.videoId';
const _closedReasonKey = 'community.pendingUpload.closedReason';
const _closedResetsAtKey = 'community.pendingUpload.closedResetsAt';
const _reservationIdKey = 'community.pendingUpload.reservationId';
const _reservationRequestKey = 'community.pendingUpload.reservationRequestId';

/// A reset time a few hours ahead, on a whole minute (UTC).
DateTime _resetAhead() {
  final ahead = DateTime.now().toUtc().add(const Duration(hours: 5));
  return DateTime.utc(ahead.year, ahead.month, ahead.day, ahead.hour);
}

http.Response _json(int status, Map<String, Object?> body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// One posting attempt against fake NIARIM and YouTube servers.
class _Harness {
  _Harness({
    required this.quota,
    required this.register,
    this.reserve,
    this.uploadFails = false,
  });

  /// The answer to GET /me/post-quota.
  final http.Response Function() quota;

  /// The answer to POST /works.
  final http.Response Function() register;

  /// The answer to POST /me/post-reservations (null: a server without
  /// reservations, 404).
  final http.Response Function(Map<String, dynamic> body)? reserve;

  /// Whether the YouTube upload fails (before any video is made).
  final bool uploadFails;

  final niarimCalls = <String>[];

  /// The JSON bodies sent with each call, in order.
  final niarimBodies = <String, List<Map<String, dynamic>>>{};
  final youtubeCalls = <String>[];

  late final community = CommunityService(
    api: CommunityApi(
      NiarimApiClient(
        baseUrl: 'https://niarim.invalid',
        maxGetRetries: 0,
        tokenProvider: () async => 'id-token',
        httpClient: MockClient((request) async {
          final call = '${request.method} ${request.url.path}';
          niarimCalls.add(call);
          final body = request.body.isEmpty
              ? const <String, dynamic>{}
              : jsonDecode(request.body) as Map<String, dynamic>;
          (niarimBodies[call] ??= []).add(body);
          if (request.method == 'DELETE' &&
              request.url.path.startsWith('/me/post-reservations/')) {
            return http.Response('', 204);
          }
          return switch (request.url.path) {
            '/me/post-quota' => quota(),
            '/me/post-reservations' when reserve != null => reserve!(body),
            '/me/works' => _json(200, {'authorId': 'Nposter', 'works': []}),
            '/works' => register(),
            _ => _json(404, {'error': 'no route'}),
          };
        }),
      ),
    ),
  );

  YoutubeUploadService uploader() => YoutubeUploadService(
    httpClient: MockClient((request) async {
      youtubeCalls.add(request.method);
      if (uploadFails) return http.Response('{"error":"backend"}', 500);
      if (request.method == 'POST') {
        return http.Response(
          '',
          200,
          headers: {'location': 'https://upload.invalid/session'},
        );
      }
      return http.Response('{"id":"$_videoId"}', 200);
    }),
  );

  Widget app() => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SettingsService()),
      ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
      ChangeNotifierProvider.value(value: community),
    ],
    child: MaterialApp(
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CommunityPostScreen(createUploader: uploader),
    ),
  );
}

final _l10n = lookupAppLocalizations(const Locale('ja'));
final _submit = find.byKey(const Key('communityPostSubmitButton'));
final _discardClosed = find.byKey(
  const Key('communityPostDiscardClosedButton'),
);

Future<void> _open(WidgetTester tester, _Harness harness) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(480, 1500);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(harness.app());
  await pumpRealAsync(tester, const Duration(milliseconds: 100));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder.hitTestable());
  await tester.pump();
}

/// Fills the form and presses "Upload to YouTube and post". [beforeSubmit]
/// runs once the form is filled, just before the press.
Future<void> _post(
  WidgetTester tester, {
  Future<void> Function()? beforeSubmit,
}) async {
  final directory = Directory.systemTemp.createTempSync('post_quota_');
  addTearDown(() => directory.deleteSync(recursive: true));
  final file = File('${directory.path}/film.mp4')..writeAsBytesSync([0, 1]);
  FilePicker.platform = _VideoPicker(file);
  for (final field in ['communityPostTitle', 'communityPostYoutubeTitle']) {
    await tester.enterText(find.byKey(Key(field)), 'My film');
  }
  await _tapVisible(tester, find.text(_l10n.communityPostPickVideo));
  // The sheet of video sources slides up; the device's videos are last.
  await tester.pump(const Duration(milliseconds: 500));
  await _tapVisible(tester, find.byKey(const Key('communityPostDeviceVideo')));
  for (final group in [
    'communityYoutubeSyntheticMedia',
    'communityYoutubeMadeForKids',
  ]) {
    await _tapVisible(
      tester,
      find.descendant(
        of: find.byKey(Key(group)),
        matching: find.widgetWithText(
          RadioListTile<bool>,
          _l10n.customAutomationNo,
        ),
      ),
    );
  }
  await beforeSubmit?.call();
  await _tapVisible(tester, _submit);
  await pumpRealAsync(tester, const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

Finder _errorText(String message) =>
    find.text(_l10n.communityPostErrorLabel(message));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      kLegalConsentVersionKey: kLegalDocumentsVersion,
    });
  });

  testWidgets('no post left today: nothing is uploaded to YouTube, and the '
      'server\'s reset time is shown', (tester) async {
    final resetsAt = DateTime.utc(2026, 12, 1, 8);
    final harness = _Harness(
      quota: () => _json(200, {
        'limit': 1,
        'used': 1,
        'remaining': 0,
        'resetsAt': resetsAt.toIso8601String(),
      }),
      register: () => fail('POST /works must not be called'),
    );
    await _open(tester, harness);
    await _post(tester);

    expect(harness.niarimCalls, ['GET /me/post-quota']);
    expect(harness.youtubeCalls, isEmpty);
    expect(
      _errorText(communityPostQuotaUsedUpText(_l10n, resetsAt)),
      findsOneWidget,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_pendingVideoIdKey), isNull);
    expect(tester.widget<FilledButton>(_submit).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a server without resetsAt: the next Pacific midnight is shown', (
    tester,
  ) async {
    final harness = _Harness(
      quota: () => _json(200, {'limit': 1, 'used': 1, 'remaining': 0}),
      register: () => fail('POST /works must not be called'),
    );
    await _open(tester, harness);
    await _post(tester);

    expect(harness.youtubeCalls, isEmpty);
    expect(
      _errorText(
        communityPostQuotaUsedUpText(
          _l10n,
          nextYoutubeQuotaReset(DateTime.now()),
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a suspended account is told so before any upload', (
    tester,
  ) async {
    final harness = _Harness(
      quota: () =>
          _json(403, {'error': '投稿を停止しています', 'code': 'POSTING_SUSPENDED'}),
      register: () => fail('POST /works must not be called'),
    );
    await _open(tester, harness);
    await _post(tester);

    expect(harness.youtubeCalls, isEmpty);
    expect(_errorText(_l10n.communityErrorPostingSuspended), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a server without the question still lets POST /works decide', (
    tester,
  ) async {
    final harness = _Harness(
      quota: () => _json(404, {'error': 'no route'}),
      register: () => _json(201, {
        'work': {
          'workId': _videoId,
          'authorId': 'Nposter',
          'title': 'My film',
          'containsGenerativeAiImageOrVideo': false,
          'isNiarimPublished': true,
        },
      }),
    );
    await _open(tester, harness);
    await _post(tester);

    expect(harness.youtubeCalls, ['POST', 'PUT']);
    expect(harness.niarimCalls, contains('POST /works'));
  });

  // Refusals no retry of the same video gets past: the day's limit reached
  // while the video was uploading (another device posted first), and a video
  // no longer just uploaded (the server checks it was uploaded moments ago).
  final resetsAt = _resetAhead();
  // The messages are written in the test: dates are formatted only once the
  // app's localizations have loaded the date data.
  final closingRefusals = {
    'POST_QUOTA_EXCEEDED': (
      409,
      () => communityPostQuotaUsedUpText(_l10n, resetsAt),
    ),
    'VIDEO_NOT_RECENT': (403, () => _l10n.communityErrorVideoNotRecent),
  };
  for (final MapEntry(key: code, value: (status, messageOf))
      in closingRefusals.entries) {
    testWidgets('$code after the upload closes the registration, '
        'and cancelling it is the only way on', (tester) async {
      final message = messageOf();
      final harness = _Harness(
        quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
        register: () => _json(status, {
          'error': '登録できません',
          'code': code,
          if (code == 'POST_QUOTA_EXCEEDED')
            'resetsAt': resetsAt.toIso8601String(),
        }),
      );
      await _open(tester, harness);
      await _post(tester);

      expect(harness.youtubeCalls, ['POST', 'PUT']);
      expect(
        harness.niarimCalls.where((call) => call == 'POST /works'),
        hasLength(1),
      );
      expect(
        find.text(_l10n.communityPostStatusRegistrationClosed),
        findsOneWidget,
      );
      expect(_errorText(message), findsOneWidget);
      // No retry: the bar's only button cancels the registration, and the
      // card no longer promises a retry without a re-upload.
      expect(_submit, findsNothing);
      expect(find.text(_l10n.communityPostSubmitRetry), findsNothing);
      expect(find.textContaining(_l10n.communityPostNoReupload), findsNothing);
      expect(_discardClosed.hitTestable(), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_pendingVideoIdKey), _videoId);

      // Opened again later, the screen is in the same state.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(harness.app());
      await pumpRealAsync(tester, const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(
        find.text(_l10n.communityPostStatusRegistrationClosed),
        findsOneWidget,
      );
      // The reason stays, the reset time included, while it is ahead.
      expect(_errorText(message), findsOneWidget);
      expect(_submit, findsNothing);

      await tester.tap(_discardClosed);
      await tester.pumpAndSettle();
      expect(find.text(_l10n.communityPostDiscardPendingConfirm), findsOne);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(
            FilledButton,
            _l10n.communityPostDiscardPending,
          ),
        ),
      );
      await pumpRealAsync(tester, const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(prefs.getString(_pendingVideoIdKey), isNull);
      expect(prefs.getString(_closedReasonKey), isNull);
      expect(prefs.getString(_closedResetsAtKey), isNull);
      expect(_discardClosed, findsNothing);
      expect(tester.widget<FilledButton>(_submit).onPressed, isNotNull);
      expect(find.text(_l10n.communityPostSubmitUpload), findsOneWidget);
      expect(
        harness.niarimCalls.where((call) => call == 'POST /works'),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('POST_QUOTA_EXCEEDED from a server without resetsAt saves the '
      'next Pacific midnight with the closed registration', (tester) async {
    final harness = _Harness(
      quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
      register: () =>
          _json(409, {'error': '上限です', 'code': 'POST_QUOTA_EXCEEDED'}),
    );
    await _open(tester, harness);
    await _post(tester);

    final expected = nextYoutubeQuotaReset(DateTime.now());
    expect(
      _errorText(communityPostQuotaUsedUpText(_l10n, expected)),
      findsOneWidget,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_closedReasonKey), 'postQuotaUsedUp');
    expect(
      DateTime.parse(prefs.getString(_closedResetsAtKey)!),
      expected.toUtc(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a registration closed by the limit, opened after the reset, '
      'no longer says when posting comes back', (tester) async {
    SharedPreferences.setMockInitialValues({
      kLegalConsentVersionKey: kLegalDocumentsVersion,
      _pendingVideoIdKey: _videoId,
      _closedReasonKey: 'postQuotaUsedUp',
      _closedResetsAtKey: DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 1))
          .toIso8601String(),
    });
    final harness = _Harness(
      quota: () => fail('nothing is sent'),
      register: () => fail('nothing is sent'),
    );
    await _open(tester, harness);
    await tester.pumpAndSettle();

    expect(
      find.text(_l10n.communityPostStatusRegistrationClosed),
      findsOneWidget,
    );
    expect(_discardClosed, findsOneWidget);
    expect(
      find.textContaining(
        _l10n.communityPostErrorLabel('').trim(),
        findRichText: true,
      ),
      findsNothing,
    );
    expect(harness.niarimCalls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  // The age refusal has a message of its own in every language, instead of
  // "You don't have permission to do this" for a 403.
  for (final locale in AppLocalizations.supportedLocales) {
    test('VIDEO_NOT_RECENT is explained (${locale.toLanguageTag()})', () {
      final l10n = lookupAppLocalizations(locale);
      const error = NiarimApiException(
        403,
        '投稿直後の動画ではないため登録できません',
        code: 'VIDEO_NOT_RECENT',
      );
      expect(
        communityErrorText(l10n, error),
        l10n.communityErrorVideoNotRecent,
      );
      expect(
        l10n.communityErrorVideoNotRecent,
        isNot(l10n.communityErrorForbidden),
      );
    });
  }

  // Owner's decision, 2026-11-30: reserve today's post before uploading.
  group('reserving the post before the upload', () {
    final work = {
      'work': {
        'workId': _videoId,
        'authorId': 'Nposter',
        'title': 'My film',
        'containsGenerativeAiImageOrVideo': false,
        'isNiarimPublished': true,
      },
    };
    http.Response reserved(Map<String, dynamic> _) => _json(201, {
      'reservationId': 'r1',
      'createdAt': '2026-12-01T00:00:00.000Z',
      'expiresAt': '2026-12-02T00:00:00.000Z',
    });

    testWidgets('the post is reserved before the upload and the video is '
        'registered with the reservation', (tester) async {
      final harness = _Harness(
        quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
        reserve: reserved,
        register: () => _json(201, work),
      );
      await _open(tester, harness);
      await _post(tester);

      expect(harness.niarimCalls.take(2), [
        'GET /me/post-quota',
        'POST /me/post-reservations',
      ]);
      expect(harness.youtubeCalls, ['POST', 'PUT']);
      final requestId = harness
          .niarimBodies['POST /me/post-reservations']!
          .single['requestId'];
      expect(requestId, matches(RegExp(r'^[0-9a-f]{32}$')));
      // No thumbnail was chosen: the app sets none itself.
      expect(
        harness
            .niarimBodies['POST /me/post-reservations']!
            .single['customThumbnail'],
        isFalse,
      );
      expect(
        harness.niarimBodies['POST /works']!.single['reservationId'],
        'r1',
      );
      expect(harness.niarimCalls.where((c) => c.startsWith('DELETE')), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_reservationIdKey), isNull);
      expect(prefs.getString(_reservationRequestKey), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a full day at the reservation uploads nothing and says when '
        'posting comes back', (tester) async {
      final resetsAt = _resetAhead();
      final harness = _Harness(
        // Another device took the last post after the look.
        quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
        reserve: (_) => _json(409, {
          'error': '上限',
          'code': 'POST_QUOTA_EXCEEDED',
          'resetsAt': resetsAt.toIso8601String(),
        }),
        register: () => fail('POST /works must not be called'),
      );
      await _open(tester, harness);
      await _post(tester);

      expect(harness.youtubeCalls, isEmpty);
      expect(
        _errorText(communityPostQuotaUsedUpText(_l10n, resetsAt)),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_submit).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed upload gives the reserved post back', (tester) async {
      final harness = _Harness(
        quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
        reserve: reserved,
        uploadFails: true,
        register: () => fail('POST /works must not be called'),
      );
      await _open(tester, harness);
      await _post(tester);

      expect(harness.niarimCalls, contains('DELETE /me/post-reservations/r1'));
      expect(harness.niarimCalls, isNot(contains('POST /works')));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_reservationIdKey), isNull);
      expect(prefs.getString(_reservationRequestKey), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a reservation request saved before the app closed is sent '
        'again, so no second post is taken', (tester) async {
      SharedPreferences.setMockInitialValues({
        kLegalConsentVersionKey: kLegalDocumentsVersion,
        _reservationRequestKey: 'saved-request-1234',
      });
      final harness = _Harness(
        quota: () => _json(200, {'limit': 1, 'used': 1, 'remaining': 1}),
        reserve: reserved,
        register: () => _json(201, work),
      );
      await _open(tester, harness);
      await _post(tester);

      expect(
        harness.niarimBodies['POST /me/post-reservations']!.single['requestId'],
        'saved-request-1234',
      );
      expect(harness.niarimCalls, contains('POST /works'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a lapsed reservation registers the video the old way', (
      tester,
    ) async {
      var registrations = 0;
      final harness = _Harness(
        quota: () => _json(200, {'limit': 1, 'used': 0, 'remaining': 1}),
        reserve: reserved,
        register: () => registrations++ == 0
            ? _json(409, {'error': '期限切れ', 'code': 'RESERVATION_EXPIRED'})
            : _json(201, work),
      );
      await _open(tester, harness);
      await _post(tester);

      final sent = harness.niarimBodies['POST /works']!;
      expect(sent, hasLength(2));
      expect(sent.first['reservationId'], 'r1');
      expect(sent.last.containsKey('reservationId'), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  // 作品広場の横画面・縦画面は動画の縦横比で決まる。大きさを読み終える前に
  // 投稿を押しても、読み終えてから送り始め、縦の動画は縦画面として登録する。
  testWidgets('posting before the size is read waits for it', (tester) async {
    final size = Completer<Map<String, int>>();
    const channel = MethodChannel('com.niarim.niarim/video_frame');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method != 'getVideoSize') return null;
      return size.future;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final harness = _Harness(
      quota: () => _json(404, {'error': 'no route'}),
      register: () => _json(201, {
        'work': {
          'workId': _videoId,
          'authorId': 'Nposter',
          'title': 'My film',
          'containsGenerativeAiImageOrVideo': false,
          'isNiarimPublished': true,
        },
      }),
    );
    await _open(tester, harness);
    await _post(tester);
    expect(harness.youtubeCalls, isEmpty);
    expect(harness.niarimCalls, isNot(contains('POST /works')));

    size.complete({'width': 1080, 'height': 1920});
    await pumpRealAsync(tester, const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(harness.youtubeCalls, ['POST', 'PUT']);
    expect(harness.niarimBodies['POST /works']!.single['isShort'], isTrue);
    expect(tester.takeException(), isNull);
  });

  // 動画の縦横比から選んだ側は初めの値で、投稿する人が選び直した側で登録する。
  testWidgets('a side chosen by hand is the one registered', (tester) async {
    const channel = MethodChannel('com.niarim.niarim/video_frame');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method != 'getVideoSize') return null;
      return {'width': 1080, 'height': 1920};
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final harness = _Harness(
      quota: () => _json(404, {'error': 'no route'}),
      register: () => _json(201, {
        'work': {
          'workId': _videoId,
          'authorId': 'Nposter',
          'title': 'My film',
          'containsGenerativeAiImageOrVideo': false,
          'isNiarimPublished': true,
        },
      }),
    );
    await _open(tester, harness);
    await _post(
      tester,
      beforeSubmit: () => _tapVisible(
        tester,
        find.byKey(const Key('communityPostOrientation-landscape')),
      ),
    );
    expect(harness.niarimBodies['POST /works']!.single['isShort'], isFalse);
    expect(tester.takeException(), isNull);
  });
}
