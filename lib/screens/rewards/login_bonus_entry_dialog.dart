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

/// A cumulative-login milestone bonus that can be claimed now, shown in
/// its own frame under today's login bonus.
typedef LoginBonusMilestoneOffer = ({int days, int coins});

/// The login-bonus screen shown when entering the Works Plaza records a
/// new Japan day: today's bonus can be claimed here, and claiming shows
/// the "Opals earned" dialog with the double-reward ad below it. Any
/// cumulative-login milestone bonus that is ready appears in an extra
/// frame under today's bonus and is claimed together with it. The only
/// button is Claim. Nothing is credited by showing this dialog.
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
  if (status['milestones'] is! List) {
    // The visit answer does not carry the milestone state: read it, so a
    // ready milestone bonus (for example the 10-day one) shows in the
    // extra frame under today's bonus. Failing that, today's bonus
    // alone still shows.
    try {
      final full = await api.myLoginBonus();
      if (!context.mounted) return;
      if (full['milestones'] is List) status = {...status, ...full};
    } catch (_) {
      if (!context.mounted) return;
    }
  }
  final milestones = <LoginBonusMilestoneOffer>[
    for (final raw in (status['milestones'] as List? ?? const []))
      if (raw is Map &&
          raw['eligible'] == true &&
          raw['claimed'] != true &&
          (raw['days'] as num?) != null &&
          ((raw['coins'] as num?)?.toInt() ?? 0) > 0)
        (
          days: (raw['days'] as num).toInt(),
          coins: (raw['coins'] as num).toInt(),
        ),
  ]..sort((a, b) => a.days.compareTo(b.days));
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    // Claim is the only way out: tapping outside must not lose the bonus.
    barrierDismissible: false,
    builder: (_) => _LoginBonusEntryDialog(
      owner: owner,
      api: api,
      amount: amount,
      milestones: milestones,
    ),
  );
}

class _LoginBonusEntryDialog extends StatefulWidget {
  const _LoginBonusEntryDialog({
    required this.owner,
    required this.api,
    required this.amount,
    required this.milestones,
  });

  final String owner;
  final CommunityApi api;
  final int amount;
  final List<LoginBonusMilestoneOffer> milestones;

  @override
  State<_LoginBonusEntryDialog> createState() => _LoginBonusEntryDialogState();
}

class _LoginBonusEntryDialogState extends State<_LoginBonusEntryDialog> {
  bool _busy = false;
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Claim is the only way out, so an account change underneath must
    // close the dialog itself: it could never succeed for the old
    // account, and claiming would pay the new account while journaling
    // the Opals to the old one.
    final auth = context.watch<GoogleAuthService?>();
    final community = context.watch<CommunityService>();
    if (auth?.account?.id != widget.owner ||
        !identical(community.api, widget.api)) {
      _close();
    }
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  bool _sameOwner() =>
      mounted &&
      !_closing &&
      context.read<GoogleAuthService?>()?.account?.id == widget.owner &&
      identical(context.read<CommunityService>().api, widget.api);

  Future<Map<String, dynamic>> _claimOne(String kind, int? days) =>
      OpalCreditJournal.instance.claim(
        widget.owner,
        const {OpalCreditSource.loginBonus},
        () => widget.api.claimLoginBonus(kind: kind, days: days),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(
              sources: const {OpalCreditSource.loginBonus},
              coins: coins,
              missionId: answer['missionId'] as String?,
            ),
        ],
      );

  Future<void> _claim() async {
    if (_busy) return;
    if (!_sameOwner()) {
      _close();
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _claimOne('daily', null);
      if (!mounted || !_sameOwner()) return;
      final l10n = appLocalizationsOf(context);
      final credits = <OpalCredit>[
        if (newlyPaidCoins(result) case final paid?)
          OpalCredit(reason: OpalCreditReasons.loginDaily(l10n), coins: paid),
      ];
      // The milestone bonuses shown in the extra frame are claimed
      // together; one failing must not hide what was already paid.
      var milestoneFailed = false;
      for (final milestone in widget.milestones) {
        if (!_sameOwner()) return;
        try {
          final answer = await _claimOne('milestone', milestone.days);
          if (!mounted || !_sameOwner()) return;
          if (newlyPaidCoins(answer) case final paid?) {
            credits.add(
              OpalCredit(
                reason: OpalCreditReasons.loginMilestone(l10n, milestone.days),
                coins: paid,
              ),
            );
          }
        } catch (_) {
          milestoneFailed = true;
        }
      }
      if (!mounted || !_sameOwner()) return;
      // The earned dialog is shown from above this dialog, which closes.
      final host = Navigator.of(context).context;
      final messenger = ScaffoldMessenger.of(context);
      final failedText = LoginBonusLabels.of(context)['failed'];
      _closing = true;
      Navigator.of(context).pop();
      if (credits.isNotEmpty && host.mounted) {
        opalWalletRevision.value++;
        await showOpalEarnedDialog(
          host,
          owner: widget.owner,
          credits: credits,
          api: widget.api,
          offer: LoginAdDoubleOffer.fromJson(result['adDouble']),
        );
      }
      if (milestoneFailed) {
        messenger.showSnackBar(SnackBar(content: messageText(failedText)));
      }
    } catch (_) {
      if (!mounted || !_sameOwner()) return;
      final t = LoginBonusLabels.of(context);
      final messenger = ScaffoldMessenger.of(context);
      _closing = true;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: messageText(t['failed'])));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _amountRow(BuildContext context, int coins, {Key? key}) {
    final l10n = appLocalizationsOf(context);
    final theme = Theme.of(context);
    return Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.diamond_outlined,
          size: 22,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: keepTogetherWords(
            l10n.loginBonusDailyCoins(coins),
            keep: [l10n.coinAmount(coins)],
            style: theme.textTheme.titleMedium,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = LoginBonusLabels.of(context);
    final l10n = appLocalizationsOf(context);
    final theme = Theme.of(context);
    return PopScope(
      // Claim is the only button, so Back does not dismiss it either.
      canPop: false,
      child: AlertDialog(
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
            _amountRow(
              context,
              widget.amount,
              key: const Key('loginBonusEntryAmount'),
            ),
            if (widget.milestones.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                key: const Key('loginBonusMilestoneFrame'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    messageText(t['milestones']),
                    for (final milestone in widget.milestones) ...[
                      const SizedBox(height: 8),
                      keepTogetherWords(
                        l10n.loginBonusMilestone(milestone.days),
                        keep: const [],
                      ),
                      const SizedBox(height: 4),
                      _amountRow(
                        context,
                        milestone.coins,
                        key: Key('loginBonusMilestoneAmount_${milestone.days}'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            key: const Key('loginBonusEntryClaim'),
            onPressed: _busy ? null : _claim,
            child: messageText(t['claim']),
          ),
        ],
      ),
    );
  }
}
