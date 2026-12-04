import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/stepped_slider.dart';
import 'canvas_icon_button.dart';

/// ブラシの太さ・不透明度スライダー。描画エリアを圧迫しないよう、
/// デフォルトでは折りたたまれた1行の要約表示にし、ユーザーが開閉
/// ボタンをタップした時だけ2本のスライダーを展開する（描画エリア最大化のため）。
/// 展開した2本はアプリのほかのスライダーと同じ形（[LabeledSlider]：1行目に
/// 名前と値、2行目に［－］スライダー［＋］）。スライダーの行の高さは±ボタンの
/// 押せる所（48×48、[SteppedSlider.buttonExtent]）。
///
/// キャンバス上の常設UIとして、帯状の背景は持たせず完全に透過する。
/// 文字・アイコン色は現在のテーマから取得する。
class BrushSizeSlider extends StatefulWidget {
  final double brushSize;
  final int opacity;
  final ValueChanged<double> onSizeChanged;
  final ValueChanged<int> onOpacityChanged;

  /// 1回の操作が終わったとき（スライダーを離した・±を押した・数字を
  /// 打って確定した）。動かしている間の値は[onSizeChanged]・
  /// [onOpacityChanged]で届く。
  final VoidCallback? onChangeEnd;

  const BrushSizeSlider({
    super.key,
    required this.brushSize,
    required this.opacity,
    required this.onSizeChanged,
    required this.onOpacityChanged,
    this.onChangeEnd,
  });

  @override
  State<BrushSizeSlider> createState() => _BrushSizeSliderState();
}

class _BrushSizeSliderState extends State<BrushSizeSlider> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final fgColor = scheme.onSurface;
    final fgColorVariant = scheme.onSurfaceVariant;
    // Bars are transparent; their icons and short labels need the same
    // theme-derived outline as the main toolbar to survive varied artwork.
    final shadows = CanvasIconButton.foregroundShadows(fgColor, scheme);
    final variantShadows = CanvasIconButton.foregroundShadows(
      fgColorVariant,
      scheme,
    );
    final labelStyle = TextStyle(
      fontSize: 13,
      height: 1.35,
      color: fgColor,
      shadows: shadows,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            key: const Key('brushSizeSliderToggle'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = !_expanded),
            // 行の高さが約21pxしかなく、指で押すには小さすぎた（開かないと
            // 見える不具合の原因になりうる）。押せる高さはちょうど44px：
            // 行の高さは矢印のボタン（44×44）で決め、上下に余白を足さない
            // （余白を足すと74pxになり、PCの縦のツールバーが短くなった）。
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  Icon(Icons.circle, size: 8, color: fgColor, shadows: shadows),
                  const SizedBox(width: 5),
                  Text(
                    '${widget.brushSize.round()}',
                    style: TextStyle(
                      fontSize: 13,
                      color: fgColor,
                      shadows: shadows,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Icon(
                    Icons.opacity,
                    size: 14,
                    color: fgColor,
                    shadows: shadows,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.opacity}%',
                    style: TextStyle(
                      fontSize: 13,
                      color: fgColor,
                      shadows: shadows,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.canvasBrushSliderToggleLabel,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 12,
                        color: fgColorVariant,
                        shadows: variantShadows,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  // 行全体のタップとは別に、矢印自体も44px以上のボタンにする
                  // （内側のタップが勝ち、行のタップと二重にはならない）。
                  IconButton(
                    key: const Key('brushSizeSliderExpandButton'),
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    // 既定の押せる所（48px）へ広げず、行と同じ44pxにする。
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
                      size: 18,
                      color: fgColor,
                      shadows: shadows,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            // The app's one slider layout (the name and value on a line of
            // their own, the slider across the row between −/+). Over the
            // artwork the words carry the same outline as the toolbar.
            LabeledSlider(
              padding: EdgeInsets.zero,
              label: l10n.brushSettingsSizeLabel,
              labelStyle: labelStyle,
              valueStyle: labelStyle,
              valueText: '${widget.brushSize.round()}',
              value: widget.brushSize,
              min: 1,
              max: 500,
              onChanged: widget.onSizeChanged,
              onChangeEnd: (_) => widget.onChangeEnd?.call(),
            ),
            LabeledSlider(
              padding: EdgeInsets.zero,
              label: l10n.brushSettingsOpacityLabel,
              labelStyle: labelStyle,
              valueStyle: labelStyle,
              valueText: '${widget.opacity}%',
              unit: '%',
              value: widget.opacity.toDouble(),
              min: 1,
              max: 100,
              onChanged: (v) => widget.onOpacityChanged(v.round()),
              onChangeEnd: (_) => widget.onChangeEnd?.call(),
            ),
          ],
        ],
      ),
    );
  }
}
