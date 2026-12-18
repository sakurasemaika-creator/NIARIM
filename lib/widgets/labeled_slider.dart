import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'action_beside_or_below.dart';
import 'editable_slider_value.dart';
import 'stepped_slider.dart';

/// 1行目に項目名と値、2行目に［－］スライダー［＋］を並べる共通の
/// スライダー行。項目名や値をスライダーと同じ行に置くと、スマホの狭い
/// 画面ではそのぶんスライダーが縮み、つまみを動かせる幅がほとんど
/// 残らない。項目名と値を上の行へ出し、スライダー本体を－と＋の間で
/// 画面の横幅いっぱいに広げる。
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.valueText,
    this.unit,
    this.editable = true,
    this.isInt = true,
    this.divisions,
    this.step = 1,
    this.labelTrailing,
    this.labelIcon,
    this.activeColor,
    this.inactiveColor,
    this.sliderLabel,
    this.showSteppers = true,
    this.stepperExtent = SteppedSlider.buttonExtent,
    this.labelStyle,
    this.valueStyle,
    this.padding = const EdgeInsets.symmetric(vertical: 4),
    this.hint,
    this.wrap = false,
    this.sliderKey,
    this.stepFrom,
    this.stepTooltip,
    this.typedValue,
    this.typedMin,
    this.typedMax,
    this.onTyped,
    this.compact = false,
    this.compactSliderWidth = 190,
  });

  /// 1行目に出す項目名。
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;

  /// 1行目の右端に出す値。nullなら出さない。
  final String? valueText;

  /// 直接入力の欄の後ろに添える単位（「秒」等）。
  final String? unit;

  /// 値をタップして直接入力できるか。
  final bool editable;

  /// 直接入力を整数で受けるか。
  final bool isInt;
  final int? divisions;

  /// ［－］［＋］1回の増減幅。
  final double step;

  /// 項目名の右に添えるもの（説明のアイコン・スイッチ等）。
  final Widget? labelTrailing;

  /// 項目名の代わりに出すアイコン。長押し（PCではホバー）で項目名が
  /// 吹き出しで出る。PCドックの太さ・不透明度のように、文字を置かず
  /// アイコンで表す所用（所有者の依頼、2026-12-18）。
  final IconData? labelIcon;
  final Color? activeColor;
  final Color? inactiveColor;

  /// つまみを動かしている間の吹き出し（[Slider.label]）。
  final String? sliderLabel;
  final bool showSteppers;

  /// ±ボタンの押せる所の一辺（[SteppedSlider.stepperExtent]）。
  final double stepperExtent;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final EdgeInsetsGeometry padding;

  /// 項目名の行とスライダーの間に出す説明。
  final Widget? hint;

  /// ［－］［＋］が端で反対の端へ回るか（角度など）。
  final bool wrap;

  /// スライダー本体（[Slider]）に付けるキー。
  final Key? sliderKey;

  /// ［－］［＋］で移る先（[SteppedSlider.stepFrom]）。
  final double? Function(double from, {required bool minus})? stepFrom;
  final String Function({required bool minus})? stepTooltip;

  /// 打つ値がスライダーの位置と違う尺度のとき（対数の目盛り等）の、打つ欄の
  /// 値・範囲と受け取り先。[onTyped]があれば、打った値は[onChanged]ではなく
  /// こちらへ渡す。
  final double? typedValue;
  final double? typedMin;
  final double? typedMax;
  final ValueChanged<double>? onTyped;

  /// 1行に収める形（PCキャンバスのインスペクタ帯・ドックの太さ／
  /// 不透明度のような高さの無い所用）。項目名・［－］スライダー［＋］・
  /// 打てる値を横に並べる。[compactSliderWidth]があればその幅
  /// （横スクロールする帯用）、nullなら残りの幅いっぱいに伸ばす。
  final bool compact;
  final double? compactSliderWidth;

  @override
  Widget build(BuildContext context) {
    if (!compact) {
      return Padding(padding: padding, child: _twoRow(context));
    }
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) => _compactFits(context, constraints)
            ? _compactRow(context, constraints)
            // 1行に収まらない幅（ドック200px・文字2倍・ko/zh/zh-Hant等）
            // では、項目名を切ったりスライダーを押し潰したりせず、
            // 通常の2行の形へ回す。以前は項目名（全体の4割）＋値で
            // 残りが±ボタンの分（48px）にも足りず、スライダーの行が
            // 3.6pxはみ出した。
            : _twoRow(context),
      ),
    );
  }

  /// 項目名・値・スライダー（±と、つまみを動かせるだけの通り道）が
  /// 1行に入るか。[compactSliderWidth]で幅を決め打ちする形（横へ
  /// スクロールする帯）は今までどおり1行のままにする。
  bool _compactFits(BuildContext context, BoxConstraints constraints) {
    if (compactSliderWidth != null || !constraints.hasBoundedWidth) {
      return true;
    }
    final inset = stepperExtent >= SteppedSlider.buttonExtent
        ? SteppedSlider.sliderInset
        : stepperExtent;
    final minSliderWidth = showSteppers ? inset * 2 + 48 : 48.0;
    final labelWidth = labelIcon != null
        ? 24.0
        : _textWidth(
            context,
            label,
            labelStyle ?? const TextStyle(fontSize: 13, height: 1.35),
          );
    final shown = valueText;
    final valueWidth = shown == null
        ? 0.0
        : _textWidth(
                context,
                shown,
                valueStyle ?? const TextStyle(fontSize: 13),
              ) +
              // 打てる値の右のペンの印と、その手前の空き。
              (editable && onChanged != null ? 11 : 0);
    return labelWidth + valueWidth + minSliderWidth <= constraints.maxWidth;
  }

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _compactRow(BuildContext context, BoxConstraints constraints) {
    final valueTextStyle = valueStyle ?? const TextStyle(fontSize: 13);
    final shown = valueText;
    final stepped = SteppedSlider(
      sliderKey: sliderKey,
      wrap: wrap,
      stepFrom: stepFrom,
      stepTooltip: stepTooltip,
      value: value.clamp(min, max),
      min: min,
      max: max,
      divisions: divisions,
      step: step,
      compact: true,
      label: sliderLabel,
      activeColor: activeColor,
      inactiveColor: inactiveColor,
      showSteppers: showSteppers,
      stepperExtent: stepperExtent,
      onChanged: onChanged,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
    );
    return Row(
      mainAxisSize: compactSliderWidth == null
          ? MainAxisSize.max
          : MainAxisSize.min,
      children: [
        // 残りの幅いっぱいに伸ばす形では、長い項目名（言語によっては
        // 「X-axis rotation」等）がスライダーを押し潰さないよう、
        // 名前は全体の4割までで「…」にする。
        if (labelIcon != null)
          Tooltip(
            message: label,
            child: Semantics(
              label: label,
              child: SizedBox(
                width: 24,
                child: Icon(
                  labelIcon,
                  size: 16,
                  color: labelStyle?.color,
                  shadows: labelStyle?.shadows,
                ),
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth:
                  compactSliderWidth == null && constraints.hasBoundedWidth
                  ? constraints.maxWidth * 0.4
                  : double.infinity,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labelStyle ?? const TextStyle(fontSize: 13, height: 1.35),
            ),
          ),
        if (compactSliderWidth case final width?)
          SizedBox(width: width, child: stepped)
        else
          Expanded(child: stepped),
        if (shown != null)
          editable && onChanged != null
              ? EditableSliderValue(
                  text: shown,
                  style: valueTextStyle,
                  title: label,
                  unit: unit,
                  value: onTyped != null ? (typedValue ?? value) : value,
                  min: onTyped != null ? (typedMin ?? min) : min,
                  max: onTyped != null ? (typedMax ?? max) : max,
                  isInt: isInt,
                  onChanged: (v) {
                    if (onTyped case final typed?) {
                      typed(v.toDouble());
                      return;
                    }
                    final next = v.toDouble().clamp(min, max);
                    onChanged!(next);
                    onChangeEnd?.call(next);
                  },
                )
              : Text(shown, style: valueTextStyle),
      ],
    );
  }

  Widget _twoRow(BuildContext context) {
    final valueTextStyle = valueStyle ?? const TextStyle(fontSize: 13);
    final shown = valueText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1行目：項目名と値（鉛筆マークも値の操作範囲に含める）。
        // 並べると項目名が語の
        // 途中で折れる（狭い幅・大きな文字・長い言語）ときは、値を項目名の
        // 下（行の終わりの側）へ回す。
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, end: 9),
          child: ActionBesideOrBelow(
            minTextFraction: 0,
            gap: 8,
            spacing: 4,
            text: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (labelIcon != null)
                  Tooltip(
                    message: label,
                    child: Semantics(
                      label: label,
                      child: Icon(
                        labelIcon,
                        size: 16,
                        color: labelStyle?.color,
                        shadows: labelStyle?.shadows,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: Text(
                      label,
                      style:
                          labelStyle ??
                          const TextStyle(fontSize: 13, height: 1.35),
                    ),
                  ),
                ?labelTrailing,
              ],
            ),
            action: shown == null
                ? const SizedBox.shrink()
                : editable && onChanged != null
                ? EditableSliderValue(
                    text: shown,
                    style: valueTextStyle,
                    textAlign: TextAlign.end,
                    title: label,
                    unit: unit,
                    value: onTyped != null ? (typedValue ?? value) : value,
                    min: onTyped != null ? (typedMin ?? min) : min,
                    max: onTyped != null ? (typedMax ?? max) : max,
                    isInt: isInt,
                    onChanged: (v) {
                      if (onTyped case final typed?) {
                        typed(v.toDouble());
                        return;
                      }
                      final next = v.toDouble().clamp(min, max);
                      onChanged!(next);
                      onChangeEnd?.call(next);
                    },
                  )
                : Text(shown, style: valueTextStyle, textAlign: TextAlign.end),
          ),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, end: 9, top: 2),
            child: hint!,
          ),
        // 2行目：－・スライダー・＋だけで横幅いっぱいを使う。
        SteppedSlider(
          sliderKey: sliderKey,
          wrap: wrap,
          stepFrom: stepFrom,
          stepTooltip: stepTooltip,
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          step: step,
          compact: true,
          label: sliderLabel,
          activeColor: activeColor,
          inactiveColor: inactiveColor,
          showSteppers: showSteppers,
          stepperExtent: stepperExtent,
          onChanged: onChanged,
          onChangeStart: onChangeStart,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}

/// [LabeledSlider]と同じ形の範囲スライダー（開始と終了の2つのつまみ）。1行目に
/// 項目名と範囲、2行目にスライダー（横幅いっぱい）。1つの［－］［＋］では
/// どちらのつまみを動かすか決まらないので、3行目に「開始 ［－］値✎［＋］」
/// 「終了 ［－］値✎［＋］」を並べる（入らない幅では2行）。値とペンの印を押すと
/// 開始と終了を打つダイアログが開く（押した方の欄から）。開始は終了を、終了は
/// 開始を越えない。
class LabeledRangeSlider extends StatelessWidget {
  const LabeledRangeSlider({
    super.key,
    required this.label,
    required this.values,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.valueText,
    required this.startLabel,
    required this.endLabel,
    required this.orderError,
    this.onChangeEnd,
    this.divisions,
    this.labels,
    this.shownOffset = 0,
    this.sideText,
    this.sliderKey,
    this.valueKey,
    this.padding = const EdgeInsets.symmetric(vertical: 4),
  });

  final String label;
  final RangeValues values;
  final double min;
  final double max;
  final ValueChanged<RangeValues>? onChanged;
  final ValueChanged<RangeValues>? onChangeEnd;

  /// 1行目の右端に出す範囲。
  final String valueText;

  /// 打つダイアログの開始・終了の欄の名前と、終了が開始より前のときの文。
  final String startLabel;
  final String endLabel;
  final String orderError;
  final int? divisions;

  /// つまみを動かしている間の吹き出し。
  final RangeLabels? labels;

  /// 画面に出す数とスライダーの値の差。
  final int shownOffset;

  /// 3行目の［－］［＋］の間に出す、つまみ1つの値の文（「F3」等）。nullなら
  /// スライダーの値に[shownOffset]を足した数。
  final String Function(double value)? sideText;

  /// スライダー本体（[RangeSlider]）と値の文（[Text]）に付けるキー。
  final Key? sliderKey;
  final Key? valueKey;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    const valueTextStyle = TextStyle(fontSize: 13);
    final clamped = RangeValues(
      values.start.clamp(min, max),
      values.end.clamp(min, max),
    );
    final slider = SliderTheme(
      // 押せる所を通り道の上下に取り、通り道を真ん中に置く（重ねて描く輪は無い）。
      data: SliderTheme.of(
        context,
      ).copyWith(overlayShape: const _RangeTouchRoom()),
      child: RangeSlider(
        key: sliderKey,
        values: clamped,
        min: min,
        max: max,
        divisions: divisions,
        labels: labels,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
      ),
    );
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, end: 9),
            child: ActionBesideOrBelow(
              minTextFraction: 0,
              gap: 8,
              spacing: 4,
              text: Text(
                label,
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
              // 開始と終了を打つのは、下の行の値（数字とペン）を押したとき。
              action: Text(
                valueText,
                key: valueKey,
                style: valueTextStyle,
                textAlign: TextAlign.end,
              ),
            ),
          ),
          // ［－］［＋］はすぐ下の行にあるので、スライダーは横幅いっぱい。
          slider,
          // 3行目：開始と終了のつまみを1つずつ動かす［－］［＋］。開始は左端、
          // 終了は右端（終了の［＋］はスライダーの右端の下）。
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                _side(
                  context,
                  clamped,
                  start: true,
                  availableWidth: constraints.maxWidth,
                ),
                _side(
                  context,
                  clamped,
                  start: false,
                  availableWidth: constraints.maxWidth,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ［－］［＋］1回で動く幅（目盛り1つ）。
  double get _step {
    final d = divisions;
    return d != null && d > 0 ? (max - min) / d : 1;
  }

  String _shown(double v) => sideText?.call(v) ?? '${v.round() + shownOffset}';

  /// 「開始 ［－］F3［＋］」のひとまとまり。
  Widget _side(
    BuildContext context,
    RangeValues at, {
    required bool start,
    required double availableWidth,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final name = start ? l10n.rangeSliderStartSide : l10n.rangeSliderEndSide;
    final step = _step;
    // 小数の誤差で端の目盛りを押せなくならないように、目盛りの1000分の1を
    // 余分に見る。
    final slack = step / 1000;
    final value = start ? at.start : at.end;
    final low = start ? min : at.start;
    final high = start ? at.end : max;
    final enabled = onChanged != null;
    const style = TextStyle(fontSize: 13);
    // 値の欄の幅は一番広い値に合わせ、値が変わっても［＋］が動かないようにする。
    // 名前と値の欄の幅は開始と終了で同じにする（2行に折れたとき［－］［＋］が
    // 縦にそろう）。値の欄は一番広い値に合わせ、値が変わっても［＋］が動かない。
    double widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width.ceilToDouble();
    }

    final nameWidth = math.max(
      widthOf(l10n.rangeSliderStartSide),
      widthOf(l10n.rangeSliderEndSide),
    );
    // 値の欄は数字の右のペンの印の分も取る（押せる所の左右に4pxずつ）。
    final valueWidth =
        math.max(widthOf(_shown(min)), widthOf(_shown(max))) +
        EditableRangeValue.pencilRoom +
        8;
    // A narrow pane in a long language (320px, Spanish, larger text) can
    // leave less than one side's natural width: give up the two 4px gaps
    // first, then let the name shrink (it ellipsises) rather than overflow
    // the row and cut the [+] button off.
    final fixedWidth = SteppedSlider.buttonExtent * 2 + valueWidth;
    final gap = nameWidth + fixedWidth + 8 <= availableWidth ? 4.0 : 0.0;
    final shownNameWidth = math.max(
      0.0,
      math.min(nameWidth, availableWidth - fixedWidth - gap * 2),
    );

    void move(double to) {
      final snapped = min + ((to - min) / step).round() * step;
      final next = start
          ? RangeValues(snapped.clamp(min, at.end), at.end)
          : RangeValues(at.start, snapped.clamp(at.start, max));
      onChanged!(next);
      onChangeEnd?.call(next);
    }

    Widget button({required bool minus}) {
      final canMove = minus
          ? value - step >= low - slack
          : value + step <= high + slack;
      return SizedBox(
        width: SteppedSlider.buttonExtent,
        height: SteppedSlider.buttonExtent,
        child: IconButton(
          key: ValueKey(
            'rangeSlider${start ? 'Start' : 'End'}${minus ? 'Minus' : 'Plus'}',
          ),
          icon: Icon(
            minus ? Icons.remove_circle_outline : Icons.add_circle_outline,
            size: 22,
          ),
          // 押せないときの色も周りの印の色から作る（SteppedSliderと同じ）。
          disabledColor: IconTheme.of(context).color?.withValues(alpha: 0.38),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(
            width: SteppedSlider.buttonExtent,
            height: SteppedSlider.buttonExtent,
          ),
          visualDensity: VisualDensity.standard,
          tooltip: '$name ${minus ? '-' : '+'}1',
          onPressed: enabled && canMove
              ? () => move(minus ? value - step : value + step)
              : null,
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 名前の始まりは1行目の項目名にそろえる。
        SizedBox(width: gap),
        SizedBox(
          width: shownNameWidth,
          child: Text(
            name,
            style: style,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(width: gap),
        button(minus: true),
        SizedBox(
          width: valueWidth,
          child: enabled
              // 数字とペンを押すと開始と終了を打つダイアログ（押した方の欄から）。
              ? EditableRangeValue(
                  key: ValueKey('rangeSlider${start ? 'Start' : 'End'}Edit'),
                  text: _shown(value),
                  textKey: ValueKey(
                    'rangeSlider${start ? 'Start' : 'End'}Value',
                  ),
                  style: style,
                  title: label,
                  values: at,
                  min: min,
                  max: max,
                  shownOffset: shownOffset,
                  startLabel: startLabel,
                  endLabel: endLabel,
                  orderError: orderError,
                  focusEnd: !start,
                  semanticsLabel: '$name ${_shown(value)}',
                  onChanged: (v) {
                    onChanged!(v);
                    onChangeEnd?.call(v);
                  },
                )
              : Center(
                  child: Text(
                    _shown(value),
                    key: ValueKey('rangeSlider${start ? 'Start' : 'End'}Value'),
                    style: style,
                    maxLines: 1,
                  ),
                ),
        ),
        button(minus: false),
      ],
    );
  }
}

/// 範囲のスライダーの押せる所の高さ。何も描かず、横の幅も取らない（通り道の
/// 端はつまみの半分のまま）。RangeSliderは自分の高さを部品の高さの最大から
/// 決めるので、これで通り道が押せる所の真ん中に来る。
class _RangeTouchRoom extends SliderComponentShape {
  const _RangeTouchRoom();

  /// 通り道とつまみ（直径20）の上下を合わせた、押せる所の高さ。
  static const double height = 40;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size(0, height);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {}
}
