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
import '../../utils/app_locale.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/typing_dialog_inset.dart';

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

/// Where the Opals shown in the dialog's title came from.
enum LoginBonusEarnedSource { loginBonus, doubleAd, ad }

/// Shows what the daily login bonus paid and, while the server offers it, a
/// double-reward ad below. Each verified double reward shows its amount and
/// the next offer in the same dialog; closing it ends the chain until the
/// next day's login bonus.
Future<void> showLoginBonusEarnedDialog(
  BuildContext context, {
  required CommunityApi api,
  required String owner,
  required int amount,
  LoginAdDoubleOffer? offer,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => LoginBonusEarnedDialog(
    api: api,
    owner: owner,
    amount: amount,
    offer: offer,
  ),
);

class LoginBonusEarnedDialog extends StatefulWidget {
  const LoginBonusEarnedDialog({
    super.key = const Key('loginBonusEarnedDialog'),
    required this.api,
    required this.owner,
    required this.amount,
    this.offer,
  });

  final CommunityApi api;

  /// The account that claimed; the dialog closes if another one signs in.
  final String owner;
  final int amount;
  final LoginAdDoubleOffer? offer;

  /// Seconds between the checks after an ad was watched. Google's signed
  /// confirmation usually arrives within a few seconds.
  static const List<int> settleChecks = [1, 2, 3, 4, 5, 5, 5, 5];

  /// A second look when the first round did not see the confirmation.
  static const List<int> recheck = [0, 3, 5];

  @override
  State<LoginBonusEarnedDialog> createState() => _LoginBonusEarnedDialogState();
}

class _LoginBonusEarnedDialogState extends State<LoginBonusEarnedDialog> {
  late int _amount = widget.amount;
  LoginBonusEarnedSource _source = LoginBonusEarnedSource.loginBonus;
  late LoginAdDoubleOffer? _offer = widget.offer;
  bool _busy = false;

  /// The session of a watched ad whose confirmation has not arrived yet.
  String? _pendingNonce;
  String? _notice;
  bool _noticeIsCaution = false;
  bool _closing = false;
  final _noticeKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = context.watch<GoogleAuthService>().account?.id;
    if (account != widget.owner) _close();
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
    if (offer == null || _busy) return;
    final ads = context.read<AdvertisingService>();
    final l10n = appLocalizationsOf(context);
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final invitation = await widget.api.beginLoginAdDoubleSession(
        ticket: offer.ticket,
        rewardCoins: offer.rewardCoins,
        offerVersion: offer.offerVersion,
      );
      if (!_sameOwner()) {
        _leaveIfOwnerChanged();
        return;
      }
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
      );
      if (!_sameOwner()) {
        _leaveIfOwnerChanged();
        return;
      }
      switch (result) {
        case RewardedAdResult.closedEarly:
          _say(l10n.rewardUnlockRewardClosedEarly, caution: true);
        case RewardedAdResult.notShown:
          _say(l10n.rewardUnlockRewardUnavailable, caution: true);
        case RewardedAdResult.rewarded:
          await _settle(
            customData.split('.').last,
            LoginBonusEarnedDialog.settleChecks,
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
  Future<void> _settle(String nonce, List<int> delays) async {
    final l10n = appLocalizationsOf(context);
    for (final seconds in delays) {
      if (seconds > 0) await Future<void>.delayed(Duration(seconds: seconds));
      if (!_sameOwner()) return;
      try {
        final status = await widget.api.rewardedAdStatus(nonce);
        if (!_sameOwner()) return;
        if (status['credited'] == true) {
          final credited = status['creditedCoins'];
          opalWalletRevision.value++;
          setState(() {
            _pendingNonce = null;
            _notice = null;
            if (credited is int && credited > 0) _amount = credited;
            _source = status['doubled'] == true
                ? LoginBonusEarnedSource.doubleAd
                : LoginBonusEarnedSource.ad;
            _offer = LoginAdDoubleOffer.fromJson(status['adDouble']);
          });
          return;
        }
        if (status['status'] == 'expired' || status['status'] == 'not_found') {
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
    if (nonce == null || _busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _settle(nonce, LoginBonusEarnedDialog.recheck);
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
    final canShowAds = context.select<AdvertisingService, bool>(
      (ads) => ads.canOfferRewardedAds,
    );
    final offer = canShowAds ? _offer : null;
    final pending = _pendingNonce != null;
    final amountText = l10n.coinAmount(_amount);
    final source = switch (_source) {
      LoginBonusEarnedSource.loginBonus => l10n.loginBonusDaily,
      LoginBonusEarnedSource.doubleAd => l10n.rewardUnlockHistoryAdDouble,
      LoginBonusEarnedSource.ad => l10n.rewardUnlockHistoryAd,
    };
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
          key: const Key('loginBonusEarnedTitle'),
          keep: [amountText],
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          wordsText(
            context,
            source,
            key: const Key('loginBonusEarnedSource'),
            style: quiet,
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
          key: const Key('loginBonusEarnedClose'),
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
