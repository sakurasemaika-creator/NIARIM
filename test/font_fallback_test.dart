// 使用フォントに収録されていない文字が、それぞれの改変元フォントで
// 補われることを確認する。
//
// くらむぼん（8,262文字）は改変元のDela Gothic One（9,030文字）より収録
// 文字が少なく、未収録の文字はそのままだと豆腐（□）になる。テーマ側の
// fontFamilyFallbackで「Dela Gothic One → Noto Serif JP」の順に補うよう
// 配線しているため、それが将来壊れないよう固定する。
//
// 判定方法：フォールバックが効いていれば、補完側フォントで直接描いた場合と
// 同じ字幅になる。効いていなければ豆腐（.notdef）の幅になり一致しない。
// なおflutter testは既定で実フォントを読み込まない（すべて同じテスト用
// フォントで描かれ字幅に差が出ない）ため、実物をFontLoaderで登録する。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/config/font_fallback.dart';
import 'package:niarim/l10n/app_localizations.dart';

Future<void> loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

double widthOf(String text, String family, {List<String>? fallback}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: 64,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadFont('Kuramubon', 'assets/fonts/Kuramubon.otf');
    await loadFont('DelaGothicOne', 'assets/fonts/DelaGothicOne-Regular.ttf');
    await loadFont('NotoSerifJP', 'assets/fonts/NotoSerifJP.ttf');
    await loadFont('HakkouMincho', 'assets/fonts/HakkouMincho.ttf');
  });

  // くらむぼんに無く、改変元のDela Gothic Oneにある文字。
  const inDelaOnly = '〖';
  // くらむぼんにもDela Gothic Oneにも無く、Noto Serif JPにある文字。
  const inNotoOnly = '丂';

  test('代替フォント列が改変元フォントを先頭に持つ', () {
    expect(
      kHeadingFontFallback.first,
      'DelaGothicOne',
      reason: 'くらむぼんの補完は、まず改変元のDela Gothic Oneで行う',
    );
    expect(
      kBodyFontFallback,
      contains('NotoSerifJP'),
      reason: '白光明朝の補完には改変元のNoto Serif JPを含める',
    );
  });

  testWidgets('くらむぼん未収録の文字が改変元のDela Gothic Oneで補われる', (
    WidgetTester tester,
  ) async {
    final fallbackWidth = widthOf(
      inDelaOnly,
      'Kuramubon',
      fallback: kHeadingFontFallback,
    );
    final directWidth = widthOf(inDelaOnly, 'DelaGothicOne');
    final noFallbackWidth = widthOf(inDelaOnly, 'Kuramubon');

    expect(
      fallbackWidth,
      closeTo(directWidth, 0.5),
      reason: 'Dela Gothic Oneで描いた場合と字幅が一致しない＝補われていない',
    );
    expect(
      fallbackWidth,
      isNot(closeTo(noFallbackWidth, 0.5)),
      reason: 'フォールバック有無で字幅が同じ＝そもそも補完が起きていない',
    );
  });

  testWidgets('本文用スタックではDela Gothic Oneにも無い文字がNoto Serif JPで補われる', (
    WidgetTester tester,
  ) async {
    final fallbackWidth = widthOf(
      inNotoOnly,
      'Kuramubon',
      fallback: kBodyFontFallback,
    );
    final directWidth = widthOf(inNotoOnly, 'NotoSerifJP');
    expect(
      fallbackWidth,
      closeTo(directWidth, 0.5),
      reason: 'Noto Serif JPで描いた場合と字幅が一致しない＝補われていない',
    );
  });

  testWidgets('heading styles use Kuramubon only at 24px and above', (
    tester,
  ) async {
    // 24px 以上だけくらむぼん、それより小さい見出しは Roboto（サンセリフ）。
    // 中国語・韓国語はどの大きさでも本文と同じ書体。
    for (final (locale, size) in [
      (const Locale('ja'), 18.0),
      (const Locale('ja'), 24.0),
      (const Locale('ja'), 32.0),
      (const Locale('en'), 18.0),
      (const Locale('ko'), 18.0),
      (const Locale('zh'), 18.0),
      (
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        18.0,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Text(
                inDelaOnly,
                style: localizedHeadingStyle(
                  context,
                  TextStyle(fontSize: size, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      );
      final actual = tester.widget<Text>(find.text(inDelaOnly)).style!;
      expect(
        actual.fontFamily,
        headingFontForSize(locale, size),
        reason: locale.toLanguageTag(),
      );
      expect(
        actual.fontFamilyFallback,
        headingFallbackForSize(locale, size),
        reason: locale.toLanguageTag(),
      );
      expect(actual.fontSize, size);
      expect(actual.fontWeight, FontWeight.w700);
    }
  });

  test('headings below 24px use Roboto, 24px and above use Kuramubon', () {
    for (final size in [8.0, 13.0, 18.0, 22.0, 23.0]) {
      expect(headingFontForSize(const Locale('ja'), size), 'Roboto');
      expect(
        headingFallbackForSize(const Locale('ja'), size),
        kSansHeadingFontFallback,
      );
    }
    for (final size in [24.0, 28.0, 32.0]) {
      expect(headingFontForSize(const Locale('ja'), size), 'Kuramubon');
      expect(
        headingFallbackForSize(const Locale('ja'), size),
        kHeadingFontFallback,
      );
    }
    // サイズ未指定は既定 14px 相当とみなしサンセリフ。
    expect(headingFontForSize(const Locale('ja'), null), 'Roboto');
    // 中国語・韓国語はどの大きさでも本文と同じ書体。
    for (final locale in [const Locale('ko'), const Locale('zh')]) {
      expect(headingFontForSize(locale, 18), bodyFontFamilyFor(locale));
      expect(headingFontForSize(locale, 32), bodyFontFamilyFor(locale));
      expect(
        headingFallbackForSize(locale, 18),
        headingFontFallbackFor(locale),
      );
    }
  });

  test('app heading styles go through the locale-aware resolver', () {
    final forced = RegExp(r"""fontFamily\s*:\s*['"]Kuramubon['"]""");
    final overrides = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              forced.hasMatch(file.readAsStringSync()),
        )
        .map((file) => file.path)
        .toList();
    expect(overrides, isEmpty);
  });
}
