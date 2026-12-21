import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/opal_gifts.dart';
import '../../services/advertising_service.dart';
import '../../services/api/community_api.dart';
import '../../services/api/niarim_api_exception.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import '../../utils/coin_duration_label.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/typing_dialog_inset.dart';
import 'rewarded_ad_loading.dart';

/// The double-reward ad the server offers after the daily login bonus (and
/// after each double reward, up to the day's limit). The amount and the
/// single-use ticket come from the server; the app never computes either.
class LoginAdDoubleOffer {
  const LoginAdDoubleOffer({
    required this.ticket,
    required this.rewardCoins,
    required this.offerVersion,
    required this.remaining,
  });

  final String ticket;
  final int rewardCoins;
  final String offerVersion;

  /// Double rewards still available on this Japan day, this one included.
  final int remaining;

  static final RegExp _ticketPattern = RegExp(
    r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
  );

  /// Null for anything but a well-formed offer (no offer, the day's limit,
  /// payouts switched off).
  static LoginAdDoubleOffer? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final ticket = raw['ticket'];
    final coins = raw['rewardCoins'];
    final version = raw['offerVersion'];
    final remaining = raw['remaining'];
    if (ticket is! String ||
        !_ticketPattern.hasMatch(ticket) ||
        coins is! int ||
        coins < 1 ||
        version is! String ||
        version.isEmpty ||
        remaining is! int ||
        remaining < 1) {
      return null;
    }
    return LoginAdDoubleOffer(
      ticket: ticket,
      rewardCoins: coins,
      offerVersion: version,
      remaining: remaining,
    );
  }

  /// The same ticket at the amount the server quoted back.
  LoginAdDoubleOffer? requoted(Map<String, dynamic>? body) {
    final coins = body?['rewardCoins'];
    final version = body?['offerVersion'];
    if (coins is! int || coins < 1 || version is! String || version.isEmpty) {
      return null;
    }
    return LoginAdDoubleOffer(
      ticket: ticket,
      rewardCoins: coins,
      offerVersion: version,
      remaining: remaining,
    );
  }
}

/// Opals the server confirmed it paid, and why (already in the display
/// language).
@immutable
class OpalCredit {
  const OpalCredit({
    required this.reason,
    required this.coins,
    this.keep = const [],
  });

  final String reason;
  final int coins;

  /// Parts of [reason] that are never broken across lines (a coupon code:
  /// "WXYZ-2345-ABCD" broke after a hyphen).
  final List<String> keep;
}

/// The reasons shown under "You earned …". Every path that adds Opals names
/// its reason here, so the same credit reads the same wherever it is shown.
abstract final class OpalCreditReasons {
  static String loginDaily(AppLocalizations l10n) => l10n.loginBonusDaily;

  static String loginMilestone(AppLocalizations l10n, int days) =>
      l10n.opalEarnedLoginMilestone(days);

  static String ad(AppLocalizations l10n) => l10n.rewardUnlockHistoryAd;

  static String adDouble(AppLocalizations l10n) =>
      l10n.rewardUnlockHistoryAdDouble;

  /// A mission whose goal is already written out ([goal]).
  static String mission(AppLocalizations l10n, String goal) =>
      l10n.opalEarnedMission(goal);

  /// A weekly or monthly login mission ([period] is `week` or `month`).
  static String recurringMission(
    AppLocalizations l10n, {
    required String period,
    required int days,
  }) => mission(
    l10n,
    period == 'week'
        ? l10n.recurringMissionGoalWeek(days)
        : l10n.recurringMissionGoalMonth(days),
  );

  /// A Works Plaza visit mission ([period] is `day`, `week` or `month`).
  static String plazaMission(
    AppLocalizations l10n, {
    required String period,
    required int seconds,
  }) => l10n.opalEarnedPeriodicMission(
    l10n.plazaMissionGoal(missionDurationLabel(l10n, seconds)),
    period == 'day' || period == 'week' ? period : 'month',
  );

  static String present(AppLocalizations l10n, String title) =>
      l10n.opalEarnedPresent(title);

  static String coupon(AppLocalizations l10n, String code) =>
      l10n.opalEarnedCoupon(code);

  static final _editHours = RegExp(r'^edit_(\d+)h$');
  static final _followers = RegExp(r'^followers_(\d+)$');
  static final _bookmarks = RegExp(r'^work_bookmarks_(\d+)$');
  static final _reposts = RegExp(r'^work_reposts_(\d+)$');
  static final _rank = RegExp(r'^bookmark_rank_(\d+)$');
  static final _grid = RegExp(r'^works_(\d+)_x_(\d+)$');
  static final _recurring = RegExp(r'^visit_(week|month)_(\d+)$');
  static final _plaza = RegExp(r'^plaza_(day|week|month)_(\d+)(m|h)$');
  static final _loginDaily = RegExp(r'^login_daily_(\d{8})$');
  static final _loginTotal = RegExp(r'^login_total_(\d+)$');

  static int? _number(String text) {
    final value = int.tryParse(text);
    return value != null && value >= 0 && value < 1000000000 ? value : null;
  }

  /// The goal of a creator mission named only by its id (the coin history
  /// keeps the id, not the work's title). Null for an id this version does
  /// not know.
  static String? creatorMissionGoal(AppLocalizations l10n, String? id) {
    if (id == null) return null;
    if (id == 'work_posted') return l10n.creatorMissionGenericPublished;
    RegExpMatch? match;
    int? n(int group) => _number(match!.group(group)!);
    if ((match = _editHours.firstMatch(id)) != null && n(1) != null) {
      return l10n.creatorMissionTime(n(1)!);
    }
    if ((match = _followers.firstMatch(id)) != null && n(1) != null) {
      return l10n.creatorMissionFollowers(n(1)!);
    }
    if ((match = _bookmarks.firstMatch(id)) != null && n(1) != null) {
      return l10n.creatorMissionGenericBookmark(n(1)!);
    }
    if ((match = _reposts.firstMatch(id)) != null && n(1) != null) {
      return l10n.creatorMissionGenericRepost(n(1)!);
    }
    if ((match = _rank.firstMatch(id)) != null && n(1) != null) {
      return n(1) == 1
          ? l10n.creatorMissionRankOne
          : l10n.creatorMissionRank(n(1)!);
    }
    if ((match = _grid.firstMatch(id)) != null &&
        n(1) != null &&
        n(2) != null) {
      return n(2) == 0
          ? l10n.creatorMissionWorksPublished(n(1)!)
          : l10n.creatorMissionWorksGoal(n(1)!, n(2)!);
    }
    return null;
  }

  /// The reason of an entry of the coin history (a credit the app learns
  /// about only from the history).
  static String fromHistory(
    AppLocalizations l10n,
    OpalHistoryCredit credit, {
    DateTime? now,
  }) {
    final id = credit.missionId;
    switch (credit.source) {
      case OpalCreditSource.loginBonus:
        final daily = id == null ? null : _loginDaily.firstMatch(id);
        if (daily != null) {
          final japan = (now ?? DateTime.now()).toUtc().add(
            const Duration(hours: 9),
          );
          final today =
              '${japan.year.toString().padLeft(4, '0')}'
              '${japan.month.toString().padLeft(2, '0')}'
              '${japan.day.toString().padLeft(2, '0')}';
          return daily.group(1) == today
              ? loginDaily(l10n)
              : l10n.opalEarnedLoginDaily;
        }
        final total = id == null ? null : _loginTotal.firstMatch(id);
        final days = total == null ? null : _number(total.group(1)!);
        return days != null ? loginMilestone(l10n, days) : l10n.loginBonusTitle;
      case OpalCreditSource.rewardedAd:
        return ad(l10n);
      case OpalCreditSource.rewardedAdDouble:
        return adDouble(l10n);
      case OpalCreditSource.recurringMission:
        final match = id == null ? null : _recurring.firstMatch(id);
        final days = match == null ? null : _number(match.group(2)!);
        return days != null
            ? recurringMission(l10n, period: match!.group(1)!, days: days)
            : l10n.recurringMissionsTitle;
      case OpalCreditSource.plazaMission:
        final match = id == null ? null : _plaza.firstMatch(id);
        final amount = match == null ? null : _number(match.group(2)!);
        if (amount == null) return l10n.plazaMissionsTitle;
        return plazaMission(
          l10n,
          period: match!.group(1)!,
          seconds: amount * (match.group(3) == 'h' ? 3600 : 60),
        );
      case OpalCreditSource.creatorMission || OpalCreditSource.creatorGrid:
        final goal = creatorMissionGoal(l10n, id);
        return goal != null
            ? mission(l10n, goal)
            : l10n.rewardUnlockHistoryMission;
      case OpalCreditSource.crossPlatformMission:
        return l10n.crossPlatformMissionGoal;
      case OpalCreditSource.present:
        return l10n.rewardUnlockHistoryPresent;
      case OpalCreditSource.coupon:
        return l10n.rewardUnlockHistoryCoupon;
    }
    return l10n.rewardUnlockHistoryOther;
  }
}

/// Shows how many Opals were earned and why: one reason under the total, or
/// a row per reason with its amount when several credits arrive together
/// ("Collect all", credits found in the history). Only credits the server
/// confirmed are passed here, and nothing is shown for none.
///
/// With [offer] (the daily login bonus), the double-reward ad the server
/// offers is shown below. Each verified double reward shows its amount and
/// the next offer in the same dialog; closing it ends the chain until the
/// next day's login bonus.
Future<void> showOpalEarnedDialog(
  BuildContext context, {
  required String owner,
  required List<OpalCredit> credits,
  CommunityApi? api,
  LoginAdDoubleOffer? offer,
}) async {
  final paid = [
    for (final credit in credits)
      if (credit.coins > 0) credit,
  ];
  if (paid.isEmpty) return;
  final chain = api != null ? offer : null;
  await showDialog<void>(
    context: context,
    // Tapping outside would lose the double-reward offer by accident.
    barrierDismissible: chain == null,
    builder: (_) =>
        OpalEarnedDialog(owner: owner, credits: paid, api: api, offer: chain),
  );
}

/// Polls the confirmation of a watched rewarded ad after its screen or
/// dialog is gone, and tells the wallet once the server paid (the reason is
/// then announced from the coin history).
Future<void> watchRewardedAdSettlement({
  required CommunityApi api,
  required String nonce,
  required bool Function() stillSignedIn,
  List<int> delays = OpalEarnedDialog.backgroundChecks,
}) async {
  for (final seconds in delays) {
    if (seconds > 0) await Future<void>.delayed(Duration(seconds: seconds));
    if (!stillSignedIn()) return;
    try {
      final status = await api.rewardedAdStatus(nonce);
      if (!stillSignedIn()) return;
      if (status['credited'] == true) {
        opalWalletRevision.value++;
        return;
      }
      if (status['status'] == 'expired' || status['status'] == 'not_found') {
        return;
      }
    } catch (_) {
      // The next check may succeed when the connection returns.
    }
  }
  // Not confirmed yet: the wallet and the history are read again anyway.
  if (stillSignedIn()) opalWalletRevision.value++;
}

class OpalEarnedDialog extends StatefulWidget {
  const OpalEarnedDialog({
    super.key = const Key('opalEarnedDialog'),
    required this.owner,
    required this.credits,
    this.api,
    this.offer,
  });

  /// The account that was paid; the dialog closes if another one signs in.
  final String owner;
  final List<OpalCredit> credits;
  final CommunityApi? api;
  final LoginAdDoubleOffer? offer;

  /// Seconds between the checks after an ad was watched. Google's signed
  /// confirmation usually arrives within a few seconds.
  static const List<int> settleChecks = [1, 2, 3, 4, 5, 5, 5, 5];

  /// A second look when the first round did not see the confirmation.
  static const List<int> recheck = [0, 3, 5];

  /// The checks that go on after the screen or dialog was closed.
  static const List<int> backgroundChecks = [1, 2, 4, 6, 10, 15, 20, 30, 30];

  @override
  State<OpalEarnedDialog> createState() => _OpalEarnedDialogState();
}

class _OpalEarnedDialogState extends State<OpalEarnedDialog> {
  late List<OpalCredit> _credits = widget.credits;
  late LoginAdDoubleOffer? _offer = widget.offer;
  bool _busy = false;

  /// The session of a watched ad whose confirmation has not arrived yet.
  String? _pendingNonce;

  /// The session of a watched ad being confirmed now or still awaited.
  String? _settlingNonce;
  String? _notice;
  bool _noticeIsCaution = false;
  bool _closing = false;
  final _noticeKey = GlobalKey();
  GoogleAuthService? _auth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _auth = context.watch<GoogleAuthService>();
    if (_auth?.account?.id != widget.owner) _close();
  }

  @override
  void dispose() {
    // An ad watched here that the server has not confirmed yet is still
    // followed, so its Opals are announced once they arrive.
    final nonce = _settlingNonce;
    final api = widget.api;
    final auth = _auth;
    if (nonce != null && api != null && auth != null) {
      unawaited(
        watchRewardedAdSettlement(
          api: api,
          nonce: nonce,
          stillSignedIn: () => auth.account?.id == widget.owner,
        ),
      );
    }
    super.dispose();
  }

  bool _sameOwner() =>
      mounted &&
      !_closing &&
      context.read<GoogleAuthService>().account?.id == widget.owner &&
      identical(context.read<CommunityService>().api, widget.api);

  void _close() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _say(String text, {bool caution = false}) {
    setState(() {
      _notice = text;
      _noticeIsCaution = caution;
    });
    // The notice is at the bottom of a dialog that scrolls with large text:
    // bring it into view so the reason is not hidden below the button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _noticeKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Future<void> _watch() async {
    final offer = _offer;
    final api = widget.api;
    if (offer == null || api == null || _busy) return;
    final ads = context.read<AdvertisingService>();
    final l10n = appLocalizationsOf(context);
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      // The whole wait (server session, then the ad load) sits behind a
      // full-screen loading screen the viewer can cancel out of.
      final loaded = await showRewardedAdLoading(context, (loading) async {
        final invitation = await api.beginLoginAdDoubleSession(
          ticket: offer.ticket,
          rewardCoins: offer.rewardCoins,
          offerVersion: offer.offerVersion,
        );
        if (loading.isCancelled || !_sameOwner()) return null;
        final adUnit = invitation['adUnitId'];
        final customData = invitation['customData'];
        if (adUnit is! String ||
            customData is! String ||
            invitation['rewardCoins'] != offer.rewardCoins) {
          throw StateError('Missing server-issued double-reward ad session');
        }
        final result = await ads.showRewardedCoinAd(
          adUnitId: adUnit,
          customData: customData,
          shouldShow: _sameOwner,
          cancelSignal: loading.cancelSignal,
          onAdShown: loading.dismiss,
        );
        return (result: result, customData: customData);
      });
      if (loaded == null || loaded.result == RewardedAdResult.cancelled) {
        return;
      }
      final result = loaded.result;
      final customData = loaded.customData;
      if (!_sameOwner()) {
        _leaveIfOwnerChanged();
        return;
      }
      switch (result) {
        case RewardedAdResult.cancelled:
          return;
        case RewardedAdResult.closedEarly:
          _say(l10n.rewardUnlockRewardClosedEarly, caution: true);
        case RewardedAdResult.notShown:
          _say(l10n.rewardUnlockRewardUnavailable, caution: true);
        case RewardedAdResult.rewarded:
          await _settle(
            api,
            customData.split('.').last,
            OpalEarnedDialog.settleChecks,
          );
      }
    } on NiarimApiException catch (error) {
      if (_sameOwner()) _refused(error, offer, l10n);
    } catch (_) {
      if (_sameOwner()) _say(l10n.rewardUnlockRewardUnavailable, caution: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leaveIfOwnerChanged() {
    if (mounted && !_closing) _close();
  }

  void _refused(
    NiarimApiException error,
    LoginAdDoubleOffer offer,
    AppLocalizations l10n,
  ) {
    switch (error.code) {
      case 'REWARDED_AD_OFFER_CHANGED':
        final requoted = offer.requoted(error.body);
        setState(() => _offer = requoted);
        _say(
          requoted == null
              ? l10n.rewardUnlockRewardUnavailable
              : l10n.loginAdDoubleOfferChanged,
          caution: true,
        );
      case 'LOGIN_AD_DOUBLE_ENDED':
        setState(() => _offer = null);
        _say(l10n.loginAdDoubleEnded);
      case 'LOGIN_BONUS_PAYOUTS_DISABLED' || 'REWARDED_AD_DISABLED':
        setState(() => _offer = null);
        _say(l10n.loginAdDoublePaused);
      case 'REWARDED_AD_DAILY_LIMIT':
        setState(() => _offer = null);
        _say(l10n.rewardUnlockRewardQuotaReached);
      default:
        _say(
          error.isTooManyActions
              ? l10n.apiErrorTooManyActions
              : l10n.rewardUnlockRewardUnavailable,
          caution: true,
        );
    }
  }

  /// Waits for Google's signed confirmation of the watched ad. The Opals and
  /// the next offer come only from the server's answer.
  Future<void> _settle(CommunityApi api, String nonce, List<int> delays) async {
    final l10n = appLocalizationsOf(context);
    _settlingNonce = nonce;
    for (final seconds in delays) {
      if (seconds > 0) await Future<void>.delayed(Duration(seconds: seconds));
      if (!_sameOwner()) return;
      try {
        final status = await api.rewardedAdStatus(nonce);
        if (!_sameOwner()) return;
        if (status['credited'] == true) {
          final credited = status['creditedCoins'];
          final doubled = status['doubled'] == true;
          if (credited is int && credited > 0) {
            // Announced here: the coin history must not announce it again.
            await OpalCreditJournal.instance.told(widget.owner, [
              OpalCreditTrace(
                sources: doubled
                    ? const {OpalCreditSource.rewardedAdDouble}
                    : const {OpalCreditSource.rewardedAd},
                coins: credited,
              ),
            ]);
          }
          _settlingNonce = null;
          opalWalletRevision.value++;
          if (!_sameOwner()) return;
          setState(() {
            _pendingNonce = null;
            _notice = null;
            if (credited is int && credited > 0) {
              _credits = [
                OpalCredit(
                  reason: doubled
                      ? OpalCreditReasons.adDouble(l10n)
                      : OpalCreditReasons.ad(l10n),
                  coins: credited,
                ),
              ];
            }
            _offer = LoginAdDoubleOffer.fromJson(status['adDouble']);
          });
          return;
        }
        if (status['status'] == 'expired' || status['status'] == 'not_found') {
          _settlingNonce = null;
          setState(() => _pendingNonce = null);
          _say(l10n.rewardUnlockRewardUnavailable, caution: true);
          return;
        }
      } catch (_) {
        // The next check may succeed when the connection returns.
      }
    }
    if (!_sameOwner()) return;
    setState(() => _pendingNonce = nonce);
    _say(l10n.rewardUnlockRewardPending);
  }

  Future<void> _checkAgain() async {
    final nonce = _pendingNonce;
    final api = widget.api;
    if (nonce == null || api == null || _busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _settle(api, nonce, OpalEarnedDialog.recheck);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appLocalizationsOf(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final reasonRoom =
        MediaQuery.textScalerOf(context).scale(quiet?.fontSize ?? 14) * 8;
    // Only the login bonus brings an offer (it stays for this dialog).
    final canShowAds =
        widget.offer != null &&
        context.select<AdvertisingService, bool>(
          (ads) => ads.canOfferRewardedAds,
        );
    final offer = canShowAds ? _offer : null;
    final pending = _pendingNonce != null;
    final total = _credits.fold<int>(0, (sum, credit) => sum + credit.coins);
    final amountText = l10n.coinAmount(total);
    final notice = _notice;
    Widget busyMark() => const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    return AlertDialog(
      insetPadding: dialogInsetPadding(context),
      scrollable: true,
      title: Semantics(
        liveRegion: true,
        child: wordsText(
          context,
          l10n.loginAdDoubleEarned(amountText),
          key: const Key('opalEarnedTitle'),
          keep: [amountText],
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_credits.length == 1)
            wordsText(
              context,
              _credits.single.reason,
              key: const Key('opalEarnedReason'),
              keep: _credits.single.keep,
              style: quiet,
            )
          else
            for (final (index, credit) in _credits.indexed)
              Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : 10),
                child: Builder(
                  builder: (context) {
                    final coins = l10n.coinAmount(credit.coins);
                    return ActionBesideOrBelow(
                      key: Key('opalEarnedRow_$index'),
                      spacing: 2,
                      // Every row decides alike: amounts go under the
                      // reasons once a reason would get fewer than about
                      // eight characters a line (large text, narrow screens).
                      minTextWidth: reasonRoom,
                      text: wordsText(
                        context,
                        credit.reason,
                        key: Key('opalEarnedRowReason_$index'),
                        keep: credit.keep,
                        style: quiet,
                      ),
                      action: wordsText(
                        context,
                        coins,
                        key: Key('opalEarnedRowAmount_$index'),
                        keep: [coins],
                        style: theme.textTheme.bodyMedium,
                      ),
                    );
                  },
                ),
              ),
          if (offer != null || pending) ...[
            const Divider(height: 32),
            if (offer != null && !pending)
              Builder(
                builder: (context) {
                  final doubled = l10n.coinAmount(offer.rewardCoins);
                  return wordsText(
                    context,
                    l10n.loginAdDoubleOffer(doubled),
                    key: const Key('loginAdDoubleOffer'),
                    keep: [doubled],
                  );
                },
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: Key(
                pending ? 'loginAdDoubleCheckAgain' : 'loginAdDoubleWatch',
              ),
              onPressed: _busy ? null : (pending ? _checkAgain : _watch),
              icon: _busy
                  ? busyMark()
                  : Icon(
                      pending
                          ? Icons.refresh
                          : Icons.play_circle_outline_rounded,
                    ),
              label: wordsText(
                context,
                pending
                    ? l10n.loginAdDoubleCheckAgain
                    : l10n.loginAdDoubleWatch,
              ),
            ),
            if (offer != null && !pending) ...[
              const SizedBox(height: 8),
              wordsText(
                context,
                l10n.loginAdDoubleRemaining(offer.remaining),
                key: const Key('loginAdDoubleRemaining'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
          if (notice != null) ...[
            const SizedBox(height: 12),
            KeyedSubtree(
              key: _noticeKey,
              child: _noticeIsCaution
                  ? IconNotice.caution(
                      notice,
                      key: const Key('loginAdDoubleNotice'),
                      liveRegion: true,
                    )
                  : IconNotice(
                      notice,
                      key: const Key('loginAdDoubleNotice'),
                      icon: Icons.info_outline,
                      liveRegion: true,
                    ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('opalEarnedClose'),
          onPressed: () {
            _closing = true;
            Navigator.of(context).pop();
          },
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}
