// 投稿の画面の「動画のフレームから選ぶ」と、投稿を押したときの誤りの知らせ
// （所有者の依頼、2026-12-06「細かな点がまだ他にも残っていないか…同じ粒度で
// 調査・修正してください」）。
//
// - フレームを選ぶ窓は、選んだ位置のコマを窓の中に出す（以前は秒の数だけで、
//   どのコマになるかは「このフレームを使う」を押すまで分からなかった）。
//   使うときは窓で見ていたコマをそのまま使う。
// - 入力が足りないまま「投稿する」を押すと、画面の一番下に出る知らせを
//   見える所まで送る（以前は知らせが画面の外に出て、押しても何も起きない
//   ように見えた）。
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_post_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/icon_notice.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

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

// A 1×1 PNG: the frame the fake reader hands back for every position.
const _png = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

void main() {
  useTemporaryProjectStorage();
  final l10n = lookupAppLocalizations(const Locale('ja'));

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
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
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder.hitTestable());
    await tester.pumpAndSettle();
  }

  testWidgets('the frame picker shows the frame at the chosen position, and '
      'uses that frame', (tester) async {
    final directory = Directory.systemTemp.createTempSync('post_frame_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final video = File('${directory.path}/film.mp4')..writeAsBytesSync([0, 1]);
    FilePicker.platform = _VideoPicker(video);
    final asked = <int>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      switch (call.method) {
        case 'getVideoSize':
          return {'width': 1920, 'height': 1080};
        case 'getVideoDuration':
          return 4000;
        case 'extractFrame':
          final at = (call.arguments as Map)['timeMs'] as int;
          asked.add(at);
          // The device writes a new file for every frame it reads.
          final frame = File('${directory.path}/frame_${asked.length}_$at.png')
            ..writeAsBytesSync(_png);
          return frame.path;
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        null,
      ),
    );

    await open(tester);
    await tapVisible(tester, find.byKey(const Key('communityPostPickVideo')));
    await tapVisible(tester, find.byKey(const Key('communityPostDeviceVideo')));
    await tapVisible(
      tester,
      find.byKey(const Key('communityPostChooseVideoFrame')),
    );
    expect(find.text(l10n.communityPostFramePickerTitle), findsOneWidget);

    String shownFrame() {
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('communityPostFramePreview')),
          matching: find.byType(Image),
        ),
      );
      return (image.image as FileImage).file.path;
    }

    // The frame at 0 s is in the window as soon as it opens.
    expect(asked, [0]);
    expect(shownFrame(), endsWith('frame_1_0.png'));

    // Moving the position reads and shows that frame.
    final slider = find.byKey(const Key('communityPostFrameSlider'));
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(asked.last, 4000);
    expect(shownFrame(), endsWith('_4000.png'));
    final readBeforeUse = asked.length;

    // 「このフレームを使う」 takes the frame shown, without reading it again.
    await tester.runAsync(() async {
      await tester.tap(find.text(l10n.communityPostFramePickerUse));
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
        if (find
            .byKey(const Key('communityPostThumbnailPreview'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
    });
    await tester.pumpAndSettle();
    expect(find.text(l10n.communityPostFramePickerTitle), findsNothing);
    expect(asked, hasLength(readBeforeUse));
    expect(
      find.byKey(const Key('communityPostThumbnailPreview')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pressing post with something missing brings the notice into '
      'view', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('communityPostSubmitButton')));
    await tester.pumpAndSettle();

    final notice = find.byWidgetPredicate(
      (widget) =>
          widget is IconNotice &&
          widget.message.startsWith(l10n.communityPostErrorLabel('').trim()),
    );
    expect(notice, findsOneWidget);
    final box = tester.getRect(notice.first);
    final bar = tester.getRect(
      find.byKey(const Key('communityPostSubmitButton')),
    );
    // On a 360×780 phone the notice sat far below the screen.
    expect(box.top, greaterThanOrEqualTo(0));
    expect(box.bottom, lessThanOrEqualTo(bar.top));
    expect(tester.takeException(), isNull);
  });
}
