import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../config/accent_text_theme.dart';
import '../../config/font_fallback.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/reward_unlock_labels.dart';
import '../../l10n/reward_navigation_labels.dart';
import '../../models/coin_unlock_quote.dart';
import '../../models/coin_benefit_price_proposal.dart';
import '../../models/opal_gifts.dart';
import '../../services/advertising_service.dart';
import '../../services/api/community_api.dart';
import '../../services/coin_redemption_attempt_store.dart';
import '../../services/individual_coin_redemption_attempt_store.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/premium_service.dart';
import '../../services/reward_exchange_combination_store.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/runtime_platform.dart';
import '../../utils/coin_duration_label.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/button_row_or_stack.dart';
import '../../widgets/coin_history_sheet.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/responsive.dart';
import '../../widgets/pc_density.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../utils/line_break.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/icon_notice.dart';
import '../../utils/app_locale.dart';
import '../community/community_error_text.dart';
import 'opal_earned_dialog.dart';
import 'rewarded_ad_loading.dart';
import 'opal_gifts.dart';
import 'rewards_sign_in_button.dart';
import '../../widgets/drag_handle_bar.dart';

enum RewardPageMode { exchange, earnCoins }

/// Displays the server wallet, reward offers and exchange prices.
class RewardUnlockScreen extends StatefulWidget {
  const RewardUnlockScreen({
    super.key,
    this.priceCatalog = const {},
    this.fullPremiumMinimumCoins,
    this.mode = RewardPageMode.exchange,
    this.embedded = false,
    this.tabIndex,
  });

  /// Server-verified price catalog. Missing entries are NOT free.
  final Map<CoinUnlockTarget, CoinUnlockUnitPrices> priceCatalog;
  final int? fullPremiumMinimumCoins;
  final RewardPageMode mode;
  final bool embedded;

  /// The tab of the surrounding [DefaultTabController] that shows this page.
  /// Leaving that tab keeps what is chosen as the last combination and
  /// clears the choice, so the exchange starts with nothing chosen each
  /// time it is opened.
  final int? tabIndex;

  @override
  State<RewardUnlockScreen> createState() => _RewardUnlockScreenState();
}

class _RewardUnlockScreenState extends State<RewardUnlockScreen>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  // Inside the tab hub the page stays alive across tab switches: an
  // exchange whose quote is loading when the user looks at another tab
  // must still reach its confirmation, instead of the state being
  // disposed and the operation vanishing without a word.
  @override
  bool get wantKeepAlive => widget.embedded;
  static const _defaultDuration = CoinUnlockDuration(1, CoinDurationUnit.hour);
  CoinUnlockDuration _duration = _defaultDuration;
  final Set<CoinUnlockTarget> _selected = {};

  /// The last combination chosen on this tab by the signed-in account
  /// (null while it is read, signed out or when there is none).
  RewardExchangeCombination? _lastCombination;
  SharedPreferences? _prefs;
  TabController? _tabs;
  final _restoreFocus = FocusNode(debugLabel: 'rewardRestoreLastCombination');
  final _scroll = ScrollController();
  final _durationFocus = FocusNode(debugLabel: 'rewardDuration');
  GoogleAuthService? _authService;
  String? _lastAccountId;
  Map<String, dynamic>? _rewardState;
  bool _walletLoading = false;
  int _walletRequest = 0;
  bool _rewardBusy = false;
  bool _redeemBusy = false;

  /// A dialog or sheet of this screen is open: activating its button
  /// again in the same frame (a fast double tap is delivered before
  /// the overlay covers the button) must not stack a second one. Two
  /// stacked confirmations could each be confirmed in turn and debit
  /// twice for one exchange.
  bool _reviewOpen = false;
  bool _durationSheetOpen = false;
  bool _historyOpen = false;
  bool _confirmOpen = false;

  /// A pushed screen (membership, earning) is being opened: a second
  /// activation in the same frame must not push it twice.
  bool _pushOpen = false;

  /// The debit request itself is in flight (after the confirmation): the
  /// redeem button shows its spinner only then, not while the quote loads
  /// or the confirmation dialog waits for the user.
  bool _redeemInFlight = false;
  Map<String, dynamic>? _officialPremiumQuote;
  Map<String, dynamic>? _officialAnnualPremiumQuote;

  bool get _annualPremiumAvailable =>
      _officialAnnualPremiumQuote?['enabled'] == true &&
      _officialAnnualPremiumQuote?['priceCoins'] ==
          CoinBenefitPriceCatalog.yearlyPremiumCoins &&
      _officialAnnualPremiumQuote?['priceVersion'] ==
          CoinBenefitPriceCatalog.version;

  bool get _fullPremiumDurationAvailable =>
      _rewardState?['redemptionEnabled'] == true &&
      (_duration.unit != CoinDurationUnit.month ||
          _duration.amount < 12 ||
          _annualPremiumAvailable);

  bool get _individualRedemptionAvailable =>
      _rewardState?['individualRedemptionEnabled'] == true;

  /// どの特典もまだ交換できず、サーバーの価格も1つも無い（ログイン前・
  /// サーバーにつながらない）。このときはどの行も確定価格なので、注記を
  /// 一覧の上に1回だけ出す（サーバーの価格がある行と混ざるときは、行ごとに
  /// 確定価格かどうかを書く）。
  bool get _redemptionClosed =>
      widget.priceCatalog.isEmpty &&
      _selectedFullPremiumQuote == null &&
      !_individualRedemptionAvailable &&
      !_fullPremiumDurationAvailable;

  bool get _canRedeemSelectedBenefits =>
      _individualRedemptionAvailable &&
      _selected.isNotEmpty &&
      !_selected.contains(CoinUnlockTarget.fullPremium) &&
      !_selected.contains(CoinUnlockTarget.communityPostQuota) &&
      !(_selected.contains(CoinUnlockTarget.allAds) &&
          _placementTargets.any(_selected.contains));

  /// Only a matching, enabled server quote can authorize spending coins.
  Map<String, dynamic>? get _selectedFullPremiumQuote {
    if (_duration.unit != CoinDurationUnit.month) return null;
    if (_duration.amount == 1) return _officialPremiumQuote;
    if (_duration.amount == 12) return _officialAnnualPremiumQuote;
    return null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _authService = context.read<GoogleAuthService>();
      _authService!.addListener(_onAccountChanged);
      opalWalletRevision.addListener(_onWalletCredited);
      _onAccountChanged();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs =
        widget.mode == RewardPageMode.exchange && widget.tabIndex != null
        ? DefaultTabController.maybeOf(context)
        : null;
    if (!identical(tabs, _tabs)) {
      _tabs?.removeListener(_onTabChanged);
      _tabs = tabs?..addListener(_onTabChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The app may be closed in the background: keep what is chosen as the
    // last combination (the choice stays on the screen).
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _rememberChoice();
    }
  }

  void _onAccountChanged() {
    final id = _authService?.account?.id;
    if (_lastAccountId == id) return;
    // What was chosen while signed in to the account before is that
    // account's last combination.
    _rememberChoice();
    _lastAccountId = id;
    _walletRequest++;
    // The choice was the previous account's: the next account starts
    // with nothing chosen, like opening the tab again, and an overlay
    // showing the previous account's prices, dates or history closes
    // instead of staying confirmable by whoever signed in next.
    _selected.clear();
    _duration = _defaultDuration;
    if (_reviewOpen || _durationSheetOpen || _historyOpen || _confirmOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Only while an overlay is still the top route: if it was
        // already confirmed or dismissed, this screen is current and
        // popping would leave the screen itself.
        if (mounted && ModalRoute.of(context)?.isCurrent == false) {
          Navigator.of(context).pop();
        }
      });
    }
    // 会員・特典の権利はここでは消さない。アカウントが替わったときはアプリ全体
    // （app_bootstrapのfollowSignedInAccount）が消して読み直す。以前はこの画面を
    // 開くたび（最初の呼び出しも「替わった」と数えた）に消していて、読み込みに
    // 失敗するとオパールのプレミアム・特典が使えないままになり、広告も出た。
    setState(() {
      _rewardState = null;
      _walletLoading = false;
      _officialPremiumQuote = null;
      _officialAnnualPremiumQuote = null;
      _lastCombination = null;
    });
    if (id != null) {
      _loadWallet(id);
      if (widget.mode == RewardPageMode.exchange) _loadLastCombination(id);
    }
  }

  Future<void> _loadLastCombination(String accountId) async {
    SharedPreferences prefs;
    try {
      prefs = _prefs ??= await SharedPreferences.getInstance();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      return;
    }
    // A combination chosen while this was read is newer than the saved one.
    if (!mounted || _lastAccountId != accountId || _lastCombination != null) {
      return;
    }
    final last = const RewardExchangeCombinationStore().read(prefs, accountId);
    if (last != null) setState(() => _lastCombination = last);
  }

  /// Keeps what is chosen now as the last combination of the signed-in
  /// account. Nothing chosen keeps the one before.
  void _rememberChoice() {
    final accountId = _lastAccountId;
    if (accountId == null || _selected.isEmpty) return;
    _rememberCombination(accountId, _selected, _duration);
  }

  void _rememberCombination(
    String accountId,
    Iterable<CoinUnlockTarget> chosen,
    CoinUnlockDuration duration,
  ) {
    final targets = Set<CoinUnlockTarget>.of(chosen);
    if (targets.isEmpty) return;
    if (accountId == _lastAccountId) {
      _lastCombination = RewardExchangeCombination([
        for (final target in CoinUnlockTarget.values)
          if (targets.contains(target)) target.name,
      ], duration);
    }
    Future<void> save(SharedPreferences prefs) =>
        const RewardExchangeCombinationStore().write(
          prefs,
          accountId,
          targets,
          duration,
        );
    final prefs = _prefs;
    unawaited(
      (prefs != null ? save(prefs) : SharedPreferences.getInstance().then(save))
          .catchError(
            (Object error, StackTrace stack) =>
                AppErrorReporter.record(error, stack),
          ),
    );
  }

  /// Another tab of the Opals screen is shown: the exchange starts again
  /// with nothing chosen (what was chosen stays as the last combination).
  void _onTabChanged() {
    final tabs = _tabs;
    if (!mounted || tabs == null) return;
    if (tabs.index == widget.tabIndex) {
      // Back on this tab: the wallet may have moved while another tab
      // was shown (a mission or ad credit), so read it again.
      final id = _lastAccountId;
      if (id != null && !_redeemBusy) _loadWallet(id);
      return;
    }
    if (_redeemBusy) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _onTabChanged());
      return;
    }
    _rememberChoice();
    // The page is kept alive in the tab hub now, so starting again
    // also means back at the top (the restore button lives there).
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_selected.isEmpty && _sameDuration(_duration, _defaultDuration)) {
      return;
    }
    setState(() {
      _selected.clear();
      _duration = _defaultDuration;
    });
  }

  static bool _sameDuration(CoinUnlockDuration a, CoinUnlockDuration b) =>
      a.unit == b.unit && a.amount == b.amount;

  /// The benefits of [combination] that can be chosen on this tab now.
  Set<CoinUnlockTarget> _restorable(RewardExchangeCombination combination) => {
    for (final target in _offeredTargets)
      if (target.isRedeemableNow && combination.targets.contains(target.name))
        target,
  };

  /// Whether choosing the last combination again would change the choice.
  bool get _canRestoreLastCombination {
    final last = _lastCombination;
    if (last == null) return false;
    final restorable = _restorable(last);
    return restorable.isNotEmpty &&
        (restorable.length != _selected.length ||
            !restorable.containsAll(_selected) ||
            !_sameDuration(last.duration, _duration));
  }

  void _restoreLastCombination() {
    if (_redeemBusy) return;
    final last = _lastCombination;
    if (last == null) return;
    final restorable = _restorable(last);
    if (restorable.isEmpty) return;
    // The button goes away once the combination is chosen: keyboard focus
    // moves to the period row under it.
    if (_restoreFocus.hasFocus) _durationFocus.requestFocus();
    // The same steps as choosing the period and ticking the boxes, so the
    // prices, the total and the review follow as they do then.
    _setDuration(last.duration);
    for (final target in CoinUnlockTarget.values) {
      if (_selected.contains(target) != restorable.contains(target)) {
        _toggle(target);
      }
    }
    if (restorable.length < last.targets.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: messageText(
            AppLocalizations.of(context)!.rewardUnlockRestorePartial,
          ),
        ),
      );
    }
  }

  void _setDuration(CoinUnlockDuration duration) {
    if (_redeemBusy) return;
    setState(() => _duration = duration);
  }

  Future<void> _loadWallet(String accountId) async {
    final api = context.read<CommunityService>().api;
    if (api == null) return;
    final premium = context.read<PremiumService>();
    final request = ++_walletRequest;
    bool isCurrent() =>
        mounted &&
        request == _walletRequest &&
        _authService?.account?.id == accountId;
    setState(() => _walletLoading = true);
    try {
      final state = await api.myRewardState();
      if (!isCurrent()) return;
      setState(() => _rewardState = state);
      DateTime? activeCoinPremium;
      DateTime? activeCoinPremiumSince;
      for (final row in (state['entitlements'] as List? ?? const [])) {
        if (row is Map &&
            row['feature'] == 'fullPremium' &&
            row['status'] == 'active' &&
            row['expiresAtEpochMs'] is num) {
          final ms = (row['expiresAtEpochMs'] as num).toInt();
          if (ms > DateTime.now().millisecondsSinceEpoch) {
            activeCoinPremium = DateTime.fromMillisecondsSinceEpoch(ms);
            final since = row['activeSinceEpochMs'];
            activeCoinPremiumSince = since is num
                ? DateTime.fromMillisecondsSinceEpoch(since.toInt())
                : null;
          }
        }
      }
      premium.applyServerCoinPremiumExpiry(
        activeCoinPremium,
        accountId: accountId,
        startsAt: activeCoinPremiumSince,
      );
      premium.applyServerCoinBenefitEntitlements(
        state['entitlements'] as List<dynamic>?,
        accountId: accountId,
      );
      if (state['redemptionEnabled'] == true) {
        try {
          final quote = await api.fullPremiumCoinQuote(months: 1);
          // Annual availability is independently approved on the server.
          // A failed annual request must not hide the verified monthly quote.
          Map<String, dynamic>? annual;
          try {
            annual = await api.fullPremiumCoinQuote(months: 12);
          } catch (_) {
            annual = null;
          }
          if (!isCurrent()) return;
          setState(() {
            _officialPremiumQuote = quote;
            _officialAnnualPremiumQuote = annual;
          });
        } catch (_) {
          if (isCurrent()) {
            setState(() {
              _officialPremiumQuote = null;
              _officialAnnualPremiumQuote = null;
            });
          }
        }
      } else {
        setState(() {
          _officialPremiumQuote = null;
          _officialAnnualPremiumQuote = null;
        });
      }
    } catch (_) {
      // Never show a stale wallet or an invented zero while offline.
      if (!isCurrent()) return;
      setState(() => _rewardState = null);
    } finally {
      if (isCurrent()) {
        setState(() => _walletLoading = false);
      }
    }
  }

  Future<void> _showCoinHistory() async {
    if (_historyOpen || _redeemBusy) return;
    final auth = context.read<GoogleAuthService>();
    final owner = auth.account?.id;
    final api = context.read<CommunityService>().api;
    if (owner == null || api == null) return;
    _historyOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => CoinHistorySheet(
          ownerId: owner,
          accountChanges: auth,
          currentAccountId: () => auth.account?.id,
          fetchPage: ({String? cursor, int limit = 20}) =>
              api.myCoinHistory(cursor: cursor, limit: limit),
        ),
      );
    } finally {
      _historyOpen = false;
    }
  }

  Future<void> _watchRewardedAd() async {
    if (_rewardBusy) return;
    final accountId = context.read<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    final ads = context.read<AdvertisingService>();
    final rewardCoins = _rewardState?['rewardedCoinsPerCompletion'];
    final offerVersion = _rewardState?['rewardedOfferVersion'];
    if (accountId == null ||
        api == null ||
        !ads.canOfferRewardedAds ||
        rewardCoins is! int ||
        rewardCoins < 1 ||
        offerVersion is! String) {
      return;
    }
    setState(() => _rewardBusy = true);
    try {
      final auth = context.read<GoogleAuthService>();
      // The whole wait (server session, then the ad load) sits behind a
      // full-screen loading screen the viewer can cancel out of.
      final loaded = await showRewardedAdLoading(context, (loading) async {
        final invitation = await api.beginRewardedAdSession(
          rewardCoins: rewardCoins,
          offerVersion: offerVersion,
        );
        if (loading.isCancelled || !mounted || auth.account?.id != accountId) {
          return null;
        }
        final adUnit = invitation['adUnitId'];
        final customData = invitation['customData'];
        if (adUnit is! String ||
            customData is! String ||
            invitation['rewardCoins'] != rewardCoins ||
            invitation['offerVersion'] != offerVersion) {
          throw StateError('Missing server-issued rewarded ad session');
        }
        final result = await ads.showRewardedCoinAd(
          adUnitId: adUnit,
          customData: customData,
          shouldShow: () => mounted && auth.account?.id == accountId,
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
      final completed = result == RewardedAdResult.rewarded;
      if (completed) {
        // Follow the settlement even if this screen was left or the
        // account changed while the ad played: the server may still pay,
        // and the wallet must be told. The watch itself stops if another
        // account is signed in.
        unawaited(
          watchRewardedAdSettlement(
            api: api,
            nonce: customData.split('.').last,
            stillSignedIn: () => auth.account?.id == accountId,
          ),
        );
      }
      if (!mounted || auth.account?.id != accountId) {
        return;
      }
      final t = RewardUnlockLabels.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: messageText(switch (result) {
            RewardedAdResult.rewarded => t['rewardPending'],
            RewardedAdResult.closedEarly => t['rewardClosedEarly'],
            RewardedAdResult.notShown => t['rewardUnavailable'],
            RewardedAdResult.cancelled => t['rewardUnavailable'],
          }),
        ),
      );
    } catch (error) {
      if (mounted &&
          context.read<GoogleAuthService>().account?.id == accountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  RewardUnlockLabels.of(context)['rewardUnavailable'],
            ),
          ),
        );
        await _loadWallet(accountId);
      }
    } finally {
      if (mounted) setState(() => _rewardBusy = false);
    }
  }

  Future<void> _redeemFullPremium() async {
    if (_redeemBusy) return;
    final accountId = context.read<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    final chosenDuration = _duration;
    final months = _duration.unit == CoinDurationUnit.month
        ? _duration.amount
        : 0;
    final serverQuote = _selectedFullPremiumQuote;
    final priceVersion = serverQuote?['priceVersion'];
    final price = serverQuote?['priceCoins'];
    if (accountId == null ||
        api == null ||
        (months != 1 && months != 12) ||
        serverQuote?['enabled'] != true ||
        priceVersion is! String ||
        price is! int ||
        price !=
            CoinBenefitPriceCatalog.cost(
              CoinUnlockTarget.fullPremium,
              _duration,
            ) ||
        priceVersion != CoinBenefitPriceCatalog.version) {
      return;
    }
    final t = RewardUnlockLabels.of(context);
    final premium = context.read<PremiumService>();
    // The backend has not implemented pausing/extending during an active
    // Google Play subscription. Refuse spending in that overlapping case.
    if (premium.hasVerifiedPlayPremium) {
      await _reviewSelections();
      return;
    }
    final activeCoin = premium.activeCoinPremiumExpiry;
    final now = DateTime.now();
    final projection = _projection(now);
    final projectedEnd = projection.bought.first.end;
    final l10n = AppLocalizations.of(context)!;
    final overlapMessage = [
      activeCoin != null && activeCoin.isAfter(now)
          ? l10n.rewardUnlockRedeemExtendNotice(projectedEnd.toLocal())
          : l10n.rewardUnlockRedeemExpiryNotice(projectedEnd.toLocal()),
      // The single benefits it moves past its time.
      ..._projectionLines(now).skip(1),
    ].join('\n\n');
    final period = coinUnlockDurationLabel(l10n, _duration);
    final amount = l10n.coinAmount(price);
    final auth = context.read<GoogleAuthService>();
    // Busy from before the dialog: a second activation in the same
    // frame must not stack a second confirmation for the same
    // exchange, and the choice is frozen while it waits.
    setState(() => _redeemBusy = true);
    _confirmOpen = true;
    var answered = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        // 低い画面でも、何を・どの期間・何コインで交換するかの文が読める
        // （既定だと本文が先に潰れ、題とボタンだけになった）。
        scrollable: true,
        title: Text(t['redeem']),
        // 期間と数＋単位は途中で行を変えない（「55000코」「인」と切れた）。
        content: keepTogetherWords(
          '${t['fullPremium']} · $period · $amount\n\n$overlapMessage',
          keep: [period, amount],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (answered) return;
              answered = true;
              Navigator.pop(ctx, false);
            },
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () {
              if (answered) return;
              answered = true;
              Navigator.pop(ctx, true);
            },
            child: messageText(t['redeem']),
          ),
        ],
      ),
    );
    _confirmOpen = false;
    if (confirmed != true ||
        !mounted ||
        context.read<GoogleAuthService>().account?.id != accountId) {
      if (mounted) setState(() => _redeemBusy = false);
      return;
    }
    setState(() {
      _redeemInFlight = true;
      _rememberCombination(accountId, const [
        CoinUnlockTarget.fullPremium,
      ], chosenDuration);
    });
    try {
      final result = await const CoinRedemptionAttemptStore().redeem(
        api: api,
        accountId: accountId,
        serverPriceVersion: priceVersion,
        months: months,
        stillSignedIn: () => auth.account?.id == accountId,
      );
      if (!mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      if (result['redeemed'] == true) {
        final done = _redeemedText(result, t['redemptionSuccess']);
        // The earn tab shows the same wallet: tell it the balance moved.
        opalWalletRevision.value++;
        await _loadWallet(accountId);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: messageText(done)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  t['redemptionUncertain'],
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _redeemBusy = false;
          _redeemInFlight = false;
        });
      }
    }
  }

  /// Flexible Full Premium period: always fetch a fresh server quote at tap.
  /// This shares the legacy idempotency store and server entitlement model.
  Future<void> _redeemFlexibleFullPremium() async {
    if (_redeemBusy ||
        _selected.length != 1 ||
        !_selected.contains(CoinUnlockTarget.fullPremium) ||
        !_fullPremiumDurationAvailable) {
      return;
    }
    final accountId = context.read<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    if (accountId == null ||
        api == null ||
        context.read<PremiumService>().hasVerifiedPlayPremium) {
      return;
    }
    final currentDuration = _duration;
    final unit = currentDuration.unit.name;
    final quantity = currentDuration.amount;
    final reference = CoinBenefitPriceCatalog.cost(
      CoinUnlockTarget.fullPremium,
      currentDuration,
    );
    setState(() => _redeemBusy = true);
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    try {
      final quote = await api.flexiblePremiumCoinQuote(
        duration: unit,
        quantity: quantity,
      );
      if (!mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      final amount = quote['priceCoins'];
      final version = quote['priceVersion'];
      final balance = _rewardState?['balanceCoins'];
      if (quote['enabled'] != true ||
          amount is! int ||
          amount != reference ||
          quote['catalogPriceCoins'] != amount ||
          version != CoinBenefitPriceCatalog.version ||
          balance is! int ||
          balance < amount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: messageText(t['redemptionUncertain'])),
        );
        return;
      }
      final period = coinUnlockDurationLabel(l10n, currentDuration);
      final cost = l10n.coinAmount(amount);
      final now = DateTime.now();
      final last = context.read<PremiumService>().activeCoinPremiumExpiry;
      final projected = _projection(now).bought.first.end;
      // The single benefits (All Ads included) it moves past its time,
      // explained the same way as the monthly/annual confirmation.
      final overlapMessage = [
        last != null && last.isAfter(now)
            ? l10n.rewardUnlockRedeemExtendNotice(projected.toLocal())
            : l10n.rewardUnlockRedeemExpiryNotice(projected.toLocal()),
        ..._projectionLines(now).skip(1),
      ].join('\n\n');
      _confirmOpen = true;
      var answered = false;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(t['redeem']),
          content: keepTogetherWords(
            '${t['fullPremium']} · $period · $cost\n\n$overlapMessage',
            keep: [period, cost],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(dialog, false);
              },
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(dialog, true);
              },
              child: messageText(t['redeem']),
            ),
          ],
        ),
      );
      _confirmOpen = false;
      if (confirmed != true ||
          !mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      setState(() {
        _redeemInFlight = true;
        _rememberCombination(accountId, const [
          CoinUnlockTarget.fullPremium,
        ], currentDuration);
      });
      final auth = context.read<GoogleAuthService>();
      final response = await const CoinRedemptionAttemptStore().redeem(
        api: api,
        accountId: accountId,
        serverPriceVersion: version,
        duration: unit,
        quantity: quantity,
        stillSignedIn: () => auth.account?.id == accountId,
      );
      if (!mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      if (response['redeemed'] == true) {
        // Show the expiry the server granted, like the other exchanges.
        final done = _redeemedText(response, t['redemptionSuccess']);
        opalWalletRevision.value++;
        await _loadWallet(accountId);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: messageText(done)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  t['redemptionUncertain'],
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _redeemBusy = false;
          _redeemInFlight = false;
        });
      }
    }
  }

  Future<void> _redeemSelectedBenefits() async {
    if (_redeemBusy || !_canRedeemSelectedBenefits) {
      return;
    }
    final accountId = context.read<GoogleAuthService>().account?.id;
    final api = context.read<CommunityService>().api;
    final premium = context.read<PremiumService>();
    // During Opal Premium the benefits start when it ends; Google Play
    // Premium already includes them.
    if (accountId == null || api == null || premium.hasVerifiedPlayPremium) {
      return;
    }
    final chosen = Set<CoinUnlockTarget>.of(_selected);
    final targets = CoinUnlockTarget.values
        .where((target) => _selected.contains(target))
        .map((target) => target.name)
        .toList(growable: false);
    final selectedDuration = _duration;
    final duration = selectedDuration.unit.name;
    final count = selectedDuration.amount;
    final expected = _selected.fold<int>(
      0,
      (sum, target) =>
          sum + CoinBenefitPriceCatalog.cost(target, selectedDuration),
    );
    if (expected <= 0) return;
    final labels = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    setState(() => _redeemBusy = true);
    try {
      // Server quote is the only authority for price and activation.
      final quote = await api.selectedBenefitCoinQuote(
        targets: targets,
        duration: duration,
        quantity: count,
      );
      if (!mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      final price = quote['priceCoins'];
      final version = quote['priceVersion'];
      final wallet = _rewardState?['balanceCoins'];
      if (quote['enabled'] != true ||
          price is! int ||
          price != expected ||
          quote['catalogPriceCoins'] != price ||
          version != CoinBenefitPriceCatalog.version ||
          wallet is! int ||
          wallet < price) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: messageText(labels['redemptionUncertain'])),
        );
        return;
      }
      final period = coinUnlockDurationLabel(l10n, selectedDuration);
      final amount = l10n.coinAmount(price);
      // When each one runs (and which running ones move past it).
      final selectedLabels = _projectionLines(DateTime.now()).join('\n');
      _confirmOpen = true;
      var answered = false;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(labels['redeem']),
          content: keepTogetherWords(
            '$selectedLabels\n\n$period · $amount',
            keep: [period, amount],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(dialog, false);
              },
              child: Text(MaterialLocalizations.of(dialog).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(dialog, true);
              },
              child: messageText(labels['redeem']),
            ),
          ],
        ),
      );
      _confirmOpen = false;
      if (confirm != true ||
          !mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      setState(() {
        _redeemInFlight = true;
        _rememberCombination(accountId, chosen, selectedDuration);
      });
      final auth = context.read<GoogleAuthService>();
      final result = await const IndividualCoinRedemptionAttemptStore().redeem(
        api: api,
        accountId: accountId,
        targets: targets,
        duration: duration,
        quantity: count,
        serverPriceVersion: version,
        stillSignedIn: () => auth.account?.id == accountId,
      );
      if (!mounted ||
          context.read<GoogleAuthService>().account?.id != accountId) {
        return;
      }
      if (result['redeemed'] == true) {
        final done = _redeemedText(result, labels['redemptionSuccess']);
        opalWalletRevision.value++;
        await _loadWallet(accountId);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: messageText(done)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: messageText(
              tooManyActionsText(appLocalizationsOf(context), error) ??
                  labels['redemptionUncertain'],
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _redeemBusy = false;
          _redeemInFlight = false;
        });
      }
    }
  }

  @override
  void dispose() {
    // Leaving the screen with something chosen keeps it as the last
    // combination.
    _rememberChoice();
    WidgetsBinding.instance.removeObserver(this);
    _tabs?.removeListener(_onTabChanged);
    _authService?.removeListener(_onAccountChanged);
    opalWalletRevision.removeListener(_onWalletCredited);
    _restoreFocus.dispose();
    _scroll.dispose();
    _durationFocus.dispose();
    super.dispose();
  }

  /// A coupon or a present credited opals from the app bar: show the new
  /// server balance.
  void _onWalletCredited() {
    final id = _authService?.account?.id;
    if (id != null && mounted) _loadWallet(id);
  }

  // The community post quota is not redeemable with opals
  // (CoinUnlockTarget.isRedeemableNow), so it is not listed.
  static const _standardTargets = <CoinUnlockTarget>[
    CoinUnlockTarget.endCardEdit,
    CoinUnlockTarget.watermark,
    CoinUnlockTarget.toneCurve,
    CoinUnlockTarget.levelAdjustment,
    CoinUnlockTarget.unlimitedDuration,
    CoinUnlockTarget.customAutomation,
  ];
  static const _placementTargets = <CoinUnlockTarget>[
    CoinUnlockTarget.projectListAds,
    CoinUnlockTarget.canvasAds,
    CoinUnlockTarget.timelineAds,
    CoinUnlockTarget.processingAds,
  ];
  static const _bundles = <CoinUnlockTarget>[CoinUnlockTarget.allAds];

  /// Every benefit listed on the tab, in the order of the list.
  static const _offeredTargets = <CoinUnlockTarget>[
    CoinUnlockTarget.fullPremium,
    ..._standardTargets,
    ..._placementTargets,
    ..._bundles,
  ];

  CoinUnlockQuote? _quote() {
    if (_selected.isEmpty) return null;
    try {
      final quote = const CoinUnlockQuoteCalculator().calculate(
        selections: [
          for (final target in _selected) CoinUnlockSelection(target: target),
        ],
        duration: _duration,
        prices: widget.priceCatalog,
        priceVersion: 'server-pending',
        fullPremiumMinimumCoins: widget.fullPremiumMinimumCoins,
      );
      // Use the catalog total when the injected unit prices cannot represent
      // annual pricing.
      final finalTotal = _selected.fold<int>(
        0,
        (sum, target) => sum + CoinBenefitPriceCatalog.cost(target, _duration),
      );
      if (quote.requiredCoins != finalTotal) return null;
      return quote;
    } on StateError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  void _toggle(CoinUnlockTarget target) {
    if (_redeemBusy) return;
    setState(() {
      if (!_selected.add(target)) {
        _selected.remove(target);
        return;
      }
      // Preserve multi-selection even when rights overlap. The review dialog
      // explains overlap/queueing; unsupported combinations cannot debit coins.
      // The server, not this widget, remains the sole owner of entitlements.
    });
  }

  /// The running entitlements in the server state: end and month day.
  Map<CoinUnlockTarget, ({DateTime end, int? anchor})> _activeSpans(
    DateTime now,
  ) {
    final spans = <CoinUnlockTarget, ({DateTime end, int? anchor})>{};
    for (final raw in (_rewardState?['entitlements'] as List? ?? const [])) {
      if (raw is! Map ||
          raw['status'] != 'active' ||
          raw['feature'] is! String ||
          raw['expiresAtEpochMs'] is! num) {
        continue;
      }
      final target = CoinUnlockTarget.values
          .where((value) => value.name == raw['feature'])
          .firstOrNull;
      if (target == null) continue;
      final end = DateTime.fromMillisecondsSinceEpoch(
        (raw['expiresAtEpochMs'] as num).toInt(),
      );
      if (!end.isAfter(now)) continue;
      final anchor = raw['monthAnchorDay'];
      spans[target] = (end: end, anchor: anchor is int ? anchor : null);
    }
    return spans;
  }

  static const _individualTargets = <CoinUnlockTarget>[
    CoinUnlockTarget.endCardEdit,
    CoinUnlockTarget.watermark,
    CoinUnlockTarget.toneCurve,
    CoinUnlockTarget.levelAdjustment,
    CoinUnlockTarget.unlimitedDuration,
    CoinUnlockTarget.customAutomation,
    ..._placementTargets,
    CoinUnlockTarget.allAds,
  ];

  /// What the server does with the chosen items (the same rule as
  /// backend/src/lib/entitlementSchedule.ts, the owner's decision of
  /// 2026-12-01): each one starts when what covers it ends (Opal Premium
  /// covers every single benefit, All Ads the four ad places), more of a
  /// running one is added to its end, and the running ones it covers keep
  /// the time they had left past it.
  ({
    List<({CoinUnlockTarget target, DateTime start, DateTime end})> bought,
    List<({CoinUnlockTarget target, DateTime before, DateTime after})> moved,
  })
  _projection(DateTime now) {
    final spans = _activeSpans(now);
    final coinUntil = context.read<PremiumService>().activeCoinPremiumExpiry;
    final premiumEnd = spans[CoinUnlockTarget.fullPremium]?.end ?? coinUntil;
    final bought =
        <({CoinUnlockTarget target, DateTime start, DateTime end})>[];
    final moved =
        <({CoinUnlockTarget target, DateTime before, DateTime after})>[];
    for (final target in CoinUnlockTarget.values) {
      if (!_selected.contains(target)) continue;
      final current = spans[target];
      final covering = <DateTime?>[
        if (target != CoinUnlockTarget.fullPremium) premiumEnd,
        if (_placementTargets.contains(target))
          spans[CoinUnlockTarget.allAds]?.end,
      ];
      var start = now;
      if (current != null && current.end.isAfter(start)) start = current.end;
      for (final end in covering) {
        if (end != null && end.isAfter(start)) start = end;
      }
      final continues = current != null && start == current.end;
      final end = _duration.previewExpiry(
        start,
        anchorDay: continues ? current.anchor : null,
        utcOffsetMinutes: redemptionUtcOffsetMinutes(),
      );
      bought.add((target: target, start: start, end: end));
      final covered = target == CoinUnlockTarget.fullPremium
          ? _individualTargets
          : target == CoinUnlockTarget.allAds
          ? _placementTargets
          : const <CoinUnlockTarget>[];
      final gained = end.difference(start);
      for (final other in covered) {
        final span = spans[other];
        if (span == null || !span.end.isAfter(start)) continue;
        moved.add((
          target: other,
          before: span.end,
          after: span.end.add(gained),
        ));
      }
    }
    return (bought: bought, moved: moved);
  }

  /// The lines saying when each chosen item runs and which running ones
  /// move past it.
  List<String> _projectionLines(DateTime now) {
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    final projection = _projection(now);
    return [
      for (final item in projection.bought)
        item.start.isAfter(now.add(const Duration(minutes: 1)))
            ? l10n.rewardUnlockReviewItemStartsAfter(
                t[item.target.name],
                item.start.toLocal(),
                item.end.toLocal(),
              )
            : l10n.rewardUnlockReviewItem(
                t[item.target.name],
                item.end.toLocal(),
              ),
      for (final item in projection.moved)
        l10n.rewardUnlockReviewItemMoved(
          t[item.target.name],
          item.before.toLocal(),
          item.after.toLocal(),
        ),
    ];
  }

  /// Why the chosen items cannot be exchanged as they are, or null.
  String? _selectionRefusal() {
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    final premium = context.read<PremiumService>();
    if (_selected.isEmpty) return null;
    if (premium.hasVerifiedPlayPremium) {
      return l10n.rewardUnlockReviewIncludedInPlay;
    }
    if (_selected.contains(CoinUnlockTarget.fullPremium) &&
        _selected.length > 1) {
      return l10n.rewardUnlockReviewSelectionTogether(t['fullPremium']);
    }
    if (_selected.contains(CoinUnlockTarget.allAds) &&
        _placementTargets.any(_selected.contains)) {
      return l10n.rewardUnlockReviewSelectionTogether(t['allAds']);
    }
    return null;
  }

  /// Review *all* chosen items before any purchase: when each one starts and
  /// ends, and which running ones move past it. The server decides the
  /// actual times when exchanging.
  Future<void> _reviewSelections() async {
    if (_selected.isEmpty || _reviewOpen) return;
    // During Play Premium the redeem button itself opens the review
    // (that path is not busy yet); while a quote or debit runs, the
    // review must not open under the coming confirmation.
    if (_redeemBusy) return;
    _reviewOpen = true;
    try {
      await _reviewSelectionsOnce();
    } finally {
      _reviewOpen = false;
    }
  }

  Future<void> _reviewSelectionsOnce() async {
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    final premium = context.read<PremiumService>();
    final now = DateTime.now();
    final paidUntil = premium.hasVerifiedPlayPremium
        ? premium.verifiedExpiryDate
        : null;
    final coinUntil = premium.activeCoinPremiumExpiry;
    final hasPlay = premium.hasVerifiedPlayPremium;
    final projection = _projection(now);
    final lines = <String>[];

    if (hasPlay) {
      lines.add(
        paidUntil != null
            ? l10n.rewardUnlockReviewPlayPremiumUntil(paidUntil.toLocal())
            : l10n.rewardUnlockReviewPlayPremiumUnknown,
      );
    } else if (coinUntil != null && coinUntil.isAfter(now)) {
      lines.add(l10n.rewardUnlockReviewCoinPremiumUntil(coinUntil.toLocal()));
    }
    final refusal = _selectionRefusal();
    if (refusal != null) lines.add(refusal);
    if (_selected.contains(CoinUnlockTarget.fullPremium) &&
        projection.moved.isNotEmpty) {
      lines.add(l10n.rewardUnlockReviewFullIncludes(t['fullPremium']));
    } else if (_selected.contains(CoinUnlockTarget.allAds) &&
        projection.moved.isNotEmpty) {
      lines.add(l10n.rewardUnlockReviewAdsOverlap(t['allAds']));
    }
    lines.addAll(_projectionLines(now));
    final referenceTotal = _selected.fold<int>(
      0,
      (sum, target) => sum + CoinBenefitPriceCatalog.cost(target, _duration),
    );
    final total = l10n.coinAmount(referenceTotal);
    lines.add(l10n.rewardUnlockReviewFixedTotal(total));
    if (!mounted) return;
    var answered = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.rewardUnlockReviewTitle),
        content: keepTogetherWords(lines.join('\n\n'), keep: [total]),
        actions: [
          FilledButton(
            key: const Key('rewardOverlapReviewClose'),
            onPressed: () {
              if (answered) return;
              answered = true;
              Navigator.pop(ctx);
            },
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
  }

  /// What the server says an exchange gave: when each item runs.
  String _redeemedText(Map<String, dynamic> result, String done) {
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final ends = <String, int>{};
    final starts = <String, int>{};
    if (result['expiresAtByTarget'] is Map) {
      for (final e in (result['expiresAtByTarget'] as Map).entries) {
        if (e.key is String && e.value is int) {
          ends[e.key as String] = e.value as int;
        }
      }
      if (result['activeSinceByTarget'] is Map) {
        for (final e in (result['activeSinceByTarget'] as Map).entries) {
          if (e.key is String && e.value is int) {
            starts[e.key as String] = e.value as int;
          }
        }
      }
    } else if (result['expiresAtEpochMs'] is int) {
      ends['fullPremium'] = result['expiresAtEpochMs'] as int;
      if (result['activeSinceEpochMs'] is int) {
        starts['fullPremium'] = result['activeSinceEpochMs'] as int;
      }
    }
    // Benefits the bought time pushed back (a tone-curve period covered
    // by Full Premium, say) moved too: name their new ends as well, or
    // the completion text hides that the exchange lengthened them.
    if (result['movedByTarget'] is Map) {
      for (final e in (result['movedByTarget'] as Map).entries) {
        if (e.key is String && e.value is num) {
          final movedEnd = (e.value as num).toInt();
          final known = ends[e.key as String];
          if (known == null || movedEnd > known) {
            ends[e.key as String] = movedEnd;
          }
        }
      }
    }
    final lines = [done];
    for (final e in ends.entries) {
      final end = DateTime.fromMillisecondsSinceEpoch(e.value);
      final since = starts[e.key];
      final start = since == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(since);
      lines.add(
        start != null && start.isAfter(now.add(const Duration(minutes: 1)))
            ? l10n.rewardUnlockRedeemedStartsAt(t[e.key], start, end)
            : l10n.rewardUnlockRedeemedUntil(t[e.key], end),
      );
    }
    return lines.join('\n');
  }

  Future<void> _chooseDuration(RewardUnlockLabels t) async {
    if (_durationSheetOpen || _redeemBusy) return;
    _durationSheetOpen = true;
    try {
      await _chooseDurationOnce(t);
    } finally {
      _durationSheetOpen = false;
    }
  }

  Future<void> _chooseDurationOnce(RewardUnlockLabels t) async {
    final l10n = AppLocalizations.of(context)!;
    final groups = <(String, List<CoinUnlockDuration>)>[
      (
        t['hour'],
        [
          for (var i = 1; i <= 24; i++)
            CoinUnlockDuration(i, CoinDurationUnit.hour),
        ],
      ),
      (
        t['day'],
        [
          for (var i = 1; i <= 6; i++)
            CoinUnlockDuration(i, CoinDurationUnit.day),
        ],
      ),
      (
        t['week'],
        [
          for (var i = 1; i <= 3; i++)
            CoinUnlockDuration(i, CoinDurationUnit.week),
        ],
      ),
      (
        t['month'],
        [
          for (var i = 1; i <= 120; i++)
            CoinUnlockDuration(i, CoinDurationUnit.month),
        ],
      ),
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.75,
            child: ListView(
              children: [
                // アプリ共通の詰めたつまみ（シートの既定のつまみは上下48px）。
                const DragHandleBar(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: messageText(
                    t['chooseDuration'],
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                for (final (label, options) in groups)
                  ExpansionTile(
                    title: Text(label),
                    // Keep all duration categories accessible without scrolling past
                    // 24 hourly choices on small phones.
                    initiallyExpanded: false,
                    children: [
                      for (final option in options)
                        // 選んでいる期間は、印だけでなく読み上げにも伝える。
                        Semantics(
                          selected:
                              _duration.unit == option.unit &&
                              _duration.amount == option.amount,
                          child: ListTile(
                            key: ValueKey(
                              'rewardDuration_${option.unit.name}_${option.amount}',
                            ),
                            title: Text(coinUnlockDurationLabel(l10n, option)),
                            trailing:
                                _duration.unit == option.unit &&
                                    _duration.amount == option.amount
                                ? Icon(
                                    Icons.check,
                                    color: AccentTextTheme.of(sheetContext),
                                  )
                                : null,
                            onTap: () {
                              if (_durationSheetOpen == false) return;
                              _durationSheetOpen = false;
                              _setDuration(option);
                              Navigator.of(sheetContext).pop();
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _targetTile(
    BuildContext context,
    RewardUnlockLabels t,
    CoinUnlockTarget target,
  ) {
    final enabled = target.isRedeemableNow;
    final selected = _selected.contains(target);
    final rate = widget.priceCatalog[target];
    int? officialPrice;
    try {
      if (enabled && rate != null) {
        final quoted = rate.cost(_duration);
        // A stale server price must not silently replace the owner-final
        // tariff. A mismatch shows the fixed catalog price instead.
        if (quoted == CoinBenefitPriceCatalog.cost(target, _duration)) {
          officialPrice = quoted;
        }
      }
    } on StateError {
      officialPrice = null;
    }
    final verifiedPremiumQuote = _selectedFullPremiumQuote;
    if (target == CoinUnlockTarget.fullPremium &&
        verifiedPremiumQuote?['enabled'] == true &&
        verifiedPremiumQuote?['priceCoins'] ==
            CoinBenefitPriceCatalog.cost(target, _duration) &&
        verifiedPremiumQuote?['priceVersion'] ==
            CoinBenefitPriceCatalog.version) {
      officialPrice = verifiedPremiumQuote!['priceCoins'] as int;
    }
    final referencePrice = enabled
        ? CoinBenefitPriceCatalog.cost(target, _duration)
        : null;
    final availableInApp = target == CoinUnlockTarget.fullPremium
        ? _fullPremiumDurationAvailable
        : _individualRedemptionAvailable;
    final hasSubscription = context.read<PremiumService>().hasPurchasedPremium;
    final l10n = AppLocalizations.of(context)!;
    // The row sits on the sheet (the menu background): its text takes the
    // sheet's text colour, not the paper's.
    final theme = menuSurfaceThemeData(context);
    final bodySmall = theme.textTheme.bodySmall;
    final Widget price;
    if (!enabled) {
      price = messageText(t['notReady'], style: bodySmall);
    } else if (officialPrice != null) {
      price = Text(l10n.coinAmount(officialPrice), style: bodySmall);
    } else if (availableInApp) {
      price = Text(l10n.coinAmount(referencePrice!), style: bodySmall);
    } else {
      // 数＋単位は途中で行を変えない（「…・70コ」「イン」と切れた）。
      // どの特典もまだ交換できないとき（ログイン前・サーバーにつながらない）
      // は、確定価格の注記を一覧の上に1回だけ出し、行には数だけを書く
      // （全部の行に同じ注記が並び、数が読みにくかった）。
      final amount = l10n.coinAmount(referencePrice!);
      price = keepTogetherWords(
        '${_redemptionClosed ? '' : '${l10n.rewardUnlockFixedPrice} · '}'
        '$amount'
        '${hasSubscription ? ' · ${t['activePremium']}' : ''}',
        keep: [amount],
        style: bodySmall,
      );
    }
    // CheckboxListTileと同じ並び（先頭のチェックボックス・題・価格・右端の
    // 印）。ただし、題か価格の語がチェックボックスの右に収まらない大きな
    // 文字では、チェックボックスを上の行へ回して題と価格に行の幅いっぱいを
    // 使わせる（CheckboxListTileは題の列をチェックボックスの右に固定する
    // ので、文字2倍のフランス語・スペイン語で「personnalisée|s」
    // 「Publication|s」と単語の途中で切れた）。
    final tileTheme = theme.listTileTheme;
    var priceStyle =
        tileTheme.subtitleTextStyle ??
        theme.textTheme.bodyMedium!.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
    if (isPcDensityContext(context)) {
      priceStyle = priceStyle.copyWith(fontSize: 12, height: 1.35);
    }
    if (!enabled) priceStyle = priceStyle.copyWith(color: theme.disabledColor);
    return MergeSemantics(
      child: ListTile(
        key: ValueKey('rewardFeature_${target.name}'),
        enabled: enabled,
        onTap: enabled ? () => _toggle(target) : null,
        // 題と価格の2行の行（CheckboxListTileの2行の行と同じ高さ）。
        minTileHeight: isPcDensityContext(context) ? 52 : 72,
        // 面の中の行。チェックボックス（押せる所40px、印18px）の印が面の
        // 字の始まり（16px）の近くに来るよう、左は4pxだけ空ける。
        contentPadding: const EdgeInsetsDirectional.only(start: 4, end: 8),
        title: ActionBesideOrBelow(
          actionFirst: true,
          gap: 16,
          spacing: 4,
          action: ExcludeFocus(
            child: Checkbox(
              value: selected,
              onChanged: enabled ? (_) => _toggle(target) : null,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          text: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            // ListTileの題と2行目の間と同じくらい空ける。
            spacing: 4,
            children: [
              // 名前の中の数と単位（「1作品」「1개」「1篇」「2時間」）と、
              // 日本語・韓国語の語は途中で行を変えない。
              keepTogetherWords(
                t[target.name],
                keep: const [],
                japaneseWords:
                    Localizations.localeOf(context).languageCode == 'ja',
              ),
              DefaultTextStyle(style: priceStyle, child: price),
            ],
          ),
        ),
        trailing: !enabled
            ? Tooltip(
                message: t['notReady'],
                child: Icon(
                  Icons.lock_clock_outlined,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            : target == CoinUnlockTarget.fullPremium && _fullBundleBadge()
            ? Chip(label: Text(t['bestValue']))
            : null,
      ),
    );
  }

  bool _fullBundleBadge() {
    final targets = [..._standardTargets, ..._placementTargets];
    try {
      return const CoinUnlockQuoteCalculator().isFullPremiumBestValue(
        duration: _duration,
        prices: widget.priceCatalog,
        comparisonTargets: targets,
        fullPremiumMinimumCoins: widget.fullPremiumMinimumCoins ?? 0,
      );
    } on StateError {
      return false;
    }
  }

  /// オパールの残高の欄。残高（無ければ読み込み中・ログインの案内・
  /// 読み込めなかった知らせの文）を印と並べ、
  /// その下に取引履歴・残高の更新（ログインしていなければ連携のボタン）を
  /// 置く。以前は残高が本文の1行で、更新・履歴のボタンが画面の別の所に
  /// 散っていた。ボタンの印は残高の印と同じ左の端にそろえる（文字の
  /// ボタンは中に左12pxの余白を持つので、欄の左の余白をそのぶん減らす）。
  Widget _walletCard(
    BuildContext context,
    RewardUnlockLabels t,
    AppLocalizations l10n, {
    required bool earn,
  }) {
    // The wallet is a sheet (the menu background).
    final theme = menuSurfaceThemeData(context);
    final balance = _rewardState?['balanceCoins'];
    return GroupedSheet(
      key: const Key('rewardWalletCard'),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 残高は数＋単位（「60,000オパール」）だけで何の数か分かるので、
              // 前に通貨の印を置かない（読み取ることの無い飾りだった）。
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                // 残高の数＋単位は1行に収め、入りきらなければ字を縮める
                // （合計の欄と同じ。大きな文字で「60,000歐 / 泊」と単位の
                // 途中で切れないように）。
                child: balance is int
                    ? Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.coinAmount(balance),
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                      )
                    // 読み込めなかったときは知らせの印を付け、下の「残高を
                    // 更新」でもう一度読み込める（以前は「画面を開き直して
                    // ください」と、すぐ下にあるボタンと違う道を案内していた）。
                    : !_walletLoading && _lastAccountId != null
                    ? DefaultTextStyle.merge(
                        style: theme.textTheme.bodyMedium,
                        child: IconNotice.caution(
                          t['balanceLoadFailed'],
                          key: const Key('rewardWalletLoadFailed'),
                        ),
                      )
                    : messageText(
                        _walletLoading
                            ? t['loading']
                            : earn
                            ? t['earnSignIn']
                            : t['balanceSignIn'],
                        style: theme.textTheme.bodyMedium,
                      ),
              ),
              const SizedBox(height: 8),
              if (_lastAccountId != null)
                // Coupon codes and the operator's presents credit this
                // wallet, so their entries follow the wallet's own actions.
                OpalGiftActions(
                  leading: [
                    if (!earn && _rewardState != null)
                      TextButton.icon(
                        key: const Key('coinHistoryButton'),
                        icon: const Icon(Icons.receipt_long_outlined),
                        onPressed: _showCoinHistory,
                        // くらむぼんの字は行の外へはみ出すので、以前と同じく
                        // 上下に4px取る（大きな文字でボタンの外へ出た）。
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: messageText(t['coinHistory']),
                        ),
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.refresh),
                      onPressed: !_walletLoading
                          ? () => _loadWallet(_lastAccountId!)
                          : null,
                      label: messageText(t['rewardRefresh']),
                    ),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(12, 4, 0, 8),
                  child: RewardsSignInButton(),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Opens the tab of the Opals screen where Opals are earned ([tab]: 0 for
  /// the missions, 1 for the ads), or that page ([route]) when this screen is
  /// shown on its own.
  void _showEarning(int tab, String route) {
    final tabs = DefaultTabController.maybeOf(context);
    if (widget.embedded && tabs != null) {
      tabs.animateTo(tab);
    } else {
      _pushOnce(route);
    }
  }

  Future<void> _pushOnce(String route) async {
    if (_pushOpen) return;
    _pushOpen = true;
    try {
      await context.push(route);
    } finally {
      _pushOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = RewardUnlockLabels.of(context);
    final l10n = AppLocalizations.of(context)!;
    final quote = _quote();
    final referenceTotal = _selected.fold<int>(
      0,
      (sum, target) => sum + CoinBenefitPriceCatalog.cost(target, _duration),
    );
    final premium = context.watch<PremiumService>();
    final fullPremiumSelected =
        _selected.length == 1 &&
        _selected.contains(CoinUnlockTarget.fullPremium);
    final fullPremiumQuote = _selectedFullPremiumQuote;
    final serverPrice =
        fullPremiumSelected &&
            fullPremiumQuote?['enabled'] == true &&
            fullPremiumQuote?['priceCoins'] ==
                CoinBenefitPriceCatalog.cost(
                  CoinUnlockTarget.fullPremium,
                  _duration,
                ) &&
            fullPremiumQuote?['priceVersion'] == CoinBenefitPriceCatalog.version
        ? fullPremiumQuote!['priceCoins'] as int
        : null;
    final balance = _rewardState?['balanceCoins'];
    // During Opal Premium a single benefit starts when it ends; Google Play
    // Premium already includes them.
    final individualOffer =
        _canRedeemSelectedBenefits && !premium.hasVerifiedPlayPremium;
    final fullPremiumOffer =
        fullPremiumSelected &&
        _fullPremiumDurationAvailable &&
        !premium.hasVerifiedPlayPremium;
    final canRedeem =
        !_redeemBusy &&
        balance is int &&
        balance >= (serverPrice ?? referenceTotal);
    // What the balance lacks for the chosen benefits, when that is the only
    // thing keeping them from being redeemed.
    final opalsShort =
        balance is int &&
            _selected.isNotEmpty &&
            (individualOffer || fullPremiumOffer)
        ? (serverPrice ?? referenceTotal) - balance
        : 0;
    final rewardCoins = _rewardState?['rewardedCoinsPerCompletion'];
    final rewardDailyLimit = _rewardState?['rewardedDailyLimit'];
    final rewardDailyRemaining = _rewardState?['rewardedDailyRemaining'];
    final rewardCapReached =
        rewardDailyLimit is int &&
        rewardDailyRemaining is int &&
        rewardDailyRemaining <= 0;
    final rewardQuotaLabel = rewardCapReached
        ? t['rewardQuotaReached']
        : rewardDailyLimit is int && rewardDailyRemaining is int
        ? l10n.rewardUnlockRewardQuotaRemaining(rewardDailyRemaining)
        : t['rewardQuotaUncapped'];
    final nav = RewardNavigationLabels.of(context);
    final earn = widget.mode == RewardPageMode.earnCoins;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: FitOrHideTitle(earn ? nav['earn'] : nav['exchange'])),
      body: desktopCentered(
        context,
        ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          children: [
            // 交換のタブの見出しはタブ・画面の名前と同じなので出さない。
            // 広告のタブは、何ができるかの説明を見出しにする。
            if (earn) ...[
              messageText(
                nav['earnDescription'],
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
            ],
            _walletCard(context, t, l10n, earn: earn),
            if (earn && _rewardState?['rewardEarningEnabled'] == true) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('rewardWatchAdButton'),
                icon: _rewardBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.smart_display_outlined),
                onPressed:
                    !_rewardBusy &&
                        !rewardCapReached &&
                        rewardCoins is int &&
                        rewardCoins > 0 &&
                        context.watch<AdvertisingService>().canOfferRewardedAds
                    ? _watchRewardedAd
                    : null,
                label: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    messageText(
                      t['watchRewardedAd'],
                      textAlign: TextAlign.center,
                    ),
                    if (rewardCoins is int && rewardCoins > 0)
                      messageText('+${l10n.coinAmount(rewardCoins)}'),
                    messageText(
                      rewardQuotaLabel,
                      style: Theme.of(context).textTheme.labelSmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: messageText(
                  t['rewardQuotaCaution'],
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            // 広告を止めているのはサーバーが答えたときだけ。読み込み中・
            // ログインしていない・読み込めなかったときは残高の欄がそれぞれの
            // 状態を出す（以前は残高が無いだけで「利用できません」と出て、
            // 広告を配っている間も止まっているように読めた）。
            if (earn &&
                _rewardState != null &&
                _rewardState!['rewardEarningEnabled'] != true)
              Padding(
                key: const Key('rewardEarningPausedNotice'),
                padding: const EdgeInsets.only(top: 16),
                child: IconNotice(
                  nav['earnUnavailable'],
                  icon: Icons.info_outline,
                ),
              ),
            if (!earn) ...[
              const SizedBox(height: 16),
              // The exchange starts with nothing chosen each time it is
              // opened; this chooses the last combination (the benefits and
              // the period) again. Only while that would change the choice.
              if (_canRestoreLastCombination) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const Key('rewardRestoreLastCombination'),
                    focusNode: _restoreFocus,
                    icon: const Icon(Icons.history),
                    onPressed: _restoreLastCombination,
                    // 日本語の語を途中で折らない（狭い幅・大きな文字）。
                    label: messageText(
                      l10n.rewardUnlockRestoreLast,
                      keep: Localizations.localeOf(context).languageCode == 'ja'
                          ? japaneseKeepParts(l10n.rewardUnlockRestoreLast)
                          : const [],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              // Shared duration goes BEFORE the list of checkboxes.
              // 期間は「利用期間」の行に今の値を出し、押すと選ぶシートを開く
              // （以前は見出しの下に差し色の枠のピル「1時間」があり、
              // 主な操作のボタンと同じ重さに見えた）。
              GroupedSheet(
                children: [
                  // 名前と今の値を並べ、名前が語の途中で折れる幅（大きな文字・
                  // 長い言語）では値を名前の下へ回す。
                  InkWell(
                    focusNode: _durationFocus,
                    onTap: () => _chooseDuration(t),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: isPcDensityContext(context) ? 40 : 56,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: GroupedSheet.rowInsetOf(context),
                          vertical: isPcDensityContext(context) ? 6 : 12,
                        ),
                        // 狭い幅・大きな文字では印を外して名前の幅を取る
                        // （SheetRowと同じ決まり）。
                        child: LayoutBuilder(
                          builder: (context, row) => Row(
                            children: [
                              if (row.maxWidth /
                                      MediaQuery.textScalerOf(
                                        context,
                                      ).scale(1) >=
                                  232) ...[
                                Icon(
                                  Icons.schedule,
                                  size: 22,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 16),
                              ],
                              Expanded(
                                child: ActionBesideOrBelow(
                                  text: messageText(
                                    t['duration'],
                                    keepLineStarts: true,
                                    style: localizedHeadingStyle(
                                      context,
                                      const TextStyle(
                                        fontSize: 15,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  action: KeyedSubtree(
                                    key: const Key('rewardDurationButton'),
                                    child: Text(
                                      coinUnlockDurationLabel(l10n, _duration),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              messageText(
                t['chooseBenefits'],
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              messageText(
                l10n.premiumPackHalfPrice,
                // 日本語の語を途中で折らない（文字2倍で「単 / 品合計」）。
                keep: Localizations.localeOf(context).languageCode == 'ja'
                    ? japaneseKeepParts(l10n.premiumPackHalfPrice)
                    : const [],
                style: Theme.of(context).textTheme.titleSmall,
              ),
              messageText(l10n.premiumPackPriceBasis),
              if (_redemptionClosed) ...[
                const SizedBox(height: 4),
                messageText(
                  l10n.rewardUnlockFixedPrice,
                  key: const Key('rewardFixedPriceNote'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // 特典はまとまり（コンプリートパック・機能・広告なし・すべての
              // 広告なし）ごとに1枚の面に並べ、行の間は細い線で区切る
              // （以前は用紙の上に行が並び、まとまりの間だけ線があった）。
              for (final (index, group) in [
                [CoinUnlockTarget.fullPremium],
                _standardTargets,
                _placementTargets,
                _bundles,
              ].indexed) ...[
                if (index > 0) const SizedBox(height: 12),
                GroupedSheet(
                  children: [
                    for (final target in group) _targetTile(context, t, target),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              GroupedSheet(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        messageText(
                          t['total'],
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (_selected.isEmpty)
                          // 特典を選ぶと合計が出ることの説明なので、合計の数の
                          // 見出しの大きな字ではなく本文の書体・大きさで出す
                          // （見出しの字では、長い言語・大きな文字で1つの語が
                          // 欄より広くなり、「conver / sion」「disponibl / es」と
                          // 語の途中で折れた）。韓国語の語も途中で折らない。
                          messageText(
                            t['unavailable'],
                            key: const Key('rewardTotalCoins'),
                            style: Theme.of(context).textTheme.bodyLarge,
                          )
                        else
                          // 合計の数＋単位は1行に収め、入りきらなければ字を
                          // 縮める（大きな文字で「55000コイ」「ン」と単位の
                          // 途中で切れた）。
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                serverPrice != null
                                    ? l10n.coinAmount(serverPrice)
                                    : quote != null
                                    ? l10n.coinAmount(quote.requiredCoins)
                                    : l10n.coinAmount(referenceTotal),
                                key: const Key('rewardTotalCoins'),
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                            ),
                          ),
                        // 確定価格（サーバーの見積もりが無く、まだ交換できない
                        // とき）の注記は注釈なので、見出しの大きな字に混ぜず
                        // 本文の書体の別の行に出す（見出しにつなぐと、長い
                        // 言語・大きな文字で単語の途中で切れた）。
                        // 押せない理由：会員に含まれる・一緒に選べない組み合わせ
                        // ・サーバーにつながらない（以前はどれも「サーバーに接続
                        // すると交換できます」だった）。
                        if (serverPrice == null &&
                            quote == null &&
                            !individualOffer &&
                            !fullPremiumOffer &&
                            _selected.isNotEmpty)
                          messageText(
                            _selectionRefusal() ?? l10n.rewardUnlockFixedPrice,
                            key: const Key('rewardTotalReferenceNote'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const Key('rewardOverlapPreviewButton'),
                          icon: const Icon(Icons.fact_check_outlined),
                          onPressed: _selected.isNotEmpty && !_redeemBusy
                              ? _reviewSelections
                              : null,
                          label: messageText(l10n.rewardUnlockReviewButton),
                        ),
                        const SizedBox(height: 8),
                        // Redeeming needs a server quote. Never claim a
                        // completed redemption without a server ack.
                        OutlinedButton(
                          key: const Key('rewardRedeemButton'),
                          onPressed: canRedeem && fullPremiumOffer
                              ? (serverPrice != null
                                    ? _redeemFullPremium
                                    : _redeemFlexibleFullPremium)
                              : canRedeem && individualOffer
                              ? _redeemSelectedBenefits
                              : null,
                          // While the debit itself runs, the button shows
                          // a spinner and says so, announced as a live
                          // region so it is not only a greyed-out button.
                          child: _redeemInFlight
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Semantics(
                                        liveRegion: true,
                                        child: messageText(t['redeeming']),
                                      ),
                                    ),
                                  ],
                                )
                              : messageText(t['redeem']),
                        ),
                        if (opalsShort > 0) ...[
                          const SizedBox(height: 12),
                          messageText(
                            l10n.rewardUnlockOpalsShort(opalsShort),
                            key: const Key('rewardOpalsShort'),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          ButtonRowOrStack(
                            children: [
                              // Windows版 has no rewarded ads: only the
                              // missions entry is offered there.
                              if (!isWindowsDesktop)
                                TextButton.icon(
                                  key: const Key('rewardOpalsShortEarn'),
                                  icon: const Icon(
                                    Icons.smart_display_outlined,
                                  ),
                                  onPressed: () =>
                                      _showEarning(1, '/earn-coins'),
                                  label: messageText(nav['earnTab']),
                                ),
                              TextButton.icon(
                                key: const Key('rewardOpalsShortMissions'),
                                icon: const Icon(Icons.flag_outlined),
                                onPressed: () =>
                                    _showEarning(0, '/creator-missions'),
                                label: messageText(nav['missions']),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // 「広告を見るとオパールが貯まります」はWindows版では出さない。
              if (!isWindowsDesktop)
                messageText(
                  t['freeOnly'],
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              messageText(
                t['earning'],
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton(
                onPressed: () => _pushOnce('/membership'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(nav['membership']),
              ),
            ],
            if (earn && !widget.embedded)
              OutlinedButton.icon(
                onPressed: () => _pushOnce('/rewards'),
                icon: const Icon(Icons.redeem_outlined),
                label: messageText(nav['exchange']),
              ),
          ],
        ),
      ),
    );
  }
}
