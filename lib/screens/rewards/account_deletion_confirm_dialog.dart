import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/signal_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../services/google_auth_service.dart';
import '../../widgets/app_toast_messenger.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/name_entry_dialog.dart';
import '../../widgets/typing_dialog_inset.dart';
import '../settings/widgets/erase_all_dialog.dart';

/// アカウント削除の確かめ。「全データを削除」と同じく、決めた言葉を
/// 打つまで削除のボタンを押せない。言葉が合ったら公式サイトの手続き
/// ページを開く（削除そのものはサイト側の手続き）。`true`で閉じたら
/// 手続きページを開いてよい。
class AccountDeletionConfirmDialog extends StatefulWidget {
  const AccountDeletionConfirmDialog({super.key, this.owner});

  /// The account whose deletion is being confirmed: the dialog closes
  /// if another one signs in, so the typed word can never confirm the
  /// deletion procedure for the account switched to.
  final String? owner;

  /// 削除のボタン（`FilledButton`）のキー。
  static const confirmKey = Key('accountDeletionConfirm');

  /// 確かめの言葉を打つ欄のキー。
  static const wordFieldKey = Key('accountDeletionConfirmWord');

  @override
  State<AccountDeletionConfirmDialog> createState() =>
      _AccountDeletionConfirmDialogState();
}

class _AccountDeletionConfirmDialogState
    extends State<AccountDeletionConfirmDialog> {
  final _controller = TextEditingController();
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = widget.owner;
    if (owner == null || _closing) return;
    if (context.watch<GoogleAuthService>().account?.id != owner) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(false);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _matches(AppLocalizations l10n) => eraseConfirmWordMatches(
    _controller.text,
    l10n.storageEraseAllConfirmWord,
  );

  void _confirm() {
    if (_closing || !_matches(AppLocalizations.of(context)!)) return;
    _closing = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 320;
    final inset = typingDialogInsetPadding(
      context,
      usual: compact
          ? const EdgeInsets.symmetric(horizontal: 20, vertical: 8)
          : null,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        // 欄の隣のボタンや空いた所を押しても欄のフォーカスを外さない
        // （続けて打てるように）。
        child: TextFieldTapRegion(child: _buildAlert(context, inset, compact)),
      ),
    );
  }

  Widget _buildAlert(BuildContext context, EdgeInsets? inset, bool compact) {
    final l10n = AppLocalizations.of(context)!;
    final matches = _matches(l10n);
    final word = l10n.storageEraseAllConfirmWord;
    return AlertDialog(
      key: const Key('accountDeletionConfirmDialog'),
      insetPadding: inset,
      constraints: const BoxConstraints(maxWidth: 560),
      scrollable: true,
      titlePadding: compact ? const EdgeInsets.fromLTRB(16, 12, 16, 0) : null,
      contentPadding: compact ? const EdgeInsets.fromLTRB(16, 8, 16, 12) : null,
      title: wordsText(context, l10n.accountDeletionConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 元に戻せない操作なので、警告色の印と文の部品で出す（素の
          // error 色の字だけでは知らせだと分からない）。
          IconNotice.warning(l10n.accountDeletionConfirmBody),
          const SizedBox(height: 20),
          wordsText(
            context,
            l10n.storageEraseAllConfirmPrompt(word),
            keep: [word],
          ),
          const SizedBox(height: 8),
          TextField(
            key: AccountDeletionConfirmDialog.wordFieldKey,
            controller: _controller,
            textInputAction: TextInputAction.done,
            // 日本語の変換を切らない（予測・自動修正を切ると日本語
            // キーボードが変換の窓を出さず、打った字をそのまま確定する）。
            onChanged: (_) => setState(() {}),
            // 合っていないままEnterを押しても欄から抜けず、続けて打てる。
            onEditingComplete: () {},
            onSubmitted: (_) => _confirm(),
            decoration: InputDecoration(
              hintText: word,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: () {
                    if (_closing) return;
                    _closing = true;
                    Navigator.of(context).pop(false);
                  },
                  child: Text(
                    l10n.commonCancel,
                    style: TextStyle(shadows: cancelLabelShadows(context)),
                  ),
                ),
                // 取り消せない操作の塗り（警告色）。言葉が合うまでは押せない
                // （押せない間はテーマの押せないボタンの色）。
                FilledButton(
                  key: AccountDeletionConfirmDialog.confirmKey,
                  style: warningFilledButtonStyle(
                    context,
                    FilledButton.styleFrom(
                      padding: eraseAllButtonPadding(context),
                      foregroundBuilder: (context, states, child) =>
                          child ?? const SizedBox.shrink(),
                    ),
                  ),
                  onPressed: matches ? _confirm : null,
                  child: KeepTogetherText(
                    l10n.accountDeletionConfirmButton,
                    keep: bracketedWords(l10n.accountDeletionConfirmButton),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 公式サイトのアカウント削除の手続きページを開く（設定画面の
/// 「NIARIMアカウントを削除」と同じ行き先）。開けなければ知らせる。
Future<void> openAccountDeletionPage(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final language = Localizations.localeOf(context).toLanguageTag();
  final uri = Uri.https('niarim.miranima-studio.com', '/account-deletion/', {
    'lang': language == 'zh' ? 'zh-Hans' : language,
  });
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // 開けなければ下の知らせで知らせる。
  }
  if (!opened && context.mounted) {
    showOwnSnackBar(
      context,
      SnackBar(
        key: const ValueKey('settingsAccountDeletionLinkNotice'),
        content: Text(l10n.settingsAccountDeletionLinkFailed),
      ),
    );
  }
}
