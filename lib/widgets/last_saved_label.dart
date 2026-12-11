import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// 「最終保存 HH:MM」の小さな表示。保存のたびに [savedAt] が更新される
/// ので、画面を作り直さなくても時刻だけが追随する。
///
/// 置き場所の幅に入らないときは出さない（省略記号で「最終保存 0…」と
/// 切らない。作品名を入るときだけ出す決まりと同じで、スマホの
/// タイムライン上部バーでは作品名が隠れてもこちらだけ切れて残っていた）。
/// 出さないときも読み上げと吹き出しでは全部読める。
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
        final style = TextStyle(
          fontSize: fontSize,
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        return LayoutBuilder(
          builder: (context, constraints) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              locale: Localizations.maybeLocaleOf(context),
              maxLines: 1,
            )..layout();
            final fits = painter.width <= constraints.maxWidth;
            final height = painter.height;
            painter.dispose();
            if (!fits) {
              return Tooltip(
                message: text,
                excludeFromSemantics: true,
                child: Semantics(
                  label: text,
                  child: SizedBox(
                    width: constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : 0,
                    height: height,
                  ),
                ),
              );
            }
            return Semantics(
              label: text,
              child: ExcludeSemantics(
                child: Text(
                  text,
                  key: const Key('lastSavedLabel'),
                  maxLines: 1,
                  softWrap: false,
                  style: style,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
