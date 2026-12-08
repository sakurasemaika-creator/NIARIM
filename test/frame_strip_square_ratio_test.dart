import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File(
    'lib/screens/canvas/widgets/frame_strip_widget.dart',
  ).readAsStringSync();

  test('phone and PC frame thumbnails keep their own square dimensions', () {
    expect(source, contains('static const double _phoneItemExtent = 50;'));
    expect(source, contains('static const double _desktopItemExtent = 44;'));
    expect(
      source,
      contains('double get _itemExtent =>'),
    );
    expect(
      RegExp(
        r'width:\s*_itemExtent,\s*\n\s*height:\s*_itemExtent,',
        multiLine: true,
      ).allMatches(source).length,
      greaterThanOrEqualTo(3),
    );
    expect(source, contains('static const double desktopHeight = 50;'));
  });

  test('フレームセル内部のプレビュー領域もセル全体へ1:1で展開される', () {
    expect(source, contains('fit: StackFit.expand'));
    expect(source, contains('_FrameThumbnail('));
  });

  test('元キャンバス比率はBoxFit.containで保持し、正方形セルへ引き伸ばさない', () {
    expect(
      source,
      contains('return RawImage(image: image, fit: BoxFit.contain);'),
    );

    // サムネイル生成時は元のキャンバス（描画範囲全体）の比率を保持する
    // （所有者の依頼、2026-12-06：フレーム一覧もキャンバス全体が収まる）。
    // 表示先の正方形セル（PC 44px・phone 50px）側でcontainすることで、
    // 縦長/横長キャンバスも歪ませず一覧へ収める。
    expect(
      source,
      contains(
        'final thumbH = (thumbW * drawH / drawW).round().clamp(1, 300).toInt();',
      ),
    );
  });
}
