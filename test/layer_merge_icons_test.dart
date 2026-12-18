import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/layer_state_icons.dart';

/// レイヤー統合の印は、シートを重ねただけの形（本が積み重なって
/// いるように見えた）ではなく、シートと下向き矢印で「下の1枚に
/// なる」動きを見せる（所有者の指摘、2026-12-18）。全統合は
/// 3枚が3本の矢印で集まり、下のレイヤーと結合は1枚が1本の
/// 矢印で下りる。行の結合ボタンもメニューの結合も
/// [MergeDownLayerIcon]にそろえているので、この印の描き分けが
/// そのまま全ての入口の描き分けになる。
void main() {
  Future<ByteData> capture(WidgetTester tester, Widget icon) async {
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
    return bytes!;
  }

  // 96pxで描くので、24の格子の1単位は4px。
  bool dark(ByteData bytes, double gridX, double gridY) {
    final x = (gridX * 4).round();
    final y = (gridY * 4).round();
    final offset = (y * 96 + x) * 4;
    return bytes.getUint8(offset) < 100;
  }

  testWidgets('下と結合は1枚→矢印→1枚、全統合は3枚→3本の矢印→1枚', (tester) async {
    final down = await capture(
      tester,
      const MergeDownLayerIcon(size: 96, color: Colors.black),
    );
    final all = await capture(
      tester,
      const MergeAllLayersIcon(size: 96, color: Colors.black),
    );

    // 下と結合：上の1枚（横に長く途切れない）・中央の矢印・
    // 結合後の1枚。
    expect(dark(down, 12, 2.4), isTrue, reason: '上のシートの上辺');
    expect(dark(down, 8.55, 2.4), isTrue, reason: '上のシートは1枚で途切れない');
    expect(dark(down, 12, 11), isTrue, reason: '下向き矢印の軸');
    expect(dark(down, 12, 15.5), isTrue, reason: '下向き矢印の頭');
    expect(dark(down, 12, 19.6), isTrue, reason: '結合後の1枚');
    // 矢印は中央の1本だけ（左右には無い）。
    expect(dark(down, 6, 12), isFalse);
    expect(dark(down, 18, 12), isFalse);

    // 全統合：上の3枚は隙間で分かれ、矢印は3本とも下の1枚へ集まる。
    for (final centerX in const [4.7, 12.0, 19.3]) {
      expect(dark(all, centerX, 2.6), isTrue, reason: '上のシート $centerX');
    }
    expect(dark(all, 8.55, 2.6), isFalse, reason: 'シートとシートの隙間');
    expect(dark(all, 15.45, 2.6), isFalse, reason: 'シートとシートの隙間');
    expect(dark(all, 6.3, 12), isTrue, reason: '左の矢印');
    expect(dark(all, 12, 11), isTrue, reason: '中央の矢印');
    expect(dark(all, 17.7, 12), isTrue, reason: '右の矢印');
    expect(dark(all, 12, 19.6), isTrue, reason: '結合後の1枚');

    // 2つの印は見た目がはっきり違う。
    var different = 0;
    for (var i = 0; i < down.lengthInBytes; i += 4) {
      if ((down.getUint8(i) - all.getUint8(i)).abs() > 60) different++;
    }
    expect(different, greaterThan(200));
  });
}
