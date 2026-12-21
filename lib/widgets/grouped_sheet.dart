import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/font_fallback.dart';
import 'action_beside_or_below.dart';
import 'keep_together_text.dart';
import 'menu_surface.dart';
import 'pc_density.dart';

/// 意味のまとまった行を1枚の面（シート）に載せる。
///
/// 画面の用紙（パネルの背景色）の上に、メニューの背景色の面を1枚だけ置き、
/// 行どうしは字の始まりから引いた細い線で分ける。行ごとに影のついたカードを
/// 浮かせて隙間で分ける作りにしない（どの行も同じ重さの箱になり、まとまりが
/// 読めない）。影は付けない（浮かぶのはダイアログ・メニュー・知らせ・浮かぶ
/// ボタンだけ）。
///
/// [title]は面の上に置くまとまりの名前（見出しとして読み上げる）、[footer]は
/// 面の下に置く補足。面の中はメニューの面のテーマ（[MenuSurface]）で描くので、
/// 本文とメニューの文字色を分けたテーマでも、行の文字はメニューの文字色になる。
class GroupedSheet extends StatelessWidget {
  const GroupedSheet({
    super.key,
    this.title,
    this.footer,
    this.dividerIndent = rowInset,
    required this.children,
  });

  final String? title;
  final String? footer;
  final List<Widget> children;

  /// [SheetRow]でない行の上の区切りの線の始まり（行の名前の書き始めに
  /// そろえる。先頭に印を置いた行なら[SheetRow.textStart]と同じ値）。
  final double dividerIndent;

  /// 面の角の丸み。
  static const double radius = 16;

  /// 行の左右の余白（まとまりの名前・補足もこの位置から書き始める）。
  static const double rowInset = 16;

  /// PC密度での行の左右の余白。スマホ基準の16px・行高56/68pxのままだと
  /// PCの設定一覧で見える行数が少なかった（2026-12-17の圧縮）。
  static const double pcRowInset = 10;

  /// いまの画面での行の左右の余白。
  static double rowInsetOf(BuildContext context) =>
      isPcDensityContext(context) ? pcRowInset : rowInset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pc = isPcDensityContext(context);
    final inset = pc ? pcRowInset : rowInset;
    final sheetColor = theme.cardTheme.color ?? scheme.surface;
    final rule =
        theme.dividerTheme.color ?? scheme.outlineVariant.withValues(alpha: .6);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        final next = children[i];
        rows.add(
          next is SheetRow
              // 印を外す幅・文字の大きさでは、線も名前の始まり（行の余白）から。
              ? LayoutBuilder(
                  builder: (context, constraints) => Divider(
                    height: 1,
                    thickness: 1,
                    indent: next.textStartIn(context, constraints.maxWidth),
                  ),
                )
              : Divider(
                  height: 1,
                  thickness: 1,
                  indent: next is SheetDividerStart
                      ? (next as SheetDividerStart).dividerStart
                      : (pc && dividerIndent == rowInset
                            ? pcRowInset
                            : dividerIndent),
                ),
        );
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              inset,
              0,
              inset,
              pc ? 4 : 8,
            ),
            child: Semantics(
              header: true,
              child: messageText(
                title!,
                keepLineStarts: true,
                japaneseWords: showsJapanese(context),
                style: localizedHeadingStyle(
                  context,
                  TextStyle(
                    fontSize: pc ? 12 : 14,
                    height: kHeadingLineHeight,
                    letterSpacing: 0.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        MenuSurface(
          child: Builder(
            builder: (context) => ListTileTheme.merge(
              // 面の中のスイッチ・チェック・ラジオ・開閉の行（ListTile）も、
              // SheetRowと同じ行間・補足の書式・左右の余白で並べる。テーマの
              // 名前の書式は行間を持たず、2行に折れると行どうしが接していた。
              // 名前の字は今までどおり14px（長い名前の多い一覧で、狭い幅・
              // 大きな文字でも長い語が1行に入る）。
              titleTextStyle: SheetRow.titleStyleOf(
                context,
                fontSize: pc ? 13 : 14,
              ),
              subtitleTextStyle: SheetRow.subtitleStyleOf(context),
              dense: pc ? true : null,
              visualDensity: pc ? VisualDensity.compact : null,
              minVerticalPadding: pc ? PcDensity.listRowVerticalPadding : null,
              minTileHeight: pc ? PcDensity.listTileHeight : null,
              horizontalTitleGap: pc ? 6 : null,
              minLeadingWidth: pc ? 20 : null,
              contentPadding: EdgeInsets.symmetric(horizontal: inset),
              child: Material(
                color: sheetColor,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(pc ? 10 : radius),
                  side: BorderSide(color: rule),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: rows,
                ),
              ),
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              inset,
              pc ? 4 : 8,
              inset,
              0,
            ),
            child: messageText(
              footer!,
              keepLineStarts: true,
              japaneseWords: showsJapanese(context),
              style: TextStyle(
                fontSize: pc ? 11 : 12,
                height: pc ? 1.35 : 1.5,
                color: scheme.onSurface.withValues(alpha: 0.87),
              ),
            ),
          ),
      ],
    );
  }
}

/// [GroupedSheet]の中の自前の行で、上の区切りの線を行の名前の書き始めから
/// 引くもの（[SheetRow]と同じ位置。色の見本を先頭に置いた行など）。
abstract interface class SheetDividerStart {
  /// 上の区切りの線の始まり（行の左端から）。
  double get dividerStart;
}

/// [GroupedSheet]の1行：先頭の印・名前・補足・末尾（値・スイッチ・矢印）。
///
/// 先頭の印は差し色の下地に載せず、補助の文字色で描く（差し色は押せる主な
/// 操作・選んでいる状態・リンクのためにとっておく）。押せる行で[trailing]が
/// 無ければ、行の先へ進むことを表す矢印を末尾に出す。
class SheetRow extends StatelessWidget {
  const SheetRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron,
    this.enabled = true,
    this.selected = false,
  });

  final IconData? icon;

  /// [icon]の代わりに置く部品（Font Awesomeの印など）。24pxの枠に収める。
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// 末尾の矢印。省略すると「押せて、[trailing]が無い」ときだけ出す。
  final bool? showChevron;

  /// 偽なら押せない行として薄く描く（Materialの使えない部品と同じ38%）。
  /// 矢印は残し、押せるようになれば先へ進む行だと分かるようにする。
  final bool enabled;

  /// 選んでいる行（設定のマスター・ディテールの現在地等）。背景を
  /// テーマの選択色にし、右端の印だけに頼らない。
  final bool selected;

  static const double _iconBox = 24;
  static const double _iconGap = 16;
  static const double _pcIconBox = 18;
  static const double _pcIconGap = 8;
  static const double _chevronRoom = 8 + 20;

  /// 行の名前の書式（見出しの書体・[fontSize]（15px）・行間
  /// [kHeadingLineHeight]。1.3では、折れた名前の2行目の始めの「É」が上の
  /// 行の「p」に重なった）。
  static TextStyle titleStyleOf(BuildContext context, {double fontSize = 15}) {
    // 既定の15pxはスマホ基準。PC密度では項目名13px（PcDensity.fontTitle）。
    final size = fontSize == 15 && isPcDensityContext(context)
        ? PcDensity.fontTitle
        : fontSize;
    return DefaultTextStyle.of(context).style.merge(
      localizedHeadingStyle(
        context,
        TextStyle(fontSize: size, height: kHeadingLineHeight),
      ),
    );
  }

  /// 行の補足の書式（本文の書体・13px・行間1.45・補助の文字色）。
  static TextStyle subtitleStyleOf(BuildContext context) {
    final theme = Theme.of(context);
    final pc = isPcDensityContext(context);
    return DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: pc ? PcDensity.fontSmall : 13,
        height: pc ? 1.35 : 1.45,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  bool get _hasLeading => icon != null || leading != null;

  /// 幅[rowWidth]の行で先頭の印を出すか。狭い幅・大きな文字では印を外して
  /// 名前の幅を取る（名前が語の途中で折れるより、印が無い方が読める）。
  bool _showsLeadingIn(BuildContext context, double rowWidth) {
    if (!_hasLeading) return false;
    final textScale = MediaQuery.textScalerOf(context).scale(15) / 15;
    return rowWidth / textScale >= 232;
  }

  /// 行の名前が書き始まる位置（区切りの線をここから引く）。
  double get textStart =>
      GroupedSheet.rowInset + (_hasLeading ? _iconBox + _iconGap : 0);

  /// 幅[rowWidth]の行で名前が書き始まる位置（印を外した幅では行の余白）。
  double textStartIn(BuildContext context, double rowWidth) {
    final pc = isPcDensityContext(context);
    return (pc ? GroupedSheet.pcRowInset : GroupedSheet.rowInset) +
        (_showsLeadingIn(context, rowWidth)
            ? (pc ? _pcIconBox + _pcIconGap : _iconBox + _iconGap)
            : 0);
  }

  /// 名前の中のいちばん広い語が、矢印を置いた名前の幅に入らないか。
  /// 入らなければ矢印を外して語を途中で折らない（仏語の文字2倍・320pxの
  /// 「Performance / s」。行より広い語も、折れる所が少なくなる）。印を外した
  /// 行でだけ測る。
  bool _wordNeedsChevronRoom(
    BuildContext context,
    TextStyle style,
    double textWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: title, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final widest = widestUnbreakableWidth(
      painter,
      reported: painter.minIntrinsicWidth,
    );
    painter.dispose();
    return widest > textWidth - _chevronRoom;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pc = isPcDensityContext(context);
    final tap = enabled ? onTap : null;
    final titleStyle = titleStyleOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final showLeading = _showsLeadingIn(context, constraints.maxWidth);
        var chevron = showChevron ?? (onTap != null && trailing == null);
        if (chevron &&
            !showLeading &&
            _wordNeedsChevronRoom(
              context,
              titleStyle,
              constraints.maxWidth - 2 * GroupedSheet.rowInsetOf(context),
            )) {
          chevron = false;
        }
        final row = InkWell(
          onTap: tap,
          // マウス前提の画面では右クリックでも同じ先へ進める（ヘルプの
          // 「行やカードを右クリックすると同じメニュー」と食い違わない
          // よう、メニューの無い行は開く動作そのものを割り当てる）。
          onSecondaryTap: pc ? tap : null,
          hoverColor: pc ? scheme.onSurface.withValues(alpha: 0.04) : null,
          child: Ink(
            decoration: selected
                ? BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.55),
                  )
                : null,
            child: ConstrainedBox(
              // PCでは1行34px・補足つき44px（スマホ56/68px）。補足が
              // 2行に折れる行は文字の高さで伸びる。
              constraints: BoxConstraints(
                minHeight: pc
                    ? (subtitle == null ? 34 : 44)
                    : (subtitle == null ? 56 : 68),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: GroupedSheet.rowInsetOf(context),
                  vertical: pc ? 5 : 12,
                ),
                child: Row(
                  children: [
                    if (showLeading) ...[
                      SizedBox.square(
                        dimension: pc ? _pcIconBox : _iconBox,
                        child: Center(
                          child: IconTheme.merge(
                            data: IconThemeData(
                              size: pc ? 16 : 22,
                              color: scheme.onSurfaceVariant,
                            ),
                            child: leading ?? Icon(icon),
                          ),
                        ),
                      ),
                      SizedBox(width: pc ? _pcIconGap : _iconGap),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          messageText(
                            title,
                            keepLineStarts: true,
                            keepLastPhrase: true,
                            japaneseWords: showsJapanese(context),
                            style: titleStyle,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            messageText(
                              subtitle!,
                              keepLineStarts: true,
                              keepLastPhrase: true,
                              japaneseWords: showsJapanese(context),
                              style: subtitleStyleOf(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      SizedBox(width: pc ? 8 : 12),
                      trailing!,
                    ],
                    if (chevron) ...[
                      SizedBox(width: pc ? 4 : 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: pc ? 16 : 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
        if (enabled) return row;
        return Semantics(
          enabled: false,
          // 38%では灰色が薄すぎて読めなかった（PC監査の軽微）。押せない
          // ことは分かる範囲で少し濃くする。
          child: Opacity(opacity: 0.55, child: row),
        );
      },
    );
  }
}

/// [GroupedSheet]のスイッチの行（名前・補足・右端のスイッチ）。
///
/// いつもは[SwitchListTile]。名前のいちばん広い語がスイッチの横に入らない
/// 狭い幅・大きな文字では、スイッチを名前と補足の下（行の終わりの側）へ
/// 回し、名前を語の途中で折らない（仏語の文字2倍・320pxで
/// 「Notificati / ons」「Enregistre / ment」と折れた）。行のどこを押しても
/// 切り替わり、読み上げはどちらの形でも1つのスイッチ。
class SheetSwitchRow extends StatelessWidget {
  const SheetSwitchRow({
    super.key,
    this.tileKey,
    required this.title,
    this.subtitle,
    this.secondary,
    required this.value,
    required this.onChanged,
  });

  /// いつもの形の[SwitchListTile]に付けるキー（testが行を探す）。
  final Key? tileKey;
  final String title;
  final String? subtitle;

  /// 先頭の印（[SwitchListTile.secondary]と同じ）。
  final Widget? secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// スイッチ（押せる所を含む幅）と名前の間の空き。
  static const double _switchRoom = 60 + 16;

  /// 先頭の印の欄（[ListTile]の印の最小の幅と名前までの空き）。
  static const double _secondaryRoom = 24 + 16;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textWidth =
            constraints.maxWidth -
            2 * GroupedSheet.rowInsetOf(context) -
            (secondary == null ? 0 : _secondaryRoom);
        // 名前と補足のいちばん広い語（日本語の表示では日本語の語と、後ろに
        // 付く句読点・閉じ括弧まで。描くときにつなぐかたまりと同じ）。補足の
        // 語がスイッチの横に入らないときも下へ回す（文字2倍の320pxで、補足が
        // 「ジェスチャーは引き続 / き使用できます。」と語の途中で折れた）。
        double widestOf(String text, TextStyle style) {
          final shown = wordsText(context, text, style: style);
          final painter = TextPainter(
            text: shown is KeepTogetherText
                ? shown.joinedSpan(style)
                : TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            locale: Localizations.maybeLocaleOf(context),
          )..layout();
          final widest = widestUnbreakableWidth(
            painter,
            reported: painter.minIntrinsicWidth,
          );
          painter.dispose();
          return widest;
        }

        final style =
            ListTileTheme.of(context).titleTextStyle ??
            SheetRow.titleStyleOf(context, fontSize: 14);
        final subtitleStyle =
            ListTileTheme.of(context).subtitleTextStyle ??
            SheetRow.subtitleStyleOf(context);
        final widest = math.max(
          widestOf(title, style),
          subtitle == null ? 0.0 : widestOf(subtitle!, subtitleStyle),
        );
        // 下へ回しても入らない語（欄より広い語）も、横に並べるより折れる所が
        // 少ない。
        final below = widest > textWidth - _switchRoom;
        if (!below) {
          return SwitchListTile(
            key: tileKey,
            secondary: secondary,
            title: wordsText(context, title),
            subtitle: subtitle == null ? null : wordsText(context, subtitle!),
            value: value,
            onChanged: onChanged,
          );
        }
        return MergeSemantics(
          child: ListTile(
            key: tileKey,
            leading: secondary,
            enabled: onChanged != null,
            onTap: onChanged == null ? null : () => onChanged!(!value),
            title: wordsText(context, title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (subtitle != null) wordsText(context, subtitle!),
                // キーボードでは行の1か所にだけ止まる（SwitchListTileと同じ。
                // スイッチにも止まると2か所になる）。
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ExcludeFocus(
                    child: Switch(value: value, onChanged: onChanged),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
