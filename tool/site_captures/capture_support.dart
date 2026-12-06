import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/utils/app_locale.dart';

/// The app's language codes the website is captured in, with the suffix the
/// website gives each language's file (`<name><suffix>.webp`).
const siteCaptureLanguages = <String, String>{
  'ja': '',
  'en': '-en',
  'es': '-es',
  'fr': '-fr',
  'ko': '-ko',
  'zh': '-zh-Hans',
  'zh_Hant': '-zh-Hant',
};

/// The language this capture run is for (`CAP_LANG`, an app language code).
String captureLanguage() {
  final lang = Platform.environment['CAP_LANG'] ?? 'ja';
  if (!siteCaptureLanguages.containsKey(lang)) {
    throw ArgumentError('CAP_LANG must be one of $siteCaptureLanguages');
  }
  return lang;
}

/// The folder the PNGs of this run are written to (`CAP_OUT`).
Directory captureOutput(String set, String lang) {
  final path =
      Platform.environment['CAP_OUT'] ?? 'build/site-captures/$set/$lang';
  return Directory(path)..createSync(recursive: true);
}

/// The app's words in [lang], for finding buttons by their names.
AppLocalizations wordsOf(String lang) =>
    lookupAppLocalizations(localeFromLanguageCode(lang));

/// The file picker of a test run: nothing is ever picked.
class NoFilePicker extends FilePicker {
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
  }) async => null;
}

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

/// Points the app's documents and temporary folders into a fresh folder that
/// is deleted after the test.
Directory usePrivateFolders() {
  final root = Directory.systemTemp.createTempSync('niarim_site_capture_');
  final docs = Directory('${root.path}/docs')..createSync();
  final tmp = Directory('${root.path}/tmp')..createSync();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    _pathChannel,
    (call) async =>
        call.method == 'getTemporaryDirectory' ? tmp.path : docs.path,
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(_pathChannel, null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  return docs;
}

/// Sets the test window to [width]×[height] logical pixels at [ratio].
void useWindow(
  WidgetTester tester,
  double width,
  double height, {
  double ratio = 2,
}) {
  tester.view.physicalSize = Size(width * ratio, height * ratio);
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Lets the real asynchronous work (compositing, thumbnails, image files)
/// finish between frames; the fake clock alone never completes it.
Future<void> settleReal(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  // Image files (saved thumbnails, covers) decode only with real time.
  for (final element in find.byType(Image).evaluate().toList()) {
    final image = (element.widget as Image).image;
    if (image is FileImage ||
        (image is ResizeImage && image.imageProvider is FileImage)) {
      await tester.runAsync(() => precacheImage(image, element));
    }
  }
  await tester.pump(const Duration(milliseconds: 50));
}

/// The PNG of what [boundary] shows, [ratio] image pixels per logical pixel.
Future<Uint8List> boundaryPng(
  WidgetTester tester,
  GlobalKey boundary, {
  required double ratio,
}) async {
  final render =
      boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

/// Writes [bytes] to [file] with real I/O.
Future<void> writeCapture(WidgetTester tester, File file, Uint8List bytes) =>
    tester.runAsync(() => file.writeAsBytes(bytes)).then((_) {});

/// Fails the test with the exception the last frames threw, if any.
void expectNoException(WidgetTester tester, String step) {
  final exception = tester.takeException();
  expect(exception, isNull, reason: '$step: $exception');
}
