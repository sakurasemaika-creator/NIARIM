import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/router.dart';
import 'package:niarim/widgets/sort_mode_control.dart';
import 'package:niarim/widgets/app_tutorial.dart';

import 'helpers/load_app_fonts.dart';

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
  }) async => null;
}

/// 主要画面を「一般的な小型Android端末相当の320論理px幅」で実際に描画し、
/// 操作の直前・直後をPNGとして build/visual-smoke/ に保存する。
///
/// 既存app_smoke_test.dartは例外検出を主目的としており、テスト画面幅が
/// 1080論理pxだったため、実機の狭いAppBarでのみ発生するRenderFlex overflowを
/// 見逃す余地があった。このテストは狭幅でのレイアウト崩れ検出と、CIでの
/// 人間によるスクリーンショット確認を補完する。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final screenshotKey = GlobalKey();
  late Directory tempDir;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      // 初回の案内のあとのログインのお誘いは、この見張りの対象ではない
      // （案内を閉じたあとに出て、ホームの操作を覆ってしまう）。見たことに
      // して、ホームの操作そのものを確かめる。
      'login_bonus.sign_in_invite.shown': true,
    });
    appRouter.go('/');
    FilePicker.platform = _FakeFilePicker();

    tempDir = Directory.systemTemp.createTempSync('niarim_visual_smoke_');
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => tempDir.path);
  });

  tearDown(() {
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void useCompactPhoneSize(WidgetTester tester) {
    // 960 / DPR 3 = 320 logical px, 2160 / DPR 3 = 720 logical px.
    // 320px幅でもAppBarが崩れないことを明示的に確認する。
    tester.view.physicalSize = const Size(960, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await tester.pump(const Duration(milliseconds: 120));
    final renderObject =
        screenshotKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await renderObject.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final dir = Directory('build/visual-smoke');
    dir.createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('visual-smoke captured: $name');
  }

  void expectNoFlutterException(WidgetTester tester, String operation) {
    final exception = tester.takeException();
    expect(exception, isNull, reason: '$operation でFlutter例外/overflow');
  }

  Future<void> boot(WidgetTester tester) async {
    useCompactPhoneSize(tester);
    await loadAppFonts(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotKey,
        child: MultiProvider(providers: providers!, child: const NiarimApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expectNoFlutterException(tester, '起動画面表示');
    await capture(tester, '01_splash');
  }

  Future<void> goHome(WidgetTester tester) async {
    final create = find.byIcon(Icons.brush_outlined);
    expect(create, findsOneWidget);
    await tester.tap(create);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expectNoFlutterException(tester, '作品をつくる→ホーム');

    final dialog = find.byType(AppTutorial);
    expect(dialog, findsOneWidget);
    final firstLaunch = find.byKey(const Key('tutorialSkip'));
    await capture(tester, '02_first_launch_dialog');
    await tester.tap(firstLaunch);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expectNoFlutterException(tester, '初回案内を閉じる');
    await capture(tester, '03_home_default');
  }

  testWidgets('320px幅の主要ホーム操作をスクリーンショット付きで巡回しoverflowしない', (tester) async {
    await boot(tester);
    await goHome(tester);

    final sortControl = find.byType(SortModeControl);
    final l10n = AppLocalizations.of(tester.element(sortControl))!;
    final sortPopup = find.descendant(
      of: sortControl,
      matching: find.byTooltip(l10n.homeSortFieldUpdated),
    );
    expect(sortPopup, findsOneWidget);
    expect(tester.widget<SortModeControl>(sortControl).sortAscending, isFalse);
    final directionButton = find.byTooltip(l10n.homeSortDirectionDescTooltip);
    if (directionButton.evaluate().isNotEmpty) {
      await tester.tap(directionButton.hitTestable());
    } else {
      await tester.tap(sortPopup.hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(l10n.homeSortDirectionDescTooltip).hitTestable(),
      );
    }
    await tester.pumpAndSettle();
    expectNoFlutterException(tester, '昇順/降順切り替え');
    expect(tester.widget<SortModeControl>(sortControl).sortAscending, isTrue);
    await capture(tester, '04_home_sort_ascending');

    await tester.tap(sortPopup);
    await tester.pumpAndSettle();
    expectNoFlutterException(tester, '並び替え基準メニュー表示');
    await capture(tester, '05_home_sort_menu_open');

    final nameItem = find.text(l10n.homeSortFieldName).hitTestable();
    expect(nameItem, findsOneWidget);
    await tester.tap(nameItem);
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '名前順へ変更');
    expect(tester.widget<SortModeControl>(sortControl).sortByName, isTrue);
    await capture(tester, '06_home_sort_by_name');

    // ボタンのアイコンは今の表示サイズを表すので、読み上げ名で探す。
    final viewMode = find.byTooltip(l10n.homeViewModeTooltip);
    expect(viewMode, findsOneWidget);
    await tester.tap(viewMode);
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '表示サイズメニュー表示');
    await capture(tester, '07_home_view_mode_menu');
    await tester.tapAt(const Offset(8, 220));
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '表示サイズメニューを閉じる');

    final search = find.byIcon(Icons.search);
    expect(search, findsOneWidget);
    await tester.tap(search);
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '検索モード開始');
    await capture(tester, '08_home_search_empty');
    await tester.enterText(
      find.byType(TextField).first,
      '非常に長い検索キーワードを入力してもレイアウトが壊れない確認用テキスト',
    );
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '検索文字入力');
    await capture(tester, '09_home_search_long_text');

    // 一致する作品が無いときは、空の表示にも「検索をやめる」がある。
    final closeSearch = find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.close),
    );
    expect(closeSearch, findsOneWidget);
    await tester.tap(closeSearch);
    await tester.pump(const Duration(milliseconds: 250));
    expectNoFlutterException(tester, '検索モード終了');

    final menu = find.byIcon(Icons.menu);
    expect(menu, findsOneWidget);
    await tester.tap(menu);
    await tester.pump(const Duration(milliseconds: 500));
    expectNoFlutterException(tester, 'ホームドロワー表示');
    await capture(tester, '10_home_drawer');
    // Drawer自身のBuildContextから親Scaffoldを取得する。画面内の
    // Scaffold.firstを使うとDrawer内部などの入れ子Scaffoldを掴む余地が
    // あるため、HomeScreenのScaffoldを一意に特定できる経路を使う。
    final drawer = find.byType(Drawer);
    expect(drawer, findsOneWidget);
    final homeScaffold = Scaffold.of(tester.element(drawer));
    expect(homeScaffold.isEndDrawerOpen, isTrue);
    homeScaffold.closeEndDrawer();
    await tester.pumpAndSettle();
    expect(find.byType(Drawer).hitTestable(), findsNothing);
    expect(homeScaffold.isEndDrawerOpen, isFalse);
    expectNoFlutterException(tester, 'ホームドロワーを閉じる');

    final worksTab = find.byKey(const ValueKey('home_tab_1')).hitTestable();
    expect(worksTab, findsOneWidget);
    await tester.tap(worksTab);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expectNoFlutterException(tester, '作品一覧タブ切り替え');
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('home_tab_1')))
          .properties
          .selected,
      isTrue,
    );
    await capture(tester, '11_home_works_tab');

    final scaffoldContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(scaffoldContext).push('/new-project');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expectNoFlutterException(tester, '新規プロジェクト画面表示');
    await capture(tester, '12_new_project');

    final currentScaffold = tester.element(find.byType(Scaffold).first);
    GoRouter.of(currentScaffold).go('/settings');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expectNoFlutterException(tester, '設定一覧画面表示');
    await capture(tester, '13_settings');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
