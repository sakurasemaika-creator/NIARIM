// スマホのキャンバスで選択ツールの窓が出ている間はツールバーが畳まれる。
// 窓の見出しに選択の種類（矩形・投げ縄・自動選択）を示すボタンがあり、そこで
// 種類を選び替えられることを見張る。以前の窓には種類が出ず、ツールバーの
// 矩形の印のボタンを押しても投げ縄で囲み始め、替えるには窓を閉じて（選択範囲も
// 終わる）ツールバーのボタンを長押しするしかなかった。あわせて、ペンを使って
// いる間に選択のボタンを長押ししたとき、押すと選ぶ種類が選んだ行になること。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final appDocs = Directory(
    '${Directory.systemTemp.path}/niarim_selection_shape_menu_docs',
  );
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    appDocs.createSync(recursive: true);
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (call) async => appDocs.path,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (appDocs.existsSync()) appDocs.deleteSync(recursive: true);
  });

  testWidgets('選択ツールの窓の見出しで選択の種類が分かり、選び替えられる', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadAppFonts(tester);

    final providers = (await tester.runAsync(buildAppProviders))!;
    ProjectService? ps;
    StateSetter? rebuildHost;
    String? projectId;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatefulBuilder(
              builder: (context, setState) {
                ps ??= context.read<ProjectService>();
                rebuildHost = setState;
                if (projectId == null) return const SizedBox.expand();
                return CanvasScreen(projectId: projectId);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final project = (await tester.runAsync(
      () => ps!.createProject(
        name: 'selection-shape-menu',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 320,
      ),
    ))!;
    projectId = project.id;
    rebuildHost!(() {});
    await tester.pump(const Duration(milliseconds: 1400));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(ToolbarWidget)),
    )!;
    final selectButton = find.descendant(
      of: find.byType(ToolbarWidget),
      matching: find.byTooltip(l10n.toolbarSelectTooltip),
    );
    DrawingTool canvasTool() =>
        tester.widget<CanvasArea>(find.byType(CanvasArea)).currentTool;

    ListTile sheetRow(String title) => tester.widget<ListTile>(
      find.ancestor(of: find.text(title), matching: find.byType(ListTile)),
    );

    Future<void> longPressSelectButton() async {
      await tester.ensureVisible(selectButton.first);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.longPress(selectButton.first);
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> closeSheet() async {
      Navigator.of(tester.element(find.text(l10n.toolbarSelectRect))).pop();
      await tester.pump(const Duration(milliseconds: 400));
    }

    // ペンを使っている間の長押し：押すと選ぶ種類（最初は投げ縄）が選んだ行。
    expect(canvasTool(), DrawingTool.pen);
    await longPressSelectButton();
    expect(sheetRow(l10n.toolbarSelectLasso).selected, isTrue);
    expect(sheetRow(l10n.toolbarSelectRect).selected, isFalse);
    await closeSheet();

    // 押すと投げ縄で始まり、窓の見出しに投げ縄の印のボタンが出る。
    await tester.tap(selectButton.first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(canvasTool(), DrawingTool.selectLasso);
    final shapeMenu = find.byKey(const ValueKey('selection-shape-menu'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('selection-focus-menu')),
        matching: shapeMenu,
      ),
      findsOneWidget,
      reason: 'the selection window shows the selection type in its header',
    );
    expect(
      find.byKey(const ValueKey('selection-shape-menu-selectLasso')),
      findsOneWidget,
    );
    expect(
      tester.widget<PopupMenuButton<DrawingTool>>(shapeMenu).tooltip,
      l10n.canvasSelectionShapeTooltip(l10n.toolbarSelectLasso),
    );

    // 見出しのボタンから矩形へ替える（窓は閉じない）。
    await tester.tap(shapeMenu);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    for (final key in ['selectRect', 'selectLasso', 'selectMagicWand']) {
      expect(find.byKey(ValueKey('selection-shape-$key')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('selection-shape-selectRect')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(canvasTool(), DrawingTool.selectRect);
    expect(
      find.byKey(const ValueKey('selection-focus-menu')),
      findsOneWidget,
      reason: 'choosing the type keeps the selection window open',
    );
    expect(
      find.byKey(const ValueKey('selection-shape-menu-selectRect')),
      findsOneWidget,
    );

    // 自動選択にも替えられる。
    await tester.tap(shapeMenu);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(
      find.byKey(const ValueKey('selection-shape-selectMagicWand')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(canvasTool(), DrawingTool.selectMagicWand);
    expect(
      find.byKey(const ValueKey('selection-shape-menu-selectMagicWand')),
      findsOneWidget,
    );

    // 窓を閉じてペンに戻った後、長押しの一覧は最後に選んだ種類が選んだ行。
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-close')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(canvasTool(), isNot(DrawingTool.selectMagicWand));
    await longPressSelectButton();
    expect(sheetRow(l10n.toolbarSelectMagicWand).selected, isTrue);
    expect(sheetRow(l10n.toolbarSelectLasso).selected, isFalse);
    await closeSheet();

    // 自由変形・メッシュ変形の窓には種類のボタンを出さない。
    await tester.tap(selectButton.first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(canvasTool(), DrawingTool.selectMagicWand);
    await tester.tap(find.text(l10n.canvasSelectionMeshTransform));
    await tester.pump(const Duration(milliseconds: 400));
    if (canvasTool() == DrawingTool.meshTransform) {
      expect(shapeMenu, findsNothing);
    }
  });
}
