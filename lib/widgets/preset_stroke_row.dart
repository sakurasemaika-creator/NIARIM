import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/font_fallback.dart';
import '../models/brush.dart';
import '../models/stamp.dart';
import '../models/tone.dart';
import '../utils/line_break.dart';
import 'keep_together_text.dart';
import 'stroke_sample_preview.dart';
import 'docked_panel_scope.dart';
import 'ellipsized_name_text.dart';
import 'secondary_click_menu.dart';

/// 字の間で折り返せる日本語・中国語の字（かな・漢字）。
final RegExp _cjk = RegExp(
  r'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]',
);

/// Identical row for the brush, tone and stamp catalogues and their
/// quick-select tabs. Two rows everywhere. PC (docked): the kind
/// icon and name alone on the first row (the name gets the full
/// width), and on the second row the stroke sample at half width
/// with the action buttons (favourite, delete, menu, drag handle)
/// on its right. The phone splits the buttons two and two so the
/// large touch buttons are never squeezed: favourite and menu on
/// the name row, delete and drag handle beside the sample
/// (owner, 2026-12-18).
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
    this.favoriteAction,
    this.deleteAction,
    this.menuAction,
    this.dragAction,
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
  final Widget? favoriteAction;
  final Widget? deleteAction;
  final Widget? menuAction;
  final Widget? dragAction;

  @override
  Widget build(BuildContext context) {
    final docked = DockedPanelScope.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final style = TextStyle(
      fontSize: 14,
      // 選んだ行は地が選択色になるので、名前も選択色の上の文字色で描く
      // （PCの compactStyle と同じ。スマホだけ面の文字色のままで、
      // ダークのテーマでは選択色の上で読めなかった）。
      color: selected
          ? (ListTileTheme.of(context).selectedColor ??
                Theme.of(context).colorScheme.primary)
          : null,
      fontFamily: headingFontFamilyFor(locale),
      fontFamilyFallback: headingFontFallbackFor(locale),
    );
    // 名前は2行まで折り返してから「…」で切る（狭いドック・大きな文字で
    // 「三角形」が「三…」と1字で切れた）。ただし行に入らない語がある名前と、
    // 1行に2字も入らない狭い行（折り返すと1字ずつ縦に並ぶ）は、1行で「…」に
    // する。折り返すときは、長音符・小さいかな・閉じ括弧で行を始めない
    // （「カリグラフィ / ー」にしない。日本語の行頭禁則）。
    Widget nameText(TextStyle nameStyle) {
      final shown = KeepTogetherText(
        name,
        keep: lineStartKeepParts(name),
        style: nameStyle,
      );
      return LayoutBuilder(
        builder: (context, constraints) {
          final merged = DefaultTextStyle.of(context).style.merge(nameStyle);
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
          final twoCharacters =
              2 *
              MediaQuery.textScalerOf(context).scale(nameStyle.fontSize ?? 14);
          final wraps = !wordBreaks && constraints.maxWidth >= twoCharacters;
          return EllipsizedNameText(
            text: name,
            style: nameStyle,
            maxLines: wraps ? 2 : 1,
            child: DefaultTextStyle.merge(
              maxLines: wraps ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              child: shown,
            ),
          );
        },
      );
    }

    final title = nameText(style);
    final label = semanticsLabel == null
        ? title
        : Semantics(label: semanticsLabel, child: title);
    final pcActions = <Widget>[
      ?favoriteAction,
      ?deleteAction,
      ?menuAction,
      ?dragAction,
    ];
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
    // PCの2行目：半分幅の線の見本＋右側に操作（お気に入り・ごみ箱・
    // 3点メニュー・並べ替え）。操作が無い行（クイック変更）も見本は
    // 半分幅のままで、右側は空ける（行ごとに形を変えない）。
    Widget secondRow(Widget preview, List<Widget> actions) {
      return LayoutBuilder(
        builder: (context, constraints) {
          // 見本は操作ボタン群（4つ×24px＋間隔）より広く取る。
          // 半分幅では見本が小さく、右側に操作が密集して見えた。
          final actionsWidth = actions.isEmpty ? 0.0 : 106.0;
          final previewWidth = (constraints.maxWidth - 8 - actionsWidth).clamp(
            48.0,
            constraints.maxWidth,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: previewWidth, child: preview),
              const SizedBox(width: 8),
              Expanded(
                child: actions.isEmpty
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: actions,
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      );
    }

    // スマホの2行目：見本＋右側にごみ箱・並べ替え。操作が無い行は
    // 見本が半分幅のままで、右側は空ける。
    Widget phoneSecondRow(Widget preview) {
      // 48pxの当たり判定のままでは行が間延びするので、44pxまで詰める。
      // アイコン自体は大きくしてあるので、見た目の余白は減る。
      Widget compact(Widget action) => SizedBox(
        height: 44,
        child: FittedBox(fit: BoxFit.scaleDown, child: action),
      );
      final actions = <Widget>[
        if (deleteAction != null) compact(deleteAction!),
        if (dragAction != null) compact(dragAction!),
      ];
      if (actions.isEmpty && favoriteAction == null && menuAction == null) {
        return LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              SizedBox(width: (constraints.maxWidth - 8) / 2, child: preview),
              const SizedBox(width: 8),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: preview),
          const SizedBox(width: 8),
          Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: actions),
        ],
      );
    }

    Widget shell({
      required Widget nameRow,
      required Widget previewRow,
      required EdgeInsetsGeometry padding,
      double rowGap = 2,
    }) {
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
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  nameRow,
                  SizedBox(height: rowGap),
                  previewRow,
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (docked) {
      // PCドック：1行目は種類の印＋名前だけ（名前が幅いっぱい使える）、
      // 2行目は半分幅の見本＋右側に操作。
      final compactStyle = style.copyWith(
        fontSize: 12,
        color: selected
            ? (ListTileTheme.of(context).selectedColor ??
                  Theme.of(context).colorScheme.primary)
            : null,
      );
      return shell(
        nameRow: Row(
          children: [
            kindMark(18),
            const SizedBox(width: 4),
            // PCドックでも名前は2行まで折り返す（ドック200px・文字2倍で
            // 「Rounded square」が1行で切れた）。
            Expanded(
              child: Semantics(
                label: semanticsLabel,
                child: nameText(compactStyle),
              ),
            ),
          ],
        ),
        previewRow: secondRow(
          StrokeSamplePreview(
            brush: brush,
            tone: tone,
            stamp: stamp,
            color: color,
            height: 18,
          ),
          [
            for (final action in pcActions)
              // 操作枠は24px（PcDensity.controlExtent）。20pxに詰めると
              // FittedBoxがアイコンまで縮小して小さく見えた。
              SizedBox(
                height: 24,
                child: FittedBox(fit: BoxFit.scaleDown, child: action),
              ),
          ],
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 2, 0),
        rowGap: 0,
      );
    }
    // スマホは2行：1行目は印＋名前＋右側にお気に入り・3点メニュー、
    // 2行目は見本＋右側にごみ箱・並べ替え。操作を2つずつ分けるので
    // ボタンは44pxまで詰め、文字・印・見本・アイコンを大きくして
    // 余白で間延びさせない。
    return shell(
      nameRow: Row(
        children: [
          kindMark(20),
          const SizedBox(width: 6),
          Expanded(child: label),
          if (favoriteAction != null) ...[
            const SizedBox(width: 4),
            SizedBox(
              height: 44,
              child: FittedBox(fit: BoxFit.scaleDown, child: favoriteAction),
            ),
          ],
          if (menuAction != null) ...[
            const SizedBox(width: 4),
            SizedBox(
              height: 44,
              child: FittedBox(fit: BoxFit.scaleDown, child: menuAction),
            ),
          ],
        ],
      ),
      previewRow: phoneSecondRow(
        StrokeSamplePreview(
          brush: brush,
          tone: tone,
          stamp: stamp,
          color: color,
          height: 38,
        ),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 6, 2),
      rowGap: 0,
    );
  }
}
