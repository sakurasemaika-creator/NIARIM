import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/layer_state_icons.dart';

/// 描画内容クリアの印は、シートの中の描線が粒になってほどけ、
/// 右上の閃光へ「パッと」消えていく形（所有者の依頼、
/// 2026-12-18）。以前の[Icons.layers_clear]は斜線の入った目の
/// ように見えて「絵が消える」ことが伝わらなかった。レイヤーの
/// 描画内容クリアとフレーム内初期化はこの印にそろえる。
void main() {
  testWidgets('シート・描線・粒・閃光で「パッと消える」を描く', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: Container(
              color: Colors.white,
              child: const ClearDrawingIcon(size: 96, color: Colors.black),
            ),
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
    bool dark(double gridX, double gridY) {
      final x = (gridX * 4).round();
      final y = (gridY * 4).round();
      final offset = (y * 96 + x) * 4;
      return bytes!.getUint8(offset) < 100;
    }

    // 残るシートの枠（左辺・下辺）。
    expect(dark(2, 13.75), isTrue, reason: 'シートの左辺');
    expect(dark(9, 21), isTrue, reason: 'シートの下辺');
    // シートの中の描線（左下）と、ほどけた粒（右上へ）。
    expect(dark(4.7, 15.9), isTrue, reason: '描線の始まり');
    expect(dark(12, 10.3), isTrue, reason: 'ほどけた粒');
    expect(dark(13.9, 8.9), isTrue, reason: '小さくなった粒');
    // 「パッと」消えた閃光（大きな星の中心と上向きの先、小さな星）。
    expect(dark(18.7, 5.6), isTrue, reason: '閃光の中心');
    expect(dark(18.7, 2.2), isTrue, reason: '閃光の上向きの先');
    expect(dark(20.6, 13.4), isTrue, reason: '小さな閃光');
    // シートの中は描線と粒以外は空き、閃光の周りも空いている
    // （絵が消えてシートだけが残る）。
    expect(dark(5, 9), isFalse, reason: 'シートの中の空き');
    expect(dark(9, 18.5), isFalse, reason: '描線の下の空き');
    expect(dark(21.5, 20), isFalse, reason: 'シートの外の空き');
  });
}
