import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/home/widgets/exported_work_card.dart';
import 'package:niarim/screens/home/widgets/home_selection_toolbar.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/splash/splash_screen.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/local_file_trash_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/color_contrast.dart';
import 'package:niarim/widgets/sort_mode_control.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:niarim/widgets/app_tutorial.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';

// ホームの表示マトリクス・初回の案内・幅の連続変更（A003）の画像を見比べて
// 見つかった見た目の不具合の見張り。本物のアプリ（buildAppProviders＋
// NiarimApp）を同梱の書体で描き、描かれた文字・色・位置で確かめる。

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');
const _ffmpegEventChannel = EventChannel(
  'flutter.arthenica.com/ffmpeg_kit_event',
);

/// 表示マトリクスの自作テーマ：用紙は明るく、メニュー（上部バー・引き出し・
/// カード）は暗く、本文の文字は暗い・メニューの文字は明るい。
const _customTheme = AppThemePreset(
  id: ThemeService.customCurrentId,
  name: 'Matrix custom',
  accentColor: Color(0xFF2E7D6B),
  textColor: Color(0xFF1F2328),
  buttonTextColor: Color(0xFFFFFFFF),
  menuTextColor: Color(0xFFEDEFF2),
  selectionTextColor: Color(0xFFFFFFFF),
  panelBgColor: Color(0xFFF7F4EC),
  menuBgColor: Color(0xFF1E2430),
  selectionColor: Color(0xFF2E7D6B),
  updateMarkColor: Color(0xFFE0A100),
);

/// 初回の案内を見たことの保存だけを断る保存先。
class _RejectFirstLaunchStore extends SharedPreferencesStorePlatform {
  _RejectFirstLaunchStore(this.delegate);

  final SharedPreferencesStorePlatform delegate;

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (key == 'flutter.first_launch' && value == false) {
      return Future.value(false);
    }
    return delegate.setValue(valueType, key, value);
  }

  @override
  Future<Map<String, Object>> getAll() => delegate.getAll();
  @override
  Future<bool> remove(String key) => delegate.remove(key);
  @override
  Future<bool> clear() => delegate.clear();
}

class _Home {
  _Home(this.tester);

  final WidgetTester tester;
  final GlobalKey _captureBoundaryKey = GlobalKey();
  late Directory directory;
  late ProjectService projects;
  late SettingsService settings;
  late ThemeService themes;

  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(HomeScreen)))!;

  Future<void> frames([int count = 8]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> settleIo([int rounds = 3]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> open({
    String language = 'ja',
    Size size = const Size(390, 844),
    double scale = 1,
    double top = 0,
    double bottom = 0,
    bool failing = false,
    bool firstLaunch = false,
    bool rejectFirstLaunchSave = false,
    Map<String, Object> prefs = const {},
    bool captureRoot = false,
  }) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({
      'first_launch': firstLaunch,
      'language': language,
      'force_pc_mode': 0,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      ...prefs,
    });
    if (rejectFirstLaunchSave) {
      final store = _RejectFirstLaunchStore(
        SharedPreferencesStorePlatform.instance,
      );
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(
        () => SharedPreferencesStorePlatform.instance = store.delegate,
      );
    }
    directory = Directory.systemTemp.createTempSync('niarim_a003_visual_');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathChannel, (call) async {
      if (failing && call.method == 'getApplicationDocumentsDirectory') {
        // 書類フォルダが本当に使えない場合。null（＝xdg-user-dirs 不在）は
        // フォールバックで回復するため、ここでは使わない。
        throw PlatformException(code: 'unavailable');
      }
      return directory.path;
    });
    messenger.setMockStreamHandler(
      _ffmpegEventChannel,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    final insets = FakeViewPadding(top: top, bottom: bottom);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      messenger.setMockMethodCallHandler(_pathChannel, null);
      messenger.setMockStreamHandler(_ffmpegEventChannel, null);
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          if (directory.existsSync()) directory.deleteSync(recursive: true);
          return;
        } on FileSystemException {
          continue;
        }
      }
    });
    ExportStorage.invalidate();
    appRouter.go('/home');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final app = MultiProvider(providers: providers, child: const NiarimApp());
    await tester.pumpWidget(
      captureRoot ? RepaintBoundary(key: _captureBoundaryKey, child: app) : app,
    );
    await frames(6);
    await settleIo();
    final home = tester.element(find.byType(HomeScreen));
    projects = home.read<ProjectService>();
    settings = home.read<SettingsService>();
    themes = home.read<ThemeService>();
  }

  /// 実際のアプリ画面をPNGで保存する（CIの視覚証拠用）。
  Future<void> capture(String name) async {
    final object = _captureBoundaryKey.currentContext?.findRenderObject();
    expect(object, isA<RenderRepaintBoundary>());
    final boundary = object! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        expect(data, isNotNull);
        final output = Directory('build/disc145-folder-row')
          ..createSync(recursive: true);
        await File(
          '${output.path}/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  /// 終わったら画面を外し、保存の途中の処理を終わらせる。
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settleIo(2);
  }

  Future<Project> addProject(String name, {bool favourite = false}) async {
    late Project project;
    await tester.runAsync(() async {
      project = await projects.createProject(
        name: name,
        fps: 12,
        durationSeconds: 2,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 640,
        exportHeight: 360,
      );
      if (favourite) await projects.setFavorite(project.id, true);
    });
    await frames(4);
    await settleIo();
    return project;
  }

  Future<void> addFolder(String name) async {
    await tester.runAsync(() => projects.createFolder(name));
    await frames(4);
    await settleIo();
  }

  /// 書き出した作品のファイルを置く（[trash]ならゴミ箱へ移す）。
  Future<void> addExports(
    List<String> names, {
    List<String> trash = const [],
  }) async {
    await tester.runAsync(() async {
      final exports = await ExportStorage.createManagedDirectory();
      for (final name in names) {
        File('${exports.path}/$name').writeAsBytesSync(List.filled(64, 1));
      }
      for (final name in trash) {
        await LocalFileTrashService.move(
          File('${exports.path}/$name'),
          LocalTrashKind.exportedWork,
        );
      }
      ExportStorage.invalidate();
      await ExportEngine.listExportedFiles(forceRefresh: true);
    });
    await frames(4);
    await settleIo();
  }

  Future<void> trashProject(String name) async {
    await tester.runAsync(() async {
      final project = await projects.createProject(
        name: name,
        fps: 8,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
      );
      await projects.deleteProject(project.id);
    });
    await frames(4);
    await settleIo();
  }

  Future<void> setPc(bool value) async {
    await tester.runAsync(() => settings.setForcePcMode(value));
    await frames(6);
  }

  /// タブを開き、その一覧の読み込み（本物のファイルの読み書き）を待つ。
  Future<void> showTab(int index) async {
    await tester.tap(find.byKey(ValueKey('home_tab_$index')));
    await frames(10);
    for (var i = 0; i < 5; i++) {
      await settleIo(3);
      await frames(4);
    }
  }

  /// テーマを替え、テーマの移り変わり（アニメーション）を終える。
  Future<void> applyTheme(AppThemePreset preset) async {
    themes.previewCurrent(preset);
    await frames(12);
  }
}

/// [finder]の描いた段落（Text・Text.richの中のRenderParagraph）。
RenderParagraph _paragraph(WidgetTester tester, Finder finder) {
  final element = finder.evaluate().single;
  RenderParagraph? found;
  void visit(Element e) {
    if (found != null) return;
    final render = e.renderObject;
    if (render is RenderParagraph) {
      found = render;
      return;
    }
    e.visitChildElements(visit);
  }

  visit(element);
  return found!;
}

/// 描いた段落の根の書式（Text が DefaultTextStyle と合わせた書式）。
TextStyle _style(RenderParagraph paragraph) => paragraph.text.style!;

/// [scope]の中の文字（ボタンの名前とアイコンを除く）と入力欄の文字のうち、
/// [ink]で書いていないもの（不透明度は見ない。ヒントは薄くしてよい）。
/// 差し色（[accents]：入力中の欄の名前など）で書く文字は数えない。
List<String> _notInInk(
  Finder scope,
  Color ink, {
  Set<Color> accents = const {},
}) {
  bool same(Color? color, Color other) =>
      color != null && color.withAlpha(255) == other.withAlpha(255);
  bool inButtonOrIcon(Element element) {
    var found = false;
    element.visitAncestorElements((a) {
      found = a.widget is ButtonStyleButton || a.widget is Icon;
      return !found;
    });
    return found;
  }

  final wrong = <String>[];
  for (final element
      in find
          .descendant(of: scope, matching: find.byType(RichText))
          .evaluate()) {
    if (inButtonOrIcon(element)) continue;
    final paragraph = element.renderObject! as RenderParagraph;
    final color = _style(paragraph).color;
    if (same(color, ink) || accents.any((a) => same(color, a))) continue;
    wrong.add('"${paragraph.text.toPlainText()}" $color');
  }
  for (final element
      in find
          .descendant(of: scope, matching: find.byType(EditableText))
          .evaluate()) {
    final editable = element.widget as EditableText;
    if (!same(editable.style.color, ink)) {
      wrong.add('field "${editable.controller.text}" ${editable.style.color}');
    }
  }
  return wrong;
}

/// [element]から外へたどって最初に出会う[Material]の色。
Color? _materialColorAround(Element element) {
  Color? color;
  element.visitAncestorElements((a) {
    final widget = a.widget;
    if (widget is Material && widget.color != null) {
      color = widget.color;
      return false;
    }
    return true;
  });
  return color;
}

/// 2つの字の間で行が変わっている所のうち、[inWord]が両方の字に真を返す所
/// （語の途中での折り返し）。
List<String> _breaksInsideWords(
  RenderParagraph paragraph,
  bool Function(String char) inWord,
) {
  final lines = ParagraphLines(paragraph);
  final text = lines.visible;
  final found = <String>[];
  for (var i = 1; i < text.length; i++) {
    final a = lines.lineOf(i - 1);
    final b = lines.lineOf(i);
    if (a == null || b == null || a == b) continue;
    if (inWord(text[i - 1]) && inWord(text[i])) {
      found.add(
        '${text.substring(0, i)} / ${text.substring(i)}'.replaceAll('\n', ' '),
      );
    }
  }
  return found;
}

final _hangulSyllable = RegExp(r'[가-힣]');
bool _isHangul(String c) => _hangulSyllable.hasMatch(c);
bool _isAlnum(String c) => RegExp(r'[A-Za-z0-9]').hasMatch(c);
bool _isLatinLetter(String c) => RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(c);

void main() {
  testWidgets('共有の切り替えの選んでいない側の名前・印が、その下地の上で読める', (tester) async {
    final home = _Home(tester);
    for (final (size, language) in const [
      (Size(390, 844), 'ja'),
      (Size(1280, 900), 'en'),
    ]) {
      await home.open(language: language, size: size);
      await home.applyTheme(_customTheme);
      await home.showTab(2);
      for (final outgoing in [false, true]) {
        if (outgoing) {
          final control = find.byKey(
            const Key('sharedDirectionSegmentedControl'),
          );
          final segments = find.descendant(
            of: control,
            matching: find.byType(TextButton),
          );
          await tester.tap(segments.last);
          await home.frames(6);
          await home.settleIo(2);
        }
        final control = find.byKey(
          const Key('sharedDirectionSegmentedControl'),
        );
        expect(control, findsOneWidget);
        final faint = <String>[];
        for (final element
            in find
                .descendant(of: control, matching: find.byType(RichText))
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          final ink = _style(paragraph).color!;
          final under = _materialColorAround(element)!;
          final ratio = contrastRatio(
            opaqueOver(ink, under),
            opaqueOver(under, _customTheme.panelBgColor),
          );
          if (ratio < 3) {
            faint.add(
              '"${paragraph.text.toPlainText()}" $ink on $under '
              '(${ratio.toStringAsFixed(2)}:1)',
            );
          }
        }
        expect(
          faint,
          isEmpty,
          reason:
              '$language ${size.width.round()} outgoing=$outgoing: '
              'labels/icons not readable on their segment',
        );
      }
      await home.close();
    }
  });

  testWidgets('お気に入りでないカードの星が、丸い下地の上で見える', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(390, 844));
    await home.addProject('星なし');
    await home.addProject('星あり', favourite: true);
    await home.applyTheme(_customTheme);
    final faint = <String>[];
    for (final element
        in find
            .byWidgetPredicate(
              (w) =>
                  w is Icon &&
                  w.icon == Icons.star &&
                  w.size != null &&
                  w.size! <= 16,
            )
            .evaluate()) {
      final icon = element.widget as Icon;
      Color? fill;
      element.visitAncestorElements((a) {
        final w = a.widget;
        if (w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle) {
          fill = (w.decoration as BoxDecoration).color;
          return false;
        }
        return true;
      });
      final under = opaqueOver(fill!, _customTheme.panelBgColor);
      final ratio = contrastRatio(opaqueOver(icon.color!, under), under);
      if (ratio < 3) {
        faint.add('${icon.color} on $fill (${ratio.toStringAsFixed(2)}:1)');
      }
    }
    expect(faint, isEmpty, reason: 'favourite stars not visible');
    await home.close();
  });

  testWidgets('引き出しの見出しのアプリ名は見出しの書体（くらむぼん）', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(390, 844));
    final menu = find.byIcon(Icons.menu);
    await tester.tap(menu.last);
    await home.frames(10);
    final paragraph = _paragraph(tester, find.text('NIARIM').last);
    expect(_style(paragraph).fontFamily, 'Kuramubon');
    expect(_style(paragraph).fontFamilyFallback, kHeadingFontFallback);
    await home.close();
  });

  testWidgets('文字2倍の狭い画面では列を減らし、カードの名前を語の途中で切らない', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(320, 844), scale: 2);
    await home.addFolder('Archive of finished commissions');
    for (var i = 1; i <= 4; i++) {
      await home.addProject('カット0$i');
    }
    final grid = tester.renderObject<RenderSliverGrid>(
      find.byType(SliverGrid).first,
    );
    final layout =
        grid.gridDelegate.getLayout(grid.constraints)
            as SliverGridRegularTileLayout;
    final name = _paragraph(
      tester,
      find.text('Archive of finished commissions', findRichText: true),
    );
    expect(
      _breaksInsideWords(name, _isLatinLetter),
      isEmpty,
      reason: 'card width ${layout.childCrossAxisExtent}',
    );
    expect(
      layout.crossAxisCount,
      lessThanOrEqualTo(2),
      reason: 'card width ${layout.childCrossAxisExtent} at text x2 on 320',
    );
    await home.close();
  });

  testWidgets('DISC145 フランス語の長いフォルダ名は詳細行で幅内に折り返す', (tester) async {
    final semanticsHandle = tester.ensureSemantics();
    final home = _Home(tester);
    const parentName = 'Archive';
    const name = 'Storyboards (2)';
    await home.open(
      language: 'fr',
      size: const Size(320, 844),
      scale: 2,
      prefs: {'home.projectViewMode.v1': 'detail'},
      captureRoot: true,
    );
    await home.addFolder(parentName);
    final parent = home.projects.folders.singleWhere(
      (folder) => folder.name == parentName,
    );
    await tester.runAsync(
      () => home.projects.createFolder(name, parentFolderId: parent.id),
    );
    await home.frames(12);
    final parentRow = find.text(parentName, findRichText: true);
    expect(parentRow, findsOneWidget);
    await tester.tap(parentRow);
    await home.frames(12);
    final rowText = find.text(name, findRichText: true);
    final row = find.ancestor(of: rowText, matching: find.byType(ListTile));
    expect(row, findsOneWidget);
    late final String semanticLabel;
    try {
      semanticLabel = tester.getSemantics(row).label;
    } finally {
      semanticsHandle.dispose();
    }
    expect(semanticLabel, contains(name));
    expect(semanticLabel, isNot(contains(String.fromCharCode(0x200B))));
    final paragraph = _paragraph(tester, rowText);
    final lines = ParagraphLines(paragraph);
    expect(lines.lines.length, lessThanOrEqualTo(2));
    final tile = tester.widget<ListTile>(row);
    expect(tile.trailing, isNull);
    expect(tile.subtitle, isA<Column>());
    final actions = tester.widget<CollectionActionRow>(
      find.byType(CollectionActionRow),
    );
    expect(actions.direction, Axis.horizontal);
    expect(lines.visible.replaceAll(RegExp('[\\u200B\\u2060]'), ''), name);
    expect(lines.charsOutsideWidth(), isEmpty);
    expect(lines.lineEdgeViolations(), isEmpty);
    expect(tester.takeException(), isNull);
    await home.capture('fr-mobile-320x844-text-2x');
    await home.close();
  });

  testWidgets('DISC145 フランス語の長いフォルダ名はPC詳細行でも幅内に収まる', (tester) async {
    final home = _Home(tester);
    const parentName = 'Archive';
    const name = 'Storyboards (2)';
    await home.open(
      language: 'fr',
      size: const Size(1280, 900),
      scale: 1,
      prefs: {'force_pc_mode': 1, 'home.projectViewMode.v1': 'detail'},
      captureRoot: true,
    );
    await home.addFolder(parentName);
    final parent = home.projects.folders.singleWhere(
      (folder) => folder.name == parentName,
    );
    await tester.runAsync(
      () => home.projects.createFolder(name, parentFolderId: parent.id),
    );
    await home.frames(12);
    final parentRow = find.text(parentName, findRichText: true);
    expect(parentRow, findsOneWidget);
    await tester.tap(parentRow);
    await home.frames(12);
    final rowText = find.text(name, findRichText: true);
    final row = find.ancestor(of: rowText, matching: find.byType(ListTile));
    expect(row, findsOneWidget);
    final paragraph = _paragraph(tester, rowText);
    final lines = ParagraphLines(paragraph);
    final tile = tester.widget<ListTile>(row);
    expect(tile.trailing, isA<CollectionActionRow>());
    final actions = tester.widget<CollectionActionRow>(
      find.byType(CollectionActionRow),
    );
    expect(actions.direction, Axis.horizontal);
    expect(lines.charsOutsideWidth(), isEmpty);
    expect(lines.lineEdgeViolations(), isEmpty);
    expect(tester.takeException(), isNull);
    await home.capture('fr-pc-1280x900-text-1x');
    await home.close();
  });

  testWidgets('一覧が空なら「一番上へ」は出さない（送る先が無い）', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(390, 844));
    expect(find.byKey(const Key('homeScrollToTopFab')), findsNothing);
    for (var i = 1; i <= 12; i++) {
      await home.addProject('カット$i');
    }
    // 一覧の一番上では出さず（上へ戻る先が無い。DISC181）、送ると出る。
    expect(find.byKey(const Key('homeScrollToTopFab')), findsNothing);
    tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ProjectListWidget),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .jumpTo(200);
    await home.frames(2);
    expect(find.byKey(const Key('homeScrollToTopFab')), findsOneWidget);
    await home.close();
  });

  testWidgets('空のホームの新規プロジェクトは作成画面を直接開く', (tester) async {
    final home = _Home(tester);
    await home.open();
    final words = home.l10n;
    final create = find.widgetWithText(
      FilledButton,
      words.homeAddSheetNewProject,
    );
    expect(create.hitTestable(), findsOneWidget);
    await tester.tap(create);
    await home.frames();
    expect(find.text(words.newProjectNameLabel), findsOneWidget);
    expect(find.text(words.homeAddSheetNewFolder), findsNothing);
    await home.close();
  });

  testWidgets('状態バー・ボタンの帯のある低い画面・文字2倍でも、作り方の案内が浮かぶボタンに隠れない', (tester) async {
    final home = _Home(tester);
    for (final language in const ['ja', 'en', 'es', 'fr', 'ko']) {
      await home.open(
        language: language,
        size: const Size(320, 568),
        scale: 2,
        top: 24,
        bottom: 48,
      );
      final hint = find.text(home.l10n.homeAddSheetNewProject);
      expect(hint, findsOneWidget, reason: language);
      final hintRect = tester.getRect(hint);
      // 案内は、一覧の見える所（スクロールの枠）の中に全部見えている。
      final viewport = tester.getRect(
        find.ancestor(of: hint, matching: find.byType(Scrollable)).first,
      );
      expect(
        hintRect.bottom,
        lessThanOrEqualTo(viewport.bottom + 0.5),
        reason: '$language hint $hintRect cut by $viewport',
      );
      for (final fab in find.byType(FloatingActionButton).evaluate()) {
        final fabRect = tester.getRect(find.byWidget(fab.widget));
        expect(
          hintRect.overlaps(fabRect),
          isFalse,
          reason: '$language hint $hintRect under a FAB $fabRect',
        );
      }
      await home.close();
    }
  });

  testWidgets('横向きの低い画面（640x360）でも、空の表示の見出しを途中で切らない', (tester) async {
    final home = _Home(tester);
    for (final language in const ['en', 'fr', 'ko']) {
      await home.open(language: language, size: const Size(640, 360));
      final l10n = home.l10n;
      for (final (tab, title) in [
        (2, l10n.homeSharedEmpty),
        (3, l10n.homeTrashEmpty),
      ]) {
        await home.showTab(tab);
        // 描いた段落のうち、画面の中のもの（タブを送る前の隣のタブは画面の
        // 外）。語を途中で折らない文（KeepTogetherText、韓国語の空の表示）は
        // 字の間に語結合子（U+2060）・幅の無い空白（U+200B）を入れた段落を描く
        // ので、それを除いて比べる。
        final shown = find
            .byWidgetPredicate(
              (w) =>
                  w is RichText &&
                  w.text.toPlainText().replaceAll(
                        RegExp('[\u2060\u200B]'),
                        '',
                      ) ==
                      title,
            )
            .evaluate()
            .where((e) {
              final rect = tester.getRect(find.byWidget(e.widget));
              return rect.left >= 0 && rect.right <= 640;
            })
            .toList();
        expect(shown, hasLength(1), reason: '$language tab $tab');
        final rect = tester.getRect(find.byWidget(shown.single.widget));
        final viewport = tester.getRect(
          find
              .ancestor(
                of: find.byWidget(shown.single.widget),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(
          rect.bottom,
          lessThanOrEqualTo(viewport.bottom + 0.5),
          reason: '$language tab $tab: "$title" $rect cut by $viewport',
        );
      }
      await home.close();
    }
  });

  testWidgets('並び順の名前は、省略記号で切らずに全部出すか印だけにする（英語・320・文字1.3倍）', (tester) async {
    final home = _Home(tester);
    await home.open(language: 'en', size: const Size(320, 844), scale: 1.3);
    await home.addProject('Walk cycle');
    for (final tab in [0, 1, 2]) {
      if (tab != 0) await home.showTab(tab);
      final label = find.text(home.l10n.homeSortFieldUpdated);
      for (final element in label.evaluate()) {
        final paragraph = element.renderObject;
        if (paragraph is! RenderParagraph || !paragraph.attached) continue;
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'tab $tab: sort label cut to "Updat…"',
        );
      }
    }
    await home.close();
  });

  testWidgets('作品一覧を読めなかったときも、ほかのタブと同じ知らせと「再試行」', (tester) async {
    final home = _Home(tester);
    await home.open(language: 'en', size: const Size(390, 844), failing: true);
    await home.showTab(1);
    final message = find.text(home.l10n.homeWorksLoadFailed);
    expect(message, findsOneWidget);
    expect(
      find.ancestor(
        of: message,
        matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'ProjectsLoadFailureNotice',
        ),
      ),
      findsOneWidget,
      reason: 'works failure is drawn differently from the other tabs',
    );
    await home.close();
  });

  testWidgets('韓国語：ゴミ箱の「삭제됨」・日付、詳細表示の名前、作品一覧の読めなかった知らせ', (tester) async {
    final home = _Home(tester);
    final problems = <String>[];
    for (final width in const [320.0, 360.0, 390.0]) {
      await home.open(
        language: 'ko',
        size: Size(width, 844),
        scale: 1.3,
        prefs: const {'home.projectViewMode.v1': 'detail'},
      );
      await home.addProject('애니메이션 연습 장면과 표정 연습 모음');
      for (final element
          in find
              .text('애니메이션 연습 장면과 표정 연습 모음', findRichText: true)
              .evaluate()) {
        final render = element.renderObject;
        if (render is! RenderParagraph) continue;
        problems.addAll(
          _breaksInsideWords(render, _isHangul).map((b) => '$width name: $b'),
        );
      }
      await home.trashProject('오래된 초안');
      await home.showTab(3);
      for (final element
          in find.textContaining('삭제됨', findRichText: true).evaluate()) {
        final render = element.renderObject;
        if (render is! RenderParagraph) continue;
        problems.addAll(
          _breaksInsideWords(
            render,
            (c) => _isHangul(c) || RegExp(r'[0-9.]').hasMatch(c),
          ).map((b) => '$width trash: $b'),
        );
      }
      await home.close();
    }
    await home.open(
      language: 'ko',
      size: const Size(320, 844),
      scale: 2,
      failing: true,
    );
    await home.showTab(1);
    for (final element
        in find.textContaining('불러오지', findRichText: true).evaluate()) {
      final render = element.renderObject;
      if (render is! RenderParagraph) continue;
      problems.addAll(
        _breaksInsideWords(render, _isHangul).map((b) => 'works: $b'),
      );
    }
    expect(problems, isEmpty);
    await home.close();
  });

  testWidgets('ファイル名：「_」の後・拡張子の前で折り返し、字の途中では切らない', (tester) async {
    final home = _Home(tester);
    final problems = <String>[];
    await home.open(size: const Size(760, 900));
    await home.setPc(true);
    await home.addExports(const [
      'walk_cycle_loop.gif',
      'festival_teaser_vertical.webm',
    ]);
    await home.showTab(1);
    for (final name in const [
      'walk_cycle_loop.gif',
      'festival_teaser_vertical.webm',
    ]) {
      final paragraph = _paragraph(
        tester,
        find.text(name, findRichText: true).first,
      );
      problems.addAll(
        _breaksInsideWords(paragraph, _isAlnum).map((b) => 'works 760: $b'),
      );
    }
    await home.close();
    await home.open(language: 'en', size: const Size(320, 844), scale: 1.3);
    await home.addExports(
      const ['discarded_take_03.mp4'],
      trash: const ['discarded_take_03.mp4'],
    );
    await home.showTab(3);
    final paragraph = _paragraph(
      tester,
      find.text('discarded_take_03.mp4', findRichText: true).first,
    );
    problems.addAll(
      _breaksInsideWords(paragraph, _isAlnum).map((b) => 'trash 320: $b'),
    );
    expect(problems, isEmpty);
    await home.close();
  });

  testWidgets('折り返した欧文の名前（見出しの書体）は、行どうしが重ならない行の高さ', (tester) async {
    final home = _Home(tester);
    const name = 'Une très longue séquence d’animation pour le festival d’été';
    await home.open(
      language: 'fr',
      size: const Size(360, 844),
      prefs: const {'home.projectViewMode.v1': 'detail'},
    );
    await home.addProject(name);
    final paragraph = _paragraph(tester, find.text(name).first);
    final lines = ParagraphLines(paragraph);
    final count =
        [
          for (var i = 0; i < lines.visible.length; i++) ?lines.lineOf(i),
        ].reduce((a, b) => a > b ? a : b) +
        1;
    expect(count, greaterThan(1));
    // 書式に大きさが無いときは、文字の既定の大きさ（14）で描かれる。
    final fontSize = paragraph.textScaler.scale(
      _style(paragraph).fontSize ?? 14,
    );
    final perLine = paragraph.size.height / count;
    expect(
      perLine / fontSize,
      greaterThanOrEqualTo(1.2),
      reason:
          '$count lines of ${fontSize}px in ${paragraph.size.height}px: '
          'accents touch the line above',
    );
    await home.close();
  });

  testWidgets('初回の案内（使い方）の文をスクロールしても、ページの外へ描かない', (tester) async {
    final home = _Home(tester);
    await home.open(
      language: 'fr',
      size: const Size(360, 260),
      scale: 2,
      firstLaunch: true,
      rejectFirstLaunchSave: true,
    );
    await home.frames(10);
    final skip = find.byKey(const Key('tutorialSkip'));
    expect(skip, findsOneWidget);
    await tester.tap(skip);
    await home.frames(6);
    await home.settleIo(2);
    await home.frames(6);
    // 保存できなかったので閉じず、最後のページで知らせている。
    final guide = find.byType(AppTutorial);
    expect(guide, findsOneWidget);
    final pages = find.byKey(const Key('tutorialPages'));
    final scroll = find.descendant(
      of: pages,
      matching: find.byType(Scrollable),
    );
    await tester.drag(scroll.last, const Offset(0, -60));
    await home.frames(6);
    // スクロールした文・図は、ページの見える所（スクロールの枠）で切り取る。
    // 切り取らないと、大きな文字では下の「はじめる」・知らせの上に文が出る。
    final outside = <String>[];
    for (final element
        in find
            .descendant(of: pages, matching: find.byType(RichText))
            .evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      var clipped = false;
      RenderObject? node = paragraph.parent;
      while (node != null && !clipped) {
        clipped = switch (node) {
          RenderViewportBase(:final clipBehavior) => clipBehavior != Clip.none,
          RenderPhysicalShape(:final clipBehavior) => clipBehavior != Clip.none,
          RenderClipRect(:final clipBehavior) => clipBehavior != Clip.none,
          _ => false,
        };
        node = node.parent;
      }
      if (!clipped) {
        outside.add(
          '"${paragraph.text.toPlainText()}" is not clipped to the page',
        );
      }
    }
    expect(outside, isEmpty);
    await home.close();
  });
  // ---- 実操作（Linux）で見つかった、タブ・戻る・Esc・フォーカスの見張り ----

  /// ゴミ箱のタブを開き、ゴミ箱の作品を長押しして選ぶ。
  Future<void> selectInTrash(_Home home, String name) async {
    await home.trashProject(name);
    await home.showTab(3);
    final card = find.descendant(
      of: find.byType(TrashScreen),
      matching: find.text(name),
    );
    expect(card, findsWidgets, reason: 'trash card "$name" not listed');
    await home.tester.longPress(card.first);
    await home.frames(6);
    expect(find.byType(HomeSelectionToolbar), findsOneWidget);
  }

  testWidgets('ゴミ箱のタブで選んでいる間の「戻る」は、選ぶのを終えるだけ（起動画面へ戻らない）', (tester) async {
    final home = _Home(tester);
    await home.open();
    await selectInTrash(home, 'ゴミの作品');
    await tester.binding.handlePopRoute();
    await home.frames(20);
    expect(
      find.byType(SplashScreen),
      findsNothing,
      reason: 'Back left Home while a trash item was selected',
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(HomeSelectionToolbar), findsNothing);
    expect(
      tester.widget<TabBarView>(find.byType(TabBarView)).controller!.index,
      3,
      reason: 'Back changed the tab',
    );
    // 何も開いていなければ、次の「戻る」で起動画面へ戻る。
    await tester.binding.handlePopRoute();
    await home.frames(20);
    expect(find.byType(SplashScreen), findsOneWidget);
    await home.close();
  });

  testWidgets('作品一覧・共有・ゴミ箱のタブでも、Escで選ぶのを終え、入力を終えた検索を閉じる', (tester) async {
    final home = _Home(tester);
    await home.open();
    await selectInTrash(home, 'ゴミの作品');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(6);
    expect(
      find.byType(HomeSelectionToolbar),
      findsNothing,
      reason: 'Esc did not end the selection on the Trash tab',
    );

    await tester.tap(find.byKey(const Key('homeSearchButton')));
    await home.frames(6);
    await tester.enterText(find.byKey(const Key('homeSearchInput')), 'ゴミ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await home.frames(6);
    expect(find.byKey(const Key('homeSearchInput')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(6);
    expect(
      find.byKey(const Key('homeSearchInput')),
      findsNothing,
      reason: 'Esc after Enter did not close the search on the Trash tab',
    );
    await home.close();
  });

  testWidgets('検索の結果を選んでいる間のEscは、まず選ぶのを終える（「戻る」と同じ順）', (tester) async {
    final home = _Home(tester);
    await home.open();
    await home.addProject('検索の作品A');
    await home.addProject('検索の作品B');
    await tester.tap(find.byKey(const Key('homeSearchButton')));
    await home.frames(6);
    await tester.enterText(find.byKey(const Key('homeSearchInput')), '検索');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await home.frames(6);
    await tester.longPress(
      find
          .descendant(
            of: find.byType(ProjectListWidget),
            matching: find.text('検索の作品A'),
          )
          .first,
    );
    await home.frames(6);
    expect(find.byType(HomeSelectionToolbar), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(6);
    expect(find.byType(HomeSelectionToolbar), findsNothing);
    expect(
      find.byKey(const Key('homeSearchInput')),
      findsOneWidget,
      reason: 'one Esc closed the search together with the selection',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('homeSearchInput')))
          .controller!
          .text,
      '検索',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(6);
    expect(find.byKey(const Key('homeSearchInput')), findsNothing);
    await home.close();
  });

  testWidgets('タブを切り替えて戻っても、作品一覧・共有・ゴミ箱の並び順と絞り込みを覚えている', (tester) async {
    final home = _Home(tester);
    await home.open();
    await home.addExports(const ['walk.mp4', 'run.gif']);
    await home.trashProject('ゴミの作品');

    SortModeControl sortIn(Type screen) => tester.widget<SortModeControl>(
      find.descendant(
        of: find.byType(screen),
        matching: find.byType(SortModeControl),
      ),
    );
    Finder worksSort() => find.ancestor(
      of: find.byKey(const Key('worksFavoritesOnlyFilter')),
      matching: find.byKey(const Key('homeCollectionSortHeader')),
    );
    SortModeControl sortUnder(Finder header) => tester.widget<SortModeControl>(
      find.descendant(of: header, matching: find.byType(SortModeControl)),
    );
    FilterChip chip(Key key) => tester.widget<FilterChip>(find.byKey(key));

    // 作品一覧：お気に入りだけ・名前の昇順。
    await home.showTab(1);
    await tester.tap(find.byKey(const Key('worksFavoritesOnlyFilter')));
    await home.frames(4);
    sortUnder(worksSort()).onSortByNameChanged(true);
    await home.frames(4);
    sortUnder(worksSort()).onToggleDirection();
    await home.frames(4);
    // 共有：お気に入りだけ・名前の降順。
    await home.showTab(2);
    await tester.tap(find.byKey(const Key('sharedFavoritesOnlyFilter')));
    await home.frames(4);
    sortIn(SharedScreen).onSortByNameChanged(true);
    await home.frames(4);
    // ゴミ箱：書き出した作品の種類を外す・名前の降順。
    await home.showTab(3);
    await tester.tap(
      find.byKey(ValueKey('trashKind_${TrashEntryKind.exportedWork.name}')),
    );
    await home.frames(4);
    sortIn(TrashScreen).onSortByNameChanged(true);
    await home.frames(4);

    // プロジェクトへ移ってから、それぞれのタブへ戻る。
    await home.showTab(0);
    final lost = <String>[];
    await home.showTab(1);
    if (!chip(const Key('worksFavoritesOnlyFilter')).selected) {
      lost.add('works favourites');
    }
    final works = sortUnder(worksSort());
    if (!works.sortByName || !works.sortAscending) lost.add('works sort');
    await home.showTab(0);
    await home.showTab(2);
    if (!chip(const Key('sharedFavoritesOnlyFilter')).selected) {
      lost.add('shared favourites');
    }
    final shared = sortIn(SharedScreen);
    if (!shared.sortByName || shared.sortAscending) lost.add('shared sort');
    await home.showTab(0);
    await home.showTab(3);
    if (chip(
      ValueKey('trashKind_${TrashEntryKind.exportedWork.name}'),
    ).selected) {
      lost.add('trash kind filter');
    }
    if (!sortIn(TrashScreen).sortByName) lost.add('trash sort');
    expect(lost, isEmpty, reason: 'reset by a tab switch');
    await home.close();
  });

  testWidgets('自作テーマ（暗いメニュー）のメニューの項目は、メニューの文字色で書く', (tester) async {
    final home = _Home(tester);
    await home.open();
    await home.addProject('メニューの作品');
    await home.applyTheme(_customTheme);
    final wrong = <String>[];
    Future<void> check(Finder button, String label) async {
      await tester.tap(button);
      await home.frames(10);
      final item = find.descendant(
        of: find.byWidgetPredicate((w) => w is PopupMenuItem),
        matching: find.text(label),
      );
      expect(item, findsOneWidget, reason: 'menu item "$label" not open');
      final color = _style(_paragraph(tester, item)).color;
      if (color != _customTheme.menuTextColor) wrong.add('"$label" $color');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await home.frames(10);
    }

    await check(
      find.byKey(const Key('homeCollectionViewModeMenu')),
      home.l10n.homeViewModeLarge,
    );
    await check(
      find
          .descendant(
            of: find.byType(ProjectListWidget),
            matching: find.byIcon(Icons.more_vert),
          )
          .first,
      home.l10n.projectListOpenAction,
    );
    expect(
      wrong,
      isEmpty,
      reason: 'menu items not in menuTextColor ${_customTheme.menuTextColor}',
    );
    await home.close();
  });

  testWidgets('Tabで回っても、見えない「ホームの画面」に止まらない', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(1280, 900));
    await home.addProject('Tabの作品');
    final stops = <String>[];
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await home.frames(2);
      final focus = FocusManager.instance.primaryFocus;
      if (focus?.debugLabel == 'Home') stops.add('Tab #${i + 1}');
    }
    expect(stops, isEmpty, reason: 'Tab stopped on the invisible Home node');
    await home.close();
  });

  testWidgets('一覧を下までスクロールした後のTabでも、移った先は画面に出す', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(1280, 800));
    for (var i = 0; i < 40; i++) {
      await home.addProject('Tab ${i.toString().padLeft(2, '0')}');
    }
    final list = find
        .descendant(
          of: find.byType(ProjectListWidget),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(list).position;
    position.jumpTo(position.maxScrollExtent);
    await home.frames(6);
    final hidden = <String>[];
    for (var i = 0; i < 70; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await home.frames(4);
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null || !context.mounted) continue;
      final inList = find
          .descendant(of: list, matching: find.byWidget(context.widget))
          .evaluate()
          .isNotEmpty;
      if (!inList) continue;
      final box = context.findRenderObject()! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final listBox = tester.renderObject<RenderBox>(list);
      final viewport = listBox.localToGlobal(Offset.zero) & listBox.size;
      if (rect.top < viewport.top - 0.5 ||
          rect.bottom > viewport.bottom + 0.5) {
        hidden.add(
          'Tab #${i + 1} at ${rect.top.round()}..${rect.bottom.round()}',
        );
      }
    }
    expect(
      hidden,
      isEmpty,
      reason: 'focus moved to a control scrolled out of the list viewport',
    );
    await home.close();
  });

  testWidgets('自作テーマ（暗いメニュー）のシート・ダイアログ・入力欄の文字はメニューの文字色、知らせの文字はボタンの文字色で書く', (
    tester,
  ) async {
    final home = _Home(tester);
    await home.open();
    await home.addProject('知らせの作品');
    await tester.runAsync(() => home.projects.createSharedFolder('受け取り'));
    await home.frames(4);
    await home.settleIo();
    await home.applyTheme(_customTheme);
    final ink = _customTheme.menuTextColor;
    final l10n = home.l10n;
    final wrong = <String, List<String>>{};
    void check(String what, Finder scope, {Color? inkOverride}) {
      expect(scope, findsWidgets, reason: '$what not open');
      final found = _notInInk(
        scope.first,
        inkOverride ?? ink,
        accents: {
          _customTheme.accentColor,
          _customTheme.effectiveAccentTextColor,
        },
      );
      if (found.isNotEmpty) wrong[what] = found;
    }

    // プロジェクトの「＋」のシートと、そこから開く新しいフォルダの名前。
    await tester.tap(find.byTooltip(l10n.commonAdd).last);
    await home.frames(10);
    check('+ sheet', find.byType(BottomSheet));
    await tester.tap(find.text(l10n.homeAddSheetNewFolder));
    await home.frames(10);
    await tester.enterText(find.byType(TextField).last, 'あたらしい');
    await home.frames(4);
    check('new folder dialog', find.byType(Dialog));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(10);

    // 共有のフォルダの「︙」のシート（名前の変更）と、名前の変更のダイアログ。
    await home.showTab(2);
    final folder = home.projects.sharedFolders.single;
    await tester.tap(find.byKey(ValueKey('collectionFolderMenu_${folder.id}')));
    await home.frames(10);
    check(
      'folder sheet: rename',
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.widgetWithText(ListTile, l10n.commonRename),
      ),
    );
    await tester.tap(find.text(l10n.commonRename));
    await home.frames(10);
    check('rename dialog', find.byType(Dialog));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(10);

    // メニューの色の上部バーに出る検索の入力欄。
    await home.showTab(0);
    await tester.tap(find.byKey(const Key('homeSearchButton')));
    await home.frames(10);
    check('search hint', find.byKey(const Key('homeSearchInput')));
    await tester.enterText(find.byKey(const Key('homeSearchInput')), '知らせ');
    await home.frames(6);
    check('search field', find.byKey(const Key('homeSearchInput')));
    await tester.tap(find.byKey(const Key('homeSearchCloseButton')));
    await home.frames(10);

    // カードの「︙」からゴミ箱へ移したときの知らせ。
    await tester.tap(
      find
          .descendant(
            of: find.byType(ProjectListWidget),
            matching: find.byIcon(Icons.more_vert),
          )
          .first,
    );
    await home.frames(20);
    await tester.tap(find.text(l10n.projectDetailTrashMenuItem));
    for (var i = 0; i < 20 && find.byType(SnackBar).evaluate().isEmpty; i++) {
      await home.settleIo();
      await home.frames(4);
    }
    await home.frames(10);
    // 知らせ（トースト）の下地は差し色で、文はボタンの文字色
    // （所有者の指定、2026-12-14）。メニューの文字色ではない。
    check(
      'trash notice',
      find.byType(SnackBar),
      inkOverride: _customTheme.buttonTextColor,
    );

    expect(
      wrong,
      isEmpty,
      reason:
          'text on menu surfaces not in menuTextColor $ink '
          '(the trash notice in buttonTextColor ${_customTheme.buttonTextColor})',
    );
    await home.close();
  });

  testWidgets('自作テーマ（暗いメニュー）の「ゴミ箱へ移動」は、メニューの文字色で書いて印のアイコンを付ける', (tester) async {
    final home = _Home(tester);
    await home.open(size: const Size(1280, 900));
    await home.addProject('ゴミ箱の作品');
    await home.addFolder('ゴミ箱のフォルダ');
    await home.addExports(['movie.png']);
    await tester.runAsync(() => home.projects.createSharedFolder('受け取り'));
    await home.frames(4);
    await home.settleIo();
    await home.applyTheme(_customTheme);
    final ink = _customTheme.menuTextColor;
    final l10n = home.l10n;
    final wrong = <String>[];
    Color? painted(Finder finder) => tester
        .renderObject<RenderParagraph>(
          find
              .descendant(
                of: finder,
                matching: find.byType(RichText),
                matchRoot: true,
              )
              .first,
        )
        .text
        .style
        ?.color;

    /// 開いたポップアップメニューの「ゴミ箱へ移動」の項目：文字と印の
    /// アイコンがメニューの文字色。
    Future<void> checkMenu(
      String where,
      Finder opener, {
      int buttons = kPrimaryButton,
    }) async {
      await tester.tap(opener, buttons: buttons, kind: PointerDeviceKind.mouse);
      await home.frames(20);
      final label =
          find.text(l10n.projectDetailTrashMenuItem).evaluate().isNotEmpty
          ? l10n.projectDetailTrashMenuItem
          : l10n.homeMoveToTrash;
      final item = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
      );
      expect(item, findsOneWidget, reason: '$where: "$label" not open');
      final text = painted(find.text(label));
      if (text != ink) wrong.add('$where: label $text');
      final icon = find.descendant(
        of: item,
        matching: find.byIcon(Icons.delete_outline),
      );
      if (icon.evaluate().isEmpty) {
        wrong.add('$where: no delete icon');
      } else if (painted(icon) != ink) {
        wrong.add('$where: icon ${painted(icon)}');
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await home.frames(20);
    }

    final cardMenus = find.descendant(
      of: find.byType(ProjectListWidget),
      matching: find.byIcon(Icons.more_vert),
    );
    expect(cardMenus, findsNWidgets(2), reason: 'a folder and a project');
    for (var i = 0; i < 2; i++) {
      await checkMenu('projects card #$i', cardMenus.at(i));
    }

    // 共有のフォルダの「︙」のシートと、右クリックのメニュー。
    await home.showTab(2);
    final folder = home.projects.sharedFolders.single;
    await tester.tap(find.byKey(ValueKey('collectionFolderMenu_${folder.id}')));
    await home.frames(20);
    final row = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.widgetWithText(ListTile, l10n.homeMoveToTrash),
    );
    expect(row, findsOneWidget);
    final rowText = painted(
      find.descendant(of: row, matching: find.text(l10n.homeMoveToTrash)),
    );
    if (rowText != ink) wrong.add('shared folder sheet: label $rowText');
    final rowIcon = find.descendant(
      of: row,
      matching: find.byIcon(Icons.delete_outline),
    );
    expect(rowIcon, findsOneWidget);
    // 一覧の行の印はメニューの文字色から作る補助の色（危ない操作の印も
    // 差し色にしない）。透明度だけ違ってよい。
    if (painted(rowIcon)?.withValues(alpha: 1) != ink) {
      wrong.add('shared folder sheet: icon ${painted(rowIcon)}');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.frames(20);
    await checkMenu(
      'shared folder right click',
      find.byKey(ValueKey('collectionFolder_${folder.id}')),
      buttons: kSecondaryMouseButton,
    );

    // 作品一覧（書き出したファイル）のカードの「︙」。
    await home.showTab(1);
    await checkMenu(
      'works card',
      find
          .descendant(
            of: find.byType(ExportedWorkCard),
            matching: find.byIcon(Icons.more_vert),
          )
          .first,
    );

    expect(
      wrong,
      isEmpty,
      reason: 'move-to-trash items must use the menu text colour $ink',
    );
    await home.close();
  });
}
