import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/bundled_fonts.dart';
import 'package:niarim/services/font_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/icon_notice.dart';
import 'package:niarim/widgets/text_font_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/cut_controls.dart';
import 'helpers/list_ink_leaks.dart';
import 'helpers/load_app_fonts.dart';

/// The device file the fake picker hands over (null: the person cancelled).
String? _pickedPath;

class _FakeFilePicker extends FilePicker {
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
  }) async {
    final path = _pickedPath;
    if (path == null) return null;
    final file = File(path);
    return FilePickerResult([
      PlatformFile(
        path: path,
        name: file.uri.pathSegments.last,
        size: file.lengthSync(),
      ),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const license = 'Copyright Font Authors\n\nSIL Open Font License 1.1';
  late Directory sandbox;
  late FontService fonts;
  late Uint8List fixture;

  setUp(() async {
    sandbox = Directory.systemTemp.createTempSync('niarim_text_font_picker_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, (_) async => sandbox.path);
    SharedPreferences.setMockInitialValues({});
    FilePicker.platform = _FakeFilePicker();
    _pickedPath = null;
    fonts = FontService();
    fixture = await File('assets/fonts/NotoSerifKRSubset.ttf').readAsBytes();
  });

  tearDown(() async {
    fonts.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, null);
    await sandbox.delete(recursive: true);
  });

  final boundary = GlobalKey();

  /// A screen with only the font field, as the text dialogs show it.
  Future<ValueNotifier<String>> showField(
    WidgetTester tester, {
    Locale locale = const Locale('ja'),
    double width = 390,
    double height = 800,
    double scale = 1,
  }) async {
    await loadAppFonts(tester);
    await tester.runAsync(fonts.init);
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final family = ValueNotifier(kStandardTextFontFamily);
    addTearDown(family.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<FontService>.value(
        value: fonts,
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: ThemeService().themeDataFor(locale),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ValueListenableBuilder(
                  valueListenable: family,
                  builder: (context, value, _) => TextFontField(
                    family: value,
                    onChanged: (picked) => family.value = picked,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return family;
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.byType(TextFontField));
    // The catalog is read when the picker opens.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Lets the real file and font work of a download or an import finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(TextFontPickerDialog).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> capture(WidgetTester tester, String name) async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final dir = Directory('build/text-font-picker')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
  }

  Finder catalogRow(String id) => find.byKey(ValueKey('textFontCatalog-$id'));

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(
      find.byKey(const ValueKey('textFontPickerSearch')),
      query,
    );
    await tester.pump();
  }

  testWidgets('the picker offers the bundled fonts and the Japanese fonts to '
      'download first', (tester) async {
    final family = await showField(tester);
    expect(fonts.catalogLoaded, isFalse, reason: 'not read at start');
    await openPicker(tester);
    expect(fonts.catalogLoaded, isTrue);
    expect(fonts.catalog.length, greaterThan(2100));

    for (final bundled in kBundledFonts) {
      expect(
        find.byKey(ValueKey('textFontReady-${bundled.family}')),
        findsOneWidget,
      );
    }
    expect(find.text('白光明朝'), findsOneWidget);
    expect(find.text('くらむぼん'), findsOneWidget);
    expect(find.text('Dela Gothic One'), findsOneWidget);
    await capture(tester, 'ja_390_open');

    // In Japanese the list starts with the fonts that have Japanese letters.
    final japanese = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, '日本語'),
    );
    expect(japanese.selected, isTrue);
    await search(tester, 'zen maru');
    expect(catalogRow('dlfont_zenmarugothic'), findsOneWidget);
    expect(catalogRow('dlfont_zenmarugothic_bold'), findsOneWidget);
    await search(tester, 'noto sans jp');
    expect(catalogRow('dlfont_notosansjp_otf_black'), findsOneWidget);
    await search(tester, 'abeezee');
    expect(catalogRow('dlfont_abeezee'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, '日本語'));
    await tester.pump();
    expect(catalogRow('dlfont_abeezee'), findsOneWidget);

    // A bundled font is chosen at once.
    await search(tester, '');
    await tester.tap(find.byKey(const ValueKey('textFontReady-Kuramubon')));
    await tester.pumpAndSettle();
    expect(find.byType(TextFontPickerDialog), findsNothing);
    expect(family.value, 'Kuramubon');
    expect(find.text('くらむぼん'), findsOneWidget);
  });

  testWidgets('a font downloaded in the picker is chosen and kept with its '
      'license', (tester) async {
    final family = await showField(tester);
    final requested = <Uri>[];
    await http.runWithClient(
      () async {
        await openPicker(tester);
        await search(tester, 'zen maru gothic');
        final entry = fonts.catalog.firstWhere(
          (e) => e.id == 'dlfont_zenmarugothic',
        );
        await tester.tap(catalogRow(entry.id));
        await tester.pump();
        expect(fonts.isDownloading(entry.id), isTrue);
        await settle(tester);
      },
      () => MockClient((request) async {
        requested.add(request.url);
        if (request.url.path.endsWith('.ttf')) {
          return http.Response.bytes(fixture, 200);
        }
        return http.Response(license, 200);
      }),
    );
    expect(requested.first.path, endsWith('ZenMaruGothic-Regular.ttf'));
    expect(find.byType(TextFontPickerDialog), findsNothing);
    expect(family.value, 'UserFont_dlfont_zenmarugothic');
    expect(find.text('Zen Maru Gothic'), findsOneWidget);
    final font = fonts.fonts.single;
    expect(font.id, 'dlfont_zenmarugothic');
    expect(font.licenseNotice, contains(license));

    // Opened again, it is ready to use and chosen.
    await openPicker(tester);
    final row = find.byKey(
      const ValueKey('textFontReady-UserFont_dlfont_zenmarugothic'),
    );
    expect(row, findsOneWidget);
    expect(tester.widget<ListTile>(row).selected, isTrue);
  });

  testWidgets('a Noto JP weight takes its license from noto-cjk', (
    tester,
  ) async {
    await showField(tester);
    final requested = <Uri>[];
    await http.runWithClient(
      () async {
        await openPicker(tester);
        await search(tester, 'noto serif jp bold');
        await tester.tap(catalogRow('dlfont_notoserifjp_otf_bold'));
        await tester.pump();
        await settle(tester);
      },
      () => MockClient((request) async {
        requested.add(request.url);
        if (request.url.path.endsWith('.otf')) {
          return http.Response.bytes(fixture, 200);
        }
        return http.Response(license, 200);
      }),
    );
    expect(requested.map((u) => u.toString()), [
      'https://raw.githubusercontent.com/notofonts/noto-cjk/main/Serif/'
          'SubsetOTF/JP/NotoSerifJP-Bold.otf',
      'https://raw.githubusercontent.com/notofonts/noto-cjk/main/Serif/'
          'LICENSE',
    ]);
    expect(fonts.fonts.single.licenseNotice, contains(license));
  });

  testWidgets('a download that fails says why and leaves the picker open', (
    tester,
  ) async {
    final family = await showField(tester);
    await http.runWithClient(() async {
      await openPicker(tester);
      await search(tester, 'zen maru gothic');
      await tester.tap(catalogRow('dlfont_zenmarugothic'));
      await tester.pump();
      await settle(tester);
    }, () => MockClient((_) async => http.Response('', 404)));
    expect(find.byType(TextFontPickerDialog), findsOneWidget);
    final words = AppLocalizations.of(
      tester.element(find.byType(TextFontPickerDialog)),
    )!;
    expect(
      find.byWidgetPredicate(
        (w) => w is IconNotice && w.message == words.fontDownloadUnavailable,
      ),
      findsOneWidget,
    );
    expect(fonts.fonts, isEmpty);
    expect(family.value, kStandardTextFontFamily);
    await capture(tester, 'ja_390_download_failed');
  });

  testWidgets('a font file from the device is imported in the picker and '
      'chosen', (tester) async {
    final family = await showField(tester);
    final source = File('${sandbox.path}/MyLetters.ttf')
      ..writeAsBytesSync(fixture);
    _pickedPath = source.path;
    await openPicker(tester);
    await tester.tap(find.byKey(const ValueKey('textFontPickerImport')));
    await tester.pump();
    await settle(tester);
    expect(find.byType(TextFontPickerDialog), findsNothing);
    final font = fonts.fonts.single;
    expect(font.displayName, 'MyLetters');
    expect(family.value, fonts.familyNameOf(font));
    expect(find.text('MyLetters'), findsOneWidget);

    // A file that is not a font is refused inside the picker.
    final bad = File('${sandbox.path}/notes.txt')..writeAsStringSync('x');
    _pickedPath = bad.path;
    await openPicker(tester);
    await tester.tap(find.byKey(const ValueKey('textFontPickerImport')));
    await tester.pump();
    await settle(tester);
    final words = AppLocalizations.of(
      tester.element(find.byType(TextFontPickerDialog)),
    )!;
    expect(
      find.byWidgetPredicate(
        (w) => w is IconNotice && w.message == words.fontUnsupportedSnackbar,
      ),
      findsOneWidget,
    );
    expect(fonts.fonts, hasLength(1));
  });

  for (final (locale, width, scale) in [
    (const Locale('ja'), 320.0, 2.0),
    (const Locale('fr'), 320.0, 2.0),
    (const Locale('fr'), 390.0, 1.0),
    (const Locale('ko'), 360.0, 1.3),
    (
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      360.0,
      1.3,
    ),
  ]) {
    final tag = '${locale.toLanguageTag()}_${width.round()}_x$scale';
    testWidgets('the picker fits a $tag screen', (tester) async {
      await showField(tester, locale: locale, width: width, scale: scale);
      await openPicker(tester);
      expect(tester.takeException(), isNull);
      expect(cutControls(tester), isEmpty);
      expect(listInkLeaks(tester), isEmpty);
      await capture(tester, tag);
      // The rows to download are further down the list.
      await tester.drag(
        find.byKey(const ValueKey('textFontPickerList')),
        const Offset(0, -900),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await capture(tester, '${tag}_scrolled');
    });
  }
}
