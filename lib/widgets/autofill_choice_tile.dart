import 'package:flutter/material.dart';

import '../utils/line_break.dart' show japaneseKeepParts;
import 'keep_together_text.dart';

/// [text] for a label or note in a dialog, broken only between words: in
/// Japanese not inside a word (「色だ / け更新」), nor between a one-kanji
/// prefix and the katakana word it goes with (「全 / フレーム」), and in any
/// language not before a prolonged sound mark, a small kana or a closing
/// bracket (「現在のシ / ーン」), nor inside a Korean word or a number and its
/// unit. A word too wide for the line is still broken between its letters.
Widget wordKeptText(
  BuildContext context,
  String text, {
  Key? key,
  TextStyle? style,
}) => messageText(
  text,
  key: key,
  style: style,
  keepLineStarts: true,
  keep: Localizations.localeOf(context).languageCode == 'ja'
      ? [
          for (final m in _prefixedKatakana.allMatches(text)) m[0]!,
          ...japaneseKeepParts(text),
        ]
      : const [],
);

/// One kanji on its own (not the end of a longer kanji word) and the
/// katakana word right after it: 「全フレーム」「各パーツ」.
final RegExp _prefixedKatakana = RegExp(
  r'(?<![\u3400-\u4DBF\u4E00-\u9FFF\u3005])'
  r'[\u3400-\u4DBF\u4E00-\u9FFF][\u30A1-\u30FA\u30FC-\u30FF]+',
);

/// One choice of the auto-fill dialogs (the way to fill, the frames to fill):
/// a radio button with its [title] and [notes] (small print under it), both
/// broken only between words ([wordKeptText]), with little room before the
/// button so the words keep the dialog's width.
class AutofillChoiceTile<T> extends StatelessWidget {
  const AutofillChoiceTile({
    super.key,
    required this.value,
    required this.title,
    this.notes = const [],
  });

  final T value;
  final String title;
  final List<String> notes;

  @override
  Widget build(BuildContext context) => Theme(
    // The radio button's own box is the compact one: the whole row is what
    // takes the tap.
    data: Theme.of(context).copyWith(visualDensity: VisualDensity.compact),
    child: ListTileTheme.merge(
      horizontalTitleGap: 8,
      minLeadingWidth: 24,
      child: RadioListTile<T>(
        value: value,
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsetsDirectional.only(end: 4),
        title: wordKeptText(context, title),
        subtitle: notes.isEmpty
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final note in notes)
                    wordKeptText(
                      context,
                      note,
                      style: const TextStyle(fontSize: 11),
                    ),
                ],
              ),
      ),
    ),
  );
}

/// The 「途切れた線をつないで塗る」 check of the auto-fill dialogs, in the
/// same row shape as [AutofillChoiceTile] (same leading box, gap, title and
/// note sizes) so the check lines up with the radio choices above it.
class AutofillJoinBrokenLinesTile extends StatelessWidget {
  const AutofillJoinBrokenLinesTile({
    super.key,
    required this.title,
    required this.note,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(visualDensity: VisualDensity.compact),
    child: ListTileTheme.merge(
      horizontalTitleGap: 8,
      minLeadingWidth: 24,
      child: CheckboxListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsetsDirectional.only(end: 4),
        controlAffinity: ListTileControlAffinity.leading,
        title: wordKeptText(context, title),
        subtitle: wordKeptText(
          context,
          note,
          style: const TextStyle(fontSize: 11),
        ),
        value: value,
        onChanged: (v) => onChanged(v ?? true),
      ),
    ),
  );
}
