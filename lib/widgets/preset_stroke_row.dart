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
/// quick-select tabs. On PC (docked) it is two columns: the kind icon
/// and name in the first column, the stroke sample filling the rest of
/// the second column, with the owner's action buttons and drag handle
/// at the far end. On the phone the name (with the same icon) sits
/// above a full-width sample, because the 48px touch actions leave no
/// room for a name column beside the sample.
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
      // PCドックでは2列にする（所有者の依頼、2026-12-17）：1列目に
      // 種類の印＋名前、2列目は残りの幅いっぱいの線の見本（操作は
      // 2列目の右端）。1項目28px（PC密度の一覧1行と同じ。以前は
      // 34px、その前は名前の行＋見本の行で68〜74px）。
      // ただし名前の欄（64px）に入らない名前は「…」で切らない。見本と
      // 操作の分が残る幅なら名前の欄を広げて1行のままにし、残らなければ
      // 名前を折り返して見本を下の行へ回す（ドック200px・文字2倍で
      // 「Triangle」「丸角四角」が切れた。字は縮めない）。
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
      final painter = TextPainter(
        text: compactName.joinedSpan(
          DefaultTextStyle.of(context).style.merge(compactStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      final nameWidth = painter.width;
      painter.dispose();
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
      final nameText = Semantics(
        label: semanticsLabel,
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compactStyle,
        ),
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 28),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 1, 2, 1),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // 名前の欄（64px）・広げられる上限（150px）・見本に残す幅
                    // （150px）は文字1倍での値。文字を大きくしたときは同じ
                    // 倍率で広げる（2倍で4字の名前88pxが欄に入らず
                    // 「细节…」と切れた）。
                    final scale = MediaQuery.textScalerOf(context).scale(1);
                    final nameColumn = 64 * scale;
                    // 狭いドック（120px等）では印＋名前の欄＋操作3つが1行に
                    // 入らず右へはみ出した。1列目と操作（最大80px）・
                    // 隙間が入る幅でなければ縦積みの形にする。
                    final nameBox = nameWidth <= nameColumn
                        ? math.min(
                            nameColumn,
                            math.max(
                              nameWidth + 1,
                              constraints.maxWidth * 0.45,
                            ),
                          )
                        : nameWidth + 1;
                    final oneRow =
                        constraints.maxWidth >= nameBox + 104 &&
                        (nameWidth <= nameColumn ||
                            (nameWidth <= 150 * scale &&
                                constraints.maxWidth - nameWidth >= 150));
                    if (oneRow) {
                      return Row(
                        children: [
                          // 1列目：種類の印＋名前（列の幅はそろえる）。
                          SizedBox(
                            width: 18 + nameBox,
                            child: Row(
                              children: [
                                kindMark(14),
                                const SizedBox(width: 4),
                                Expanded(child: nameText),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          // 2列目：残りの幅いっぱいの線の見本。
                          Expanded(child: preview),
                          ?actions,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (actions == null)
                          Row(
                            children: [
                              kindMark(14),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Semantics(
                                  label: semanticsLabel,
                                  child: compactName,
                                ),
                              ),
                            ],
                          )
                        else
                          ActionBesideOrBelow(
                            text: Row(
                              children: [
                                kindMark(14),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Semantics(
                                    label: semanticsLabel,
                                    child: compactName,
                                  ),
                                ),
                              ],
                            ),
                            action: actions,
                            // いちばん広い語が横に入らないときは、操作を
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
                    );
                  },
                ),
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
