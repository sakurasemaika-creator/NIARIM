import 'package:flutter/material.dart';

import '../config/signal_colors.dart';
import '../l10n/app_localizations.dart';
import 'keep_together_text.dart';

/// ゴミ箱アイコンタップ時に一発で削除せず、確認ダイアログを挟む共通ヘルパー
/// （アプリ全体で誤操作による削除を防止する）。[itemName]を
/// 指定すると確認文に対象名を含める。trueが返れば削除確定・falseまたは
/// nullなら取り消し。削除のボタンは取り消せない操作の塗り（警告色）。
///
/// 絵の全消しのように「削除」ではない破壊的操作は、[title]と[confirmLabel]で
/// 見出しと確定ボタンの言葉を差し替えて同じ形で確かめる。
Future<bool> confirmDelete(
  BuildContext context, {
  String? itemName,
  String? message,
  String? title,
  String? confirmLabel,
  Key? confirmKey,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title ?? l10n.commonDelete),
      // 韓国語の語・数と単位は、1行に入れば途中で折らない。
      content: messageText(
        message ??
            (itemName == null
                ? l10n.confirmDeleteGenericBody
                : l10n.confirmDeleteNamedBody(itemName)),
      ),
      actions: [
        TextButton(
          // 取消側が差し色で目立たないよう中立色にする（削除が主役）。
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(ctx).colorScheme.onSurfaceVariant,
          ),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: confirmKey,
          style: warningFilledButtonStyle(ctx),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel ?? l10n.commonDelete),
        ),
      ],
    ),
  );
  return result ?? false;
}
