// 設定・ヘルプ・プレミアム・チュートリアル・素材一覧の全幅目視監査
// （320×568〜1920×1080）で見つけた不具合の回帰テスト。
//
// 1. パフォーマンス設定のUndo回数ダイアログが横向きスマホ（844×390）で
//    はみ出し、下の選択肢が切れていた（scrollableが無かった）。
// 2. 壊れた画像素材のサムネイルに例外の文がそのまま出ていた。
// 3. PC幅の設定の右側が、初期表示では題名と同名のボタンだけだった
//    （アイコンと説明が出ていなかった）。
// 4. 空の一覧の操作ボタンがPC幅で画面の端まで伸びていた
//    （フォント管理の「探してDL」が相方と釣り合わなかった）。
// 5. テーマ画面プレビューの起動画面が320×568で下の操作バーに
//    覆われていた。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/material_asset.dart' as assets;
import 'package:niarim/screens/materials/material_list_screen.dart';
import 'package:niarim/screens/settings/performance_settings_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/screens/settings/theme_preview_gallery_screen.dart';
import 'package:niarim/services/material_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/button_row_or_stack.dart';
import 'package:niarim/widgets/empty_state_placeholder.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

Future<List<SingleChildWidget>> _providers(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'first_launch': false,
    'language': 'ja',
    firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
  });
  final dir = Directory.systemTemp.createTempSync('niarim_settings_audit_');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (_) async => dir.path);
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return (await tester.runAsync(buildAppProviders))!;
}

Widget _app(List<SingleChildWidget> providers, Widget home) => MultiProvider(
  providers: providers,
  child: MaterialApp(
    locale: const Locale('ja'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

Future<void> _frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

class _BrokenMaterials extends MaterialService {
  _BrokenMaterials(this.path);
  final String path;
  @override
  List<assets.MaterialAsset> materialsOf(String projectId) => [
    assets.MaterialAsset(
      id: 'broken',
      originalFileName: 'broken.png',
      type: assets.MaterialType.image,
      sizeBytes: 4,
      addedAt: DateTime.utc(2026),
    ),
  ];
  @override
  Future<List<assets.MaterialAsset>> detectMissing(String projectId) async =>
      [];
  @override
  Future<String?> pathOf(String projectId, String materialId) async => path;
}

class _Projects extends ProjectService {
  @override
  bool isMaterialUsed(String projectId, String materialId) => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Undo回数ダイアログは844×390でもはみ出さず200回を選べる', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final providers = await _providers(tester);
    await tester.pumpWidget(_app(providers, const PerformanceSettingsScreen()));
    await _frames(tester, 16);
    final row = find.text('Undo回数');
    await tester.ensureVisible(row.first);
    await _frames(tester, 4);
    await tester.tap(row.first, warnIfMissed: false);
    await _frames(tester, 10);
    expect(tester.takeException(), isNull);
    // 一番下の選択肢までスクロールして押せる。
    final last = find.text('200回');
    await tester.scrollUntilVisible(
      last,
      60,
      scrollable: find.byType(Scrollable).last,
    );
    await _frames(tester, 4);
    expect(tester.takeException(), isNull);
    await tester.tap(last, warnIfMissed: false);
    await _frames(tester, 6);
    // ダイアログは閉じ、行の値が200回に替わる。
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('200回'), findsOneWidget);
  });

  testWidgets('壊れた画像素材のサムネイルは例外の文でなくアイコン', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('niarim_broken_mat_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/broken.png')
      ..writeAsBytesSync([137, 80, 78, 71]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MaterialService>.value(
            value: _BrokenMaterials(file.path),
          ),
          ChangeNotifierProvider<ProjectService>(create: (_) => _Projects()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
        ],
        child: const MaterialApp(
          locale: Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MaterialListScreen(projectId: 'p'),
        ),
      ),
    );
    await _frames(tester, 16);
    // 画像の読み込み失敗は実非同期で届くので、届くまで待つ。
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byIcon(Icons.image_outlined).evaluate().isNotEmpty) break;
    }
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });

  testWidgets('PC幅の設定の右側は初期表示でもアイコンと説明が出る', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final providers = await _providers(tester);
    await tester.pumpWidget(_app(providers, const SettingsScreen()));
    await _frames(tester, 16);
    expect(tester.takeException(), isNull);
    // 説明は左の一覧の行と右側の両方に出る。
    expect(find.text('FPS・言語・描画領域'), findsNWidgets(2));
    final button = find.byKey(const Key('settingsDetailOpenButton'));
    expect(button, findsOneWidget);
    // 右側のアイコンはボタンの上にある（左の一覧のアイコンとは別）。
    final buttonTop = tester.getTopLeft(button).dy;
    final iconsAbove = find
        .byIcon(Icons.settings)
        .evaluate()
        .where((e) => tester.getTopLeft(find.byWidget(e.widget)).dy < buttonTop)
        .length;
    expect(iconsAbove, greaterThanOrEqualTo(2));
  });

  testWidgets('空の一覧の操作ボタンはPC幅でも文の幅まで', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyStatePlaceholder(
            icon: Icons.font_download_outlined,
            title: 'フォントがありません',
            hint: '「探してDL」または「読み込み」タブから追加できます',
            action: ButtonRowOrStack(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () {},
                  icon: const Icon(Icons.travel_explore_outlined),
                  label: const Text('探してDL'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('読み込み'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final row = find.byType(ButtonRowOrStack);
    expect(tester.getSize(row).width, lessThanOrEqualTo(432));
    // 中央にそろう。
    expect(tester.getCenter(row).dx, closeTo(720, 1));
  });

  testWidgets('テーマプレビューの起動画面は320×568で操作バーに覆われない', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final providers = await _providers(tester);
    await tester.pumpWidget(_app(providers, const ThemePreviewGalleryScreen()));
    await _frames(tester, 16);
    expect(tester.takeException(), isNull);
    final create = find.text('作品をつくる');
    expect(create, findsOneWidget);
    // 操作バー（下から約60px）より上で終わる。
    expect(tester.getBottomLeft(create).dy, lessThan(568 - 60));
  });
}
