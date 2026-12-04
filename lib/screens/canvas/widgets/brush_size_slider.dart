import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widgets/editable_slider_value.dart';
import '../../../widgets/stepped_slider.dart';
import 'canvas_icon_button.dart';

/// ブラシの太さ・不透明度スライダー。描画エリアを圧迫しないよう、
/// デフォルトでは折りたたまれた1行の要約表示にし、ユーザーが開閉
/// ボタンをタップした時だけ2本のスライダーを展開する（描画エリア最大化のため）。
/// 展開した行の高さは±ボタンの押せる所（48×48、[SteppedSlider.buttonExtent]）。
/// 隣の行のボタンと押せる所が重ならないようにするため。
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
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
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: fgColor,
                    shadows: shadows,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: SteppedSlider.buttonExtent,
                    child: Row(
                      children: [
                        Expanded(
                          child: SteppedSlider(
                            min: 1,
                            max: 500,
                            value: widget.brushSize,
                            onChanged: widget.onSizeChanged,
                            onChangeEnd: (_) => widget.onChangeEnd?.call(),
                          ),
                        ),
                        SizedBox(
                          width: 47,
                          child: EditableSliderValue(
                            text: '${widget.brushSize.round()}',
                            title: l10n.brushSettingsSizeLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: fgColor,
                              shadows: shadows,
                            ),
                            value: widget.brushSize,
                            min: 1,
                            max: 500,
                            onChanged: (v) {
                              widget.onSizeChanged(v.toDouble());
                              widget.onChangeEnd?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: SteppedSlider.buttonExtent,
                    child: Row(
                      children: [
                        Expanded(
                          child: SteppedSlider(
                            min: 1,
                            max: 100,
                            value: widget.opacity.toDouble(),
                            onChanged: (v) =>
                                widget.onOpacityChanged(v.round()),
                            onChangeEnd: (_) => widget.onChangeEnd?.call(),
                          ),
                        ),
                        SizedBox(
                          width: 47,
                          child: EditableSliderValue(
                            text: '${widget.opacity}%',
                            title: l10n.brushSettingsOpacityLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: fgColor,
                              shadows: shadows,
                            ),
                            value: widget.opacity,
                            min: 1,
                            max: 100,
                            onChanged: (v) {
                              widget.onOpacityChanged(v.round());
                              widget.onChangeEnd?.call();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
