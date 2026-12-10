import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// 「最終保存 HH:MM」の小さな表示。保存のたびに [savedAt] が更新される
/// ので、画面を作り直さなくても時刻だけが追随する。
class LastSavedLabel extends StatelessWidget {
  const LastSavedLabel({
    super.key,
    required this.savedAt,
    this.color,
    this.fontSize = 11,
  });

  final ValueListenable<DateTime?> savedAt;
  final Color? color;
  final double fontSize;

  static String formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: savedAt,
      builder: (context, time, _) {
        if (time == null) return const SizedBox.shrink();
        final text = '${l10n.projectDetailInfoLastSaved} ${formatTime(time)}';
        return Semantics(
          label: text,
          child: ExcludeSemantics(
            child: Text(
              text,
              key: const Key('lastSavedLabel'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        );
      },
    );
  }
}
