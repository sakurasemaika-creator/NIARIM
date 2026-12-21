import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/accent_text_theme.dart';
import '../../l10n/creator_mission_labels.dart';
import '../../models/opal_gifts.dart';
import '../../services/api/community_api.dart';
import '../../services/api/niarim_api_exception.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../services/project_service.dart';
import '../../utils/app_locale.dart';
import '../../utils/ranking_window.dart';
import '../../widgets/sheet_list_segment.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/responsive.dart';
import '../../widgets/grouped_sheet.dart';
import '../community/community_error_text.dart';
import 'opal_earned_dialog.dart';
import 'login_bonus_panel.dart';
import 'recurring_missions_panel.dart';
import 'cross_platform_mission_panel.dart';
import 'plaza_missions_panel.dart';
import 'rewards_sign_in_button.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/menu_surface.dart';

/// Display-only policy. The server must independently verify every request.
bool missionClaimActionAllowed({
  required bool eligible,
  required bool ready,
  required bool claimed,
  required bool enabled,
}) => eligible && ready && !claimed && enabled;

/// The user explicitly requests each reward. Never credit coins from a GET,
/// a local counter, or a Flutter button callback.
int missionSortPriority(Map<String, dynamic> row) {
  if (row['_genericTemplate'] == true) return 4;
  final claimed = row['claimed'] == true;
  final eligible = row['eligible'] == true;
  if (eligible && !claimed) {
    return row['readyForClaim'] == true ? 0 : 1;
  }
  if (claimed) return 2;
  return 3;
}

class CreatorMissionsScreen extends StatefulWidget {
  const CreatorMissionsScreen({super.key, this.workId, this.embedded = false});
  final String? workId;
  final bool embedded;

  @override
  State<CreatorMissionsScreen> createState() => _CreatorMissionsScreenState();
}

class _CreatorMissionsScreenState extends State<CreatorMissionsScreen> {
  String? _owner;
  String? _workId;
  CommunityApi? _api;
  Future<Map<String, dynamic>>? _future;
  final List<Map<String, dynamic>> _extraWorks = [];
  final Set<String> _claimBusy = {};
  String? _nextWorkCursor;
  bool _loadedExtraPage = false;
  bool _moreBusy = false;
  bool _bulkBusy = false;
  int _bulkPanelGeneration = 0;
  // Bumped when the list restarts (refresh or account change) so an
  // in-flight page cannot append stale rows to the new list, and claim
  // tokens so a claim from before an A→B→A switch cannot clear the busy
  // mark of the claim that replaced it.
  int _generation = 0;
  final Map<String, int> _claimTokens = {};
  int _nextClaimToken = 0;

  Future<Map<String, dynamic>> _fetch(CommunityApi api) async {
    final results = await Future.wait(<Future<Map<String, dynamic>>>[
      api.myCreatorMissions(workId: widget.workId),
      if (widget.workId == null) api.myWorkCountMissions(),
      if (widget.workId == null) api.myWorkMissionAchievements(),
    ]);
    return {
      'account': results[0],
      if (widget.workId == null) 'grid': results[1],
      if (widget.workId == null) 'works': results[2],
    };
  }

  void _refresh(CommunityApi api) => setState(() {
    _generation++;
    _moreBusy = false;
    _future = _fetch(api)..ignore();
    _extraWorks.clear();
    _nextWorkCursor = null;
    _loadedExtraPage = false;
  });

  Future<void> _claim(
    CommunityApi api,
    String id,
    String? workId,
    String goal,
  ) async {
    final owner = context.read<GoogleAuthService>().account?.id;
    if (owner == null) return;
    final key = '$id:${workId ?? "account"}';
    if (_claimBusy.contains(key)) return;
    final token = ++_nextClaimToken;
    _claimTokens[key] = token;
    setState(() => _claimBusy.add(key));
    try {
      final receipt = await OpalCreditJournal.instance.claim(
        owner,
        OpalCreditSource.creatorClaims,
        () => api.claimCreatorMission(missionId: id, workId: workId),
        (answer) => [
          if (newlyPaidCoins(answer) case final coins?)
            OpalCreditTrace(
              sources: OpalCreditSource.creatorClaims,
              coins: coins,
              missionId: id,
              workId: workId,
            ),
        ],
      );
      final paid = newlyPaidCoins(receipt);
      if (paid != null || receipt['claimed'] == true) {
        // A claim paid earlier (its answer was lost) is told by the coin
        // history.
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
            credits: [
              OpalCredit(
                reason: OpalCreditReasons.mission(
                  appLocalizationsOf(context),
                  goal,
                ),
                coins: paid,
              ),
            ],
          ),
        );
      } else if (receipt['claimed'] != true) {
        final t = CreatorMissionLabels.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              receipt['pending'] == true
                  ? t.get('holdStarted')
                  : t.get('claimFailed'),
            ),
          ),
        );
      }
      _refresh(api);
    } catch (error) {
      if (mounted &&
          context.read<GoogleAuthService>().account?.id == owner &&
          identical(_api, api)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  CreatorMissionLabels.of(context).get('claimFailed'),
            ),
          ),
        );
        _refresh(api);
      }
    } finally {
      if (mounted && _claimTokens[key] == token) {
        setState(() => _claimBusy.remove(key));
      }
    }
  }

  /// Collect every currently claimable server-verified mission. Individual
  /// endpoints retain their atomic wallet/idempotency protection. Failed or
  /// pending claims are never represented as credited coins.
  Future<void> _bulkClaim(
    CommunityApi api,
    Map<String, dynamic> pageData,
  ) async {
    if (_bulkBusy) return;
    final owner = context.read<GoogleAuthService>().account?.id;
    if (owner == null) return;
    setState(() => _bulkBusy = true);
    final l10n = appLocalizationsOf(context);
    final t = CreatorMissionLabels.of(context);
    var received = 0;
    var failed = 0;
    // What the claims paid, with their reasons, for one summary at the end.
    final credits = <OpalCredit>[];
    // Set once the server refuses a claim because this account sent too many
    // actions: the rest would be refused too, so they are left for later.
    var tooMany = false;
    try {
      bool sameOwner() =>
          mounted &&
          context.read<GoogleAuthService>().account?.id == owner &&
          identical(context.read<CommunityService>().api, api);

      // Query independent sources once. Do not infer earned coins locally.
      final statuses = await Future.wait<Map<String, dynamic>>([
        api.myLoginBonus(),
        api.myRecurringMissions(),
        api.myPlazaMissions(),
        api.myCrossPlatformMission(),
      ]);
      if (!sameOwner()) return;
      final login = statuses[0];
      final recurring = statuses[1];
      final plaza = statuses[2];
      final crossPlatform = statuses[3];

      // The day's login bonus brings the double-reward ad offer shown under
      // the summary.
      Map<String, dynamic>? dailyReceipt;
      Future<void> collect(
        Set<String> sources,
        Future<Map<String, dynamic>> Function() request,
        String reason, {
        String? missionId,
        String? workId,
        bool daily = false,
      }) async {
        if (!sameOwner() || tooMany) return;
        try {
          final receipt = await OpalCreditJournal.instance.claim(
            owner,
            sources,
            request,
            (answer) => [
              if (newlyPaidCoins(answer) case final coins?)
                OpalCreditTrace(
                  sources: sources,
                  coins: coins,
                  missionId: missionId ?? answer['missionId'] as String?,
                  workId: workId,
                ),
            ],
          );
          if (daily) dailyReceipt = receipt;
          final paid = newlyPaidCoins(receipt);
          if (paid != null) {
            received++;
            credits.add(OpalCredit(reason: reason, coins: paid));
          }
        } catch (error) {
          if (error is NiarimApiException && error.isTooManyActions) {
            tooMany = true;
          } else {
            failed++;
          }
        }
      }

      final extraWorks = _extraWorks.toList();
      final works = pageData['works'] as Map<String, dynamic>?;
      var cursor = _loadedExtraPage
          ? _nextWorkCursor
          : works?['nextCursor'] as String?;
      final seenCursors = <String>{};
      while (works?['rewardEnabled'] == true && cursor != null) {
        if (!sameOwner()) return;
        if (!seenCursors.add(cursor)) {
          throw StateError('Repeated work mission cursor');
        }
        final page = await api.myWorkMissionAchievements(cursor: cursor);
        extraWorks.addAll(
          (page['items'] as List? ?? const []).whereType<Map>().map(
            (row) => Map<String, dynamic>.from(row),
          ),
        );
        cursor = page['nextCursor'] as String?;
      }
      if (!sameOwner()) return;

      const loginSources = {OpalCreditSource.loginBonus};
      if (login['rewardEnabled'] == true) {
        if (login['visitedToday'] == true && login['dailyClaimed'] != true) {
          await collect(
            loginSources,
            () => api.claimLoginBonus(kind: 'daily'),
            OpalCreditReasons.loginDaily(l10n),
            daily: true,
          );
        }
        for (final row in (login['milestones'] as List? ?? const [])) {
          if (row is! Map ||
              row['eligible'] != true ||
              row['claimed'] == true ||
              row['days'] is! num) {
            continue;
          }
          final days = (row['days'] as num).toInt();
          await collect(
            loginSources,
            () => api.claimLoginBonus(kind: 'milestone', days: days),
            OpalCreditReasons.loginMilestone(l10n, days),
          );
        }
      }
      for (final row in (recurring['missions'] as List? ?? const [])) {
        if (row is! Map || row['ready'] != true || row['id'] is! String) {
          continue;
        }
        final id = row['id'] as String;
        await collect(
          const {OpalCreditSource.recurringMission},
          () => api.claimRecurringMission(missionId: id),
          OpalCreditReasons.recurringMission(
            l10n,
            period: row['period'] as String? ?? 'week',
            days: (row['requiredDays'] as num?)?.toInt() ?? 0,
          ),
          missionId: id,
        );
      }
      for (final row in (plaza['missions'] as List? ?? const [])) {
        if (row is! Map || row['ready'] != true || row['id'] is! String) {
          continue;
        }
        final id = row['id'] as String;
        await collect(
          const {OpalCreditSource.plazaMission},
          () => api.claimPlazaMission(id),
          OpalCreditReasons.plazaMission(
            l10n,
            period: row['period'] as String? ?? 'day',
            seconds: (row['requiredSeconds'] as num?)?.toInt() ?? 0,
          ),
          missionId: id,
        );
      }
      if (crossPlatform['ready'] == true) {
        await collect(
          const {OpalCreditSource.crossPlatformMission},
          () => api.claimCrossPlatformMission(),
          l10n.crossPlatformMissionGoal,
          missionId: crossPlatform['missionId'] as String?,
        );
      }
      final attempted = <(String, String?)>{};
      for (final row in _rows(pageData, extraWorks: extraWorks)) {
        if (row['readyForClaim'] != true ||
            row['rewardEnabled'] != true ||
            row['claimed'] == true ||
            row['_genericTemplate'] == true) {
          continue;
        }
        final id = (row['id'] ?? row['missionId']) as String?;
        if (id == null || id.isEmpty) continue;
        final workId = row['_workId'] as String?;
        if (!attempted.add((id, workId))) continue;
        await collect(
          OpalCreditSource.creatorClaims,
          () => api.claimCreatorMission(missionId: id, workId: workId),
          OpalCreditReasons.mission(l10n, _goal(t, row)),
          missionId: id,
          workId: workId,
        );
      }
      if (credits.isNotEmpty) opalWalletRevision.value++;
      if (mounted && sameOwner() && credits.isNotEmpty) {
        // One summary: the total and a row per reason. The double-reward ad
        // the day's login bonus offers is shown below it.
        final daily = dailyReceipt;
        final dailyPaid = daily == null ? null : newlyPaidCoins(daily);
        await showOpalEarnedDialog(
          context,
          owner: owner,
          credits: credits,
          api: dailyPaid != null ? api : null,
          offer: dailyPaid != null
              ? LoginAdDoubleOffer.fromJson(daily?['adDouble'])
              : null,
        );
      }
      // The summary dialog says what was received; a notice is left only for
      // what could not be received (or when there was nothing to receive).
      if (mounted && sameOwner() && (failed > 0 || tooMany || received == 0)) {
        final result = l10n.creatorMissionClaimAllResult(received, failed);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooMany ? '$result\n${l10n.apiErrorTooManyActions}' : result,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted && context.read<GoogleAuthService>().account?.id == owner) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              appLocalizationsOf(context).creatorMissionClaimAllLoadFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        // The busy mark is released even when the account changed during
        // the bulk claim: it belongs to this screen, and leaving it set
        // disabled "collect all" for the next account until the screen
        // was recreated. Only the refresh stays owner-bound.
        setState(() {
          _bulkBusy = false;
          _bulkPanelGeneration++;
        });
        if (context.read<GoogleAuthService>().account?.id == owner &&
            identical(_api, api)) {
          _refresh(api);
        }
      }
    }
  }

  Future<void> _more(CommunityApi api, String cursor) async {
    if (_moreBusy) return;
    final owner = context.read<GoogleAuthService>().account?.id;
    if (owner == null) return;
    final generation = _generation;
    bool current() =>
        mounted &&
        generation == _generation &&
        context.read<GoogleAuthService>().account?.id == owner &&
        identical(_api, api);
    setState(() => _moreBusy = true);
    try {
      final data = await api.myWorkMissionAchievements(cursor: cursor);
      if (!current()) return;
      setState(() {
        _extraWorks.addAll(
          (data['items'] as List? ?? const []).whereType<Map>().map(
            (x) => Map<String, dynamic>.from(x),
          ),
        );
        _nextWorkCursor = data['nextCursor'] as String?;
        _loadedExtraPage = true;
      });
    } catch (_) {
      if (mounted && current()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              CreatorMissionLabels.of(context).get('workListError'),
            ),
          ),
        );
      }
    } finally {
      if (current()) setState(() => _moreBusy = false);
    }
  }

  String _goal(CreatorMissionLabels t, Map<String, dynamic> row) {
    final l10n = appLocalizationsOf(context);
    final required = (row['required'] as num?)?.toInt() ?? 0;
    final each = (row['eachWorkBookmarks'] as num?)?.toInt() ?? 0;
    final workTitle = row['_workTitle'] as String?;
    return switch (row['kind']) {
      'qualifiedWorks' =>
        each == 0
            ? l10n.creatorMissionWorksPublished(required)
            : l10n.creatorMissionWorksGoal(required, each),
      'workBookmarks' =>
        required == 0
            ? workTitle != null
                  ? l10n.creatorMissionNamedPublished(workTitle)
                  : t.get('genericPublished')
            : workTitle != null
            ? l10n.creatorMissionNamedBookmark(workTitle, required)
            : l10n.creatorMissionGenericBookmark(required),
      'workReposts' =>
        workTitle != null
            ? l10n.creatorMissionNamedRepost(workTitle, required)
            : l10n.creatorMissionGenericRepost(required),
      'followers' => l10n.creatorMissionFollowers(required),
      'verifiedEditSeconds' => l10n.creatorMissionTime(required ~/ 3600),
      'niarimBookmarkRanking' =>
        workTitle != null
            ? l10n.creatorMissionNamedRank(workTitle, required)
            : required == 1
            ? t.get('rankOne')
            : l10n.creatorMissionRank(required),
      _ => row['id'] as String? ?? '?',
    };
  }

  /// [_goal]の文の中で途中で行を変えない部分（空白を挟む言語の時間
  /// 「10 hours」。空白なしの数と単位は[KeepTogetherText]が自分でまとめる）。
  List<String> _goalKeep(Map<String, dynamic> row) => [
    if (row['kind'] == 'verifiedEditSeconds')
      appLocalizationsOf(
        context,
      ).missionDurationHours(((row['required'] as num?)?.toInt() ?? 0) ~/ 3600),
  ];

  /// The lines of the details of a ranking mission: the place that achieved
  /// it, the best place so far, why it cannot be claimed yet and the rules.
  List<String> _rankingDetails(
    CreatorMissionLabels t,
    Map<String, dynamic> row, {
    required bool template,
    required bool earned,
    required bool claimed,
  }) {
    final l10n = appLocalizationsOf(context);
    final goal = (row['required'] as num?)?.toInt() ?? 0;
    final achieved = template
        ? null
        : RankingPlacement.parse(row['rankingAchievement']);
    final best = template ? null : RankingPlacement.parse(row['rankingBest']);
    final minBookmarks = row['rankingMinPeriodBookmarks'];
    return [
      if (achieved != null)
        l10n.creatorMissionRankAchievedIn(
          achieved.windowLabel(l10n),
          achieved.place,
          achieved.periodBookmarks,
        ),
      if (best != null && (achieved == null || !best.sameAs(achieved)))
        l10n.creatorMissionRankBestIn(
          best.windowLabel(l10n),
          best.place,
          best.periodBookmarks,
        ),
      if (template)
        t.get('rankSelectWork')
      else if (!claimed) ...[
        if (row['rankingWorkVisible'] == false)
          l10n.creatorMissionRankNotInRankings,
        if (!earned) l10n.creatorMissionRankNotPlaced,
      ],
      if (minBookmarks is num && goal > 0)
        l10n.creatorMissionRankRule(goal, minBookmarks.toInt()),
      l10n.creatorMissionRankClaimRule,
    ];
  }

  /// The dates of the places in [_rankingDetails], so that the details keep
  /// each date on one line.
  List<String> _rankingDates(Map<String, dynamic> row) {
    if (row['kind'] != 'niarimBookmarkRanking' ||
        row['_genericTemplate'] == true) {
      return const [];
    }
    final l10n = appLocalizationsOf(context);
    return [
      for (final raw in [row['rankingAchievement'], row['rankingBest']])
        ...?RankingPlacement.parse(raw)?.dateTexts(l10n),
    ];
  }

  /// One short line under the status of a ranking mission of a work: the
  /// place that achieved it, or else the best place so far.
  String? _rankingShortLine(Map<String, dynamic> row) {
    if (row['kind'] != 'niarimBookmarkRanking' ||
        row['_genericTemplate'] == true) {
      return null;
    }
    final l10n = appLocalizationsOf(context);
    final achieved = RankingPlacement.parse(row['rankingAchievement']);
    if (achieved != null) {
      return l10n.creatorMissionRankAchievedShort(
        achieved.periodLabel(l10n),
        achieved.place,
      );
    }
    final best = RankingPlacement.parse(row['rankingBest']);
    if (best == null) return null;
    return l10n.creatorMissionRankBestShort(best.periodLabel(l10n), best.place);
  }

  void _showDetails(CreatorMissionLabels t, Map<String, dynamic> row) {
    final l10n = appLocalizationsOf(context);
    final name = _goal(t, row);
    final claimed = row['claimed'] == true;
    final earned = row['eligible'] == true;
    final status = claimed
        ? t.get('claimed')
        : earned
        ? t.get('achieved')
        : row['eligible'] == null
        ? t.get('reviewing')
        : t.get('notAchieved');
    final coins = (row['coins'] as num?)?.toInt() ?? 0;
    final goal = (row['required'] as num?)?.toInt() ?? 0;
    final kind = row['kind'];
    final countKey = kind == 'workReposts' ? 'repostCount' : 'bookmarkCount';
    final progress =
        (row['progress'] as num?)?.toInt() ?? (row[countKey] as num?)?.toInt();
    final template = row['_genericTemplate'] == true;
    final details = <String>[
      name,
      status,
      if (progress != null && !template && kind == 'qualifiedWorks')
        l10n.creatorMissionDetailsWorksProgress(progress, goal),
      if (progress != null && !template && kind == 'workBookmarks' && goal > 0)
        l10n.creatorMissionDetailsWorkProgress(progress, goal),
      if (progress != null && !template && kind == 'workReposts')
        l10n.creatorMissionDetailsRepostProgress(progress, goal),
      if (progress != null && kind == 'followers')
        l10n.creatorMissionDetailsFollowersProgress(progress, goal),
      if (kind == 'niarimBookmarkRanking')
        ..._rankingDetails(
          t,
          row,
          template: template,
          earned: earned,
          claimed: claimed,
        ),
      if (kind == 'workBookmarks') t.get('detailsCreatorBookmarkRule'),
      if (kind == 'workReposts') l10n.creatorMissionDetailsRepostRule,
      if (kind == 'qualifiedWorks') ...[
        t.get('detailsCreatorWorksRule'),
        t.get('detailsDraftCount'),
      ],
      if (kind == 'followers') t.get('detailsCreatorFollowerRule'),
      if (kind == 'verifiedEditSeconds') t.get('detailsCreatorTimeRule'),
      if (kind != 'niarimBookmarkRanking' && kind != 'verifiedEditSeconds')
        t.get('detailsCreatorClaimRule'),
      if (template) t.get('detailsTemplateRule'),
      if (row['perWork'] == true)
        t.get('detailsPerWorkRule')
      else
        t.get('detailsAccountRule'),
      if (row['pendingSince'] is num && !claimed && earned)
        t.get('detailsPending'),
      if (row['rewardEnabled'] != true &&
          kind != 'verifiedEditSeconds' &&
          !(template && row['_serverRewardEnabled'] == true))
        t.get('detailsOffline'),
      l10n.coinAmount(coins),
      t.get('detailsHint'),
    ];
    final dates = _rankingDates(row);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.get('detailsTitle')),
        content: SingleChildScrollView(
          child: wordsText(ctx, details.join('\n\n'), keep: dates),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).closeButtonTooltip),
          ),
        ],
      ),
    );
  }

  /// The disabled button of a mission whose reward cannot be claimed here.
  /// A per-work template is claimed from the row of the work that qualifies
  /// (it appears above). Editing time never earns opals (the details say
  /// why), so it is simply not achieved. Otherwise the server has paused it.
  String _unavailableLabel(CreatorMissionLabels t, Map<String, dynamic> row) =>
      row['kind'] == 'verifiedEditSeconds'
      ? t.get('notAchieved')
      : row['_genericTemplate'] == true && row['_serverRewardEnabled'] == true
      ? t.get('templateClaim')
      : t.get('upcoming');

  Widget _tile(
    CreatorMissionLabels t,
    CommunityApi api,
    Map<String, dynamic> row, {
    bool first = true,
    bool last = true,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final claimed = row['claimed'] == true;
    final eligible = row['eligible'] == true;
    final ready = row['readyForClaim'] == true;
    final pending =
        row['pendingSince'] is num && eligible && !ready && !claimed;
    final available = row['rewardEnabled'] == true;
    final id = (row['id'] ?? row['missionId']) as String? ?? '';
    final workId = row['_workId'] as String?;
    final actionKey = '$id:${workId ?? "account"}';
    final coins = (row['coins'] as num?)?.toInt() ?? 0;
    final canClaim =
        missionClaimActionAllowed(
          eligible: eligible,
          ready: ready,
          claimed: claimed,
          enabled: available,
        ) &&
        !_claimBusy.contains(actionKey);
    final status = claimed
        ? t.get('claimed')
        : pending
        ? t.get('reviewing')
        : eligible
        ? t.get('achieved')
        : row['eligible'] == null && row['kind'] == 'qualifiedWorks'
        ? t.get('reviewing')
        : t.get('notAchieved');
    final rankLine = _rankingShortLine(row);
    // A ranking place that is achieved but cannot be claimed while the work
    // is not shown in the rankings.
    final rankNotShown =
        row['kind'] == 'niarimBookmarkRanking' &&
        eligible &&
        !ready &&
        !claimed;
    // ミッションの一覧は1枚の面に行を細い線で区切って並べる（1件ずつ
    // 浮かせたカードにしない）。区切りの線は文の始まり（左の余白8＋印の
    // ボタン48）から引く。
    return SheetListSegment(
      key: ValueKey('mission_$id:${workId ?? "template"}'),
      first: first,
      last: last,
      dividerIndent: 8 + 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
              key: ValueKey('missionDetails_$id:${workId ?? "template"}'),
              tooltip: t.get('detailsTooltip'),
              onPressed: () => _showDetails(t, row),
              icon: Icon(
                eligible || claimed
                    ? Icons.priority_high_rounded
                    : Icons.help_outline,
              ),
              color: eligible && !claimed
                  ? AccentTextTheme.of(context)
                  : scheme.onSurfaceVariant,
            ),
            // コインと受け取るボタンは文の横か下に置く（右端に固定すると、
            // 大きな文字や長い言語で文が単語の途中で折り返した）。
            Expanded(
              child: ActionBesideOrBelow(
                text: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    keepTogetherWords(
                      _goal(t, row),
                      keep: _goalKeep(row),
                      style: theme.textTheme.bodyMedium,
                    ),
                    messageText(status, style: theme.textTheme.bodySmall),
                    if (rankLine != null)
                      wordsText(
                        context,
                        rankLine,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
                action: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.toll_outlined,
                          size: 16,
                          color: AccentTextTheme.of(context),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          appLocalizationsOf(context).coinAmount(coins),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    if (claimed)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          t.get('claimed'),
                          style: theme.textTheme.labelSmall,
                        ),
                      )
                    else if (eligible && ready)
                      FilledButton(
                        key: ValueKey('claim_${id}_${workId ?? "account"}'),
                        onPressed: canClaim
                            ? () => _claim(api, id, workId, _goal(t, row))
                            : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        child: _claimBusy.contains(actionKey)
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(t.get('claim')),
                      )
                    else
                      OutlinedButton(
                        onPressed: null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        child: Text(
                          !available
                              ? _unavailableLabel(t, row)
                              : pending
                              ? t.get('reviewing')
                              : rankNotShown
                              ? appLocalizationsOf(
                                  context,
                                ).creatorMissionRankNotShownButton
                              : t.get('notAchieved'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _rows(
    Map<String, dynamic> data, {
    List<Map<String, dynamic>>? extraWorks,
  }) {
    final account = data['account'] as Map<String, dynamic>;
    final grid = data['grid'] as Map<String, dynamic>?;
    final works = data['works'] as Map<String, dynamic>?;
    final selectedTitle = account['selectedWorkTitle'] as String?;
    final all = <Map<String, dynamic>>[];
    for (final raw in (account['missions'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      // Only missions that can earn opals are listed: editing time is
      // measured on the device and never earns opals, and ranking rewards
      // appear once the server enables them.
      if (row['kind'] == 'verifiedEditSeconds') continue;
      if (row['kind'] == 'niarimBookmarkRanking' &&
          row['rewardEnabled'] != true) {
        continue;
      }
      if (widget.workId != null) {
        row['_workId'] = row['perWork'] == true ? widget.workId : null;
        row['_workTitle'] = row['perWork'] == true ? selectedTitle : null;
        all.add(row);
      } else if (row['perWork'] == true) {
        // Per-work templates (including ranking) are not claimable until a
        // specific work is selected; never suggest that rank alone qualifies.
        // The server's own switch is kept to tell a paused reward apart.
        all.add({
          ...row,
          '_genericTemplate': true,
          '_serverRewardEnabled': row['rewardEnabled'] == true,
          'eligible': false,
          'claimed': false,
          'readyForClaim': false,
          'rewardEnabled': false,
          'pendingSince': null,
        });
      } else {
        all.add(row);
      }
    }
    for (final raw in (grid?['missions'] as List? ?? const [])) {
      if (raw is Map) all.add(Map<String, dynamic>.from(raw));
    }
    final earned = [
      ...(works?['items'] as List? ?? const []),
      ...extraWorks ?? _extraWorks,
    ];
    // The rules of each ranking tier (the bookmarks a period needs) come with
    // the account's mission of the same id.
    final rankingRules = <Object?, Object?>{
      for (final raw in (account['missions'] as List? ?? const []))
        if (raw is Map && raw['kind'] == 'niarimBookmarkRanking')
          raw['id']: raw['rankingMinPeriodBookmarks'],
    };
    for (final raw in earned) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final ranking = row['kind'] == 'niarimBookmarkRanking';
      // A ranking place is listed only while the server pays ranking rewards
      // (each item says so; the list's own switch covers the other kinds).
      if (ranking && row['rewardEnabled'] != true) continue;
      all.add({
        ...row,
        'id': row['missionId'],
        'eligible': true,
        'perWork': true,
        'rewardEnabled': works?['rewardEnabled'] == true,
        if (ranking)
          'rankingMinPeriodBookmarks': rankingRules[row['missionId']],
        '_workId': row['workId'],
        '_workTitle': row['workTitle'],
      });
    }
    // Dart's list sort is not stable; use the original index as the tie break.
    final indexed = all.asMap().entries.toList();
    indexed.sort((a, b) {
      final priority = missionSortPriority(
        a.value,
      ).compareTo(missionSortPriority(b.value));
      return priority != 0 ? priority : a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList(growable: false);
  }

  Widget _body(
    CreatorMissionLabels t,
    CommunityApi api,
    Map<String, dynamic> data,
  ) {
    final account = data['account'] as Map<String, dynamic>;
    final grid = data['grid'] as Map<String, dynamic>?;
    final works = data['works'] as Map<String, dynamic>?;
    final rows = _rows(data);
    final cursor = _loadedExtraPage
        ? _nextWorkCursor
        : works?['nextCursor'] as String?;
    final candidateMinutes =
        ((account['candidateEditSeconds'] as num?)?.toInt() ?? 0) ~/ 60;
    final verifiedMinutes =
        ((account['verifiedEditSeconds'] as num?)?.toInt() ?? 0) ~/ 60;
    final localSeconds = context
        .watch<ProjectService>()
        .projects
        .where((project) => !project.isSharedImport)
        .fold<int>(0, (sum, project) => sum + project.totalWorkSeconds);
    final hasMore = cursor != null;
    final l10n = appLocalizationsOf(context);
    return desktopCentered(
      context,
      ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 1 + rows.length + (hasMore ? 1 : 0) + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: FilledButton.icon(
                    key: const Key('missionClaimAllButton'),
                    onPressed: _bulkBusy ? null : () => _bulkClaim(api, data),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: _bulkBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.inventory_2_outlined),
                    label: messageText(l10n.creatorMissionClaimAll),
                  ),
                ),
                if (widget.workId == null) ...[
                  LoginBonusPanel(
                    key: ValueKey('login-bulk-$_bulkPanelGeneration'),
                  ),
                  const SizedBox(height: 12),
                  RecurringMissionsPanel(
                    key: ValueKey('recurring-bulk-$_bulkPanelGeneration'),
                  ),
                  const SizedBox(height: 12),
                  PlazaMissionsPanel(
                    key: ValueKey('plaza-bulk-$_bulkPanelGeneration'),
                  ),
                  const SizedBox(height: 12),
                  CrossPlatformMissionPanel(
                    key: ValueKey('cross-platform-bulk-$_bulkPanelGeneration'),
                  ),
                  const SizedBox(height: 12),
                ],
                messageText(
                  t.get('subtitle'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                messageText(t.get('budget')),
                const SizedBox(height: 8),
                // 時間の数と単位（「0시간」「10 hours」）は途中で行を変えない。
                keepTogetherWords(
                  l10n.creatorMissionLocalTime(localSeconds ~/ 3600),
                  keep: [l10n.missionDurationHours(localSeconds ~/ 3600)],
                ),
                messageText(
                  account['editTimeVerificationReady'] == true
                      ? t.get('timeWarning')
                      : t.get('editTimeUnverified'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                keepTogetherWords(
                  l10n.creatorMissionCandidateMinutes(candidateMinutes),
                  keep: [l10n.missionDurationMinutes(candidateMinutes)],
                ),
                keepTogetherWords(
                  l10n.creatorMissionVerifiedMinutes(verifiedMinutes),
                  keep: [l10n.missionDurationMinutes(verifiedMinutes)],
                ),
                if (account['enabled'] != true &&
                    grid?['rewardEnabled'] != true)
                  messageText(l10n.missionPayoutPending),
                const SizedBox(height: 16),
              ],
            );
          }
          final rowIndex = index - 1;
          if (rowIndex < rows.length) {
            return _tile(
              t,
              api,
              rows[rowIndex],
              first: rowIndex == 0,
              last: rowIndex == rows.length - 1,
            );
          }
          if (cursor != null && rowIndex == rows.length) {
            return OutlinedButton(
              onPressed: _bulkBusy || _moreBusy
                  ? null
                  : () => _more(api, cursor),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: messageText(t.get('loadMore')),
            );
          }
          return TextButton.icon(
            onPressed: () => _refresh(api),
            icon: const Icon(Icons.refresh),
            label: messageText(t.get('retry')),
          );
        },
      ),
    );
  }

  /// ログイン・接続の案内（[text]）と、あれば操作（[action]）を画面の中央に
  /// 出す。画面の端から余白を取り、中央にそろえて折り返す（余白の無い
  /// `Center`の`Text`だった頃は、長い文が画面の左端〔x=0〕から始まった）。
  /// 韓国語の語は途中で折らない。大きな文字でも縦にはみ出さない。
  /// 文の上に飾りの印は置かない（文と操作のボタンで足りる）。
  Widget _notice(String text, {Widget? action, Widget? preview}) =>
      desktopCentered(
        context,
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                messageText(
                  text,
                  textAlign: TextAlign.center,
                  keepLastPhrase: true,
                ),
                if (preview != null) ...[const SizedBox(height: 16), preview],
                if (action != null) ...[
                  const SizedBox(height: 16),
                  Center(child: action),
                ],
              ],
            ),
          ),
        ),
      );

  /// 未ログイン時に出すミッション内容の予告（既存の説明文だけを使う）。
  Widget _missionPreview(BuildContext context, CreatorMissionLabels t) =>
      GroupedSheet(
        children: [
          for (final key in const [
            'subtitle',
            'budget',
            'detailsCreatorBookmarkRule',
            'detailsCreatorWorksRule',
            'detailsCreatorTimeRule',
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.flag_outlined, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    // 韓国語の語を途中で折らない（素のTextでは
                    // 「오 / 팔」のように割れた）。
                    child: wordsText(
                      context,
                      t.get(key),
                      style: menuSurfaceThemeData(
                        context,
                      ).textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final t = CreatorMissionLabels.of(context);
    final owner = context.watch<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (_owner != owner || _workId != widget.workId || !identical(_api, api)) {
      _owner = owner;
      _workId = widget.workId;
      _api = api;
      _generation++;
      _moreBusy = false;
      _extraWorks.clear();
      _nextWorkCursor = null;
      _loadedExtraPage = false;
      _claimBusy.clear();
      _future = owner != null && api != null ? (_fetch(api)..ignore()) : null;
    }
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: FitOrHideTitle(t.get('title'))),
      body: owner == null
          ? _notice(
              t.get('login'),
              action: const RewardsSignInButton(),
              preview: _missionPreview(context, t),
            )
          : api == null
          ? _notice(t.get('offline'))
          : FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return Center(
                    child: Semantics(
                      label: t.get('loading'),
                      child: const CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return _notice(
                    t.get('loadError'),
                    action: OutlinedButton(
                      onPressed: () => _refresh(api),
                      child: messageText(t.get('retry')),
                    ),
                  );
                }
                return _body(t, api, snapshot.data!);
              },
            ),
    );
  }
}
