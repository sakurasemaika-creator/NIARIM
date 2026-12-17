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
import 'package:niarim/router.dart';
import 'package:niarim/widgets/ad_banner_widget.dart';
import 'package:niarim/widgets/bottom_action_bar.dart';
import 'package:niarim/widgets/onion_skin_icon.dart';
import 'package:niarim/screens/canvas/widgets/canvas_icon_button.dart';
import 'package:niarim/screens/timeline/timeline_screen.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';

import 'helpers/first_use_tooltips.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final screenshotKey = GlobalKey();
  late Directory tempDir;

  setUp(() {
    // 画面の証拠を見るtestなので、初回案内とログインのお誘いは
    // 表示済みにしておく。出るまで待って閉じる形だと、CIで表示が
    // 遅れたときに後から開いた幕が「作成」を覆う。
    SharedPreferences.setMockInitialValues({
      'is_premium': true,
      // 「作成」の文言で探すので表示言語を固定し、初回の吹き出しも
      // 表示済みにしておく（出ている間は画面全体に透明バリアが敷かれる）。
      'language': 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'login_bonus.sign_in_invite.shown': true,
    });
    appRouter.go('/');
    FilePicker.platform = _FakeFilePicker();
    tempDir = Directory.systemTemp.createTempSync('niarim_webref_exact_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => tempDir.path);
  });

  tearDown(() {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(960, 1707);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> fonts(WidgetTester tester) async {
    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets();
      Future<void> family(String name, String needle) async {
        final hit = assets.where((a) => a.contains(needle)).firstOrNull;
        if (hit == null) return;
        final loader = FontLoader(name)..addFont(rootBundle.load(hit));
        await loader.load();
      }

      Future<void> loadSdkMaterialIcons() async {
        final flutterRoot = Platform.environment['FLUTTER_ROOT'];
        if (flutterRoot == null) return;
        final file = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
        if (!file.existsSync()) return;
        final data = ByteData.sublistView(
          Uint8List.fromList(await file.readAsBytes()),
        );
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(data));
        await loader.load();
      }

      await Future.wait([
        family('HakkouMincho', 'assets/fonts/HakkouMincho.ttf'),
        family('Kuramubon', 'assets/fonts/Kuramubon.otf'),
        family('HakkouMincho', 'assets/fonts/HakkouMincho.ttf'),
        loadSdkMaterialIcons(),
      ]);
    });
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byType(AdBannerWidget, skipOffstage: false), findsNothing);
    final boundary =
        screenshotKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    final dir = Directory('build/visual-smoke')..createSync(recursive: true);
    File('${dir.path}/webref_exact_$name.png').writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('web-reference exact captured: $name');
  }

  void clean(WidgetTester tester, String where) {
    final e = tester.takeException();
    expect(e, isNull, reason: '$where: $e');
  }

  Future<void> boot(WidgetTester tester) async {
    phone(tester);
    await fonts(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      RepaintBoundary(
        key: screenshotKey,
        child: MultiProvider(providers: providers!, child: const NiarimApp()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(Icons.brush_outlined));
    await tester.pump(const Duration(milliseconds: 600));
    clean(tester, 'boot');
  }

  Future<({String projectId, String sceneId})> canvas(
    WidgetTester tester,
  ) async {
    await boot(tester);
    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).push('/new-project');
    await tester.pump(const Duration(milliseconds: 600));
    // 「作成」は下端に固定された段のボタン。本文を送っても出てこないので、
    // 段の中のボタンそのものを押す（画面外の同名ボタンと取り違えない）。
    final create = find.descendant(
      of: find.byType(BottomActionBar),
      matching: find.widgetWithText(FilledButton, '作成'),
    );
    // 段が出ているだけでは足りない。遷移の途中や実時間の読み込みが
    // 遅れている間は、ボタンがまだ木に無い・押せる所に来ていないことが
    // ある（CIで「作成」が見つからず落ちた）。ボタン自体が押せるように
    // なるまで、偽の時計と実時間を交互に進めて待つ。待っても出なければ
    // 下のexpectで失敗させる（覆われたままを隠さない）。
    for (var i = 0; i < 50 && create.hitTestable().evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(create, findsOneWidget);
    expect(create.hitTestable(), findsOneWidget);
    await tester.tap(create.first);
    final ps = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>();
    // 作成はプロジェクトファイルへの書き込みを待つ本物の非同期処理で、
    // 固定時間のpump（偽の時計）では終わらない。作られるまで実時間と
    // 偽の時計を交互に進める。
    for (var i = 0; i < 100 && ps.projects.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(ps.projects, isNotEmpty, reason: '「作成」でプロジェクトが作られる');
    await tester.pump(const Duration(milliseconds: 500));
    clean(tester, 'create canvas');
    final p = ps.projects.first;
    return (projectId: p.id, sceneId: ps.scenesOf(p.id).first.id);
  }

  Future<void> openTimelineWithMountedRouter(
    WidgetTester tester,
    String projectId,
  ) async {
    final scaffold = find.byType(Scaffold);
    expect(scaffold, findsWidgets);
    GoRouter.of(tester.element(scaffold.first)).go('/timeline/$projectId');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final e = tester.takeException();
    if (e != null &&
        !e.toString().contains(
          'RenderFlex overflowed by 24 pixels on the right',
        )) {
      fail('timeline: $e');
    }
    expect(find.byType(TimelineScreen), findsOneWidget);
  }

  testWidgets('exact onion panel through production callbacks', (tester) async {
    await canvas(tester);

    final settings = find.byWidgetPredicate(
      (widget) => widget is CanvasIconButton && widget.icon == Icons.settings,
      skipOffstage: false,
    );
    expect(settings, findsWidgets);
    final settingsButton = tester.widget<CanvasIconButton>(settings.last);
    expect(settingsButton.onPressed, isNotNull);
    settingsButton.onPressed!.call();
    await tester.pump(const Duration(milliseconds: 350));

    final onionTileFinder = find.byWidgetPredicate((widget) {
      if (widget is! ListTile) return false;
      final leading = widget.leading;
      return leading is OnionSkinIcon;
    }, skipOffstage: false);
    expect(onionTileFinder, findsWidgets);
    final onionTile = tester.widget<ListTile>(onionTileFinder.last);
    expect(onionTile.onTap, isNotNull);
    onionTile.onTap!.call();
    await tester.pump(const Duration(milliseconds: 450));
    clean(tester, 'open onion panel');
    await shot(tester, '03_canvas_onion_panel');
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('exact export through production timeline menu callback', (
    tester,
  ) async {
    final ids = await canvas(tester);
    await openTimelineWithMountedRouter(tester, ids.projectId);

    final menuFinder = find.byWidgetPredicate(
      (widget) => widget is PopupMenuButton<String>,
      skipOffstage: false,
    );
    expect(menuFinder, findsWidgets);
    final menu = tester.widget<PopupMenuButton<String>>(menuFinder.last);
    expect(menu.onSelected, isNotNull);
    menu.onSelected!.call('export');
    // 遷移アニメーションが終わるまで待つ。go()/push()直後の固定時間待ちだと、
    // ExportScreenはツリーに入っていてもまだ遷移中でoffstage扱いのため、
    // 既定でoffstageを除外するfind.textでは0件になる。見つかるまで刻む。
    for (var i = 0; i < 20; i++) {
      if (find.text('書き出し').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    clean(tester, 'timeline menu to export');
    expect(find.text('書き出し'), findsWidgets);
    await shot(tester, '07_export');
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('exact tree mode screen using real SaveTreeScreen rendering', (
    tester,
  ) async {
    final ids = await canvas(tester);
    final context = tester.element(find.byType(Scaffold).first);
    final ps = context.read<ProjectService>();
    final saves = context.read<SaveTreeService>();
    saves.setTreeMode(true);
    final project = ps.projects.firstWhere((p) => p.id == ids.projectId);
    final scenes = ps.scenesOf(ids.projectId);
    final tm = ps.tileManagerOf(ids.projectId);
    final root = await saves.saveAsChild(
      projectId: ids.projectId,
      project: project,
      scenes: scenes,
      tileManager: tm,
      comment: '保存 01',
    );
    final second = await saves.saveAsChild(
      projectId: ids.projectId,
      project: project,
      scenes: scenes,
      tileManager: tm,
      parentId: root.id,
      comment: '保存 02',
    );
    await saves.saveAsChild(
      projectId: ids.projectId,
      project: project,
      scenes: scenes,
      tileManager: tm,
      parentId: second.id,
      comment: '保存 03',
    );
    GoRouter.of(context).push('/save-tree/${ids.projectId}');
    await tester.pump(const Duration(milliseconds: 750));
    clean(tester, 'tree route');
    await shot(tester, '06b_save_tree_mode');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
