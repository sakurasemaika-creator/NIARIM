import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/accent_text_theme.dart';
import '../config/font_fallback.dart';
import '../utils/line_break.dart';
import 'button_label_room.dart';
import 'keep_together_text.dart';
import 'pc_density.dart';

/// Centers an empty state in the space after its header. When the contents
/// need more room than is left, the list scrolls past the header by just the
/// overflow.
class EmptyStateSliver extends StatelessWidget {
  const EmptyStateSliver({
    super.key,
    required this.builder,
    this.clearance = 0,
  });

  final Widget Function(Size availableSize) builder;
  final double clearance;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    // Take at least the viewport space left after the preceding slivers (the
    // header) and grow with the contents beyond it. SliverFillRemaining does
    // not fit here: hasScrollBody:false asks a LayoutBuilder child for
    // intrinsic dimensions (unsupported, breaks the viewport), and
    // hasScrollBody:true reports a whole viewport of scroll extent after the
    // header, so a list with nothing in it scrolled by the header's height and
    // showed a full-height scrollbar thumb. An inner scroll view sized to the
    // remainder squeezed the copy into a strip a few pixels tall when the
    // header took most of a short window. Sizing to the contents scrolls the
    // outer list only when they really do not fit.
    builder: (context, constraints) {
      final viewport = constraints.viewportMainAxisExtent;
      final remaining = viewport - constraints.precedingScrollExtent;
      // A header taller than the list leaves no space: give the empty state
      // a whole screen of its own after it.
      final available = math.max(
        0.0,
        (remaining > 0 ? remaining : viewport) - clearance,
      );
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(bottom: clearance),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: available,
              minWidth: constraints.crossAxisExtent,
            ),
            child: builder(Size(constraints.crossAxisExtent, available)),
          ),
        ),
      );
    },
  );
}

/// 一覧画面が空のときに表示する共通プレースホルダー。その一覧の物の印
/// （差し色の文字色・台や枠なし）・くらむぼんの太字タイトル・淡色の補足文・
/// 次の操作という構成を、プロジェクト一覧・共有一覧・ゴミ箱一覧・作品一覧・
/// 素材一覧などすべての一覧画面で統一するために切り出している。
class EmptyStatePlaceholder extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;

  /// 次にできること（絞り込みを外す等）のボタン。
  final Widget? action;

  /// Whether this widget supplies its own scroll viewport. A sizing sliver
  /// can own scrolling instead by setting this to false.
  final bool scrollable;

  /// 画面の下に浮かぶ丸いボタン（ホームの「一番上へ」・＋）の分、中身の下を
  /// 空けるか。空けた所はスクロールする中身の一部なので、見える所は狭く
  /// ならず、中身は空けた所より上で真ん中にそろう（低い画面・大きな文字では
  /// スクロールして浮かぶボタンの上へ出せる）。
  final bool clearFloatingButtons;

  /// 自分でスクロールしない（[scrollable]が偽の）ときに、印の大きさを選ぶ大きさ
  /// （外の一覧の残りの幅と高さ）。渡すと、自分でスクロールするときと同じく
  /// 入る大きさの印にする（低い画面・大きな文字で、案内が浮かぶボタンの下へ
  /// 押し出されない）。
  final Size? fitIn;

  const EmptyStatePlaceholder({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.action,
    this.scrollable = true,
    this.clearFloatingButtons = false,
    this.fitIn,
  });

  /// 浮かぶボタンの分（ボタン56・下の余白16・間16）と、ボタンが上に浮く
  /// 画面の下の帯（ジェスチャーの帯・ボタンの帯）の高さ。
  double _floatingButtonsClearance(BuildContext context) =>
      clearFloatingButtons ? 88 + MediaQuery.paddingOf(context).bottom : 0;

  static const double _maxTextWidth = 432;

  /// 中央にそろえた文（[emptyStateText]）。
  static Widget _centredText(
    BuildContext context,
    String text,
    TextStyle style,
  ) => emptyStateText(context, text, style: style);

  /// 低い画面（横向きのスマホ・小さな窓、大きな文字）か。画面の高さを文字の
  /// 倍率で割った高さで見る。低い画面では丸い印を小さくし、上下の余白を
  /// 詰める（88pxの印と24pxの余白のままだと、印が見える高さを取り、見出し・
  /// 案内が画面の下の端や浮かぶボタンの所で切れた）。部品の大きさではなく
  /// 画面の大きさで決めるので、中身の高さを測らせる一覧
  /// （[scrollable]が偽）の中でも使える。
  static bool _short(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return MediaQuery.sizeOf(context).height / (scale < 1 ? 1 : scale) < 480;
  }

  TextStyle _titleStyle(BuildContext context, ColorScheme scheme) =>
      localizedHeadingStyle(
        context,
        TextStyle(
          color: scheme.onSurface,
          fontSize: isPcDensityContext(context) ? 17 : 16,
          fontWeight: FontWeight.w600,
        ),
      );

  TextStyle _hintStyle(BuildContext context, ColorScheme scheme) => TextStyle(
    color: scheme.onSurfaceVariant,
    fontSize: isPcDensityContext(context) ? 13 : 14,
    height: 1.45,
  );

  /// 印の段（88＝大きい印・56＝小さい印・0＝印を出さない）ごとの、上下の
  /// 余白と印の下の間。
  static EdgeInsets _padding(double badge) => badge >= 88
      ? const EdgeInsets.all(24)
      : const EdgeInsets.symmetric(horizontal: 24, vertical: 12);

  static double _badgeGap(double badge) =>
      badge >= 88 ? 16 : (badge > 0 ? 8 : 0);

  /// 高さ[maxHeight]に入る一番大きな印の段（88・56・無し）。[texts]は
  /// [_textsHeight]で測った文の高さ。どれも入らなければ印を出さない
  /// （文がスクロールせずに見える所を広く取る）。
  double _badgeThatFits(double texts, double maxHeight) {
    for (final badge in const [88.0, 56.0]) {
      if (_padding(badge).vertical +
              EmptyStateIcon.sizeFor(badge) +
              _badgeGap(badge) +
              texts <=
          maxHeight) {
        return badge;
      }
    }
    return 0;
  }

  /// 印を出さなくても、見出し・案内・操作のボタンが高さ[maxHeight]に入らない
  /// か。入らないときは、操作のボタンを見出しのすぐ下（案内の上）に置く
  /// （案内の後に置くと、大きな文字で「検索をやめる」が画面の下・浮かぶ
  /// ボタンの下へ押し出され、スクロールしないと押せなかった）。
  bool _actionFirst(double texts, double maxHeight) =>
      action != null &&
      hint != null &&
      _padding(0).vertical + texts > maxHeight;

  /// 印を出さなくても見出し・案内・操作のボタンが高さ[maxHeight]に入らない
  /// か（[texts]は[_textsHeight]）。入らないときは上下の余白と間を詰め、
  /// ボタンのラベルの上下の余白も字が枠を越えない分だけにする
  /// （320x568・文字2倍・下の帯48pxのスペイン語の空のホームは、見出し
  /// 2行と「Nuevo proyecto」2行のボタンだけで浮かぶ＋ボタンの上の空きを
  /// 使い切り、通常の余白のままだとボタンの下が＋の下に入った）。
  bool _tight(double texts, double maxHeight) =>
      _padding(0).vertical + texts > maxHeight;

  /// 見出し・案内・操作のボタンを並べた高さ（幅[maxWidth]、印は除く）。
  double _textsHeight(
    BuildContext context,
    double maxWidth,
    ColorScheme scheme,
  ) {
    final base = DefaultTextStyle.of(context).style;
    final painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    double heightOf(String text, TextStyle style) {
      // 描く文と同じく、語をつないだ文で測る。
      final shown = _centredText(context, text, style);
      painter
        ..text = shown is KeepTogetherText
            ? shown.joinedSpan(base.merge(style))
            : TextSpan(text: text, style: base.merge(style))
        ..layout(maxWidth: math.min(_maxTextWidth, math.max(0, maxWidth - 48)));
      return painter.height;
    }

    final texts =
        heightOf(title, _titleStyle(context, scheme)) +
        (hint == null ? 0 : 8 + heightOf(hint!, _hintStyle(context, scheme))) +
        // 操作のボタン（高さ48の押せる所）の分。大きな文字（1.5倍より上）
        // では、ボタンの名前が2行に折れることがある（仏語の「Effacer la
        // recherche」）ので2行分と見る。
        (action == null
            ? 0
            : 16 +
                  MediaQuery.textScalerOf(context).scale(20) *
                      (MediaQuery.textScalerOf(context).scale(1) > 1.5
                          ? 2
                          : 1) +
                  28);
    painter.dispose();
    return texts;
  }

  Widget _content(
    BuildContext context,
    ColorScheme scheme,
    double badge, {
    bool actionFirst = false,
    bool tight = false,
  }) => Padding(
    // 詰めるときは上下の余白を取らない（入るときは真ん中寄せで上下に
    // 空きが付き、下は浮かぶボタンの分の空きが続く）。
    padding: tight
        ? const EdgeInsets.symmetric(horizontal: 24)
        : _padding(badge),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (badge > 0)
          // どの一覧が空なのかを文を読む前に分かるよう、その一覧の物の印
          // だけを出す。差し色の丸い台・点線の枠は付けない（空の一覧は
          // どの画面にもあり、差し色は次の操作のボタンのために残す。枠は
          // 何も伝えない飾りだった）。印そのものは差し色の文字色で出す。
          EmptyStateIcon(icon: icon, large: badge >= 88),
        SizedBox(height: _badgeGap(badge)),
        Semantics(
          header: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxTextWidth),
            child: _centredText(context, title, _titleStyle(context, scheme)),
          ),
        ),
        if (actionFirst && action != null) ...[
          SizedBox(height: tight ? 8 : 16),
          _action(context, tight: tight),
        ],
        if (hint != null) ...[
          SizedBox(height: tight ? 4 : (actionFirst ? 16 : 8)),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxTextWidth),
            child: _centredText(context, hint!, _hintStyle(context, scheme)),
          ),
        ],
        if (!actionFirst && action != null) ...[
          SizedBox(height: tight ? 8 : 16),
          _action(context, tight: tight),
        ],
      ],
    ),
  );

  /// 操作のボタン。文と同じ幅（[_maxTextWidth]）までで止める
  /// （幅いっぱいに伸びるボタンの並びが、PC幅で画面の端まで
  /// 伸びて相方と釣り合わなかった。フォント管理の空の一覧）。
  Widget _action(BuildContext context, {required bool tight}) {
    final constrained = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxTextWidth),
      child: action,
    );
    if (!tight) return constrained;
    // 詰めるときは、折り返したラベルの上下の余白を字が枠を越えない分
    // （[buttonLabelRoomBuilder]のroom 0）だけにする。最小の高さは
    // テーマのまま（押せる所は狭くならない）。
    ButtonStyle tightStyle(ButtonStyle? base, double minHeight) =>
        (base ?? const ButtonStyle()).copyWith(
          foregroundBuilder: buttonLabelRoomBuilder(
            minHeight: minHeight,
            room: 0,
          ),
        );
    return FilledButtonTheme(
      data: FilledButtonThemeData(
        style: tightStyle(FilledButtonTheme.of(context).style, 48),
      ),
      child: OutlinedButtonTheme(
        data: OutlinedButtonThemeData(
          style: tightStyle(OutlinedButtonTheme.of(context).style, 48),
        ),
        child: ElevatedButtonTheme(
          data: ElevatedButtonThemeData(
            style: tightStyle(ElevatedButtonTheme.of(context).style, 40),
          ),
          child: TextButtonTheme(
            data: TextButtonThemeData(
              style: tightStyle(TextButtonTheme.of(context).style, 44),
            ),
            child: constrained,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final screenBadge = _short(context) ? 56.0 : 88.0;
    final clearance = _floatingButtonsClearance(context);
    if (!scrollable) {
      var badge = screenBadge;
      var actionFirst = false;
      var tight = false;
      if (fitIn case final size?) {
        final texts = _textsHeight(context, size.width, scheme);
        final fits = _badgeThatFits(texts, size.height - clearance);
        if (fits < badge) badge = fits;
        actionFirst = _actionFirst(texts, size.height - clearance);
        tight = _tight(texts, size.height - clearance);
      }
      return Padding(
        padding: EdgeInsets.only(bottom: clearance),
        child: _content(
          context,
          scheme,
          badge,
          actionFirst: actionFirst,
          tight: tight,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // 高さが分かるときは、入る大きさの印にする（画面の高さで決めた
        // 大きさより大きくはしない）。
        var badge = screenBadge;
        var actionFirst = false;
        var tight = false;
        if (constraints.hasBoundedHeight && constraints.hasBoundedWidth) {
          final texts = _textsHeight(context, constraints.maxWidth, scheme);
          final fits = _badgeThatFits(texts, constraints.maxHeight - clearance);
          if (fits < badge) badge = fits;
          actionFirst = _actionFirst(texts, constraints.maxHeight - clearance);
          tight = _tight(texts, constraints.maxHeight - clearance);
        }
        return SingleChildScrollView(
          child: ConstrainedBox(
            // 幅も使える分いっぱいに取る。Scaffoldのbodyは幅を「最大まで」
            // としか渡さないので、取らないと中身の幅に縮んで左へ寄る。
            constraints: BoxConstraints(
              minHeight: constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : 0,
              minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : 0,
            ),
            child: Padding(
              padding: EdgeInsets.only(bottom: clearance),
              child: _content(
                context,
                scheme,
                badge,
                actionFirst: actionFirst,
                tight: tight,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 空の表示の見出し・案内の文[text]を、中央にそろえて描く（[EmptyStatePlaceholder]
/// と、自分で並べる空の表示〔作品広場・特典の受け取り・メイキング〕）。
///
/// 語（日本語の語〔日本語の表示のときだけ、[japaneseWordParts]〕・韓国語の語・
/// 欧文の語）と数と単位を行の途中で切らず、長音符・小さいかな・閉じ括弧で
/// 行を始めない（[wordsText]）。日本語は字の間のどこでも行を変えるので、
/// 保存したサイズの空の表示が「「このサイズを保存す / る」から…」、お気に入りの
/// 空の表示が「お気 / に入りの…」と語の途中で折れた。欄の1行に入らない語
/// だけは字の間で折る。`Text.data`・読み上げは元の文のまま。
///
/// [keepLastPhrase]・[keep]は[messageText]と同じ。
Widget emptyStateText(
  BuildContext context,
  String text, {
  Key? key,
  TextStyle? style,
  bool keepLastPhrase = false,
  List<String> keep = const [],
}) => wordsText(
  context,
  text,
  key: key,
  style: style,
  textAlign: TextAlign.center,
  keepLastPhrase: keepLastPhrase,
  keep: keep,
);

/// [emptyStateText]と同じ決まりで語をつないだ文（文の前に印を並べる
/// `Text.rich`のように、[emptyStateText]を使えない所のためのもの）。幅
/// [maxWidth]の欄の1行に入る語だけをつなぐ（入らない語は字の間で折る）。
/// 表示する`TextSpan`には元の文を`semanticsLabel`に添えること。
String emptyStateLineText(
  BuildContext context,
  String text, {
  required TextStyle? style,
  required double maxWidth,
}) {
  var drawn = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final painter = TextPainter(
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  final kept = keepPartsTogether(
    text,
    [
      ...koreanWordParts(text),
      if (showsJapanese(context)) ...japaneseWordParts(text),
      ...numberUnitParts(text),
      ...lineStartKeepParts(text),
    ],
    fits: (part) {
      painter
        ..text = TextSpan(text: part, style: drawn)
        ..layout();
      return painter.width <= maxWidth;
    },
  );
  painter.dispose();
  return kept;
}

/// 空の一覧の印：その一覧の物の印（ゴミ箱・フォント・探して見つからない等）を、
/// 差し色の文字色で、台や枠を付けずに出す。[EmptyStatePlaceholder]と、自分で
/// 並べる空の表示（作品広場のフォロー・ブックマーク・通知）で同じ大きさ・色に
/// そろえる。以前は補助の文字色（グレー）だったが、空の表示が寂しく見えた
/// ため温かいテーマ色に寄せた（差し色の文字色は[AccentTextTheme]の決まり
/// で、空の表示の印もその対象。丸い台・点線の枠は付けない）。
class EmptyStateIcon extends StatelessWidget {
  const EmptyStateIcon({super.key, required this.icon, this.large = true});

  final IconData icon;

  /// 大きい印（40px）か、低い画面・狭い所の小さい印（28px）か。
  final bool large;

  /// 印の段（88・56・0）ごとの印の大きさ。
  static double sizeFor(double badge) =>
      badge >= 88 ? 40 : (badge > 0 ? 28 : 0);

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: large ? 40 : 28, color: AccentTextTheme.of(context));
}
