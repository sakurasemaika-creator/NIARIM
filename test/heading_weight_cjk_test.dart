import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/services/theme_service.dart';

/// 中国語・韓国語の見出しは本文と同じ書体（Noto Serif SC/KR、太さ400）なので、
/// 太字で本文と分ける。1つの文の字は同じ太さ：部分フォントに無い字も、同じ
/// 太さ400のもう一方の言語のNoto Serifから先に取る（所有者の判断、
/// 2026-12-02「太さが混ざるのは避けましょう。…単純にboldとかで区別に
/// 対応してください」）。
void main() {
  const zhHant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');

  test('ko/zh headings are bold, other headings keep their weight', () {
    for (final locale in const [Locale('ko'), Locale('zh'), zhHant]) {
      expect(headingWeightFor(locale, null), FontWeight.w700);
      expect(headingWeightFor(locale, FontWeight.w500), FontWeight.w700);
      expect(headingWeightFor(locale, FontWeight.w900), FontWeight.w900);
      expect(
        headingStyleFor(locale, const TextStyle(fontSize: 15)).fontWeight,
        FontWeight.w700,
      );
    }
    for (final locale in const [Locale('ja'), Locale('en'), Locale('fr')]) {
      expect(headingWeightFor(locale, null), isNull);
      expect(headingWeightFor(locale, FontWeight.w500), FontWeight.w500);
    }
  });

  test('ko/zh heading fallbacks take the other 400-weight serif first', () {
    expect(
      headingFontFallbackFor(const Locale('zh')).first,
      'NotoSerifKRSubset',
    );
    expect(headingFontFallbackFor(zhHant).first, 'NotoSerifKRSubset');
    expect(
      headingFontFallbackFor(const Locale('ko')).first,
      'NotoSerifSCSubset',
    );
    for (final locale in const [Locale('ko'), Locale('zh')]) {
      final list = headingFontFallbackFor(locale);
      expect(list.indexOf('HakkouMincho'), greaterThan(0));
      expect(list, isNot(contains('NotoSerifJP')));
    }
    expect(headingFontFallbackFor(const Locale('ja')), kHeadingFontFallback);
  });

  test('the theme draws ko/zh titles bold and body text regular', () {
    final themes = ThemeService();
    for (final locale in const [Locale('ko'), Locale('zh')]) {
      final text = themes.themeDataFor(locale).textTheme;
      for (final style in [
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.headlineSmall,
      ]) {
        expect(style!.fontWeight, FontWeight.w700, reason: '$locale');
        expect(style.fontFamily, headingFontFamilyFor(locale));
      }
      expect(text.bodyMedium!.fontWeight, isNot(FontWeight.w700));
    }
    expect(
      themes.themeDataFor(const Locale('ja')).textTheme.titleMedium!.fontWeight,
      isNot(FontWeight.w700),
    );
  });
}
