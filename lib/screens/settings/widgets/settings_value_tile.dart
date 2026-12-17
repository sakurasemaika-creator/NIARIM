import 'package:flutter/material.dart';

import '../../../widgets/action_beside_or_below.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/pc_density.dart';

/// A tappable setting with a current value. Place the value below the label
/// when the translation or system text size leaves too little room beside it.
class SettingsValueTile extends StatelessWidget {
  const SettingsValueTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pc = isPcDensityContext(context);
    final theme = Theme.of(context);
    final tileTheme = ListTileTheme.of(context);
    final titleStyle =
        tileTheme.titleTextStyle ??
        theme.listTileTheme.titleTextStyle ??
        theme.textTheme.titleMedium;
    final detailStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: pc ? 1.3 : 1.4,
    );

    final label = messageText(title, style: titleStyle);
    final hint = subtitle;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: pc ? 34 : 56),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: pc ? 10 : 16,
                vertical: pc ? 5 : 12,
              ),
              child: Center(
                heightFactor: 1,
                child: ActionBesideOrBelow(
                  gap: pc ? 8 : 12,
                  spacing: 4,
                  minTextFraction: 0.62,
                  text: hint != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            label,
                            messageText(hint, style: detailStyle),
                          ],
                        )
                      : label,
                  action: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: messageText(
                          value,
                          textAlign: TextAlign.end,
                          // 今の値は状態なので補助の文字色（差し色はリンク・
                          // 主な操作・選んでいる印のため）。
                          style: detailStyle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: pc ? 16 : 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
