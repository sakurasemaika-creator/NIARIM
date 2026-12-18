import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widgets/labeled_slider.dart';
import 'canvas_icon_button.dart';

/// ブラシの太さ・不透明度スライダー。描画エリアを圧迫しないよう、
/// デフォルトでは折りたたまれた1行の要約表示にし、ユーザーが開閉
/// ボタンをタップした時だけ2本のスライダーを展開する（描画エリア最大化のため）。
/// ただし指先（歪み）・ぼかし・モザイクを初めて選んだときだけは
/// [autoExpand] で自動で開く（度合いの存在に気づいてもらうため）。
/// 2回目以降は折りたたみのままで、開閉ボタンはいつでも使える。
/// 展開した2本はアプリのほかのスライダーと同じ形（[LabeledSlider]：1行目に
/// 名前と値、2行目に［－］スライダー［＋］）。PCドックの窓では2本だけ
/// なので、名前・［－］スライダー［＋］・値を1行に収める形にして
/// 高さを詰める（所有者の依頼、2026-12-17）。
///
/// キャンバス上の常設UIとして、帯状の背景は持たせず完全に透過する。
/// 文字・アイコン色は現在のテーマから取得する。PCドックでは[windowed]で
/// ほかのツール窓と同じドック窓（ドラッグハンドル・題・折り畳み・
/// 窓メニュー・高さリサイズはドック側が付ける）の中身として出し、
/// 要約行は出さずスライダーだけを並べる。項目名は文字ではなく
/// アイコンで表し、長押しで「サイズ」「不透明度」と出る
/// （所有者の依頼、2026-12-18）。
///
/// 指先（歪み）・ぼかし・モザイクでは、同じ行が「範囲」（効く円の大きさ。
/// 値は太さと同じ）と「度合い」（[strength]）になる（不透明度はこの
/// ツールでは使わない）。
class BrushSizeSlider extends StatefulWidget {
  final double brushSize;
  final int opacity;
  final ValueChanged<double> onSizeChanged;
  final ValueChanged<int> onOpacityChanged;

  /// 指先・ぼかし・モザイクの度合い（1〜100）。渡すと、不透明度の代わりに
  /// これを出して[onStrengthChanged]へ届ける。
  final int? strength;
  final ValueChanged<int>? onStrengthChanged;

  /// 1回の操作が終わったとき（スライダーを離した・±を押した・数字を
  /// 打って確定した）。動かしている間の値は[onSizeChanged]・
  /// [onOpacityChanged]で届く。
  final VoidCallback? onChangeEnd;

  /// スライダーを触っている間だけ true（離すと false）。キャンバス中央に
  /// 太さ・不透明度のプレビューを出すために使う（所有者の依頼、2026-12-18）。
  final ValueChanged<bool>? onAdjustingChanged;

  /// 指先・ぼかし・モザイクを初めて選んだときだけ、開いた状態で出す。
  /// 2回目以降は false のまま、折りたたみで出す。
  final bool autoExpand;

  /// PCドックでは最初から開いて出す。
  final bool initiallyExpanded;

  /// PCドックの窓の中身として出す：要約行を出さず、項目名は
  /// アイコン（長押しで名前）にして高さを詰める。
  final bool windowed;

  /// [autoExpand] の対象（ツール名など）。対象が変わって [autoExpand]
  /// が true のままなら、その対象を初めて選んだものとしてもう一度
  /// 自動で開く。対象が変わっても [autoExpand] が false なら開かない。
  /// 指先→ぼかしのように強さツール同士を直接切り替えたとき、折りたたみ
  /// のままだと新しい対象の初回自動展開が起きないためのもの。
  final Object? autoExpandKey;

  /// [autoExpand] で初めて開いたときに呼ぶ。呼び出し側はここで
  /// 既読を保存し、次からは [autoExpand] を false にする。
  final VoidCallback? onAutoExpanded;

  const BrushSizeSlider({
    super.key,
    required this.brushSize,
    required this.opacity,
    required this.onSizeChanged,
    required this.onOpacityChanged,
    this.onChangeEnd,
    this.onAdjustingChanged,
    this.strength,
    this.onStrengthChanged,
    this.autoExpand = false,
    this.initiallyExpanded = false,
    this.windowed = false,
    this.autoExpandKey,
    this.onAutoExpanded,
  });

  /// 太さ・不透明度の行（閉じているときの全体）の高さ。押せる所の高さでも
  /// ある（40px以上）。
  static const double summaryHeight = 40;

  /// 窓として出すときの見出し行の高さ（PC密度で34→24）。
  static const double windowedSummaryHeight = 24;

  @override
  State<BrushSizeSlider> createState() => _BrushSizeSliderState();
}

class _BrushSizeSliderState extends State<BrushSizeSlider> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void initState() {
    super.initState();
    if (widget.autoExpand) _applyAutoExpand();
  }

  @override
  void didUpdateWidget(BrushSizeSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoExpand &&
        (!oldWidget.autoExpand ||
            widget.autoExpandKey != oldWidget.autoExpandKey)) {
      _applyAutoExpand();
    }
  }

  /// 初回だけの自動展開。開いたことを[onAutoExpanded]で知らせるので、
  /// 呼び出し側が既読を保存できる（次の描画からは折りたたみのまま）。
  /// ユーザーが手で閉じたあとは、[autoExpand] が false になるか
  /// [autoExpandKey] の対象が変わるまで再展開しない。
  void _applyAutoExpand() {
    _expanded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onAutoExpanded?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final fgColor = scheme.onSurface;
    final fgColorVariant = scheme.onSurfaceVariant;
    // Bars are transparent; their icons and short labels need the same
    // theme-derived outline as the main toolbar to survive varied artwork.
    // In a dock window the surface behind the words does that job instead.
    final shadows = widget.windowed
        ? const <Shadow>[]
        : CanvasIconButton.foregroundShadows(fgColor, scheme);
    final variantShadows = widget.windowed
        ? const <Shadow>[]
        : CanvasIconButton.foregroundShadows(fgColorVariant, scheme);
    final labelStyle = TextStyle(
      fontSize: widget.windowed ? 11 : 13,
      height: widget.windowed ? 1.15 : 1.35,
      color: fgColor,
      shadows: shadows,
    );
    final summaryHeight = widget.windowed
        ? BrushSizeSlider.windowedSummaryHeight
        : BrushSizeSlider.summaryHeight;
    final strength = widget.strength;
    // ドック窓では折り畳みは窓側のルール（見出しの矢印）で行うので、
    // 中身は常にスライダーを出す。
    final expanded = widget.windowed || _expanded;
    // 透明な色でも塗ると行全体が押せる所になり、下のキャンバスへ指が届かない。
    // 塗らずに、行の何も無い所（左右の余白・「詳細」の項目名と値の間）の
    // 押下はキャンバスへ届ける。
    final body = Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.windowed ? 6 : 13),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.windowed)
            GestureDetector(
              key: const Key('brushSizeSliderToggle'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _expanded = !_expanded),
              // 押せる高さは行の高さ（[summaryHeight]）。行の高さは矢印の
              // ボタンで決め、上下に余白を足さない（余白を足すと74pxになり、
              // PCの縦のツールバーが短くなった）。以前の約21pxは指で押すには
              // 小さすぎ、44pxはキャンバスの下の段を高くしていた。
              child: SizedBox(
                height: summaryHeight,
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: fgColor,
                      shadows: shadows,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${widget.brushSize.round()}',
                      style: TextStyle(
                        fontSize: widget.windowed ? 12 : 13,
                        color: fgColor,
                        shadows: shadows,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Icon(
                      strength == null ? Icons.opacity : Icons.speed,
                      size: widget.windowed ? 13 : 14,
                      color: fgColor,
                      shadows: shadows,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      strength == null ? '${widget.opacity}%' : '$strength',
                      key: const Key('brushSizeSliderSecondValue'),
                      style: TextStyle(
                        fontSize: widget.windowed ? 12 : 13,
                        color: fgColor,
                        shadows: shadows,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      // 狭いドック＋大きな文字では「詳細」の語が1行の
                      // 最小幅でも収まらず行がはみ出した（ko/zh/zh-Hant）。
                      // 切らずに縮めて収める。
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.canvasBrushSliderToggleLabel,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: widget.windowed ? 11 : 12,
                              color: fgColorVariant,
                              shadows: variantShadows,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    // 行全体のタップとは別に、矢印自体も行の高さのボタンにする
                    // （内側のタップが勝ち、行のタップと二重にはならない）。
                    IconButton(
                      key: const Key('brushSizeSliderExpandButton'),
                      iconSize: widget.windowed ? 16 : 18,
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints(
                        minWidth: summaryHeight,
                        minHeight: summaryHeight,
                      ),
                      // 既定の押せる所（48px）へ広げず、行と同じ高さにする。
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      tooltip: l10n.canvasBrushSliderToggleLabel,
                      onPressed: () => setState(() => _expanded = !_expanded),
                      // 矢印は開く・閉じる向き。この行は画面の下の段にあり、
                      // 開くとスライダーの分だけ上へ伸びるので、閉じている間は
                      // 上向き（開く）、開いている間は下向き（閉じる）。下の
                      // ツールバー・フレーム一覧の開閉の矢印と同じ決まり。
                      icon: Icon(
                        _expanded
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_up,
                        size: widget.windowed ? 16 : 18,
                        color: fgColor,
                        shadows: shadows,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (expanded) ...[
            // The app's one slider layout (the name and value on a line of
            // their own, the slider across the row between −/+). Over the
            // artwork the words carry the same outline as the toolbar.
            LabeledSlider(
              padding: EdgeInsets.zero,
              compact: widget.windowed,
              compactSliderWidth: widget.windowed ? null : 190,
              stepperExtent: widget.windowed ? 24 : 48,
              label: strength == null
                  ? l10n.brushSettingsSizeLabel
                  : l10n.canvasFingerRangeLabel,
              labelIcon: widget.windowed ? Icons.circle_outlined : null,
              labelStyle: labelStyle,
              valueStyle: labelStyle,
              valueText: '${widget.brushSize.round()}',
              value: widget.brushSize,
              min: 1,
              max: 500,
              onChanged: widget.onSizeChanged,
              onChangeStart: (_) => widget.onAdjustingChanged?.call(true),
              onChangeEnd: (_) {
                widget.onAdjustingChanged?.call(false);
                widget.onChangeEnd?.call();
              },
              sliderKey: const Key('brushSizeSliderSize'),
            ),
            if (strength != null)
              LabeledSlider(
                padding: EdgeInsets.zero,
                compact: widget.windowed,
                compactSliderWidth: widget.windowed ? null : 190,
                stepperExtent: widget.windowed ? 24 : 48,
                label: l10n.canvasFingerStrengthLabel,
                labelIcon: widget.windowed ? Icons.speed : null,
                labelStyle: labelStyle,
                valueStyle: labelStyle,
                valueText: '$strength',
                value: strength.toDouble(),
                min: 1,
                max: 100,
                onChanged: (v) => widget.onStrengthChanged?.call(v.round()),
                onChangeStart: (_) => widget.onAdjustingChanged?.call(true),
                onChangeEnd: (_) {
                  widget.onAdjustingChanged?.call(false);
                  widget.onChangeEnd?.call();
                },
                sliderKey: const Key('brushSizeSliderStrength'),
              )
            else
              LabeledSlider(
                padding: EdgeInsets.zero,
                compact: widget.windowed,
                compactSliderWidth: widget.windowed ? null : 190,
                stepperExtent: widget.windowed ? 24 : 48,
                label: l10n.brushSettingsOpacityLabel,
                labelIcon: widget.windowed ? Icons.opacity : null,
                labelStyle: labelStyle,
                valueStyle: labelStyle,
                valueText: '${widget.opacity}%',
                unit: '%',
                value: widget.opacity.toDouble(),
                min: 1,
                max: 100,
                onChanged: (v) => widget.onOpacityChanged(v.round()),
                onChangeStart: (_) => widget.onAdjustingChanged?.call(true),
                onChangeEnd: (_) {
                  widget.onAdjustingChanged?.call(false);
                  widget.onChangeEnd?.call();
                },
              ),
          ],
          if (widget.windowed) const SizedBox(height: 2),
        ],
      ),
    );
    if (!widget.windowed) return body;
    // 背景・枠・ドラッグハンドル・折り畳み・窓メニューはドック窓側が
    // ほかの窓と同じルールで付ける。ここでは中身だけを出す。
    return KeyedSubtree(key: const Key('brushSizeSliderWindow'), child: body);
  }
}
