import 'package:flutter/material.dart';

import '../config/accent_text_theme.dart';
import '../config/font_fallback.dart';
import 'pc_density.dart';

/// 今の選択にチェックが付くメニュー項目（読み上げでも選択中と伝える）。
PopupMenuItem<T> checkedMenuItem<T>(
  BuildContext context, {
  required T value,
  required bool checked,
  required String label,
  IconData? icon,
}) {
  final scheme = Theme.of(context).colorScheme;
  // 項目の高さは既定48px（スマホ基準）でテーマでは変えられない。
  // PCでは30pxに詰め、一覧で見える項目数を増やす。
  final pc = isPcDensityContext(context);
  return PopupMenuItem<T>(
    value: value,
    height: pc ? 30 : kMinInteractiveDimension,
    child: Semantics(
      selected: checked,
      inMutuallyExclusiveGroup: true,
      child: Row(
        children: [
          SizedBox(
            width: pc ? 18 : 24,
            child: checked
                ? Icon(
                    Icons.check,
                    size: pc ? 16 : 20,
                    color: AccentTextTheme.of(context),
                  )
                : null,
          ),
          SizedBox(width: pc ? 6 : 8),
          if (icon != null) ...[
            Icon(icon, size: pc ? 16 : 20, color: scheme.onSurfaceVariant),
            SizedBox(width: pc ? 8 : 12),
          ],
          Flexible(child: Text(label)),
        ],
      ),
    ),
  );
}

/// ポップアップメニューの中の小見出し（選べない）。メニューの文字色で、
/// 見出しの書体（くらむぼん）。
class MenuSectionHeading<T> extends PopupMenuEntry<T> {
  const MenuSectionHeading(this.label, {super.key});

  final String label;

  @override
  double get height => 32;

  @override
  bool represents(T? value) => false;

  @override
  State<MenuSectionHeading<T>> createState() => _MenuSectionHeadingState<T>();
}

class _MenuSectionHeadingState<T> extends State<MenuSectionHeading<T>> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 4),
        child: Text(
          widget.label,
          style: localizedHeadingStyle(
            context,
            TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color:
                  theme.popupMenuTheme.textStyle?.color ??
                  theme.colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
