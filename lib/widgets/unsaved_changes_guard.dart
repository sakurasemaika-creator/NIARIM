import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'keep_together_text.dart';
import 'typing_dialog_inset.dart' show dialogInsetPadding;

/// 未保存の入力を破棄して戻ってよいか聞く。破棄して戻るなら true。
Future<bool> showUnsavedChangesDiscardDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final discard = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      insetPadding: dialogInsetPadding(ctx),
      scrollable: true,
      title: messageText(l10n.unsavedChangesTitle),
      content: messageText(l10n.unsavedChangesBody),
      actions: [
        TextButton(
          key: const Key('unsavedChangesKeepEditing'),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('unsavedChangesDiscard'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.unsavedChangesDiscard),
        ),
      ],
    ),
  );
  return discard ?? false;
}
