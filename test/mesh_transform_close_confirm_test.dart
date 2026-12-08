import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/load_app_fonts.dart';

/// メッシュ変形パネルの×の挙動：変更があるときだけ破棄の確認を出し、
/// 変更がなければそのまま破棄して閉じる（項目7）。
/// 本番の CanvasScreen を載せ、選択→メッシュ変形→×、まで実タップで通す。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (call) async => '/tmp/niarim_mesh_close_confirm_docs',
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// 書き出し座標 (x, y) に対応する画面上の位置。キャンバスの表示倍率・
  /// 紙の持ち上がりを考慮する（描画・メッシュの隅ドラッグで共用）。
  Offset canvasPoint(WidgetTester tester, double x, double y) {
    const exportSize = 320.0;
    final rect = tester.getRect(find.byType(CanvasArea));
    final scale = math.min(rect.width / exportSize, rect.height / exportSize);
    final top = (rect.height - exportSize * scale) / 2;
    final origin = Offset(
      rect.left + (rect.width - exportSize * scale) / 2,
      rect.top + top - math.min(canvasPaperLift(tester), top),
    );
    return origin + Offset(x * scale, y * scale);
  }

  /// ペンで短い線を描き、全選択してメッシュ変形を開く。分割数スライダー
  /// が出た状態まで進める。`free` のときは自由変形（分割数1）で開く。
  Future<AppLocalizations> openMeshTransform(
    WidgetTester tester, {
    bool free = false,
  }) async {
    tester.view.physicalSize = const Size(960, 2160);
    tester.view.devicePixelRatio = 3;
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
        name: 'mesh-close-confirm',
        fps: 24,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 320,
      ),
    ))!;
    projectId = project.id;
    rebuildHost!(() {});
    await tester.pump(const Duration(milliseconds: 1400));
    await settle(tester);

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CanvasScreen)),
    )!;

    // ペンで短い線を描く（空のレイヤーでもメッシュ変形は開けるが、絵が
    // ある状態で確認する）。
    final pen = await tester.startGesture(
      canvasPoint(tester, 96, 112),
      kind: PointerDeviceKind.touch,
    );
    for (final p in [
      canvasPoint(tester, 128, 96),
      canvasPoint(tester, 160, 136),
      canvasPoint(tester, 192, 100),
      canvasPoint(tester, 218, 148),
    ]) {
      await pen.moveTo(p);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await pen.up();
    await settle(tester);

    // 選択ツールへ切り替え、全選択する。狭い画面ではツールバーが横に
    // 送れるため、見える所へ送ってから、触れるものを押す（先頭のものは
    // 隠れた方のツールバーのもので、当たらない）。
    await tester.ensureVisible(find.byIcon(Icons.highlight_alt).first);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.highlight_alt).hitTestable().first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.select_all).hitTestable());
    await settle(tester);

    // メッシュ変形を開く（分割数3で開く。自由変形は分割数1）。
    await tester.tap(
      find.text(
        free
            ? l10n.canvasSelectionFreeTransform
            : l10n.canvasSelectionMeshTransform,
      ),
    );
    await settle(tester);
    // 自由変形は分割数1で固定のため、分割数のスライダー（と「分割数」の
    // 文言）は出さない（canvas_screen.dart の _openMeshTransformPanel は
    // 自由変形では _meshDensityChoosable を立てず、窓は _meshDensity > 1
    // || _meshDensityChoosable のときだけスライダーを出す）。メッシュ変形
    // のときだけ出ることを確かめる。
    if (free) {
      expect(find.text(l10n.meshTransformDensityLabel), findsNothing);
    } else {
      expect(find.text(l10n.meshTransformDensityLabel), findsOneWidget);
    }
    return l10n;
  }

  testWidgets('分割数を動かして×を押すと破棄の確認が出る', (tester) async {
    final l10n = await openMeshTransform(tester);
    // 分割数スライダーを動かす（メッシュ変形は分割数3で開く）。
    expect(find.byType(Slider), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await tester.pump();
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-close')));
    await tester.pump();
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsOneWidget);
    expect(find.text(l10n.meshTransformDiscardConfirmBody), findsOneWidget);

    // 「破棄する」で選択ツールの窓へ戻る。
    await tester.tap(find.text(l10n.meshTransformDiscardConfirmAction));
    await settle(tester);
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsNothing);
    expect(
      find.byKey(const ValueKey('selection-tool-action-bar')),
      findsOneWidget,
      reason: '破棄後は選択範囲を残したまま選択ツールの窓へ戻ること',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('分割数1で隅だけをドラッグして×を押すと破棄の確認が出る', (tester) async {
    final l10n = await openMeshTransform(tester, free: true);
    // 自由変形は分割数1で固定（格子点は四隅だけ）。分割数のスライダーは
    // 出ないので「1×1」の文言は画面に無く、文言が無いことは
    // openMeshTransform で確かめ済み。ここでは格子が1×1であることを
    // CanvasArea の格子から確かめる。
    final area = tester.state<CanvasAreaState>(find.byType(CanvasArea));
    expect(area.meshRows, 1);
    expect(area.meshCols, 1);

    // 右上の隅を内側へドラッグする。分割数1では格子点が四隅だけで、双線形
    // 補間の期待値が隅そのものになるため、隅だけの移動は平行四辺形不変条件
    // での判定がなければ変更と分からなかった。
    final cornerDrag = await tester.startGesture(
      canvasPoint(tester, 308, 12),
      kind: PointerDeviceKind.touch,
    );
    await cornerDrag.moveTo(
      canvasPoint(tester, 308, 12) + const Offset(-60, 40),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await cornerDrag.up();
    await tester.pump();
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-close')));
    await tester.pump();
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsOneWidget);
    expect(find.text(l10n.meshTransformDiscardConfirmBody), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('変更せずに×を押すと確認なしで閉じる', (tester) async {
    final l10n = await openMeshTransform(tester);
    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-close')));
    await tester.pump();
    await settle(tester);
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsNothing);
    expect(
      find.byKey(const ValueKey('selection-tool-action-bar')),
      findsOneWidget,
      reason: '変更がなければ確認なしで選択ツールの窓へ戻ること',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('確認でキャンセルを選ぶとメッシュ変形に残る', (tester) async {
    final l10n = await openMeshTransform(tester);
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await tester.pump();
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('focus-mode-menu-close')));
    await tester.pump();
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsOneWidget);

    // 確認の「キャンセル」はダイアログのもの（下のメッシュ変形の
    // キャンセルボタンと同文のため、ダイアログ内に絞って探す）。
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.commonCancel),
      ),
    );
    await tester.pump();
    await settle(tester);
    expect(find.text(l10n.meshTransformDiscardConfirmTitle), findsNothing);
    expect(
      find.text(l10n.meshTransformDensityLabel),
      findsOneWidget,
      reason: '確認でキャンセルを選んだらメッシュ変形が続くこと',
    );
    expect(tester.takeException(), isNull);
  });
}
