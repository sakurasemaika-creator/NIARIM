import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/mesh_transform_panel.dart';

/// メッシュ変形パネル（分割数・回転・倍率のスライダーとリセット、
/// 適用・キャンセル・閉じる×）の切り分けテスト。
void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    int density = 1,
    int initialDensity = 1,
    double rotateDeg = 0,
    double scaleValue = 1.0,
    ValueChanged<int>? onDensityChanged,
    ValueChanged<double>? onRotateChanged,
    ValueChanged<double>? onScaleChanged,
    VoidCallback? onApply,
    VoidCallback? onCancel,
    VoidCallback? onClose,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MeshTransformPanel(
            density: density,
            initialDensity: initialDensity,
            rotateDeg: rotateDeg,
            scaleValue: scaleValue,
            onDensityChanged: onDensityChanged ?? (_) {},
            onRotateChanged: onRotateChanged ?? (_) {},
            onScaleChanged: onScaleChanged ?? (_) {},
            onApply: onApply ?? () {},
            onCancel: onCancel ?? () {},
            onClose: onClose ?? () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('リセットボタンで密度・回転・倍率が初期値に戻る', (tester) async {
    int? density;
    double? rotate;
    double? scale;
    await pumpPanel(
      tester,
      density: 3,
      initialDensity: 1,
      rotateDeg: 30,
      scaleValue: 1.5,
      onDensityChanged: (v) => density = v,
      onRotateChanged: (v) => rotate = v,
      onScaleChanged: (v) => scale = v,
    );
    await tester.tap(find.text('リセット'));
    await tester.pump();
    expect(density, 1);
    expect(rotate, 0);
    expect(scale, 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('初期値のときリセットボタンは押せない', (tester) async {
    await pumpPanel(tester);
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'リセット'),
    );
    expect(button.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('×を押すと onClose が呼ばれる', (tester) async {
    var closes = 0;
    await pumpPanel(tester, onClose: () => closes++);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(closes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('キャンセルと適用が呼ばれる', (tester) async {
    var cancels = 0;
    var applies = 0;
    await pumpPanel(
      tester,
      onCancel: () => cancels++,
      onApply: () => applies++,
    );
    await tester.tap(find.text('キャンセル'));
    await tester.pump();
    expect(cancels, 1);
    await tester.tap(find.text('適用'));
    await tester.pump();
    expect(applies, 1);
    expect(tester.takeException(), isNull);
  });
}
