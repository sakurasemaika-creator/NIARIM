import 'package:flutter/material.dart';

/// アプリ共通のつまみの見た目（幅40・高さ4の丸い棒）。
///
/// 上下の空きは[gap]：シートのように中身のどこでも動かせる所は6px（合わせて
/// 16px）、つまみそのものをつかんで大きさを変える所は8px（合わせて20px、
/// 横いっぱいがつかめる所）。以前は場所ごとにばらばらで、シートの既定の
/// つまみ（48px）・作品広場の詳細（48px）・縦画面モードの欄（28px）・
/// タイムラインのプレビュー（22px）と上下が空きすぎていた（所有者の指定、
/// 2026-12-01「アプリ全体でドラッグハンドルの上下ちょっと余白とりすぎ」）。
class DragHandleBar extends StatelessWidget {
  const DragHandleBar({
    super.key,
    this.gap = sheetGap,
    this.barKey,
    this.width = barWidth,
  });

  /// シート（中身のどこでも動かせる）のつまみの上下の空き。
  static const double sheetGap = 6;

  /// つまみをつかんで大きさを変える所の上下の空き。
  static const double resizeGap = 8;

  static const double barWidth = 40;
  static const double barHeight = 4;

  /// [gap]の上下の空きを含めた高さ。
  static double heightFor(double gap) => barHeight + gap * 2;

  final double gap;
  final Key? barKey;

  /// The bar's width ([barWidth] unless a narrow window has less room).
  final double width;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: gap),
    child: Center(
      child: Container(
        key: barKey,
        width: width,
        height: barHeight,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(barHeight / 2),
        ),
      ),
    ),
  );
}
