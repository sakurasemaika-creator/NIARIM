import 'package:flutter/material.dart';

/// 一覧の行に置く印（お気に入りの星・︙・並べ替えのつまみ等）の色。
///
/// 選んだ行は地がテーマの選択色になり、名前は選択色の上の文字色
/// （`ListTile`の`selectedColor`）で描かれる。印に面の補助の文字色
/// （[usual]）をそのまま渡すと、選択色の上では読めないテーマがあった
/// （組み込みのダークのテーマで|Lc|19〜27）。選んだ行では名前と同じ色にする。
/// [disabled]の印は、その色を薄くして押せないことを示す。
Color selectedRowInk(
  BuildContext context, {
  required bool selected,
  required Color usual,
  bool disabled = false,
}) {
  if (!selected) return usual;
  final ink =
      ListTileTheme.of(context).selectedColor ??
      Theme.of(context).colorScheme.primary;
  return disabled ? ink.withValues(alpha: 0.38) : ink;
}
