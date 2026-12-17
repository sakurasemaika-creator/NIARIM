import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../config/font_fallback.dart';
import 'checked_menu_item.dart';
import 'pc_density.dart';

enum _SortMenuAction { name, updated, direction }

/// 追加の並び替え基準（例: ブックマーク数・リポスト数）。既存の
/// 名前／日時の形のまま、選択肢だけを増やすためのもの。
typedef SortExtraField = ({String value, String label});

/// 「名前／更新日時」の並び替え基準プルダウンと、昇順・降順を切り替える
/// 矢印ボタンを横に並べた共通コントロール。プロジェクト一覧・共有一覧・
/// ゴミ箱一覧など、名前と更新日時で並び替えられる一覧画面すべてで
/// 同じ見た目・操作性にするために切り出している。
class SortModeControl extends StatelessWidget {
  final String? dateLabel;
  final bool sortByName;
  final bool sortAscending;
  final ValueChanged<bool> onSortByNameChanged;
  final VoidCallback onToggleDirection;
  final List<SortExtraField> extraFields;
  final String? selectedExtra;
  final ValueChanged<String>? onExtraSelected;

  const SortModeControl({
    super.key,
    this.dateLabel,
    required this.sortByName,
    required this.sortAscending,
    required this.onSortByNameChanged,
    required this.onToggleDirection,
    this.extraFields = const [],
    this.selectedExtra,
    this.onExtraSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final dateFieldLabel = dateLabel ?? l10n.homeSortFieldUpdated;
    final extraLabel = extraFields
        .where((field) => field.value == selectedExtra)
        .map((field) => field.label)
        .firstOrNull;
    final fieldLabel =
        extraLabel ?? (sortByName ? l10n.homeSortFieldName : dateFieldLabel);
    // PCでは48px四方の押せる所・16pxの字を30px・12pxに詰める。
    final pc = isPcDensityContext(context);
    final extent = pc ? 30.0 : 48.0;
    final fieldStyle = localizedHeadingStyle(
      context,
      TextStyle(fontSize: pc ? 12 : 16, fontWeight: FontWeight.w500),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 極端に狭いタイトル枠では2つのボタンを並べられないため、
        // 並び順の切り替えも同じメニューから操作できるようにする。
        if (constraints.hasBoundedWidth && constraints.maxWidth < 96) {
          return PopupMenuButton<Object>(
            tooltip: fieldLabel,
            onSelected: (action) {
              switch (action) {
                case _SortMenuAction.name:
                  onSortByNameChanged(true);
                case _SortMenuAction.updated:
                  onSortByNameChanged(false);
                case _SortMenuAction.direction:
                  onToggleDirection();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _SortMenuAction.name,
                child: Text(l10n.homeSortFieldName),
              ),
              PopupMenuItem(
                value: _SortMenuAction.updated,
                child: Text(dateFieldLabel),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _SortMenuAction.direction,
                child: Text(
                  sortAscending
                      ? l10n.homeSortDirectionAscTooltip
                      : l10n.homeSortDirectionDescTooltip,
                ),
              ),
            ],
            child: SizedBox(
              width: extent,
              height: extent,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Icon(
                  sortByName ? Icons.sort_by_alpha : Icons.update,
                  size: pc ? 16 : 20,
                ),
              ),
            ),
          );
        }
        // Keep the complete translated label, or use its named icon.
        // 描くときと同じ書式（まわりの既定の書式〔字の間隔等〕と太字の設定を
        // 合わせたもの）で測る。fieldStyle だけで測ると、描いた名前が数px
        // 広く、入らない幅で「Updat…」と省略記号で切れた。
        var drawnStyle = DefaultTextStyle.of(context).style.merge(fieldStyle);
        if (MediaQuery.boldTextOf(context)) {
          drawnStyle = drawnStyle.merge(
            const TextStyle(fontWeight: FontWeight.bold),
          );
        }
        final labelPainter = TextPainter(
          text: TextSpan(text: fieldLabel, style: drawnStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.localeOf(context),
          maxLines: 1,
        )..layout();
        final fullWidth = labelPainter.width + (pc ? 20 : 24) + extent;
        labelPainter.dispose();
        final compact =
            constraints.hasBoundedWidth && constraints.maxWidth < fullWidth;

        // 今の基準にチェックを付け、ボタンを覆わないよう下に開く（以前は
        // ボタンの上に重なって開き、どちらを選んでいるかも出なかった）。
        final fieldControl = PopupMenuButton<Object>(
          tooltip: fieldLabel,
          initialValue: selectedExtra ?? sortByName,
          position: PopupMenuPosition.under,
          onSelected: (value) {
            if (value is bool) {
              onSortByNameChanged(value);
            } else if (value is String) {
              onExtraSelected?.call(value);
            }
          },
          itemBuilder: (_) => [
            checkedMenuItem(
              context,
              value: true,
              checked: selectedExtra == null && sortByName,
              label: l10n.homeSortFieldName,
            ),
            checkedMenuItem(
              context,
              value: false,
              checked: selectedExtra == null && !sortByName,
              label: dateFieldLabel,
            ),
            for (final field in extraFields)
              checkedMenuItem(
                context,
                value: field.value,
                checked: selectedExtra == field.value,
                label: field.label,
              ),
          ],
          child: compact
              ? SizedBox(
                  width: extent,
                  height: extent,
                  child: Center(
                    child: Icon(
                      selectedExtra != null
                          ? Icons.sort
                          : sortByName
                          ? Icons.sort_by_alpha
                          : Icons.update,
                      size: pc ? 16 : 20,
                    ),
                  ),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: extent,
                    minHeight: extent,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 縮約しない幅であっても、OSの文字サイズ設定
                      // （textScaler）を大きくしている端末ではラベルが伸びて
                      // title枠を超えてしまう（1.3倍以上でRenderFlex
                      // オーバーフローが発生することを確認済み）。
                      // Flexibleで可変にし、ellipsisで枠内へ収める。
                      Flexible(
                        child: Text(
                          fieldLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: fieldStyle,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
        );

        final directionControl = IconButton(
          icon: Icon(
            sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
            size: pc ? 16 : 20,
          ),
          tooltip: sortAscending
              ? l10n.homeSortDirectionAscTooltip
              : l10n.homeSortDirectionDescTooltip,
          onPressed: onToggleDirection,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.standard,
          constraints: BoxConstraints.tightFor(width: extent, height: extent),
        );

        return Row(
          mainAxisSize: MainAxisSize.min,
          // 文字サイズ拡大時にプルダウン側が縮められるようFlexibleで包む
          // （矢印ボタンは固定幅のまま残す）。
          children: [
            Flexible(child: fieldControl),
            directionControl,
          ],
        );
      },
    );
  }
}
