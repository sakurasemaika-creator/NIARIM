// 「まとめて塗り分け」（smart autofill）が実際に使えることの実画面キャプチャ
// （2026-12-25確認用）。
// 自動塗り実行ダイアログで「まとめて塗り分け」が選べることと、
// まとめて塗り分けダイアログで線画が髪・肌・服に塗り分けプレビューされ、
// 「この内容で塗る」でガイドが返ることを撮って確かめる。
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/smart_autofill.dart';
import 'package:niarim/screens/timeline/widgets/autofill_run_dialog.dart';
import 'package:niarim/screens/timeline/widgets/smart_autofill_dialog.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture smart autofill dialogs in use', (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    PathProviderPlatform.instance = _FakePathProvider(
      '/tmp/niarim_smart_autofill_verify',
    );
    await loadAppFonts(tester);

    final ps = ProjectService();
    final presets = AutofillPresetService();
    late String projectId;
    late String sceneId;
    await tester.runAsync(() async {
      await presets.init();
      await presets.addPreset(
        const AutofillPreset(
          id: 'verify-preset',
          name: 'キャラクター',
          parts: [
            AutofillPart(id: 'verify-hair', name: '髪', color: 0xFF7A4FA3),
            AutofillPart(id: 'verify-skin', name: '肌', color: 0xFFFFD9B0),
            AutofillPart(id: 'verify-cloth', name: '服', color: 0xFF3E7CB1),
          ],
        ),
      );
      final project = await ps.createProject(
        name: 'verify',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 240,
        exportHeight: 240,
      );
      projectId = project.id;
      sceneId = ps.scenesOf(projectId).single.id;
      final layer = ps.addLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: 0,
        type: LayerType.normal,
        name: '線画',
      );
      final pixels = Uint8List(240 * 240 * 4);
      void black(double x, double y) {
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final px = x.round() + dx;
            final py = y.round() + dy;
            if (px < 0 || px >= 240 || py < 0 || py >= 240) continue;
            pixels[(py * 240 + px) * 4 + 3] = 255;
          }
        }
      }

      // Hair outline, face outline, fringe, shoulders/clothes: one combined
      // line-art layer, not split per part.
      for (var a = math.pi; a < math.pi * 2; a += 0.005) {
        black(120 + math.cos(a) * 78, 104 + math.sin(a) * 78);
      }
      for (var y = 104; y <= 168; y++) {
        black(42, y.toDouble());
        black(198, y.toDouble());
      }
      for (var x = 42; x <= 198; x++) {
        black(x.toDouble(), 168);
      }
      for (var a = 0.0; a < math.pi; a += 0.005) {
        black(120 + math.cos(a) * 52, 118 + math.sin(a) * 52);
      }
      for (var y = 92; y <= 118; y++) {
        black(68, y.toDouble());
        black(172, y.toDouble());
      }
      for (var x = 68; x <= 104; x++) {
        black(x.toDouble(), 92 + (x - 68) * 0.35);
      }
      for (var x = 104; x <= 140; x++) {
        black(x.toDouble(), 104.6 - (x - 104) * 0.35);
      }
      for (var x = 140; x <= 172; x++) {
        black(x.toDouble(), 92 + (x - 140) * 0.35);
      }
      for (var a = 0.0; a < math.pi; a += 0.005) {
        black(120 + math.cos(a) * 86, 168 + math.sin(a) * 58);
      }
      ps
          .tileManagerOf(projectId)
          .replaceLayerPixels(frameLayerKey(sceneId, 0, layer.id), pixels);
      // The seeds a user traces inside hair / skin / clothes.
      ps.setSmartAutofillGuide(
        projectId,
        SmartAutofillGuide(
          partIds: const ['verify-hair', 'verify-skin', 'verify-cloth'],
          anchors: [
            SmartAutofillAnchor(
              sceneId: sceneId,
              frameIndex: 0,
              strokes: const [
                SmartAutofillStroke(
                  partId: 'verify-hair',
                  points: [0.42, 0.24, 0.5, 0.24],
                ),
                SmartAutofillStroke(
                  partId: 'verify-skin',
                  points: [0.46, 0.56, 0.54, 0.56],
                ),
                SmartAutofillStroke(
                  partId: 'verify-cloth',
                  points: [0.46, 0.86, 0.54, 0.86],
                ),
              ],
            ),
          ],
        ),
      );
    });

    final boundary = GlobalKey();
    final output = Directory('build/smart-autofill-verify-capture')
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

    // SmartAutofillDialogは境界の合成とプレビューのisolateが終わるまで
    // CircularProgressIndicatorを出し続けるため、その間pumpAndSettleは
    // 終わらない（指標が毎フレーム描画を予約し、本物の非同期の仕事は
    // FakeAsyncの時計を進めても進まない）。代わりに、本物の非同期を
    // 挟みながら有限回pumpし、状態が整うまで待つ。
    Future<void> pumpUntil(bool Function() ready, String reason) async {
      for (var i = 0; i < 100; i++) {
        if (ready()) {
          // ダイアログの出現の動きが終わってから撮る。
          await tester.pump(const Duration(milliseconds: 400));
          return;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      fail('timed out waiting for $reason');
    }

    // まとめて塗り分けのプレビュー（塗り分け結果）がキャンバスに
    // 描かれたかどうか。読み込み中の指標が消え、描画側に結果が
    // 渡っていることで確かめる。
    bool smartPreviewPainted() {
      final canvas = find.byKey(const ValueKey('smartAutofillCanvas'));
      if (canvas.evaluate().isEmpty) return false;
      if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
        return false;
      }
      final paint = find.descendant(
        of: canvas,
        matching: find.byType(CustomPaint),
      );
      if (paint.evaluate().isEmpty) return false;
      final painter = tester.widget<CustomPaint>(paint).painter;
      return painter != null && (painter as dynamic).result != null;
    }

    Future<void> pumpHome(
      Size size,
      Widget dialog, {
      required bool Function() ready,
      required String reason,
    }) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ProjectService>.value(value: ps),
            ChangeNotifierProvider<AutofillPresetService>.value(value: presets),
            ChangeNotifierProvider<ThemeService>(create: (_) => ThemeService()),
          ],
          child: Builder(
            builder: (themeContext) => MaterialApp(
              theme: themeContext.watch<ThemeService>().themeData,
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) =>
                  RepaintBoundary(key: boundary, child: child),
              home: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showDialog<Object>(
                        context: context,
                        builder: (_) => dialog,
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await pumpUntil(ready, reason);
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1) 自動塗り実行ダイアログ（スマホ）: 「まとめて塗り分け」が選択肢として
    //    見え、選んだ状態で撮る。
    await pumpHome(
      const Size(390, 844),
      const AutofillRunDialog(
        frameCount: 12,
        initialMethod: AutofillRunMethod.smart,
      ),
      ready: () => find.text('自動塗り方法').evaluate().isNotEmpty,
      reason: 'autofill run dialog',
    );
    expect(find.text('自動塗り方法'), findsOneWidget);
    expect(find.text('まとめて塗り分け'), findsOneWidget);
    expect(find.text('従来の自動塗り'), findsOneWidget);
    await capture('ja-autofill-run-dialog-smart-phone');

    // 従来側へ切り替えられることも確かめてから閉じる。
    await tester.tap(find.text('従来の自動塗り'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('まとめて塗り分け'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    // 2) まとめて塗り分けダイアログ（スマホ）: 種から塗り分けプレビューが出る。
    await pumpHome(
      const Size(390, 844),
      SmartAutofillDialog(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: 0,
      ),
      ready: smartPreviewPainted,
      reason: 'smart autofill preview (phone)',
    );
    expect(find.byKey(const ValueKey('smartAutofillCanvas')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('smartAutofillPart-verify-hair')),
      findsOneWidget,
    );
    expect(find.text('この内容で塗る'), findsOneWidget);
    await capture('ja-smart-autofill-dialog-phone');
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    // 3) まとめて塗り分けダイアログ（PC）: 撮ったあと「この内容で塗る」を
    //    実際に押して、ガイドが返る（＝実行できる）ことまで確かめる。
    SmartAutofillGuide? returnedGuide;
    tester.view.physicalSize = const Size(1280, 900) * 2;
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProjectService>.value(value: ps),
          ChangeNotifierProvider<AutofillPresetService>.value(value: presets),
          ChangeNotifierProvider<ThemeService>(create: (_) => ThemeService()),
        ],
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                RepaintBoundary(key: boundary, child: child),
            home: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => TextButton(
                    onPressed: () async {
                      returnedGuide = await showDialog<SmartAutofillGuide>(
                        context: context,
                        builder: (_) => SmartAutofillDialog(
                          projectId: projectId,
                          sceneId: sceneId,
                          frameIndex: 0,
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUntil(smartPreviewPainted, 'smart autofill preview (pc)');
    expect(find.byKey(const ValueKey('smartAutofillCanvas')), findsOneWidget);
    await capture('ja-smart-autofill-dialog-pc');
    await tester.tap(find.byKey(const ValueKey('smartAutofillRun')));
    await tester.pumpAndSettle();
    expect(returnedGuide, isNotNull);
    expect(returnedGuide!.partIds, [
      'verify-hair',
      'verify-skin',
      'verify-cloth',
    ]);
    expect(returnedGuide!.anchors.single.strokes.length, 3);
  });
}
