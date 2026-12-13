import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/opal_gifts.dart';
import '../../services/api/community_api.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import '../../utils/coin_duration_label.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/keep_together_text.dart';
import '../community/community_error_text.dart';
import 'mission_panel_heading.dart';
import 'opal_earned_dialog.dart';
import '../../widgets/grouped_sheet.dart';

/// Authenticated, read-only view until the server explicitly enables payouts.
/// A permanently open Plaza page counts: video playback is not a requirement.
class PlazaMissionsPanel extends StatefulWidget {
  const PlazaMissionsPanel({super.key, this.refreshToken = 0});
  final int refreshToken;

  @override
  State<PlazaMissionsPanel> createState() => _PlazaMissionsPanelState();
}

class _PlazaMissionsPanelState extends State<PlazaMissionsPanel> {
  String? _owner;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _state;
  final Set<String> _claiming = {};
  final Map<String, int> _claimTokens = {};
  int _nextClaimToken = 0;

  AppLocalizations get _l10n => appLocalizationsOf(context);

  // The FutureBuilder only subscribes on the next frame; an instantly
  // failing load would otherwise surface as an unhandled error first.
  Future<Map<String, dynamic>> _loadState() =>
      _api!.myPlazaMissions()..ignore();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshIfChanged();
  }

  @override
  void didUpdateWidget(covariant PlazaMissionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken && _api != null) {
      _state = _loadState();
    }
  }

  void _refreshIfChanged() {
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (owner != _owner || !identical(api, _api)) {
      _owner = owner;
      _api = api;
      _claiming.clear();
      _state = owner != null && api != null ? _loadState() : null;
    }
  }

  Future<void> _claim(Map row) async {
    final owner = _owner;
    final api = _api;
    final id = row['id'] as String? ?? '';
    if (owner == null || api == null || _claiming.contains(id)) return;
    final reason = OpalCreditReasons.plazaMission(
      _l10n,
      period: row['period'] as String? ?? 'day',
      seconds: (row['requiredSeconds'] as num?)?.toInt() ?? 0,
    );
    final token = ++_nextClaimToken;
    _claimTokens[id] = token;
    setState(() => _claiming.add(id));
    try {
      const sources = {OpalCreditSource.plazaMission};
      final result = await OpalCreditJournal.instance.claim(
        owner,
        sources,
        () => api.claimPlazaMission(id),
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
          context.read<GoogleAuthService>().account?.id != owner ||
          !identical(_api, api)) {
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
          SnackBar(content: messageText(_l10n.missionClaimFailed)),
        );
      }
    } catch (error) {
      // A failure that lands after an account switch is not the new
      // account's failure to announce.
      if (mounted &&
          identical(_api, api) &&
          _owner == owner &&
          context.read<GoogleAuthService>().account?.id == owner) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(_l10n, error) ?? _l10n.missionClaimFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted &&
          identical(_api, api) &&
          _owner == owner &&
          _claimTokens[id] == token) {
        setState(() {
          _claiming.remove(id);
          _state = _loadState();
        });
      }
    }
  }

  String _period(String value) => switch (value) {
    'day' => _l10n.missionPeriodDaily,
    'week' => _l10n.missionPeriodWeekly,
    _ => _l10n.missionPeriodMonthly,
  };
  String _goal(int seconds) => missionDurationLabel(_l10n, seconds);

  void _showMissionDetails(Map row, bool enabled) {
    final id = row['id'] as String? ?? '';
    final period = row['period'] as String? ?? 'day';
    final goal = (row['requiredSeconds'] as num?)?.toInt() ?? 0;
    final progress = (row['progressSeconds'] as num?)?.toInt() ?? 0;
    final coins = (row['coins'] as num?)?.toInt() ?? 0;
    final claimed = row['claimed'] == true;
    final eligible = row['eligible'] == true;
    final details = [
      _l10n.plazaMissionGoal(_goal(goal)),
      // 'day'・'week'以外はマンスリー（_periodと同じ決まり）。
      _l10n.plazaMissionDetailsConditions(period, _goal(goal)),
      _l10n.plazaMissionDetailsMeasurement,
      _l10n.plazaMissionDetailsPeriods,
      _l10n.plazaMissionDetailsProgress(_goal(progress), _goal(goal)),
      _l10n.plazaMissionDetailsClaim(coins),
      claimed
          ? _l10n.missionDetailsClaimedThisPeriod
          : eligible
          ? _l10n.missionDetailsGoalCompleted
          : _l10n.missionDetailsGoalNotCompleted,
      if (!enabled) _l10n.missionDetailsPayoutUnavailable,
    ].join('\n\n');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: ValueKey('plazaMissionDetailsDialog_$id'),
        title: Text(_l10n.missionDetailsTitle),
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

  Widget _row(Map row, bool enabled) {
    final id = row['id'] as String? ?? '';
    final goal = (row['requiredSeconds'] as num?)?.toInt() ?? 0;
    final progress = (row['progressSeconds'] as num?)?.toInt() ?? 0;
    final coins = (row['coins'] as num?)?.toInt() ?? 0;
    final claimed = row['claimed'] == true;
    final eligible = row['eligible'] == true;
    return ListTile(
      key: ValueKey('plazaMission_$id'),
      // Keep the help/exclamation control to the LEFT of the mission title.
      leading: IconButton(
        key: ValueKey('plazaMissionDetails_$id'),
        tooltip: _l10n.missionDetailsTooltip,
        onPressed: () => _showMissionDetails(row, enabled),
        icon: Icon(
          eligible || claimed
              ? Icons.priority_high_rounded
              : Icons.help_outline,
        ),
      ),
      // 時間・コインの数と単位（「15分」「1コイン」「40小時」）は途中で
      // 行を変えない。
      title: keepTogetherWords(
        _l10n.plazaMissionGoal(_goal(goal)),
        keep: [_goal(goal)],
      ),
      // 受け取るボタンは説明の横か下に置き、題には行の幅をすべて使わせる。
      subtitle: ActionBesideOrBelow(
        text: keepTogetherWords(
          '${_goal(progress)} / ${_goal(goal)} · ${_l10n.coinAmount(coins)}',
          keep: [_goal(progress), _goal(goal), _l10n.coinAmount(coins)],
        ),
        action: claimed
            ? Text(_l10n.missionClaimed)
            : OutlinedButton(
                key: ValueKey('claimPlaza_$id'),
                onPressed: enabled && eligible && !_claiming.contains(id)
                    ? () => _claim(row)
                    : null,
                child: Text(
                  !enabled && eligible
                      ? _l10n.missionComingSoon
                      : eligible
                      ? _l10n.missionClaim
                      : _l10n.missionNotYet,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_owner == null || _api == null) return const SizedBox.shrink();
    // ほかの画面と同じ、細い縁の面（影なし・ほかの面と同じ幅）。
    return GroupedSheet(
      key: const Key('plazaMissionsPanel'),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _state,
            builder: (context, snapshot) {
              // A failed reload keeps the old rows in the snapshot; it
              // must still say so (with a retry) instead of silently
              // presenting stale progress as current.
              if (!snapshot.hasData ||
                  (snapshot.hasError &&
                      snapshot.connectionState == ConnectionState.done)) {
                if (snapshot.hasError) {
                  return Row(
                    children: [
                      Expanded(
                        child: messageText(_l10n.plazaMissionsUnavailable),
                      ),
                      IconButton(
                        tooltip: _l10n.creatorMissionRetry,
                        onPressed: () => setState(() {
                          _state = _loadState();
                        }),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  );
                }
                return const LinearProgressIndicator();
              }
              final data = snapshot.data!;
              final missions = (data['missions'] as List? ?? const [])
                  .whereType<Map>()
                  .toList();
              final enabled = data['enabled'] == true;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MissionPanelHeading(
                    title: _l10n.plazaMissionsTitle,
                    action: IconButton(
                      tooltip: _l10n.missionRefresh,
                      onPressed: () => setState(() {
                        _state = _loadState();
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  messageText(
                    _l10n.plazaMissionsNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (!enabled)
                    messageText(
                      _l10n.missionPayoutPending,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  for (final period in ['day', 'week', 'month']) ...[
                    const SizedBox(height: 8),
                    messageText(
                      _period(period),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    for (final m in missions.where(
                      (x) => x['period'] == period,
                    ))
                      _row(m, enabled),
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
