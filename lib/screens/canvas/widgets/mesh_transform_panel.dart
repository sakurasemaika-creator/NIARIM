import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/docked_panel_scope.dart';
import 'panel_close_bar.dart';
import '../../../config/font_fallback.dart';

/// レイヤー全体の自由変形・メッシュ変形のコントロールパネル。
/// 実際の格子点ドラッグ・ワーププレビューはCanvasArea側
/// （キャンバス上）で行い、このパネルは分割数（メッシュの細かさ）・
/// 全体の回転・拡大縮小のスライダーと、確定（適用）・キャンセルの操作
/// のみを担う。範囲選択の変形と異なり、選択範囲なしで現在レイヤー全体を
/// 対象にする。
class MeshTransformPanel extends StatelessWidget {
  static const _sliderPadding = EdgeInsets.symmetric(horizontal: 8);

  final int density;

  /// パネルを開いたときの分割数。リセットはここへ戻す（自由変形は1、
  /// 選択メニューのメッシュ変形は3など、開き方で初期値が違う）。
  final int initialDensity;
  final double rotateDeg;
  final double scaleValue;
  final ValueChanged<int> onDensityChanged;
  final ValueChanged<double> onRotateChanged;
  final ValueChanged<double> onScaleChanged;
  final VoidCallback onApply;
  final VoidCallback onCancel;
  final VoidCallback onClose;
  final bool embedded;

  const MeshTransformPanel({
    super.key,
    required this.density,
    required this.initialDensity,
    required this.rotateDeg,
    required this.scaleValue,
    required this.onDensityChanged,
    required this.onRotateChanged,
    required this.onScaleChanged,
    required this.onApply,
    required this.onCancel,
    required this.onClose,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // 下地・角・見出しの行は他の浮かぶパネル（定規・オニオンスキン）と同じ
    // （以前はこのパネルだけ灰色の面・角8で、×だけの行が題の上にあった）。
    return PanelSurface(
      width: 240,
      embedded: embedded,
      child: SizedBox(
        width: embedded ? double.infinity : 240,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // FocusModeMenu supplies the one-line title and close control
            // when this panel is embedded in the immersive canvas window.
            if (!embedded)
              PanelHeaderRow(
                onClose: onClose,
                title: wordsText(
                  context,
                  l10n.meshTransformPanelTitle,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            const Divider(height: 12),
            LabeledSlider(
              padding: _sliderPadding,
              label: l10n.meshTransformDensityLabel,
              valueText: '$density×$density',
              value: density.toDouble(),
              min: 1,
              max: 10,
              divisions: 9,
              onChanged: (v) => onDensityChanged(v.round()),
            ),
            LabeledSlider(
              padding: _sliderPadding,
              label: l10n.meshTransformRotateLabel,
              valueText: '${rotateDeg.round()}°',
              unit: '°',
              value: rotateDeg,
              min: -180,
              max: 180,
              onChanged: onRotateChanged,
            ),
            LabeledSlider(
              padding: _sliderPadding,
              label: l10n.meshTransformScaleLabel,
              valueText: '${scaleValue.toStringAsFixed(2)}×',
              unit: '×',
              isInt: false,
              value: scaleValue,
              min: 0.2,
              max: 3.0,
              step: 0.05,
              onChanged: onScaleChanged,
            ),
            const SizedBox(height: 4),
            // スライダーだけを初期値へ戻す（キャンセルは変形全体の破棄）。
            // 既に初期値なら押せない。分割数を変えると格子が作り直される
            // ため、分割数が初期値と違うときのリセットでは格子ドラッグも
            // 初期状態へ戻る（分割数スライダー自体と同じ挙動）。
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed:
                      density == initialDensity &&
                          rotateDeg == 0 &&
                          scaleValue == 1.0
                      ? null
                      : () {
                          onDensityChanged(initialDensity);
                          onRotateChanged(0);
                          onScaleChanged(1.0);
                        },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(l10n.commonReset),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onCancel,
                      child: Text(l10n.commonCancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: onApply,
                      child: Text(l10n.meshTransformApplyButton),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
