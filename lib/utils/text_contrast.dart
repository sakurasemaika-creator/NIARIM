import 'dart:math' as math;
import 'dart:ui' show Color;

/// WCAG のコントラスト比（1〜21）。同じ色なら 1、白と黒なら 21。
double textContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

/// [text] が [background] の上で読める色ならそのまま、読めなければ
/// 黒・白のうち読める方を返す。
///
/// 前回確定した文字の書式を引き継ぐと、白い背景に白字（見えない）のまま
/// 新しい文字が始まることがあった。読めるかどうかの境目は本文の目安の
/// 4.5（WCAG AA）とする。
Color readableTextColor(Color text, Color background) {
  if (textContrastRatio(text, background) >= 4.5) return text;
  const black = Color(0xFF000000);
  const white = Color(0xFFFFFFFF);
  return textContrastRatio(black, background) >=
          textContrastRatio(white, background)
      ? black
      : white;
}
