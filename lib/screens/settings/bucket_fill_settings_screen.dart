import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/settings_service.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/responsive.dart';
import '../../widgets/help_button.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/fallback_back_button.dart';

/// バケツ塗り詳細設定（許容誤差・拡張px・線の下まで潜る・途切れた線を
/// つないで塗る）。
/// ここでの設定はバケツツール使用時に常に適用される（プロジェクト単位では
/// なく端末単位の設定）。
class BucketFillSettingsScreen extends StatelessWidget {
  const BucketFillSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      // topicはヘルプ画面側の項目タイトル（日本語固定）と一致させるための
      // 内部検索キーであり、UI表示文字列ではないため翻訳しない。
      appBar: AppBar(
        leading: const FallbackBackButton(fallbackPath: '/settings'),
        titleSpacing: desktopCenteredTitleSpacing(context),
        title: FitOrHideTitle(l10n.bucketSettingsTitle),
        actions: const [HelpButton(topic: 'バケツ塗り詳細設定')],
      ),
      body: desktopCentered(
        context,
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // 項目ごとに欄へ収める（ほかの設定の画面と同じ欄）。「線の下まで
            // 潜る」は拡張の幅を使う設定なので、拡張と同じ欄に置く。
            GroupedSheet(
              children: [
                _sliderBlock(
                  context,
                  title: l10n.bucketSettingsToleranceSection,
                  hint: l10n.bucketSettingsToleranceHint,
                  valueText: '${settings.bucketTolerance.round()} / 100',
                  value: settings.bucketTolerance,
                  max: 100,
                  onChanged: (v) => settings.setBucketTolerance(v),
                ),
              ],
            ),
            const SizedBox(height: 24),
            GroupedSheet(
              children: [
                _sliderBlock(
                  context,
                  title: l10n.bucketSettingsExpandSection,
                  hint: l10n.bucketSettingsExpandHint,
                  valueText: '${settings.bucketExpandPx}px',
                  unit: 'px',
                  value: settings.bucketExpandPx.toDouble(),
                  max: 10,
                  onChanged: (v) => settings.setBucketExpandPx(v.round()),
                ),
                SheetSwitchRow(
                  title: l10n.bucketSettingsUnderLineTitle,
                  subtitle: settings.bucketExpandPx == 0
                      ? '${l10n.bucketSettingsUnderLineHint}\n${l10n.bucketSettingsUnderLineDisabledHint}'
                      : l10n.bucketSettingsUnderLineHint,
                  value: settings.bucketFillUnderLine,
                  onChanged: (v) => settings.setBucketFillUnderLine(v),
                ),
              ],
            ),
            const SizedBox(height: 24),
            GroupedSheet(
              children: [
                SheetSwitchRow(
                  tileKey: const ValueKey('bucket-join-open-strokes'),
                  title: l10n.fillJoinOpenStrokesTitle,
                  subtitle: l10n.fillJoinOpenStrokesHint,
                  value: settings.bucketJoinOpenStrokes,
                  onChanged: (v) => settings.setBucketJoinOpenStrokes(v),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 欄の中の1項目：アプリのほかのスライダーと同じ形（1行目に題と値〔押すと
  /// 打てる。並べて入らなければ値を下へ〕、説明、2行目に［－］スライダー
  /// ［＋］を横幅いっぱい）。題・説明はスイッチの行と同じ16pxから始める。
  Widget _sliderBlock(
    BuildContext context, {
    required String title,
    required String hint,
    required String valueText,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
    String? unit,
  }) {
    // The block sits on the sheet (the menu background).
    final theme = menuSurfaceThemeData(context);
    return LabeledSlider(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      label: title,
      labelStyle:
          theme.listTileTheme.titleTextStyle ?? theme.textTheme.titleMedium,
      hint: messageText(
        hint,
        style: TextStyle(
          fontSize: 13,
          height: 1.45,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      valueText: valueText,
      unit: unit,
      value: value,
      min: 0,
      max: max,
      divisions: max.round(),
      onChanged: onChanged,
    );
  }
}
