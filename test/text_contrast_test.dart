import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/text_contrast.dart';

/// テキスト初期色のコントラスト判定（不具合4）。白い背景に白字・黒い
/// 背景に黒字のように読めない組み合わせでは、黒・白のうち読める方へ
/// 決め直す。読める色はそのまま残す。
void main() {
  test('白地の白字は黒になり、白地の黒字はそのまま', () {
    expect(
      readableTextColor(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)),
      const Color(0xFF000000),
    );
    expect(
      readableTextColor(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      const Color(0xFF000000),
    );
  });

  test('黒地の黒字は白になり、黒地の白字はそのまま', () {
    expect(
      readableTextColor(const Color(0xFF000000), const Color(0xFF000000)),
      const Color(0xFFFFFFFF),
    );
    expect(
      readableTextColor(const Color(0xFFFFFFFF), const Color(0xFF000000)),
      const Color(0xFFFFFFFF),
    );
  });

  test('読める色は変えない（濃い青字 on 白地）', () {
    expect(
      readableTextColor(const Color(0xFF0000AA), const Color(0xFFFFFFFF)),
      const Color(0xFF0000AA),
    );
  });

  test('コントラスト比は白黒で最大', () {
    expect(
      textContrastRatio(const Color(0xFFFFFFFF), const Color(0xFF000000)),
      closeTo(21, 0.01),
    );
    expect(
      textContrastRatio(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)),
      closeTo(1, 0.01),
    );
  });
}
