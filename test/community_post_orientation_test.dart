// 作品広場は横画面と縦画面に分かれていて、投稿した作品をどちらに出すかは、
// 選んだ動画の大きさ（回転を含めた見える向き）から見た側が初めから選ばれ、
// 投稿する人は選び直せる（所有者の判断、2026-12-01「自動判定した画面比率が
// デフォルトで選択されていると楽」「どうしても選びたいなら変えられます」）。
// 大きさを読んでいる間は選べず、読めなければ横画面から始めて選んでもらう。
// 読み終える前に投稿を押したときは、読み終えてから送る
// （community_post_quota_testの最後）。
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
}

const _channel = MethodChannel('com.niarim.niarim/video_frame');

void main() {
  Future<void> pickVideo(
    WidgetTester tester,
    Map<String, int>? size, {
    Completer<void>? answer,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    final directory = Directory.systemTemp.createTempSync('post_orientation_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final video = File('${directory.path}/film.mp4')..writeAsBytesSync([0, 1]);
    FilePicker.platform = _VideoPicker(video);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      if (call.method != 'getVideoSize') return null;
      if (answer != null) await answer.future;
      if (answer != null) await answer.future;
      if (size == null) throw PlatformException(code: 'FRAME_READ_FAILED');
      expect(call.arguments, {'path': video.path});
      return size;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        null,
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
          ChangeNotifierProvider(create: (_) => CommunityService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityPostScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    final pick = find.text(l10n.communityPostPickVideo);
    await tester.ensureVisible(pick);
    await tester.tap(pick.hitTestable());
    await tester.pumpAndSettle();
    // The sheet offers Works, exporting a project and the device's videos.
    final device = find.byKey(const Key('communityPostDeviceVideo'));
    await tester.ensureVisible(device);
    await tester.tap(device.hitTestable());
    await tester.pumpAndSettle();
  }

  final l10n = lookupAppLocalizations(const Locale('ja'));

  final sideSwitch = find.byKey(const Key('communityPostOrientationSwitch'));
  SegmentedButton<CommunityOrientation> side(WidgetTester tester) =>
      tester.widget<SegmentedButton<CommunityOrientation>>(sideSwitch);
  String note(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('communityPostOrientationNote')))
      .data!;

  testWidgets('a tall video starts on the portrait side, and can be changed', (
    tester,
  ) async {
    await pickVideo(tester, {'width': 1080, 'height': 1920});
    expect(find.text(l10n.communityOrientationTitle), findsOneWidget);
    expect(side(tester).selected, {CommunityOrientation.portrait});
    expect(note(tester), l10n.communityPostOrientationDetected);

    await tester.ensureVisible(sideSwitch);
    await tester.tap(
      find.byKey(const Key('communityPostOrientation-landscape')),
    );
    await tester.pumpAndSettle();
    expect(side(tester).selected, {CommunityOrientation.landscape});
    expect(note(tester), l10n.communityPostOrientationDiffers);

    await tester.tap(
      find.byKey(const Key('communityPostOrientation-portrait')),
    );
    await tester.pumpAndSettle();
    expect(note(tester), l10n.communityPostOrientationDetected);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wide video starts on the landscape side', (tester) async {
    await pickVideo(tester, {'width': 1920, 'height': 1080});
    expect(side(tester).selected, {CommunityOrientation.landscape});
    expect(note(tester), l10n.communityPostOrientationDetected);
  });

  testWidgets('an unreadable size starts on landscape and asks to choose', (
    tester,
  ) async {
    await pickVideo(tester, null);
    expect(side(tester).selected, {CommunityOrientation.landscape});
    expect(side(tester).onSelectionChanged, isNotNull);
    expect(note(tester), l10n.communityOrientationHelp);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the side cannot be chosen while the size is read', (
    tester,
  ) async {
    final answer = Completer<void>();
    await pickVideo(tester, {'width': 1080, 'height': 1920}, answer: answer);
    expect(side(tester).onSelectionChanged, isNull);
    expect(find.byKey(const Key('communityPostOrientationNote')), findsNothing);
    answer.complete();
    await tester.pumpAndSettle();
    expect(side(tester).onSelectionChanged, isNotNull);
    expect(side(tester).selected, {CommunityOrientation.portrait});
  });

  testWidgets('no side is asked before a video is chosen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<GoogleAuthService>(create: (_) => _Auth()),
          ChangeNotifierProvider(create: (_) => CommunityService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityPostScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(sideSwitch, findsNothing);
  });
}
