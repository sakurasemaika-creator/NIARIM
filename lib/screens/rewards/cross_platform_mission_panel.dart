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
import '../../widgets/grouped_sheet.dart';
import '../../widgets/keep_together_text.dart';
import '../community/community_error_text.dart';
import 'mission_panel_heading.dart';
import 'opal_earned_dialog.dart';

/// One-time スマホ版×Windows版 linkage mission. The server records
/// which app family each login visit came from (derived from the
/// credential, never reported by the client); this panel only reads
/// that state and claims. Opening it records nothing.
class CrossPlatformMissionPanel extends StatefulWidget {
  const CrossPlatformMissionPanel({super.key});

  @override
  State<CrossPlatformMissionPanel> createState() =>
      _CrossPlatformMissionPanelState();
}

class _CrossPlatformMissionPanelState extends State<CrossPlatformMissionPanel> {
  String? _owner;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _future;
  bool _busy = false;
  int _busyToken = 0;

  Future<Map<String, dynamic>> _load(CommunityApi api) =>
      api.myCrossPlatformMission()..ignore();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (_owner != owner || !identical(api, _api)) {
      _owner = owner;
      _api = api;
      _busy = false;
      _future = owner != null && api != null ? _load(api) : null;
    }
  }

  Future<void> _claim() async {
    final owner = _owner, api = _api;
    if (owner == null || api == null || _busy) return;
    final token = ++_busyToken;
    setState(() => _busy = true);
    try {
      const sources = {OpalCreditSource.crossPlatformMission};
      final result = await OpalCreditJournal.instance.claim(
        owner,
        sources,
        () => api.claimCrossPlatformMission(),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(
              sources: sources,
              coins: coins,
              missionId: answer['missionId'] as String?,
            ),
        ],
      );
      final paid = newlyPaidCoins(result);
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
            credits: [
              OpalCredit(
                reason: appLocalizationsOf(context).crossPlatformMissionGoal,
                coins: paid,
              ),
            ],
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
          _busyToken == token) {
        setState(() {
          _busy = false;
          _future = _load(api);
        });
      }
    }
  }

  Widget _platformRow(String label, bool done) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(
          done ? Icons.check_circle : Icons.circle_outlined,
          size: 20,
          color: done ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: messageText(label)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_owner == null || _api == null) return const SizedBox.shrink();
    final l10n = appLocalizationsOf(context);
    return GroupedSheet(
      key: const Key('crossPlatformMissionPanel'),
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
                      child: messageText(l10n.crossPlatformMissionUnavailable),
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
              final eligible = data['eligible'] == true;
              final claimed = data['claimed'] == true;
              final coins = (data['coins'] as num?)?.toInt() ?? 0;
              final coinAmount = l10n.coinAmount(coins);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MissionPanelHeading(
                    title: l10n.crossPlatformMissionTitle,
                    action: IconButton(
                      tooltip: l10n.missionRefresh,
                      onPressed: () => setState(() {
                        _future = _load(_api!);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ActionBesideOrBelow(
                    text: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        messageText(l10n.crossPlatformMissionGoal),
                        const SizedBox(height: 8),
                        _platformRow(
                          l10n.crossPlatformMissionMobile,
                          data['mobileVisited'] == true,
                        ),
                        const SizedBox(height: 4),
                        _platformRow(
                          l10n.crossPlatformMissionWindows,
                          data['windowsVisited'] == true,
                        ),
                        const SizedBox(height: 8),
                        keepTogetherWords(coinAmount, keep: [coinAmount]),
                        if (!enabled)
                          messageText(
                            l10n.recurringMissionsPayoutPending,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                    action: claimed
                        ? Text(l10n.missionClaimed)
                        : OutlinedButton(
                            key: const Key('claimCrossPlatformMission'),
                            onPressed: enabled && eligible && !_busy
                                ? _claim
                                : null,
                            child: Text(
                              !enabled && eligible
                                  ? l10n.missionComingSoon
                                  : eligible
                                  ? l10n.missionClaim
                                  : l10n.missionNotYet,
                            ),
                          ),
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
