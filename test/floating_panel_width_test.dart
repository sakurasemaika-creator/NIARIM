// キャンバスの浮かぶパネルの幅は、スマホ360px・文字1倍では基準のまま、
// タブレットと大きな文字では広げる（以前は280pxのままで、レイヤー・ブラシ・
// スタンプの名前が「…」で切れた）。画面の左右に16pxずつは残す。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';

void main() {
  Future<double> widthAt(
    WidgetTester tester,
    Size screen,
    double textScale, {
    double base = 280,
  }) async {
    late double width;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: screen,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Builder(
          builder: (context) {
            width = floatingPanelWidth(context, base);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return width;
  }

  testWidgets('phones keep the base width, tablets and large text widen', (
    tester,
  ) async {
    expect(await widthAt(tester, const Size(360, 760), 1), 280);
    expect(await widthAt(tester, const Size(320, 640), 1), 280);
    expect(await widthAt(tester, const Size(412, 915), 1), 293);
    // 360pxより広い分の4分の1、最大+120。
    expect(await widthAt(tester, const Size(800, 1280), 1), 390);
    expect(await widthAt(tester, const Size(1280, 800), 1), 400);
    // 文字2倍は2倍まで、ただし画面の幅−32pxまで。
    expect(await widthAt(tester, const Size(360, 760), 2), 328);
    expect(await widthAt(tester, const Size(800, 1280), 2), 560);
    expect(await widthAt(tester, const Size(800, 1280), 1.3), 390);
    // 定規（基準200）も同じ決まり。
    expect(await widthAt(tester, const Size(360, 760), 1, base: 200), 200);
    expect(await widthAt(tester, const Size(360, 760), 2, base: 200), 328);
  });
}
