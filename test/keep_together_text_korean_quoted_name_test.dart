// 韓国語の文で、かぎ括弧で囲んだ名前（「사용법 보기」）の後ろに助詞が
// 空白なしで続くとき（「사용법 보기」에서）、名前を1つのかたまりにする
// 決まりと、語（空白で区切った単位）を途中で切らない決まりの両方を
// 守ること。
//
// 以前は、名前と重なる韓国語の語（「보기」에서」）を語の側から除いて
// いたので、助詞が名前から離れて「」／에서」「에／서」と語の途中で
// 折れた（使い方の6ページ目。名前と助詞を合わせたかたまりが1行に
// 入らない幅では、名前だけをつながず、語はつないだままにする）。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/keep_together_text.dart';

import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';
import 'helpers/word_breaks.dart';

void main() {
  testWidgets('a Korean particle after a quoted name stays with its word', (
    tester,
  ) async {
    await loadAppFonts(tester);
    final ko = lookupAppLocalizations(const Locale('ko'));
    final texts = [
      ko.tutorialPage4Step3,
      ko.tutorialPage6Step1,
      ko.tutorialPage6Step3,
    ];
    final problems = <String>[];
    for (final text in texts) {
      // 使い方の手順と同じ描き方（名前はかたまり、韓国語の語も切らない）。
      final keep = [for (final m in RegExp('「[^」]+」').allMatches(text)) m[0]!];
      for (final fontSize in const [15.0, 30.0]) {
        for (var width = 120.0; width <= 360; width += 4) {
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: SizedBox(
                  width: width,
                  child: messageText(
                    text,
                    keepLastPhrase: true,
                    keep: keep,
                    style: TextStyle(fontSize: fontSize, height: 1.5),
                  ),
                ),
              ),
            ),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.byType(RichText),
          );
          final at = '$text ${width.toInt()}px font$fontSize';
          for (final broken in wordsBrokenThatFit(paragraph)) {
            problems.add('$at: $broken');
          }
          final outside = ParagraphLines(paragraph).charsOutsideWidth();
          if (outside.isNotEmpty) {
            problems.add('$at: outside the column: $outside');
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
