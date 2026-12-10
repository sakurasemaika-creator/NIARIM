import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/login_bonus_labels.dart';
import '../../models/opal_gifts.dart';
import '../../services/api/community_api.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/typing_dialog_inset.dart';
import 'opal_earned_dialog.dart';

/// The login-bonus screen shown when entering the Works Plaza records a
/// new Japan day: today's bonus can be claimed here, and claiming shows
/// the "Opals earned" dialog with the double-reward ad below it. Closing
/// it leaves the bonus claimable later on the rewards page. Nothing is
/// credited by showing this dialog.
Future<void> showLoginBonusEntryDialog(
  BuildContext context, {
  required String owner,
  required CommunityApi api,
  required Map<String, dynamic> visit,
}) async {
  if (!context.mounted || visit['newlyVisited'] == false) return;
  var status = visit;
  if (visit['newlyVisited'] != true) {
    // A backend that does not report the bonus state with the visit yet:
    // read it, so the screen still appears before the mission popup.
    try {
      status = await api.myLoginBonus();
    } catch (_) {
      return;
    }
    if (!context.mounted || status['visitedToday'] != true) return;
  }
  if (status['rewardEnabled'] != true || status['dailyClaimed'] == true) {
    return;
  }
  final amount = (status['dailyCoins'] as num?)?.toInt() ?? 0;
  if (amount < 1) return;
  await showDialog<void>(
    context: context,
    builder: (_) =>
        _LoginBonusEntryDialog(owner: owner, api: api, amount: amount),
  );
}

class _LoginBonusEntryDialog extends StatefulWidget {
  const _LoginBonusEntryDialog({
    required this.owner,
    required this.api,
    required this.amount,
  });

  final String owner;
  final CommunityApi api;
  final int amount;

  @override
  State<_LoginBonusEntryDialog> createState() => _LoginBonusEntryDialogState();
}

class _LoginBonusEntryDialogState extends State<_LoginBonusEntryDialog> {
  bool _busy = false;

  bool _sameOwner() =>
      mounted &&
      context.read<GoogleAuthService?>()?.account?.id == widget.owner &&
      identical(context.read<CommunityService>().api, widget.api);

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await OpalCreditJournal.instance.claim(
        widget.owner,
        const {OpalCreditSource.loginBonus},
        () => widget.api.claimLoginBonus(kind: 'daily'),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(
              sources: const {OpalCreditSource.loginBonus},
              coins: coins,
              missionId: answer['missionId'] as String?,
            ),
        ],
      );
      if (!mounted || !_sameOwner()) return;
      final paid = newlyPaidCoins(result);
      // The earned dialog is shown from above this dialog, which closes.
      final host = Navigator.of(context).context;
      final l10n = appLocalizationsOf(context);
      Navigator.of(context).pop();
      if (paid == null || !host.mounted) return;
      opalWalletRevision.value++;
      await showOpalEarnedDialog(
        host,
        owner: widget.owner,
        credits: [
          OpalCredit(reason: OpalCreditReasons.loginDaily(l10n), coins: paid),
        ],
        api: widget.api,
        offer: LoginAdDoubleOffer.fromJson(result['adDouble']),
      );
    } catch (_) {
      if (!mounted || !_sameOwner()) return;
      final t = LoginBonusLabels.of(context);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: messageText(t['failed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = LoginBonusLabels.of(context);
    final l10n = appLocalizationsOf(context);
    return AlertDialog(
      key: const Key('loginBonusEntryDialog'),
      insetPadding: dialogInsetPadding(context),
      scrollable: true,
      title: messageText(t['title']),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          messageText(t['daily']),
          const SizedBox(height: 8),
          keepTogetherWords(
            l10n.loginBonusDailyCoins(widget.amount),
            keep: [l10n.coinAmount(widget.amount)],
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('loginBonusEntryClose'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
        FilledButton(
          key: const Key('loginBonusEntryClaim'),
          onPressed: _busy ? null : _claim,
          child: messageText(t['claim']),
        ),
      ],
    );
  }
}
