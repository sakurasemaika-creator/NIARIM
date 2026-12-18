import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/layer_state_icons.dart';

/// 描画内容クリアの印は、キャンバスを模した正方形の中は何も
/// 書かず透過のまま（全消し済み）で、大きな消しゴムが重なる形。
/// シートは残り、中の絵だけがなくなる。
/// 閃光の印はフィルターの印（[FilterSparkleIcon]）へ移した
/// （所有者の決定、2026-12-18）。ゴミ箱（レイヤー削除）とも
/// 消しゴムツール（部分的に消す道具）とも描き分ける。
void main() {
  Future<bool Function(double, double)> render(
    WidgetTester tester,
    Widget icon,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Container(color: Colors.white, child: icon),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage());
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    // 96pxで描くので、24の格子の1単位は4px。
    return (gridX, gridY) {
      final x = (gridX * 4).round();
      final y = (gridY * 4).round();
      final offset = (y * 96 + x) * 4;
      return bytes!.getUint8(offset) < 100;
    };
  }

  testWidgets('クリアは空のシート・消しゴムで描く', (tester) async {
    final dark = await render(
      tester,
      const ClearDrawingIcon(size: 96, color: Colors.black),
    );
    // 残るシートの枠（左辺・下辺）。
    expect(dark(2.5, 13), isTrue, reason: 'シートの左辺');
    expect(dark(9, 21), isTrue, reason: 'シートの下辺');
    // シートの中は何も書かない（全消しなので透過のまま）。
    // 旧描線の位置も含め、中は空いている。
    expect(dark(5, 16.8), isFalse, reason: '旧描線の始まりも空き');
    expect(dark(8, 15), isFalse, reason: 'シートの中は空き');
    expect(dark(11, 18), isFalse, reason: 'シートの中は空き');
    // 大きな消しゴム（右上）の本体。
    expect(dark(17.4, 5.4), isTrue, reason: '消しゴムの中心');
    expect(dark(14.2, 7.6), isTrue, reason: '消しゴムの拭う側');
    // 帯（白抜きの線）は拭う側＝左下寄りにある（角度はそのままで
    // 向きを逆にした、所有者の決定 2026-12-18）。旧位置（右上寄り）
    // は本体の黒に戻っている。
    expect(dark(15.0, 6.9), isFalse, reason: '帯は左下寄り');
    expect(dark(19.3, 4.2), isTrue, reason: '旧帯位置は本体');
    // 閃光は無い（フィルターへ移した）。シートの中の上部と
    // 右下の外は空いている。
    expect(dark(6, 9), isFalse, reason: 'シートの中の空き');
    expect(dark(21.5, 20), isFalse, reason: 'シートの外の空き');
    expect(dark(20.6, 13.4), isFalse, reason: '小さな閃光は無い');
  });

  testWidgets('フィルターはシート・描線・粒・閃光で描く', (tester) async {
    final dark = await render(
      tester,
      const FilterSparkleIcon(size: 96, color: Colors.black),
    );
    // シートの枠（左辺・下辺）。
    expect(dark(2, 13.75), isTrue, reason: 'シートの左辺');
    expect(dark(9, 21), isTrue, reason: 'シートの下辺');
    // シートの中の描線と、ほどけた粒。
    expect(dark(4.7, 15.9), isTrue, reason: '描線の始まり');
    expect(dark(12, 10.3), isTrue, reason: 'ほどけた粒');
    expect(dark(13.9, 8.9), isTrue, reason: '小さくなった粒');
    // 効果の閃光（大きな星の中心と上向きの先、小さな星）。
    expect(dark(18.7, 5.6), isTrue, reason: '閃光の中心');
    expect(dark(18.7, 2.2), isTrue, reason: '閃光の上向きの先');
    expect(dark(20.6, 13.4), isTrue, reason: '小さな閃光');
    expect(dark(5, 9), isFalse, reason: 'シートの中の空き');
    expect(dark(21.5, 20), isFalse, reason: 'シートの外の空き');
  });
}
