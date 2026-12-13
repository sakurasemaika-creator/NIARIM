import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/opal_gifts.dart';
import '../../services/api/community_api.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/keep_together_text.dart';
import '../community/community_error_text.dart';
import 'mission_panel_heading.dart';
import 'opal_earned_dialog.dart';
import '../../widgets/grouped_sheet.dart';

/// Server counts visits by JST day; only a confirmed POST claim can credit coins.
class RecurringMissionsPanel extends StatefulWidget {
  const RecurringMissionsPanel({super.key});

  @override
  State<RecurringMissionsPanel> createState() => _RecurringMissionsPanelState();
}

class _RecurringMissionsPanelState extends State<RecurringMissionsPanel> {
  String? _owner;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _future;
  final _busy = <String>{};
  final Map<String, int> _busyTokens = {};
  int _nextBusyToken = 0;

  // Visits are registered only when entering the Works Plaza
  // (CommunityScreen); opening this panel must not register one.
  Future<Map<String, dynamic>> _load(CommunityApi api) =>
      api.myRecurringMissions()..ignore();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (_owner != owner || !identical(_api, api)) {
      _owner = owner;
      _api = api;
      _busy.clear();
      _future = owner != null && api != null ? _load(api) : null;
    }
  }

  Future<void> _claim(Map raw) async {
    final owner = _owner;
    final api = _api;
    final id = raw['id'] as String? ?? '';
    if (owner == null || api == null || _busy.contains(id)) return;
    final reason = OpalCreditReasons.recurringMission(
      appLocalizationsOf(context),
      period: raw['period'] as String? ?? 'week',
      days: (raw['requiredDays'] as num?)?.toInt() ?? 0,
    );
    final token = ++_nextBusyToken;
    _busyTokens[id] = token;
    setState(() => _busy.add(id));
    try {
      const sources = {OpalCreditSource.recurringMission};
      final result = await OpalCreditJournal.instance.claim(
        owner,
        sources,
        () => api.claimRecurringMission(missionId: id),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(sources: sources, coins: coins, missionId: id),
        ],
      );
      final paid = newlyPaidCoins(result);
      // A claim paid earlier (its answer was lost) is told by the coin
      // history.
      if (paid != null || result['claimed'] == true) {
        opalWalletRevision.value++;
      }
      if (!mounted ||
          owner != _owner ||
          !identical(api, _api) ||
          context.read<GoogleAuthService>().account?.id != owner) {
        return;
      }
      if (paid != null) {
        unawaited(
          showOpalEarnedDialog(
            context,
            owner: owner,
            credits: [OpalCredit(reason: reason, coins: paid)],
          ),
        );
      } else if (result['claimed'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              appLocalizationsOf(context).missionClaimUnconfirmed,
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted && owner == _owner && identical(api, _api)) {
        final l10n = appLocalizationsOf(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(l10n, error) ?? l10n.missionClaimUnconfirmed,
            ),
          ),
        );
      }
    } finally {
      if (mounted &&
          owner == _owner &&
          identical(api, _api) &&
          _busyTokens[id] == token) {
        setState(() {
          _busy.remove(id);
          _future = _load(api);
        });
      }
    }
  }

  void _showMissionDetails(BuildContext context, Map raw, bool enabled) {
    final week = raw['period'] == 'week';
    final requiredDays = (raw['requiredDays'] as num?)?.toInt() ?? 0;
    final progressDays = (raw['progressDays'] as num?)?.toInt() ?? 0;
    final coins = (raw['coins'] as num?)?.toInt() ?? 0;
    final claimed = raw['claimed'] == true;
    final eligible = raw['eligible'] == true;
    final l10n = appLocalizationsOf(context);
    final details = [
      week
          ? l10n.recurringMissionGoalWeek(requiredDays)
          : l10n.recurringMissionGoalMonth(requiredDays),
      week
          ? l10n.recurringMissionDetailsConditionsWeek(requiredDays)
          : l10n.recurringMissionDetailsConditionsMonth(requiredDays),
      l10n.recurringMissionDetailsProgress(progressDays, requiredDays),
      l10n.recurringMissionDetailsClaim(coins),
      claimed
          ? l10n.missionDetailsClaimedThisPeriod
          : eligible
          ? l10n.missionDetailsGoalCompleted
          : l10n.missionDetailsGoalNotCompleted,
      if (!enabled) l10n.missionDetailsPayoutUnavailable,
    ].join('\n\n');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.missionDetailsTitle),
        content: SingleChildScrollView(child: messageText(details)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              MaterialLocalizations.of(dialogContext).closeButtonTooltip,
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, Map raw, bool enabled) {
    final id = raw['id'] as String? ?? '';
    final requiredDays = (raw['requiredDays'] as num?)?.toInt() ?? 0;
    final days = (raw['progressDays'] as num?)?.toInt() ?? 0;
    final coins = (raw['coins'] as num?)?.toInt() ?? 0;
    final achieved = raw['eligible'] == true;
    final claimed = raw['claimed'] == true;
    final l10n = appLocalizationsOf(context);
    final progress = l10n.recurringMissionProgress(days, requiredDays);
    final coinAmount = l10n.coinAmount(coins);
    return ListTile(
      key: Key('recurringMission_$id'),
      // Keep the help/exclamation control to the LEFT of the mission title.
      leading: IconButton(
        key: Key('recurringMissionDetails_$id'),
        tooltip: l10n.missionDetailsTooltip,
        onPressed: () => _showMissionDetails(context, raw, enabled),
        icon: Icon(
          achieved || claimed
              ? Icons.priority_high_rounded
              : Icons.help_outline,
        ),
      ),
      // 日数・コインの数と単位（「3日」「4金幣」）は途中で行を変えない。
      title: keepTogetherWords(
        raw['period'] == 'week'
            ? l10n.recurringMissionGoalWeek(requiredDays)
            : l10n.recurringMissionGoalMonth(requiredDays),
        keep: const [],
      ),
      // 受け取るボタンは説明の横か下に置き、題には行の幅をすべて使わせる。
      subtitle: ActionBesideOrBelow(
        text: keepTogetherWords(
          '$progress · $coinAmount',
          keep: [progress, coinAmount],
        ),
        action: claimed
            ? Text(l10n.missionClaimed)
            : OutlinedButton(
                key: Key('claimRecurring_$id'),
                onPressed: enabled && achieved && !_busy.contains(id)
                    ? () => _claim(raw)
                    : null,
                child: Text(
                  !enabled && achieved
                      ? l10n.missionComingSoon
                      : achieved
                      ? l10n.missionClaim
                      : l10n.missionNotYet,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_owner == null || _api == null) return const SizedBox.shrink();
    final l10n = appLocalizationsOf(context);
    // ほかの画面と同じ、細い縁の面（影なし・ほかの面と同じ幅）。
    return GroupedSheet(
      key: const Key('recurringMissionsPanel'),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Row(
                  children: [
                    Expanded(
                      child: messageText(l10n.recurringMissionsUnavailable),
                    ),
                    IconButton(
                      tooltip: l10n.creatorMissionRetry,
                      onPressed: () => setState(() {
                        _future = _load(_api!);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                );
              }
              final data = snapshot.data!;
              final enabled = data['enabled'] == true;
              final missions = (data['missions'] as List? ?? const [])
                  .whereType<Map>()
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MissionPanelHeading(
                    title: l10n.recurringMissionsTitle,
                    action: IconButton(
                      tooltip: l10n.missionRefresh,
                      onPressed: () => setState(() {
                        _future = _load(_api!);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  messageText(
                    l10n.recurringMissionsNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (!enabled)
                    messageText(
                      l10n.recurringMissionsPayoutPending,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  for (final period in ['week', 'month']) ...[
                    const SizedBox(height: 8),
                    messageText(
                      period == 'week'
                          ? l10n.missionPeriodWeekly
                          : l10n.missionPeriodMonthly,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    for (final row in missions.where(
                      (m) => m['period'] == period,
                    ))
                      _item(context, row, enabled),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
