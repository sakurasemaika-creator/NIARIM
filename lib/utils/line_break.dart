import 'dart:ui' show Locale;

import 'package:intl/intl.dart';

/// 単語結合子（U+2060）。幅も字形も持たず、両側での折り返しを禁じる。
const String _wordJoiner = '\u2060';

final RegExp _hangul = RegExp(r'[\uAC00-\uD7A3\u1100-\u11FF\u3130-\u318F]');

/// 韓国語の文を、語（空白で区切られた単位）の途中で折り返さないようにする。
///
/// 韓国語は語を空白で区切って書き、折り返しも空白の所で行うのが普通
/// （CSSの`word-break: keep-all`）。Flutterの折り返しはハングルを漢字と
/// 同じく「どの字の間でも折り返せる」扱いにするため、「애니메이션 만들기」が
/// 「애니메이션 만들／기」のように語の途中で切れる。語の中の字の間に
/// 単語結合子を挟み、空白の所でだけ折り返すようにする。
///
/// ハングルを含まない文はそのまま返す（日本語・中国語は字の間で折り返すのが
/// 正しく、ここで結合すると長い語が折り返せなくなる）。語そのものが
/// 表示幅より長い場合は折り返せなくなるので、短い見出し・ボタンの文言に
/// 使うこと。
String keepKoreanWordsTogether(String text) {
  if (!_hangul.hasMatch(text)) return text;
  final out = StringBuffer();
  String? previous;
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (previous != null &&
        !_isBreakable(previous) &&
        !_isBreakable(char) &&
        previous != _wordJoiner &&
        char != _wordJoiner) {
      out.write(_wordJoiner);
    }
    out.write(char);
    previous = char;
  }
  return out.toString();
}

bool _isBreakable(String char) => char.trim().isEmpty;

/// 文[text]の中の[parts]（日付・時刻など）を、それぞれ行の途中で折り返さない
/// ひとかたまりにする。かたまりの中の空白は改行しない空白（U+00A0）にし、
/// ほかの字の間には語結合子を挟む（数字・記号・ハングル・漢字のどの間でも
/// 折り返さない）。かたまりの外の空白では今までどおり折り返せる。
///
/// [fits]を渡すと、それが偽を返すかたまり（1行に入らないもの）はそのままに
/// する（かたまりにすると、行に入らないとき字の途中で切れる）。[fits]には
/// かたまりにした後の文を渡す。表示する`Text`には[plainSemanticsLabel]か
/// 元の文を読み上げに添えること。
String keepPartsTogether(
  String text,
  Iterable<String> parts, {
  bool Function(String part)? fits,
}) {
  var result = text;
  for (final part in parts) {
    if (part.isEmpty) continue;
    final at = result.indexOf(part);
    if (at < 0) continue;
    final joined = StringBuffer();
    String? previous;
    for (final rune in part.runes) {
      var char = String.fromCharCode(rune);
      if (char == ' ') char = '\u00A0';
      if (previous != null && !_isBreakable(previous) && !_isBreakable(char)) {
        joined.write(_wordJoiner);
      }
      joined.write(char);
      previous = char;
    }
    final kept = joined.toString();
    if (fits != null && !fits(kept)) continue;
    result = result.replaceRange(at, at + part.length, kept);
  }
  return result;
}

/// [when]を日付（`yMd`）と時刻（`jm`）の書き方で含む文[line]を、日付・時刻の
/// 途中と韓国語の語の途中では折り返さないようにする（狭い行・大きな文字で、
/// 「2026. 11. 13. 오 / 후 6:19」のように午後の途中で切れた）。日付と時刻の
/// 間・ほかの語との間の空白では折り返せる。[fits]は[keepPartsTogether]と同じ
/// （1行に入らない日付・時刻・語はそのまま）。
String keepDateTimeTogether(
  String line,
  DateTime when,
  String localeName, {
  bool Function(String part)? fits,
}) => keepKoreanWordsTogetherWhere(
  keepPartsTogether(line, [
    DateFormat.yMd(localeName).format(when),
    DateFormat.jm(localeName).format(when),
  ], fits: fits),
  fits ?? (_) => true,
);

/// 行の頭に置かない字（長音・小書きの仮名）。前の字と同じ行に残す
/// （日本語の行頭禁則）。
const String _noLineStart = 'ーぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ';

/// [char]が、行の頭に置かない字（長音・小書きの仮名）か。
bool isNoLineStartCharacter(String char) =>
    char.isNotEmpty && _noLineStart.contains(char);

/// 文[text]の長音（ー）・小書きの仮名（ッ・ョ等）を、前の字と同じ行に残す
/// （前に単語結合子を挟む）。Flutterの行分けはこれらの前でも行を変える
/// ので、名前が「(コピ / ー 2)」「ファーストショ / ット」のように長音・
/// 小書きの仮名から始まる行に折れた。表示する文にだけ入れ、読み上げ・
/// 文での検索には元の文を渡す（[plainSemanticsLabel]）。
String keepJapaneseLineStartsAttached(String text) {
  if (!text.runes.any((rune) => _noLineStart.runes.contains(rune))) {
    return text;
  }
  final out = StringBuffer();
  String? previous;
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (previous != null &&
        _noLineStart.contains(char) &&
        previous.trim().isNotEmpty &&
        previous != _wordJoiner) {
      out.write(_wordJoiner);
    }
    out.write(char);
    previous = char;
  }
  return out.toString();
}

/// [text]にハングルが入っているか。
bool containsHangul(String text) => _hangul.hasMatch(text);

/// ファイル名の区切りの記号（「_」「.」「-」）。
final RegExp _fileNameSeparators = RegExp(r'[_.-]');

/// 空白の無いファイル名（「walk_cycle_loop.gif」等）に、区切りの記号
/// （「_」「.」「-」）の前で行を変えてよい印（幅の無い空白 U+200B）を入れる。
///
/// 印が無いと、行に入らない名前は入る所までの字で切れ、
/// 「walk_cycle_loop.gi / f」「discarded_take_03.m / p4」のように最後の字だけ
/// 次の行へ送られた。書き出した作品の詳細の行（ExportedWorkCard）と同じ
/// 決まり。表示する文にだけ入れ、読み上げ・文での検索には元の名前を渡す。
/// ハングルを含む名前はそのまま返す（語の途中で折り返さない処理
/// 〔[keepKoreanWordsTogetherWhere]〕に任せる）。
String breakableAtFileSeparators(String name) {
  if (containsHangul(name)) return name;
  return name.replaceAllMapped(_fileNameSeparators, (m) => '\u200B${m[0]}');
}

/// [keepKoreanWordsTogether]と同じく韓国語の語の途中で折り返さないように
/// するが、[fits]が偽を返す語（1行に入らない長い語）はそのままにする（語の
/// 途中で折り返せないと、行からはみ出す）。作品名のように長さの決まって
/// いない文に使う。[fits]には語結合子を挟んだ後の語を渡す（語結合子にも
/// 字の間隔〔letterSpacing〕が付くので、挟んだ後の幅で測る）。
String keepKoreanWordsTogetherWhere(
  String text,
  bool Function(String word) fits,
) {
  if (!_hangul.hasMatch(text)) return text;
  return text.splitMapJoin(
    RegExp(r'\S+'),
    onMatch: (match) {
      final word = match[0]!;
      if (!_hangul.hasMatch(word)) return word;
      final joined = keepKoreanWordsTogether(word);
      return fits(joined) ? joined : word;
    },
  );
}

/// 字の間のどこでも折り返せる字（漢字・ひらがな・カタカナ）。
final RegExp _cjkLetter = RegExp(r'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF]');

/// 名前を囲む引用符。
const String _quotationMarks = '「」『』“”‘’«»"\'';

/// 文[text]の中の名前[phrase]（押すボタンの名前など）を、すぐ外の引用符ごと
/// 行の途中で折り返さないようにする。
///
/// 日本語・中国語は字の間のどこでも折り返せるので、「もう一度「はじめる」を
/// 押してください」が「「はじ／める」」のように、押すボタンの名前の途中で
/// 切れる。名前とそのすぐ外の引用符の字の間に単語結合子を挟む。
///
/// 名前に漢字・かなが無いとき（英語・フランス語など、語を空白で区切る言語）は
/// そのまま返す。語の途中では折り返されず、空白の所の折り返しは単語結合子
/// では止められない。韓国語は文全体を[keepKoreanWordsTogether]に通すこと。
/// 表示する`Text`には[plainSemanticsLabel]を添える。
String keepPhraseTogether(String text, String phrase) {
  if (phrase.isEmpty || !_cjkLetter.hasMatch(phrase)) return text;
  final out = StringBuffer();
  var from = 0;
  while (true) {
    final at = text.indexOf(phrase, from);
    if (at < 0) break;
    var start = at;
    var end = at + phrase.length;
    if (start > from && _quotationMarks.contains(text[start - 1])) start--;
    if (end < text.length && _quotationMarks.contains(text[end])) end++;
    out
      ..write(text.substring(from, start))
      ..write(
        text
            .substring(start, end)
            .runes
            .map(String.fromCharCode)
            .join(_wordJoiner),
      );
    from = end;
  }
  out.write(text.substring(from));
  return out.toString();
}

/// 語結合子を入れた表示の文[shown]を出す`Text`の`semanticsLabel`。
///
/// 語結合子は字形を持たないが、読み上げ（TalkBack）・点字には字として渡り、
/// 音節ごとに区切りが入る。語結合子を除いた元の文を返し、語結合子が無ければ
/// null（`Text`の既定どおり表示の文を読む）を返す。
/// [keepKoreanWordsTogether]を通した文を出すときは必ず添えること。
String? plainSemanticsLabel(String shown) =>
    shown.contains(_wordJoiner) ? shown.replaceAll(_wordJoiner, '') : null;

/// 行の始めに来てはいけない字（日本語の行頭禁則）：長音符「ー」、小さいかな、
/// 閉じ括弧・句読点。
///
/// ーぁぃぅぇぉっゃゅょゎゕゖァィゥェォッャュョヮヵヶ
/// ㇰㇱㇲㇳㇴㇵㇶㇷㇸㇹㇺㇻㇼㇽㇾㇿ
/// 、。，．・：；？！）」』】〕〉》〙〗］｝’”)]},.:;?!
///
/// 字を照らし合わせるためのもので画面には出さないので、同梱の書体に無い字
/// （小さいかなの一部・アイヌ語の小書きのカタカナ等）も入れられるよう、
/// 逃がし文字で書く。[_noLineStart]（長音・小書きの仮名だけ）より広い。
const String _noLineStartOrClosing =
    '\u30FC\u3041\u3043\u3045\u3047\u3049\u3063\u3083\u3085\u3087'
    '\u308E\u3095\u3096\u30A1\u30A3\u30A5\u30A7\u30A9\u30C3\u30E3'
    '\u30E5\u30E7\u30EE\u30F5\u30F6\u31F0\u31F1\u31F2\u31F3\u31F4'
    '\u31F5\u31F6\u31F7\u31F8\u31F9\u31FA\u31FB\u31FC\u31FD\u31FE'
    '\u31FF\u3001\u3002\uFF0C\uFF0E\u30FB\uFF1A\uFF1B\uFF1F\uFF01'
    '\uFF09\u300D\u300F\u3011\u3015\u3009\u300B\u3019\u3017\uFF3D'
    '\uFF5D\u2019\u201D)]},.:;?!';

/// 文[text]の中の、行の始めに来てはいけない字（長音符・小さいかな・閉じ
/// 括弧・句読点）の続きと、そのすぐ前の字を合わせた部分（「カリグラフィー」の
/// 「フィー」）。`KeepTogetherText`の`keep`に渡すと、その字の前で行を変え
/// ない（Flutterは長音符・小さいかなの前でも行を変え、「カリグラフィ / ー」
/// と長音符で始まる行ができた）。文の始め・空白の後の字は数えない。
List<String> lineStartKeepParts(String text) {
  final parts = <String>[];
  var i = 1;
  while (i < text.length) {
    if (!_noLineStartOrClosing.contains(text[i]) || _isBreakable(text[i - 1])) {
      i++;
      continue;
    }
    // すぐ前の字（サロゲートペアなら2単位）から、禁則の字の続きの終わりまで。
    var start = i - 1;
    if (start > 0 &&
        text.codeUnitAt(start) >= 0xDC00 &&
        text.codeUnitAt(start) <= 0xDFFF) {
      start--;
    }
    var end = i + 1;
    while (end < text.length && _noLineStartOrClosing.contains(text[end])) {
      end++;
    }
    parts.add(text.substring(start, end));
    i = end;
  }
  return parts;
}

/// ひらがな。
final RegExp _hiragana = RegExp(r'[\u3041-\u309F]');

/// 日本語の語（文節）の始まりになる字：漢字・カタカナ・英数字・開き括弧。
final RegExp _phraseHead = RegExp(
  r'[\u30A0-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF'
  r'A-Za-z0-9\uFF10-\uFF19\uFF21-\uFF3A\uFF41-\uFF5A（「『【]',
);

/// 字（文字・数字）。句読点・括弧・空白は数えない。
final RegExp _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// 日本語の文[text]の最後の語（ひらがなの後で漢字・カタカナ・英数字が
/// 始まる所から文の終わりまで）。最後の語が[minLetters]字より短いときは、
/// その前の語の始まりまで広げる（「見る」→「詳しく見る」）。
/// `KeepTogetherText`の`keep`に渡すと、最後の行へ送る字を語の途中から
/// 取らない（欄の1行に入らなければ普通に折る）。
///
/// 日本語は字と字の間のどこでも行を変えるので、ボタンの名前が1字分だけ
/// 欄に入らないと「プレミアム会員について詳しく見 / る」と最後の1字だけが
/// 次の行に出た。最後の語をつなぐと、「プレミアム会員について / 詳しく
/// 見る」と語の境目で折る。ひらがなの無い文（中国語など）・語の境目の無い
/// 文・最後の語が文の中にほかにもある文は何もしない（空のリスト）。
List<String> japaneseLastPhraseParts(String text, {int minLetters = 3}) {
  if (!_hiragana.hasMatch(text)) return const [];
  for (var i = text.length - 1; i > 0; i--) {
    if (!_hiragana.hasMatch(text[i - 1]) || !_phraseHead.hasMatch(text[i])) {
      continue;
    }
    final tail = text.substring(i);
    if (_letter.allMatches(tail).length < minLetters) continue;
    return text.indexOf(tail) == i ? [tail] : const [];
  }
  return const [];
}

/// 漢字（々〆ヶを含む）。
final RegExp _kanji = RegExp(
  r'[\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF\u3005\u3006\u30F6]',
);

/// カタカナ（長音符を含み、中黒「・」は含まない）。
final RegExp _katakanaLetter = RegExp(
  r'[\u30A1-\u30FA\u30FC-\u30FF\u31F0-\u31FF]',
);

/// 英字・数字（全角を含む）。
final RegExp _latinOrDigit = RegExp(
  r'[A-Za-z0-9\uFF10-\uFF19\uFF21-\uFF3A\uFF41-\uFF5A]',
);

/// 漢字の続きの後に1字だけ挟まって、前後の漢字を1つの語にするひらがな
/// （動詞の連用形の終わり：「読み込み」「書き出し」「切り替え」「受け取り」）。
/// 助詞になる字（に・で・て・へ・を・は・が・の・と・も）は含めない（「作品を
/// 保存」は2つの語）。
const String _compoundJoint = 'いきぎしじちひびみりえけげせぜべめれ';

/// 数字（全角を含む）。
final RegExp _digit = RegExp(r'[0-9\uFF10-\uFF19]');

/// 後ろの漢字の語に付く接頭の字（「お気に入り」「ご利用」）。
const String _honorificPrefix = 'おご';

/// 日本語の文[text]の語（漢字の続き・カタカナの続き・英数字の続きに、すぐ
/// 後のひらがな〔送り仮名・助詞〕を足したもの。ひらがなで始まる語はひらがなの
/// 続き）。2字以上の語だけを返す。`KeepTogetherText`の`keep`に渡すと、語の
/// 途中では行を変えず、語と語の間（ひらがなの後・漢字とカタカナの境目・
/// 記号や括弧の所）で行を変える（欄の1行に入らない語だけは字の間で折る）。
///
/// 漢字の語の前の「お」「ご」は後ろの語に付け（「お / 気に入り」と折らない）、
/// 漢字の間に動詞の連用形の終わりが1字だけ挟まる複合語（「読み込み」
/// 「書き出し」「切り替え」）と「気に入」、数とすぐ後の漢字の語（「20件表示
/// します」）は1つの語にする（空の表示が「読み / 込む」「お気に / 入りの」
/// 「20件表示しま / す」と語の途中で折れた）。
///
/// 日本語は字と字の間のどこでも行を変えるので、特典の名前が360pxの幅で
/// 「…（メイキング動 / 画を含む）」と語の途中で折れた。ひらがなの無い漢字
/// だけの文（中国語）では漢字の続きが文全体になるので、日本語の表示のときだけ
/// 使うこと。
List<String> japaneseWordParts(String text) {
  int kind(String char) {
    if (_kanji.hasMatch(char)) return 1;
    if (_katakanaLetter.hasMatch(char)) return 2;
    if (_latinOrDigit.hasMatch(char)) return 3;
    if (_hiragana.hasMatch(char)) return 4;
    return 0;
  }

  final parts = <String>[];
  final chars = [for (final rune in text.runes) String.fromCharCode(rune)];
  // [at]の字が、すぐ後の漢字の語に付く「お」「ご」か。
  bool prefixAt(int at) =>
      at + 1 < chars.length &&
      _honorificPrefix.contains(chars[at]) &&
      kind(chars[at + 1]) == 1;
  // ひらがなの続きを[from]から伸ばした終わり（「お」「ご」の前で止める）。
  int hiraganaEnd(int from) {
    var end = from;
    while (end < chars.length && kind(chars[end]) == 4 && !prefixAt(end)) {
      end++;
    }
    return end;
  }

  var i = 0;
  while (i < chars.length) {
    final prefixed = prefixAt(i);
    final head = prefixed ? 1 : kind(chars[i]);
    if (head == 0) {
      i++;
      continue;
    }
    var end = prefixed ? i + 1 : i;
    if (head == 4) {
      end = hiraganaEnd(i);
    } else {
      var run = head;
      while (end < chars.length && kind(chars[end]) == run) {
        end++;
      }
      // 数のすぐ後の漢字（「20件表示します」）は数と同じ語。
      if (run == 3 &&
          end < chars.length &&
          kind(chars[end]) == 1 &&
          _digit.hasMatch(chars[end - 1])) {
        run = 1;
      }
      while (true) {
        while (end < chars.length && kind(chars[end]) == run) {
          end++;
        }
        // 漢字の間に連用形の終わりが1字（「読み込み」）、または「気に入」。
        final bridges =
            run == 1 &&
            end + 1 < chars.length &&
            kind(chars[end + 1]) == 1 &&
            (_compoundJoint.contains(chars[end]) ||
                (chars[end] == 'に' &&
                    chars[end - 1] == '気' &&
                    chars[end + 1] == '入'));
        if (!bridges) break;
        end++;
      }
      end = hiraganaEnd(end);
    }
    if (end - i > 1) parts.add(chars.sublist(i, end).join());
    i = end;
  }
  return parts;
}

/// 語の後ろのひらがなの始めに付いたとき、その後で行を変えてよい助詞。
const String _particles = 'がをにはでともへやの';

/// ひらがなの続きの始めにあるとき、その後で行を変えてよい副詞。
const List<String> _leadingAdverbs = [
  'いつでも',
  'すべて',
  'あとで',
  'まだ',
  'もう',
  'すぐ',
  'また',
  'まず',
];

/// [japaneseWordParts]の語を、欄の1行に入らないときに折ってよい所（文節の
/// 切れ目に近い所）で分けたかたまり（2字以上で、語より小さいもの）。
///
/// 折ってよい所は、語の前の漢字・カタカナ・英数字の続きのすぐ後の助詞の後
/// （「色が / まだありません」「作品を / つくる」。「保存で / きません」のような
/// 「でき」「です」「でし」は助詞ではない）、助詞が無ければ2字以上の漢字だけ・
/// カタカナだけの続きとその後のひらがなの間（「表示 / します」「保存 /
/// できません」「ブロック / した」。1字の漢字の送り仮名〔「書 / きます」〕では
/// 折らない）、ひらがなの続きの始めの副詞の後（「まだ / ありません」）。
///
/// `KeepTogetherText`の`keep`に語と一緒に渡すと、語が欄の1行に入るときは語の
/// まま、入らないときはこのかたまりの間で折り、かたまりも入らないときだけ字の
/// 間で折る（「色がまだありませ / ん。」と語の終わりの字だけが次の行へ落ちた）。
List<String> japaneseWordPieces(String text) => [
  for (final word in japaneseWordParts(text)) ..._piecesOf(word),
];

/// 利用者が付けた名前[name]を日本語の名前として折るか：日本語の語
/// （[japaneseWordParts]）があり、日本語の表示（[locale]）か、かなを含む名前。
/// 中国語の表示の漢字だけの名前は、漢字の続きが名前の全部になるので偽。
bool isJapaneseName(String name, Locale? locale) =>
    japaneseWordParts(name).isNotEmpty &&
    (locale?.languageCode == 'ja' || _kanaLetter.hasMatch(name));

/// ひらがな・カタカナ（長音符を含む）。
final RegExp _kanaLetter = RegExp(r'[\u3041-\u309F\u30A1-\u30FA\u30FC-\u30FF]');

/// 文[text]の日本語の語（[japaneseWordParts]）を途中で折り返さないかたまりに
/// する（字の間に語結合子を入れる）。語が[fits]（欄の1行に入るか）でないときは、
/// 語の中の折ってよい所（[japaneseWordPieces]）のかたまりのうち入るものだけを
/// つなぐ。作品・フォルダの名前が「ボールのバウン / ド」と語の途中で折れた
/// （2026-12-06）。表示する文にだけ入れ、読み上げ・文での検索には元の文を渡す。
///
/// [text]にすでに入っている語結合子（行頭の禁則の[keepJapaneseLineStartsAttached]、
/// 韓国語の語）は残し、[fits]には、つないだ後に途中で折れなくなる字の続き
/// （前後のすでにつないだ字を含む）を渡す。語のかけらごとに測ると、禁則で
/// つないだ字と合わせて1行より長い続きができ、行の途中の思わぬ所で折れた
/// （「ファーストショ / ットの」）。
String keepJapaneseWordsWhere(String text, bool Function(String part) fits) {
  // 見えない字（語結合子・幅の無い空白）を除いた文で語を探し、元の文の位置へ写す。
  final plain = StringBuffer();
  final at = <int>[];
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == 0x2060 || unit == 0x200B) continue;
    at.add(i);
    plain.writeCharCode(unit);
  }
  final letters = plain.toString();
  final words = japaneseWordParts(letters);
  if (words.isEmpty) return text;
  // glued[i]：letters の i 番目と i+1 番目の字の間で行を変えない。
  final glued = List<bool>.generate(letters.length - 1, (i) {
    for (var k = at[i] + 1; k < at[i + 1]; k++) {
      if (text.codeUnitAt(k) == 0x2060) return true;
    }
    return false;
  });
  // [start]〜[end]をつないだとき、途中で折れなくなる字の続きが入るなら、つなぐ。
  bool joinIfFits(int start, int end) {
    if (end - start < 2) return false;
    var from = start;
    while (from > 0 && glued[from - 1]) {
      from--;
    }
    var to = end;
    while (to < letters.length && glued[to - 1]) {
      to++;
    }
    if (!fits(letters.substring(from, to))) return false;
    for (var i = start; i < end - 1; i++) {
      glued[i] = true;
    }
    return true;
  }

  var cursor = 0;
  for (final word in words) {
    final start = letters.indexOf(word, cursor);
    if (start < 0) continue;
    cursor = start + word.length;
    // 英数字だけの語は、もともと語の途中で行を変えない。
    if (!_cjkLetter.hasMatch(word) && !_kanji.hasMatch(word)) continue;
    if (joinIfFits(start, cursor)) continue;
    var pieceCursor = start;
    for (final piece in japaneseWordPieces(word)) {
      final pieceStart = letters.indexOf(piece, pieceCursor);
      if (pieceStart < 0 || pieceStart >= cursor) break;
      pieceCursor = pieceStart + piece.length;
      joinIfFits(pieceStart, pieceCursor);
    }
  }
  final out = StringBuffer(text.substring(0, at.first));
  for (var i = 0; i < letters.length; i++) {
    out.writeCharCode(text.codeUnitAt(at[i]));
    final next = i + 1 < letters.length ? at[i + 1] : text.length;
    final between = text.substring(at[i] + 1, next);
    if (i + 1 < letters.length && glued[i] && !between.contains(_wordJoiner)) {
      out
        ..write(_wordJoiner)
        ..write(between.replaceAll('\u200B', ''));
    } else {
      out.write(between);
    }
  }
  return out.toString();
}

/// [japaneseWordParts]の語と、その語を折ってよい所で分けたかたまり
/// （[japaneseWordPieces]）。`KeepTogetherText`の`keep`に渡すもの。
List<String> japaneseKeepParts(String text) => [
  ...japaneseWordParts(text),
  ...japaneseWordPieces(text),
];

List<String> _piecesOf(String word) {
  final chars = [for (final rune in word.runes) String.fromCharCode(rune)];
  bool hiragana(int at) => _hiragana.hasMatch(chars[at]);
  // 語の後ろのひらがなの続きの始まり。
  var tail = chars.length;
  while (tail > 0 && hiragana(tail - 1)) {
    tail--;
  }
  final breaks = <int>{};
  var rest = tail;
  if (tail > 0 && tail < chars.length) {
    final next = tail + 1 < chars.length ? chars[tail + 1] : '';
    final particle =
        _particles.contains(chars[tail]) &&
        !(chars[tail] == 'で' && 'きすし'.contains(next));
    if (particle) {
      rest = tail + 1;
      breaks.add(rest);
    } else if (tail >= 2 &&
        (chars.sublist(0, tail).every((c) => _kanji.hasMatch(c)) ||
            chars.sublist(0, tail).every((c) => _katakanaLetter.hasMatch(c)))) {
      breaks.add(tail);
    }
  }
  if (rest < chars.length) {
    final remainder = chars.sublist(rest).join();
    for (final adverb in _leadingAdverbs) {
      if (remainder.startsWith(adverb) &&
          remainder.length - adverb.length >= 2) {
        breaks.add(rest + adverb.length);
        break;
      }
    }
  }
  breaks.removeWhere((at) => at <= 0 || at >= chars.length);
  if (breaks.isEmpty) return const [];
  final cuts = [0, ...breaks.toList()..sort(), chars.length];
  return [
    for (var i = 0; i + 1 < cuts.length; i++)
      if (cuts[i + 1] - cuts[i] > 1) chars.sublist(cuts[i], cuts[i + 1]).join(),
  ];
}
