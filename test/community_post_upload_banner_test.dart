// YouTubeへのアップロード中（投稿画面）も、無料会員には画面の上の
// バナー広告を出す。
//
// アップロードは数分かかることがあるが、投稿画面はふだんバナーの無い
// 経路（/community/my-works の上に重ねたページ）で、進捗は画面内の
// プログレスバーだけだったため、書き出し・処理中の広告（d5c4cdf）の
// 対象から漏れていた。アップロード中だけ AdProcessingScope を出し、
// ページのタスクとして上のバナーを出す（メイキングの書き出しと同じ
// 仕組み）。アップロードが終わればバナーは消える。
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/services/ad_modal_visibility_observer.dart';
import 'package:niarim/services/ad_placement_policy.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/youtube_upload_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/pump_real_async.dart';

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
    PlatformFile(name: 'test.mp4', path: file.path, size: file.lengthSync()),
  ]);
}

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'test-account';

  @override
  String get email => 'account@example.invalid';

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
  }) async => 'test-token';

  @override
  Future<String?> youtubeReadAccessToken({
    bool promptIfNecessary = false,
  }) async => 'read-only-token';
}

class _Free extends PremiumService {
  @override
  bool get isPremium => false;
}

File _sampleVideo() {
  final directory = Directory.systemTemp.createTempSync('upload_banner_');
  addTearDown(() => directory.deleteSync(recursive: true));
  return File('${directory.path}/test.mp4')..writeAsBytesSync([0, 1]);
}

void main() {
  testWidgets('a free user uploading to YouTube sees the top banner', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    FilePicker.platform = _VideoPicker(_sampleVideo());
    final observer = adModalVisibilityObserver;

    final community = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          httpClient: MockClient((request) async {
            if (request.url.path == '/me/works') {
              return http.Response('{"authorId":"owner","works":[]}', 200);
            }
            if (request.url.path == '/me/post-quota') {
              return http.Response('{"limit":1,"used":0,"remaining":1}', 200);
            }
            if (request.url.path == '/me/post-reservations') {
              return http.Response(
                '{"reservationId":"r1",'
                '"createdAt":"2026-12-01T00:00:00.000Z",'
                '"expiresAt":"2026-12-02T00:00:00.000Z"}',
                201,
              );
            }
            if (request.url.path == '/works' && request.method == 'POST') {
              return http.Response(
                '{"workId":"test-video","authorId":"owner",'
                '"channelName":"test","channelAvatarUrl":"",'
                '"title":"My film",'
                '"postedAt":"2026-12-01T00:00:00.000Z",'
                '"youtubeUrl":"https://example.invalid/watch?v=test-video",'
                '"thumbnailUrl":"","bookmarkCount":0,"repostCount":0,'
                '"isShort":false,"tags":[],"lockedTags":[],'
                '"projectFps":12,"projectFrameCount":12,'
                '"projectWorkSeconds":1,"projectCanvasWidth":640,'
                '"projectCanvasHeight":360}',
                200,
              );
            }
            return http.Response('{}', 500);
          }),
          maxGetRetries: 0,
          tokenProvider: () async => 'test-token',
        ),
      ),
    );
    final success = Completer<http.StreamedResponse>();
    var uploadStarted = false;
    final client = MockClient.streaming((request, body) async {
      if (request.method == 'POST') {
        return http.StreamedResponse(
          const Stream.empty(),
          200,
          headers: {'location': 'https://example.invalid/upload'},
        );
      }
      uploadStarted = true;
      return success.future;
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
          ChangeNotifierProvider(create: (_) => community),
          ChangeNotifierProvider<PremiumService>.value(value: _Free()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [observer],
          // The app's own arrangement (lib/app.dart), with the release rules.
          builder: (context, child) => ListenableBuilder(
            listenable: Listenable.merge([
              observer.hidesBanner,
              observer.pageTaskRunning,
            ]),
            builder: (context, _) => AdPersistentRootFrame(
              route: '/community/my-works',
              allowBanner: topBannerAllowed(
                path: '/community/my-works',
                hasLocalContent: true,
                pageTaskRunning: observer.pageTaskRunning.value,
                popupHidesBanner: observer.hidesBanner.value,
                releaseBuild: true,
              ),
              child: child!,
            ),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CommunityPostScreen(
                      createUploader: () =>
                          YoutubeUploadService(httpClient: client),
                    ),
                  ),
                ),
                child: const Text('Open post'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const banner = Key('fixed-banner-ad-mock');
    // The my-works route itself has no banner.
    expect(find.byKey(banner), findsNothing);

    await tester.tap(find.text('Open post'));
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    for (final field in ['communityPostTitle', 'communityPostYoutubeTitle']) {
      await tester.enterText(find.byKey(Key(field)), 'My film');
    }

    Future<void> tapVisible(Finder finder) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pump();
      await tester.tap(finder.hitTestable());
      await tester.pump();
    }

    final submit = find.byKey(const Key('communityPostSubmitButton'));
    await tapVisible(find.text(l10n.communityPostPickVideo));
    await tester.pump(const Duration(milliseconds: 500));
    await tapVisible(find.byKey(const Key('communityPostDeviceVideo')));
    Finder answer(String group, bool yes) => find.descendant(
      of: find.byKey(Key(group)),
      matching: find.widgetWithText(
        RadioListTile<bool>,
        yes ? l10n.customAutomationYes : l10n.customAutomationNo,
      ),
    );
    await tapVisible(submit);
    await tapVisible(answer('communityYoutubeSyntheticMedia', false));
    await tapVisible(answer('communityYoutubeMadeForKids', true));
    await tapVisible(submit);
    final agree = find.text(l10n.legalConsentAgree);
    for (var i = 0; agree.evaluate().isEmpty && i < 30; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(agree.hitTestable(), findsOneWidget);
    await tester.tap(agree);
    await tester.pump();
    for (var i = 0; !uploadStarted && i < 30; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    expect(uploadStarted, isTrue);
    // The progress bar is indeterminate while no byte has been reported,
    // so it animates forever: settle with bounded pumps, not pumpAndSettle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    // While the upload runs, the page task brings the top banner.
    expect(observer.pageTaskRunning.value, isTrue);
    expect(find.byKey(banner), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsWidgets);

    // When the upload finishes, the banner goes away with the task.
    success.complete(
      http.StreamedResponse(Stream.value('{"id":"test-video"}'.codeUnits), 200),
    );
    for (var i = 0; observer.pageTaskRunning.value && i < 30; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 40));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(observer.pageTaskRunning.value, isFalse);
    expect(find.byKey(banner), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
