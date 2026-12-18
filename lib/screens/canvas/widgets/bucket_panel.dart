import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/settings_service.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/labeled_slider.dart';

/// PC版ツール連動左ドックのバケツ用パネル。
///
/// 設定画面「バケツ塗り」と同じ4項目（色の許容誤差・拡張・線の下まで
/// 潜る・途切れた線をつないで塗る）を、同じ[SettingsService]の値で
/// 操作する。題と閉じるボタンはドックの窓が見出しで持つので、ここには
/// 中身だけを置く。窓の高さ（260px前後）に収まらない分は
/// [PanelSurface]がドックでスクロールさせる。
class BucketPanel extends StatelessWidget {
  const BucketPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final l10n = AppLocalizations.of(context)!;
    final hintStyle = TextStyle(
      fontSize: 11,
      height: 1.35,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    return PanelSurface(
      width: 280,
      // 浮かぶ形で使う場合も画面の下へはみ出さない（ドックでは窓の
      // 高さに合わせてスクロールする）。
      maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledSlider(
              sliderKey: const ValueKey('bucket-panel-tolerance-slider'),
              padding: const EdgeInsets.symmetric(vertical: 2),
              label: l10n.bucketSettingsToleranceSection,
              hint: messageText(
                l10n.bucketSettingsToleranceHint,
                style: hintStyle,
              ),
              valueText: '${settings.bucketTolerance.round()} / 100',
              value: settings.bucketTolerance,
              min: 0,
              max: 100,
              divisions: 100,
              onChanged: (v) => settings.setBucketTolerance(v),
            ),
            const Divider(height: 17),
            // 「線の下まで潜る」は拡張の幅を使う設定なので、設定画面と
            // 同じく拡張のすぐ下に置く。
            LabeledSlider(
              sliderKey: const ValueKey('bucket-panel-expand-slider'),
              padding: const EdgeInsets.symmetric(vertical: 2),
              label: l10n.bucketSettingsExpandSection,
              hint: messageText(
                l10n.bucketSettingsExpandHint,
                style: hintStyle,
              ),
              valueText: '${settings.bucketExpandPx}px',
              unit: 'px',
              value: settings.bucketExpandPx.toDouble(),
              min: 0,
              max: 10,
              divisions: 10,
              onChanged: (v) => settings.setBucketExpandPx(v.round()),
            ),
            SwitchListTile(
              key: const ValueKey('bucket-panel-under-line-switch'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.bucketSettingsUnderLineTitle,
                style: const TextStyle(fontSize: 13),
              ),
              // 拡張が0pxのときは効果が無いことを、設定画面と同じく
              // 説明に添えて知らせる（スイッチ自体は切り替えられる）。
              subtitle: messageText(
                settings.bucketExpandPx == 0
                    ? '${l10n.bucketSettingsUnderLineHint}\n'
                          '${l10n.bucketSettingsUnderLineDisabledHint}'
                    : l10n.bucketSettingsUnderLineHint,
                style: hintStyle,
              ),
              value: settings.bucketFillUnderLine,
              onChanged: (v) => settings.setBucketFillUnderLine(v),
            ),
            const Divider(height: 17),
            SwitchListTile(
              key: const ValueKey('bucket-panel-join-open-strokes-switch'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.fillJoinOpenStrokesTitle,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: messageText(
                l10n.fillJoinOpenStrokesHint,
                style: hintStyle,
              ),
              value: settings.bucketJoinOpenStrokes,
              onChanged: (v) => settings.setBucketJoinOpenStrokes(v),
            ),
          ],
        ),
      ),
    );
  }
}
