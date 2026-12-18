import 'package:flutter/material.dart';

/// 名前（ブラシ名・レイヤー名などユーザーが付けた名前や、システムの
/// 項目名）を、欄の幅に入らないときは「…」で省略して出す（所有者の
/// 決まり、2026-12-18）。省略したときだけ、その文字にスマホなら長押し、
/// PCならホバーで省略なしのフル名称を吹き出しで出す（出し方はテーマの
/// 決まりに従う。PCは[PcHoverTooltipScope]がホバーだけに切り替える）。
///
/// [child]は実際に描く文字（[Text]やKeepTogetherText等）。[text]は
/// フル名称と、省略されるかの判定に使う文。[maxLines]行まで折り返して
/// よい名前は、その行数に入りきらないときだけ吹き出しを付ける。
class EllipsizedNameText extends StatelessWidget {
  const EllipsizedNameText({
    super.key,
    required this.text,
    required this.child,
    this.style,
    this.maxLines = 1,
  });

  /// 省略なしのフル名称。
  final String text;

  /// 実際に描く文字。省略（[TextOverflow.ellipsis]）は呼び出し側で付ける。
  final Widget child;

  /// 判定に使う書式。nullなら周りの既定の書式。
  final TextStyle? style;

  /// 折り返してよい行数。
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.maxWidth.isFinite) return child;
        final merged = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(
          text: TextSpan(text: text, style: merged),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          maxLines: maxLines,
          ellipsis: '…',
        )..layout(maxWidth: constraints.maxWidth);
        final truncated = painter.didExceedMaxLines;
        painter.dispose();
        if (!truncated) return child;
        return Tooltip(message: text, excludeFromSemantics: true, child: child);
      },
    );
  }
}
