import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/line_break.dart';
import 'package:niarim/widgets/keep_together_text.dart';

import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';

/// 日本語の語が欄の1行に入らないとき、字の途中ではなく文節の切れ目に近い所
/// （助詞の後・2字以上の漢字の続きと後のひらがなの間・始めの副詞の後）で折り、
/// そこでも入らないときだけ字の間で折る。PCの幅600×800の窓・文字2倍の色選択の
/// パネル（146px）で「色がまだありませ / ん。」と語の終わりの字だけが次の行へ
/// 落ちた。
void main() {
  test('splits a word only where a line may break naturally', () {
    expect(japaneseWordPieces('色がまだありません。'), ['色が', 'まだ', 'ありません']);
    expect(japaneseWordPieces('作品をつくる'), ['作品を', 'つくる']);
    expect(japaneseWordPieces('保存できません'), ['保存', 'できません']);
    expect(japaneseWordPieces('表示します'), ['表示', 'します']);
    expect(japaneseWordPieces('読み込みに失敗しました'), ['失敗', 'しました']);
    // カタカナだけの続きと後のひらがなの間も同じ（作品広場のランキングの
    // 「ブロックしたユーザーの作品です」が文字2倍で「ブロックし / た」と
    // 折れた）。
    expect(japaneseWordPieces('ブロックしたユーザーの作品です'), ['ブロック', 'した', '作品', 'です']);
    // 1字の漢字の送り仮名・カタカナだけ・短い語は分けない。
    expect(japaneseWordPieces('書きます'), isEmpty);
    expect(japaneseWordPieces('カリグラフィー'), isEmpty);
    expect(japaneseWordPieces('パレットに'), isEmpty);
    // 語そのものは今までどおり（語の一覧を使う所は変わらない）。
    expect(japaneseWordParts('色がまだありません。'), ['色がまだありません']);
    expect(japaneseKeepParts('色がまだありません。'), ['色がまだありません', '色が', 'まだ', 'ありません']);
  });

  Future<List<String>> linesOf(
    WidgetTester tester,
    String text,
    double width,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: messageText(
                text,
                japaneseWords: true,
                keepLineStarts: true,
                style: const TextStyle(
                  fontFamily: 'HakkouMincho',
                  fontSize: 24,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byType(RichText).last,
    );
    return ParagraphLines(paragraph).lines;
  }

  testWidgets('a word wider than the line breaks after its particle', (
    tester,
  ) async {
    await loadAppFonts(tester);
    // 1行に6字ほど：語「色がまだありません」は入らない。
    final lines = await linesOf(tester, '色がまだありません。', 146);
    expect(lines, ['色がまだ', 'ありません。']);
    // 1行に入る幅では今までどおり語のまま。
    expect(await linesOf(tester, '色がまだありません。', 400), ['色がまだありません。']);
    // かたまりも入らない幅では字の間で折る（欄の外へは出さない）。
    final narrow = await linesOf(tester, '色がまだありません。', 60);
    expect(narrow.length, greaterThan(2));
    expect(narrow.join(), '色がまだありません。');
  });
}
