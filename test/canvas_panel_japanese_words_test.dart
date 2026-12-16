// キャンバスのパネル・設定/編集メニュー・アイコンの説明の知らせの日本語が、
// 語の途中・小さいかな・長音符で行を変えず、欄の名前が「…」で切れないことを、
// 本物のキャンバスの画面（スマホ320×640・412×915、文字1倍・2倍）で確かめる。
//
// 日本語は字と字の間のどこでも行を変えるので、文字2倍で「現在の色をパレ /
// ットに追加」「三面図・資料画像をフローテ / ィング表示」「早替えツール設 /
// 定」「オニオンス / キン」「ペン（長押しでサブツ / ール）」と折れ、色選択の
// 「パレット」は横の3つの操作に押されて「パレ…」と切れた。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/color_picker_panel.dart';
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/screens/canvas/widgets/quick_tool_panel.dart';
import 'package:niarim/screens/canvas/widgets/reference_window.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/export/export_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/settings/pen_settings_screen.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/utils/line_break.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/widgets/onion_skin_icon.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';

/// [scope]の中の、画面に描かれた段落の問題（語の途中の折れ・行頭の禁則・
/// 長音符と小さいかなの行頭・切れた文）。
List<String> _problems(WidgetTester tester, Finder scope, String where) {
  final out = <String>[];
  if (scope.evaluate().isEmpty) return ['$where: not shown'];
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  for (final element
      in find
          .descendant(of: scope, matching: find.byType(RichText))
          .evaluate()) {
    final p = element.renderObject;
    if (p is! RenderParagraph || !p.attached || !p.hasSize) continue;
    if (p.text.style?.fontFamily == 'MaterialIcons') continue;
    final at = p.localToGlobal(Offset.zero);
    if (at.dy > screen.height || at.dy + p.size.height < 0) continue;
    final lines = ParagraphLines(p);
    final text = lines.visible;
    if (p.didExceedMaxLines) out.add('$where: cut "$text"');
    var from = 0;
    for (final word in japaneseWordParts(text)) {
      final i = text.indexOf(word, from);
      if (i < 0) continue;
      from = i + word.length;
      if (lines.breaksWithin(i, i + word.length).isEmpty) continue;
      final width = p
          .getBoxesForSelection(lines.sourceSelection(i, i + word.length))
          .fold<double>(0, (s, b) => s + b.right - b.left);
      if (width > p.constraints.maxWidth + 0.5) {
        // 1行に入らない語は、入るかたまり（助詞の後・漢字とひらがなの間で
        // 分けたもの）の途中では折らない。
        var pf = i;
        for (final piece in japaneseWordPieces(word)) {
          final j = text.indexOf(piece, pf);
          if (j < 0) continue;
          pf = j + piece.length;
          if (lines.breaksWithin(j, j + piece.length).isEmpty) continue;
          final pw = p
              .getBoxesForSelection(lines.sourceSelection(j, j + piece.length))
              .fold<double>(0, (s, b) => s + b.right - b.left);
          if (pw > p.constraints.maxWidth + 0.5) continue;
          out.add(
            '$where: 「$piece」 of 「$word」 split in '
            '${lines.lines.join(' / ')}',
          );
        }
        continue;
      }
      out.add('$where: 「$word」 split in ${lines.lines.join(' / ')}');
    }
    final shown = lines.lines;
    for (var i = 1; i < shown.length; i++) {
      final head = shown[i].trimLeft();
      if (head.isNotEmpty && isNoLineStartCharacter(head[0])) {
        out.add('$where: line starts with 「${head[0]}」: ${shown.join(' / ')}');
      }
    }
    for (final v in lines.lineEdgeViolations()) {
      out.add('$where: $v');
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  var fontsLoaded = false;

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder inToolbar(IconData icon) => find.descendant(
    of: find.byType(ToolbarWidget),
    matching: find.byIcon(icon),
  );

  Future<void> reveal(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 120));
  }

  Future<void> closePanels(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      final close = find
          .byWidgetPredicate(
            (w) =>
                w is IconButton &&
                w.icon is Icon &&
                (w.icon as Icon).icon == Icons.close,
          )
          .hitTestable();
      if (close.evaluate().isEmpty) break;
      await tester.tap(close.first, warnIfMissed: false);
      await settle(tester, 3);
    }
  }

  for (final size in const [Size(320, 640), Size(412, 915)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('canvas panels keep Japanese words whole '
          '(${size.width.toInt()}×${size.height.toInt()}, ×$scale)', (
        tester,
      ) async {
        final tempDir = Directory.systemTemp.createTempSync('niarim_cpjw_');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              pathChannel,
              (call) async => tempDir.path,
            );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(pathChannel, null);
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });
        appRouter.go('/home');
        SharedPreferences.setMockInitialValues({
          firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          'first_launch': false,
          'language': 'ja',
          'force_pc_mode': 0,
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        if (!fontsLoaded) {
          await loadAppFonts(tester);
          fontsLoaded = true;
        }
        final providers = (await tester.runAsync(buildAppProviders))!;
        await tester.pumpWidget(
          MultiProvider(providers: providers, child: const NiarimApp()),
        );
        await settle(tester, 4);
        final service = tester
            .element(find.byType(HomeScreen))
            .read<ProjectService>();
        late String id;
        await tester.runAsync(() async {
          final p = await service.createProject(
            name: 'words',
            fps: 8,
            durationSeconds: 1,
            backgroundColor: 0xFFFFFFFF,
            exportWidth: 480,
            exportHeight: 270,
          );
          id = p.id;
        });
        appRouter.push('/canvas/$id');
        await settle(tester, 10);
        final problems = <String>[];

        // 色選択（下までスクロールしてパレットの欄まで）。
        final swatch = find.byKey(const ValueKey('canvasColorSwatch'));
        await reveal(tester, swatch);
        await tester.tap(swatch);
        await settle(tester, 4);
        final picker = find.byType(ColorPickerPanel);
        final pickerScroll = find.descendant(
          of: picker,
          matching: find.byType(Scrollable),
        );
        await tester.drag(pickerScroll.first, const Offset(0, -2000));
        await settle(tester, 3);
        problems.addAll(_problems(tester, picker, 'colour'));
        await closePanels(tester);

        // 早替えツール（ループの印の長押し）。
        final quick = inToolbar(Icons.loop);
        await reveal(tester, quick);
        await tester.longPress(quick.first);
        await settle(tester, 4);
        problems.addAll(
          _problems(tester, find.byType(QuickToolPanel), 'quick tools'),
        );
        await closePanels(tester);

        // ペンの長押しで出る説明の知らせ。
        final pen = inToolbar(Icons.brush);
        await reveal(tester, pen);
        await tester.longPress(pen.first);
        await settle(tester, 3);
        problems.addAll(_problems(tester, find.byType(SnackBar), 'pen toast'));
        await closePanels(tester);
        await settle(tester, 30);

        // 設定/編集メニュー（上と下）。
        await tester.tap(find.byIcon(Icons.settings).hitTestable().first);
        await settle(tester, 4);
        final sheet = find.byType(BottomSheet);
        problems.addAll(_problems(tester, sheet, 'menu'));
        await tester.drag(
          find.descendant(of: sheet, matching: find.byType(Scrollable)).first,
          const Offset(0, -3000),
        );
        await settle(tester, 3);
        problems.addAll(_problems(tester, sheet, 'menu bottom'));
        await tester.drag(
          find.descendant(of: sheet, matching: find.byType(Scrollable)).first,
          const Offset(0, 3000),
        );
        await settle(tester, 3);

        // オニオンスキン（メニューから）。
        final onion = find.descendant(
          of: sheet,
          matching: find.byType(OnionSkinIcon),
        );
        await tester.ensureVisible(onion.first);
        await tester.tap(onion.first);
        await settle(tester, 6);
        problems.addAll(
          _problems(tester, find.byType(OnionSkinPanel), 'onion skin'),
        );
        await closePanels(tester);

        expect(problems, isEmpty, reason: problems.join('\n'));
        expect(tester.takeException(), isNull);
      }, timeout: const Timeout(Duration(minutes: 6)));
    }
  }

  // 全部を送って見る：[scope]の問題を集め、中のスクロールを下へ送るたびに
  // また集める。
  Future<List<String>> scrolledProblems(
    WidgetTester tester,
    Finder scope,
    String where,
  ) async {
    final out = _problems(tester, scope, where);
    final scroll = find.descendant(
      of: scope,
      matching: find.byType(Scrollable),
    );
    if (scroll.evaluate().isEmpty) return out;
    final position = tester.state<ScrollableState>(scroll.first).position;
    for (var i = 0; i < 10; i++) {
      final before = position.pixels;
      await tester.drag(scroll.first, const Offset(0, -240));
      await settle(tester, 2);
      if (position.pixels == before) break;
      out.addAll(
        _problems(tester, scope, '$where (+${position.pixels.round()})'),
      );
    }
    return out;
  }

  Future<String> openCanvas(
    WidgetTester tester,
    Size size,
    double scale,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('niarim_cpjw_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => tempDir.path);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': 'ja',
      'force_pc_mode': 0,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (!fontsLoaded) {
      await loadAppFonts(tester);
      fontsLoaded = true;
    }
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(tester, 4);
    final service = tester
        .element(find.byType(HomeScreen))
        .read<ProjectService>();
    late String id;
    await tester.runAsync(() async {
      final p = await service.createProject(
        name: 'words',
        fps: 8,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 480,
        exportHeight: 270,
      );
      id = p.id;
    });
    appRouter.push('/canvas/$id');
    await settle(tester, 10);
    return id;
  }

  // シート・ダイアログ・キャンバスとタイムラインから開く画面（2026-12-02）。
  // 直す前は、レイヤーの詳細のシートの「アニメーション（キーフレー / ム）」
  // 「色 / はそのまま」、筆圧カーブ・手ぶれ補正の「ジェスチャーは引き続 /
  // き使用できます。」、書き出しの「コマを繰り返した / り」、キャンバスサイズ
  // 変更の「四隅をドラッグし / て」、自動操作のプレミアムの案内の「実行 / は」
  // と折れ、資料ウィンドウの名前は「資料ウィン…」と切れた。
  for (final size in const [Size(320, 640), Size(412, 915)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('canvas and timeline sheets keep Japanese words whole '
          '(${size.width.toInt()}×${size.height.toInt()}, ×$scale)', (
        tester,
      ) async {
        final id = await openCanvas(tester, size, scale);
        final problems = <String>[];
        Future<void> leaveTo(Type screen) async {
          bool onTop() => ModalRoute.of(
            tester.element(find.byType(screen, skipOffstage: false).first),
          )!.isCurrent;
          for (var i = 0; i < 4 && !onTop(); i++) {
            await tester.binding.handlePopRoute();
            await settle(tester, 3);
          }
        }

        Future<void> menuItem(String label) async {
          await tester.tap(find.byIcon(Icons.settings).hitTestable().first);
          await settle(tester, 4);
          final entry = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(label),
          );
          await tester.ensureVisible(entry);
          await tester.pump();
          await tester.tap(entry);
          await settle(tester, 8);
        }

        // レイヤーの詳細のシート（行の︙）。
        final layers = inToolbar(Icons.layers);
        await reveal(tester, layers);
        await tester.tap(layers.first);
        await settle(tester, 4);
        final rowMenu = find.descendant(
          of: find.byType(LayerPanel),
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'canvasLayerMenu_',
                ),
          ),
        );
        await tester.tap(rowMenu.first);
        await settle(tester, 4);
        problems.addAll(
          await scrolledProblems(
            tester,
            find.byType(BottomSheet),
            'layer options',
          ),
        );
        await tester.binding.handlePopRoute();
        await settle(tester, 3);
        await closePanels(tester);

        // 筆圧カーブ・手ぶれ補正（設定/編集メニューから）。
        await menuItem('筆圧カーブ・手ぶれ補正');
        problems.addAll(
          await scrolledProblems(
            tester,
            find.byType(PenSettingsScreen),
            'pen settings',
          ),
        );
        await leaveTo(CanvasScreen);

        // 資料ウィンドウ（名前を「…」で切らない）。
        await menuItem('資料ウィンドウ');
        problems.addAll(
          _problems(tester, find.byType(ReferenceWindow), 'reference window'),
        );

        // タイムライン：︙のキャンバスサイズ変更・自動操作・書き出し。
        appRouter.go('/timeline/$id');
        await settle(tester, 12);
        final more = find.byKey(const ValueKey('timelineMoreMenu'));
        for (final (label, scope) in [
          ('キャンバスサイズ変更', find.byType(AlertDialog)),
          // プレミアムでなければプレミアムの案内（ダイアログ）。
          (
            '自動操作',
            find.byWidgetPredicate(
              (w) => w is Dialog || w is AlertDialog || w is BottomSheet,
            ),
          ),
          ('書き出し', find.byType(ExportScreen)),
        ]) {
          await tester.tap(more.hitTestable().first);
          await settle(tester, 3);
          await tester.tap(find.text(label).hitTestable().last);
          await settle(tester, 8);
          problems.addAll(await scrolledProblems(tester, scope, label));
          await leaveTo(TimelineScreen);
        }

        expect(problems, isEmpty, reason: problems.join('\n'));
        expect(tester.takeException(), isNull);
      }, timeout: const Timeout(Duration(minutes: 6)));
    }
  }
}
