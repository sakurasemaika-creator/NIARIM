// 自動塗り設定の共有カード導線の実画面キャプチャ（2026-12-25確認用）。
// 一覧の三点メニュー展開時と、詳細画面AppBarの共有ボタンを撮る。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/project_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  testWidgets('capture autofill share card entry points', (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    await loadAppFonts(tester);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(720, 1520);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final boundary = GlobalKey();
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                RepaintBoundary(key: boundary, child: child),
            home: const AutofillPresetScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AutofillPresetScreen));
    await context.read<AutofillPresetService>().addPreset(
      const AutofillPreset(
        id: 'capture-preset',
        name: '主人公キャプチャ用',
        parts: [
          AutofillPart(id: 'p1', name: '髪', color: 0xff875036),
          AutofillPart(id: 'p2', name: '肌', color: 0xffffd9c0),
          AutofillPart(id: 'p3', name: '服', color: 0xff5c7aff),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final output = Directory('build/autofill-sharecard-capture')
      ..createSync(recursive: true);
    Future<void> capture(String name) async {
      expect(tester.takeException(), isNull, reason: name);
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2.0);
        final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return encoded!.buffer.asUint8List();
      });
      await tester.runAsync(
        () => File('${output.path}/$name.png').writeAsBytes(bytes!),
      );
    }

    // 一覧の行の三点メニューを開く。
    final row = find.widgetWithText(ListTile, '主人公キャプチャ用');
    expect(row, findsOneWidget);
    await tester.tap(
      find.descendant(of: row, matching: find.byType(PopupMenuButton<String>)),
    );
    await tester.pumpAndSettle();
    expect(find.text('共有カードを書き出す'), findsOneWidget);
    expect(find.textContaining('niafill'), findsNothing);
    await capture('ja-autofill-list-menu');

    // メニューを閉じて詳細画面を開く。
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byTooltip('共有カードを書き出す'), findsOneWidget);
    await capture('ja-autofill-detail-share-button');

    // 一覧へ戻り、読み込み導線（AppBarボタンと＋シート）を撮る。
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('共有カードを読み込む'), findsOneWidget);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('共有カードを読み込む'), findsOneWidget);
    await capture('ja-autofill-import-sheet');

    // フィルター側の共有カード導線（パネル実画面）。
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                RepaintBoundary(key: boundary, child: child),
            home: Scaffold(
              body: FilterPanel(
                projectId: 'capture',
                sceneId: 'capture',
                layerId: null,
                frameIndex: 0,
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture('ja-filter-sharecard-panel');
  });
}
