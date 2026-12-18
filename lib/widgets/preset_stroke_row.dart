import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/font_fallback.dart';
import '../models/brush.dart';
import '../models/stamp.dart';
import '../models/tone.dart';
import '../utils/line_break.dart';
import 'action_beside_or_below.dart';
import 'keep_together_text.dart';
import 'stroke_sample_preview.dart';
import 'docked_panel_scope.dart';
import 'secondary_click_menu.dart';

/// 字の間で折り返せる日本語・中国語の字（かな・漢字）。
final RegExp _cjk = RegExp(
  r'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]',
);

/// Identical row for the brush, tone and stamp catalogues and their
/// quick-select tabs. Everywhere it is two rows: the kind icon, name
/// and the owner's action buttons (favourite, delete, menu, drag
/// handle) on the first row, and the stroke sample filling the full
/// width on the second row. PC (docked) uses smaller text, icons and
/// sample height than the phone.
class PresetStrokeRow extends StatelessWidget {
  const PresetStrokeRow({
    super.key,
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.brush,
    this.tone,
    this.stamp,
    this.semanticsLabel,
    this.trailing,
  }) : assert(
         (brush != null ? 1 : 0) +
                 (tone != null ? 1 : 0) +
                 (stamp != null ? 1 : 0) ==
             1,
       );

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Brush? brush;
  final Tone? tone;
  final Stamp? stamp;
  final String? semanticsLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final docked = DockedPanelScope.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final style = TextStyle(
      fontSize: 12,
      fontFamily: headingFontFamilyFor(locale),
      fontFamilyFallback: headingFontFallbackFor(locale),
    );
    // 名前は2行まで折り返してから「…」で切る（狭いドック・大きな文字で
    // 「三角形」が「三…」と1字で切れた）。ただし行に入らない語がある名前と、
    // 1行に2字も入らない狭い行（折り返すと1字ずつ縦に並ぶ）は、1行で「…」に
    // する。折り返すときは、長音符・小さいかな・閉じ括弧で行を始めない
    // （「カリグラフィ / ー」にしない。日本語の行頭禁則）。
    final shown = KeepTogetherText(
      name,
      keep: lineStartKeepParts(name),
      style: style,
    );
    final title = LayoutBuilder(
      builder: (context, constraints) {
        final merged = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(
          text: shown.joinedSpan(merged),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          maxLines: 2,
        )..layout(maxWidth: constraints.maxWidth);
        // 折り返して並べた後の最小の固有幅は、いちばん広い語の幅。ただし
        // Flutter（SkParagraph）は、日本語・中国語の文が1つの書体で描けて途中に
        // 空白が無いと文全体を1つの語と数える。字の間で折り返せるので、1pxの
        // 幅で並べ直して数え直す（欧文の語・数は1つのまま数える）。
        var widest = painter.minIntrinsicWidth;
        if (_cjk.hasMatch(name)) {
          painter
            ..maxLines = null
            ..layout(maxWidth: 1);
          widest = math.min(widest, painter.minIntrinsicWidth);
        }
        // 行頭禁則でつないだ字（「フィー」）・数と単位は、1つのまま数える
        // （1pxで並べ直した最小の固有幅は、つないだ字の間でも折れるものと
        // して数え、入らないかたまりを字の途中で折った）。
        for (final part in shown.keptParts()) {
          painter
            ..text = TextSpan(text: part, style: merged)
            ..maxLines = null
            ..layout();
          widest = math.max(widest, painter.width);
        }
        final wordBreaks = widest > constraints.maxWidth + 0.5;
        painter.dispose();
        final twoCharacters = 2 * MediaQuery.textScalerOf(context).scale(12);
        final wraps = !wordBreaks && constraints.maxWidth >= twoCharacters;
        return DefaultTextStyle.merge(
          maxLines: wraps ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          child: shown,
        );
      },
    );
    final label = semanticsLabel == null
        ? title
        : Semantics(label: semanticsLabel, child: title);
    // 操作（お気に入り・メニュー・並べ替え）は名前の右に置き、線の見本は
    // 行の幅いっぱいに描く（スマホの浮かぶパネルもドックと同じ形）。以前の
    // スマホの形（操作を2行の右に縦の真ん中で置く）では、名前の欄が操作の
    // 幅だけ狭く、文字2倍の320pxで「Calligraphi / e」と語の途中で折れた。
    // 名前のいちばん広い語が横に入らない行だけ、操作を名前の下へ回す。
    final rowActions = trailing;
    // 種類の印はペンのタブ（ブラシ・トーン・スタンプ）と同じ印。
    final kindIcon = brush != null
        ? Icons.brush_outlined
        : tone != null
        ? Icons.gradient_outlined
        : Icons.approval_outlined;
    Widget kindMark(double size) => Icon(
      kindIcon,
      key: const ValueKey('preset-stroke-row-icon'),
      size: size,
      color: selected
          ? (ListTileTheme.of(context).selectedColor ??
                Theme.of(context).colorScheme.primary)
          : Theme.of(context).colorScheme.onSurfaceVariant,
    );
    if (docked) {
      // PCドックでもスマホと同じ2行に統一する（所有者の依頼、
      // 2026-12-18）：1行目に種類の印＋名前＋操作（お気に入り・
      // ごみ箱・3点メニュー・並べ替え）、2行目にドックの幅いっぱいの
      // 線の見本。以前は名前＋見本＋操作を1行に詰め、名前が欄に
      // 入らない項目（カリグラフィー等）だけ2行になっていた。
      final compactStyle = style.copyWith(
        fontSize: 11,
        color: selected
            ? (ListTileTheme.of(context).selectedColor ??
                  Theme.of(context).colorScheme.primary)
            : null,
      );
      final compactName = KeepTogetherText(
        name,
        keep: lineStartKeepParts(name),
        style: compactStyle,
      );
      final actions = rowActions == null
          ? null
          : SizedBox(
              height: 24,
              child: FittedBox(fit: BoxFit.scaleDown, child: rowActions),
            );
      final preview = StrokeSamplePreview(
        brush: brush,
        tone: tone,
        stamp: stamp,
        color: color,
        height: 16,
      );
      final nameRow = Row(
        children: [
          kindMark(14),
          const SizedBox(width: 4),
          Expanded(
            child: Semantics(label: semanticsLabel, child: compactName),
          ),
        ],
      );
      return SecondaryClickMenu(
        onNoMenu: onLongPress,
        child: Material(
          color: selected
              ? (ListTileTheme.of(context).selectedTileColor ??
                    Theme.of(context).colorScheme.primaryContainer)
              : Colors.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 1, 2, 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (actions == null)
                    nameRow
                  else
                    ActionBesideOrBelow(
                      text: nameRow,
                      action: actions,
                      // いちばん広い語が横に入らない狭いドックでは、操作を
                      // 名前の下へ回して語の途中で折らない。
                      minTextWidth: _widestWord(
                        context,
                        compactName,
                        compactStyle,
                      ),
                      gap: 8,
                      spacing: 4,
                    ),
                  const SizedBox(height: 2),
                  preview,
                ],
              ),
            ),
          ),
        ),
      );
    }
    return SecondaryClickMenu(
      onNoMenu: onLongPress,
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsetsDirectional.fromSTEB(
          6,
          docked ? 0 : 1,
          6,
          docked ? 0 : 1,
        ),
        selected: selected,
        title: Padding(
          // Shift names slightly higher and separate all three asset samples.
          padding: EdgeInsets.only(bottom: docked ? 2 : 2),
          child: rowActions == null
              ? Row(
                  children: [
                    kindMark(16),
                    const SizedBox(width: 6),
                    Expanded(child: label),
                  ],
                )
              : ActionBesideOrBelow(
                  text: Row(
                    children: [
                      kindMark(16),
                      const SizedBox(width: 6),
                      Expanded(child: label),
                    ],
                  ),
                  action: rowActions,
                  // 名前のいちばん広い語が横の幅に入らない行だけ、操作を名前の
                  // 下へ回す（狭いドックで「Cuadrado redondeado」が1行の「…」に
                  // 切れた）。
                  minTextWidth: math.max(
                    MediaQuery.textScalerOf(context).scale(72),
                    _widestWord(context, shown, style),
                  ),
                  gap: 8,
                ),
        ),
        subtitle: StrokeSamplePreview(
          brush: brush,
          tone: tone,
          stamp: stamp,
          color: color,
          // The compact PC dock shows more presets per column without
          // shrinking the phone's larger, touch-oriented preview.
          height: docked ? 20 : 30,
        ),

        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

/// [shown]の名前の、行の途中で折れないいちばん広いかたまりの幅（欧文の語、
/// 行頭禁則でつないだ字、数と単位）。日本語・中国語の字の間は折れるので
/// 1字ずつ数える。
double _widestWord(
  BuildContext context,
  KeepTogetherText shown,
  TextStyle style,
) {
  final merged = DefaultTextStyle.of(context).style.merge(style);
  final painter = TextPainter(
    text: shown.joinedSpan(merged),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  )..layout();
  var widest = painter.minIntrinsicWidth;
  if (_cjk.hasMatch(shown.data ?? '')) {
    painter.layout(maxWidth: 1);
    widest = math.min(widest, painter.minIntrinsicWidth);
  }
  for (final part in shown.keptParts()) {
    painter
      ..text = TextSpan(text: part, style: merged)
      ..layout();
    widest = math.max(widest, painter.width);
  }
  painter.dispose();
  return widest;
}
