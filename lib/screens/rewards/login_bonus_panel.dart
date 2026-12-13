import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/accent_text_theme.dart';
import '../../l10n/login_bonus_labels.dart';
import '../../models/opal_gifts.dart';
import '../../services/api/community_api.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/keep_together_text.dart';
import '../community/community_error_text.dart';
import 'opal_earned_dialog.dart';
import 'mission_panel_heading.dart';
import '../../widgets/grouped_sheet.dart';

bool canClaimLoginBonus({
  required bool enabled,
  required bool achieved,
  required bool claimed,
}) => enabled && achieved && !claimed;

/// Login visits are registered independently from reward claims.
/// A visit is registered only when entering the Works Plaza; opening
/// this panel only reads the bonus state.
/// Receiving a notification or opening the page NEVER credits local coins.
class LoginBonusPanel extends StatefulWidget {
  const LoginBonusPanel({super.key});

  @override
  State<LoginBonusPanel> createState() => _LoginBonusPanelState();
}

class _LoginBonusPanelState extends State<LoginBonusPanel> {
  String? _owner;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _future;
  final Set<String> _busy = {};
  // Claim tokens: a claim from before an A→B→A account switch must not
  // clear the busy mark (or reload over) the claim that replaced it.
  final Map<String, int> _busyTokens = {};
  int _nextBusyToken = 0;

  // Visits are registered only when entering the Works Plaza
  // (CommunityScreen); opening this panel must not register one.
  // ignore(): the FutureBuilder subscribes next frame, so an instantly
  // failing load must not surface as an unhandled error first.
  Future<Map<String, dynamic>> _load(CommunityApi api) =>
      api.myLoginBonus()..ignore();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (_owner != owner || !identical(api, _api)) {
      _owner = owner;
      _api = api;
      _busy.clear();
      _future = owner != null && api != null ? _load(api) : null;
    }
  }

  Future<void> _claim(String kind, int? goal) async {
    final owner = _owner, api = _api;
    if (owner == null || api == null) return;
    final key = '$kind${goal ?? 0}';
    if (_busy.contains(key)) return;
    final token = ++_nextBusyToken;
    _busyTokens[key] = token;
    setState(() => _busy.add(key));
    try {
      final result = await OpalCreditJournal.instance.claim(
        owner,
        const {OpalCreditSource.loginBonus},
        () => api.claimLoginBonus(kind: kind, days: goal),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(
              sources: const {OpalCreditSource.loginBonus},
              coins: coins,
              missionId: answer['missionId'] as String?,
            ),
        ],
      );
      final paid = newlyPaidCoins(result);
      if (paid != null) opalWalletRevision.value++;
      if (!mounted ||
          owner != _owner ||
          !identical(api, _api) ||
          context.read<GoogleAuthService>().account?.id != owner) {
        return;
      }
      if (paid != null) {
        // What the bonus paid and why; below the day's bonus, the
        // double-reward ad the server offers with it. The panel reloads
        // behind the dialog.
        final l10n = appLocalizationsOf(context);
        final days = goal ?? (result['days'] as num?)?.toInt();
        final daily = kind == 'daily';
        unawaited(
          showOpalEarnedDialog(
            context,
            owner: owner,
            credits: [
              OpalCredit(
                reason: daily
                    ? OpalCreditReasons.loginDaily(l10n)
                    : days != null
                    ? OpalCreditReasons.loginMilestone(l10n, days)
                    : l10n.loginBonusTitle,
                coins: paid,
              ),
            ],
            api: daily ? api : null,
            offer: daily
                ? LoginAdDoubleOffer.fromJson(result['adDouble'])
                : null,
          ),
        );
        return;
      }
      if (result['claimed'] == true) {
        // Paid earlier (its answer was lost): the coin history tells it.
        opalWalletRevision.value++;
        return;
      }
      final t = LoginBonusLabels.of(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: messageText(t['failed'])));
    } catch (error) {
      if (mounted && owner == _owner && identical(api, _api)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  LoginBonusLabels.of(context)['failed'],
            ),
          ),
        );
      }
    } finally {
      if (mounted &&
          owner == _owner &&
          identical(api, _api) &&
          _busyTokens[key] == token) {
        setState(() {
          _busy.remove(key);
          _future = _load(api);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = LoginBonusLabels.of(context);
    final l10n = appLocalizationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    if (_owner == null || _api == null) return const SizedBox.shrink();
    // ほかの画面と同じ、細い縁の面（影なし・ほかの面と同じ幅）。
    return GroupedSheet(
      key: const Key('loginBonusPanel'),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Row(
                  children: [
                    Expanded(child: messageText(t['unknown'])),
                    IconButton(
                      tooltip: l10n.loginBonusRetry,
                      onPressed: () => setState(() {
                        _future = _load(_api!);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                );
              }
              final status = snapshot.data!;
              final days = (status['totalDays'] as num?)?.toInt() ?? 0;
              final amount = (status['dailyCoins'] as num?)?.toInt() ?? 10;
              final enabled = status['rewardEnabled'] == true;
              final visited = status['visitedToday'] == true;
              final dailyClaimed = status['dailyClaimed'] == true;
              final milestones = (status['milestones'] as List? ?? const [])
                  .whereType<Map>()
                  .map((m) => Map<String, dynamic>.from(m))
                  .toList();
              milestones.sort((a, b) {
                final ap = a['eligible'] == true && a['claimed'] != true
                    ? 0
                    : 1;
                final bp = b['eligible'] == true && b['claimed'] != true
                    ? 0
                    : 1;
                if (ap != bp) return ap - bp;
                return ((a['days'] as num?)?.toInt() ?? 0).compareTo(
                  (b['days'] as num?)?.toInt() ?? 0,
                );
              });
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MissionPanelHeading(
                    title: t['title'],
                    action: IconButton(
                      tooltip: t['retry'],
                      onPressed: () => setState(() {
                        _future = _load(_api!);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  // 日数・コインの数と単位（「31日」「1코인」）は途中で行を
                  // 変えない。
                  keepTogetherWords(l10n.loginBonusDays(days), keep: const []),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            messageText(t['daily']),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.diamond_outlined,
                                  size: 16,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: keepTogetherWords(
                                    l10n.loginBonusDailyCoins(amount),
                                    keep: [l10n.coinAmount(amount)],
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        key: const Key('loginDailyClaimButton'),
                        onPressed:
                            canClaimLoginBonus(
                                  enabled: enabled,
                                  achieved: visited,
                                  claimed: dailyClaimed,
                                ) &&
                                !_busy.contains('daily0')
                            ? () => _claim('daily', null)
                            : null,
                        child: messageText(
                          dailyClaimed ? t['claimed'] : t['claim'],
                        ),
                      ),
                    ],
                  ),
                  if (!visited)
                    messageText(
                      t['visitMissing'],
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (!enabled)
                    messageText(
                      t['unavailable'],
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                  messageText(
                    t['utc'],
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  ExpansionTile(
                    key: const Key('loginMilestoneExpansion'),
                    title: messageText(t['milestones']),
                    children: milestones.map((m) {
                      final goal = (m['days'] as num?)?.toInt() ?? 0;
                      final coins = (m['coins'] as num?)?.toInt() ?? 0;
                      final claimed = m['claimed'] == true;
                      final eligible = m['eligible'] == true;
                      return ListTile(
                        key: Key('loginMilestone$goal'),
                        leading: Icon(
                          eligible && !claimed
                              ? Icons.priority_high_rounded
                              : Icons.flag_outlined,
                          color: eligible
                              ? AccentTextTheme.of(context)
                              : scheme.onSurfaceVariant,
                        ),
                        title: keepTogetherWords(
                          l10n.loginBonusMilestone(goal),
                          keep: const [],
                        ),
                        // 受け取るボタンはコインの横か下に置き、題には行の幅を
                        // すべて使わせる。
                        subtitle: ActionBesideOrBelow(
                          text: keepTogetherWords(
                            l10n.coinAmount(coins),
                            keep: [l10n.coinAmount(coins)],
                          ),
                          action: claimed
                              ? Text(t['claimed'])
                              : OutlinedButton(
                                  onPressed:
                                      canClaimLoginBonus(
                                            enabled: enabled,
                                            achieved: eligible,
                                            claimed: claimed,
                                          ) &&
                                          !_busy.contains('milestone$goal')
                                      ? () => _claim('milestone', goal)
                                      : null,
                                  child: Text(
                                    eligible ? t['claim'] : t['notYet'],
                                  ),
                                ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
