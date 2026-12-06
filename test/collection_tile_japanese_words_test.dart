// 作品・フォルダの名前を、日本語の語の途中で折り返さない（ホームのカードの
// 名前が「ボールのバウン / ド」と折れていた、2026-12-06）。カードの名前は
// 2行に入る長さまで出す決まり（所有者の判断、2026-11-11）なので、語を
// つなぐと2行に入らない名前は今までどおり字の間で折る。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/line_break.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
import 'package:niarim/widgets/korean_words_text.dart';

import 'helpers/load_app_fonts.dart';

/// [paragraph]の行ごとの文（語結合子などの見えない字は除く）。
List<String> _lines(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    maxLines: paragraph.maxLines,
    ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '…' : null,
    locale: paragraph.locale,
  )..layout(maxWidth: paragraph.constraints.maxWidth);
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final lines = <String>[];
  for (final line in painter.computeLineMetrics()) {
    final start = painter.getPositionForOffset(
      Offset(0, line.baseline - line.ascent / 2),
    );
    final range = painter.getLineBoundary(start);
    lines.add(
      text
          .substring(range.start, range.end)
          .replaceAll(RegExp('[⁠​]'), '')
          .trim(),
    );
  }
  painter.dispose();
  return lines;
}

Future<RenderParagraph> _pumpName(
  WidgetTester tester,
  Widget Function(BuildContext context) child, {
  required double width,
  Locale locale = const Locale('ja'),
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService().themeDataFor(locale),
      locale: locale,
      supportedLocales: const [Locale('ja'), Locale('en'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(800, 600),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Builder(builder: child),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.renderObject<RenderParagraph>(find.byType(RichText).first);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the home card does not break 「ボールのバウンド」 mid-word', (
    tester,
  ) async {
    await loadAppFonts(tester);
    // スマホ360pxの小表示のカードの名前の帯（97px）＋左右の余白6px。
    for (final width in const [109.0, 96.0]) {
      final paragraph = await _pumpName(
        tester,
        (context) => collectionTileCaption(context, 'ボールのバウンド'),
        width: width,
      );
      final lines = _lines(paragraph);
      expect(lines, ['ボールの', 'バウンド'], reason: 'width $width');
    }
  });

  testWidgets('a name that fits two lines only by breaking anywhere keeps '
      'every character', (tester) async {
    await loadAppFonts(tester);
    // 語の境目で折ると3行要る名前（全角14字：5・4・5字の語）。字の間で
    // 折れば2行に入るので、語を丸ごとつながず、「…」で字を減らさない。
    const name = 'スケッチのポーズのクロッキー';
    final paragraph = await _pumpName(
      tester,
      (context) => collectionTileCaption(context, name),
      width: 109,
    );
    final lines = _lines(paragraph);
    expect(lines.join(), name);
    expect(lines, hasLength(2));
  });

  testWidgets('Chinese screens do not glue a kanji-only name into one word', (
    tester,
  ) async {
    await loadAppFonts(tester);
    expect(isJapaneseName('动画练习作品集', const Locale('zh')), isFalse);
    expect(isJapaneseName('ボールのバウンド', const Locale('zh')), isTrue);
    expect(isJapaneseName('作品集', const Locale('ja')), isTrue);
    expect(isJapaneseName('Ball bounce', const Locale('ja')), isTrue);
    expect(isJapaneseName('Ball bounce', const Locale('en')), isFalse);
  });

  testWidgets('the detail row name keeps Japanese words whole', (tester) async {
    await loadAppFonts(tester);
    final paragraph = await _pumpName(
      tester,
      (context) => const KoreanWordsText(
        'ボールのバウンド練習',
        keepJapaneseLineStarts: true,
        // 詳細表示の行の名前（ListTileの題）は見出しの書体。
        style: TextStyle(
          fontFamily: 'Kuramubon',
          fontSize: 16,
          height: kWrappedNameLineHeight,
        ),
      ),
      width: 120,
    );
    final lines = _lines(paragraph);
    expect(lines, ['ボールの', 'バウンド練習']);
  });
}
