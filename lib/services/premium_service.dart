import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_auth_service.dart';
import 'ms_store_client.dart';
import '../utils/runtime_platform.dart';
import '../utils/tolerant_preferences.dart';

/// プレミアム加入状態・課金処理を管理する。
/// 実際の課金はGoogle Play Billing（in_app_purchase）経由で行い、
/// 購入・復元通知をNIARIMバックエンドからGoogle Play Developer APIで
/// 検証できた場合に限り、購入権限を持つ。
///
/// 最後にサーバーで確かめた契約（Google Playの期間・オパールの権利）は、
/// その期限までこの端末に残し、ネットにつながらない間も使える（所有者の
/// 判断、2026-12-01「期限まで使える…常に最後にネットにつないだ時の最新の
/// 契約情報を端末に保持しておく」）。つながったら確かめ直し、払い戻し・
/// 解約・期限切れが分かればその時点で外す。自分でログアウトしたとき・別の
/// アカウントに替わったときは消す。残すのはサーバーで確かめた結果だけで、
/// 端末で書いた値から権利は作らない。
///
/// 無料版とPremium版を通常どおり区別する。Premiumの権限はGoogle Playで
/// サーバー検証された購入、またはサーバー発行の有効なコイン権限のみ。
/// 日付やビルドフラグによる全ユーザーへの自動無料開放は行わない。
class PremiumService extends ChangeNotifier {
  PremiumService([
    this._store,
    MsStoreClient? msStoreClient,
    this._windowsStoreOverride,
  ]) : _msStore = msStoreClient ?? const MethodChannelMsStoreClient();

  static const checkoutStartFailed = 'Google Playの購入画面を開けませんでした';
  static const checkoutStartFailedMicrosoft = 'Microsoft Storeの購入画面を開けませんでした';

  // Why a purchase could not start or be confirmed. These are identifiers;
  // the screen shows each one as a translated message.
  static const signInRequired = '購入にはログインとサーバー検証が必要です';
  static const storeUnavailable = 'ストアに接続できません';
  static const productUnavailable = '商品情報を取得できませんでした';
  static const verifierUnavailable = '購入検証サーバーが利用できないため購入を開始できません';
  static const purchaseNotConfirmed = '購入をサーバーで検証できません';
  static const noValidPurchase = 'Google Playの有効な購入を確認できませんでした';
  static const verificationFailed = '購入検証に失敗しました。購入を復元して再確認してください';
  static const purchaseFailed = '購入処理に失敗しました';
  static const cancelFailed = '定期購入の解約に失敗しました';

  // ストアに登録するサブスクリプション商品ID
  static const String monthlyProductId = 'niarim_premium_monthly';
  static const String yearlyProductId = 'niarim_premium_yearly';
  static const Set<String> _productIds = {monthlyProductId, yearlyProductId};

  // Billing Clientをサポートしない環境のテストで初期化しないよう遅延生成する。
  final InAppPurchase? _store;
  InAppPurchase get _iap => _store ?? InAppPurchase.instance;

  // Windows版はMicrosoft Store（Windows.Services.Store）で買う。権利は
  // Googleアカウント単位でバックエンドに統一されるので、Androidで
  // 買った契約はWindowsでも、Windowsで買った契約はAndroidでも有効。
  final MsStoreClient _msStore;
  final bool? _windowsStoreOverride;
  bool get _useMsStore =>
      _windowsStoreOverride ?? (_store == null && isWindowsDesktop);

  /// Which store sold the verified subscription now in force
  /// ('googlePlay' or 'microsoftStore'), null when none is.
  String? _premiumSource;
  String? get premiumSource => hasVerifiedPlayPremium ? _premiumSource : null;

  Future<Map<String, dynamic>> Function()? _msStoreAvailability;
  Future<Map<String, dynamic>> Function()? _msStoreTicket;
  Future<Map<String, dynamic>> Function(String storeIdKey)? _msStoreVerifier;
  Future<Map<String, dynamic>> Function()? _serverPremiumFetcher;
  Map<String, String> _msStoreIds = const {};
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isPremium = false;
  // When to check the subscription again with the server (the server's
  // short lease, on this device's clock).
  DateTime? _playVerifiedUntil;
  // End of the paid period on this device's clock (the server's end moved by
  // the difference between the clocks): Premium lasts to here, offline too.
  DateTime? _playEntitledUntil;
  bool? _playAutoRenewing;
  String? _playVerifiedOwner;
  Timer? _playExpiryTimer;
  Timer? _playRefreshTimer;
  Future<Map<String, dynamic>> Function(String, String)? _playVerifier;
  // Checkout preflight: the account-bound obfuscated account id to
  // pass to Billing as applicationUserName ('' from an older backend
  // that does not issue one), or null when checkout must not open.
  Future<String?> Function()? _playPreflight;
  Future<Map<String, dynamic>> Function(String, String)? _playCanceller;
  // The purchase token of the subscription last verified in this session.
  // Memory only, like the purchase flow itself: never written to the
  // device's saved settings (the server keeps only its hash). Cancellation
  // needs it to tell the backend which purchase to cancel.
  String? _verifiedPurchaseToken;
  String? _verifiedPurchaseTokenProductId;
  bool _cancellingPlaySubscription = false;

  Future<bool> Function(String)? _coinRefresher;
  Future<void>? _refreshInFlight;
  String? _refreshOwner;
  Object? _refreshMarker;
  Completer<bool>? _playRefreshCompletion;
  Timer? _coinFeatureExpiryTimer;
  bool _disposed = false;
  var _verificationUnavailable = false;

  bool get isCheckingBenefits => _refreshInFlight != null;
  bool get benefitsVerificationUnavailable => _verificationUnavailable;

  void bindCoinRefresher(Future<bool> Function(String) refresh) {
    _coinRefresher = refresh;
  }

  Future<void> refreshBenefits() {
    final owner = _boundGoogleAuth?.account?.id;
    if (_disposed || owner == null) return Future.value();
    if (_refreshOwner == owner && _refreshInFlight != null) {
      return _refreshInFlight!;
    }
    _refreshOwner = owner;
    final marker = Object();
    _refreshMarker = marker;
    final refresh = Future.microtask(() async {
      try {
        final refreshCoin = _coinRefresher;
        final results = await Future.wait([
          if (refreshCoin != null) refreshCoin(owner),
          if (_useMsStore)
            _refreshMsStore(owner)
          else if (_storeAvailable && _playVerifier != null)
            _refreshVerifiedPlay(),
          // The other store's purchase, unified on the account: an
          // Android purchase premiums Windows and the reverse. Best
          // effort beside this store's own verification.
          if (_serverPremiumFetcher != null) _refreshServerPremium(owner),
        ]).timeout(const Duration(seconds: 8));
        if (identical(_refreshMarker, marker)) {
          _verificationUnavailable = results.contains(false);
        }
      } catch (_) {
        if (identical(_refreshMarker, marker)) {
          _verificationUnavailable = true;
        }
      }
    });
    final operation = refresh.whenComplete(() {
      if (!identical(_refreshMarker, marker) || _disposed) return;
      _refreshMarker = null;
      _refreshInFlight = null;
      _refreshOwner = null;
      notifyListeners();
    });
    _refreshInFlight = operation;
    notifyListeners();
    return operation;
  }

  Future<bool> _refreshVerifiedPlay() async {
    if (_playRefreshCompletion != null) return _playRefreshCompletion!.future;
    final completion = Completer<bool>();
    _playRefreshCompletion = completion;
    try {
      return await Future.wait([
            restorePurchases().then((_) => true),
            completion.future,
          ], eagerError: true)
          .timeout(const Duration(seconds: 7))
          .then((results) => results.every((value) => value));
    } finally {
      if (identical(_playRefreshCompletion, completion)) {
        _playRefreshCompletion = null;
      }
    }
  }

  /// The caller uses the NIARIM authenticated API, never a local purchase flag.
  void bindPlayVerifier(
    Future<Map<String, dynamic>> Function(
      String productId,
      String purchaseToken,
    )
    verify, {
    required Future<String?> Function() canPurchase,
  }) {
    _playVerifier = verify;
    _playPreflight = canPurchase;
    if (_canRestoreSilently && _boundGoogleAuth?.account != null) {
      unawaited(_restorePlayPurchasesSilently());
    }
  }

  /// The in-app cancel button asks the backend to cancel through Google
  /// Play (the owner's decision, 2026-12-05). Bound beside the verifier.
  void bindPlayCanceller(
    Future<Map<String, dynamic>> Function(
      String productId,
      String purchaseToken,
    )
    cancel,
  ) {
    _playCanceller = cancel;
  }

  bool get cancelPending => _cancellingPlaySubscription;

  /// Windows版のMicrosoft Store検証を結ぶ。購入前にバックエンドの
  /// 準備状態（availability）を確認し、購入後はcollections IDキーを
  /// バックエンドで検証してから権利にする（Playと同じ形）。
  void bindMsStore({
    required Future<Map<String, dynamic>> Function() availability,
    required Future<Map<String, dynamic>> Function() ticket,
    required Future<Map<String, dynamic>> Function(String storeIdKey) verify,
  }) {
    _msStoreAvailability = availability;
    _msStoreTicket = ticket;
    _msStoreVerifier = verify;
    if (_useMsStore) {
      unawaited(refreshStoreProducts());
      if (_boundGoogleAuth?.account != null) {
        unawaited(_restorePlayPurchasesSilently());
      }
    }
  }

  /// The unified account premium read (GET /me/premium): whichever
  /// store sold the subscription, the account carries it everywhere.
  void bindServerPremiumRefresher(
    Future<Map<String, dynamic>> Function() fetch,
  ) {
    _serverPremiumFetcher = fetch;
  }

  bool get _canRestoreSilently => _useMsStore
      ? _msStoreVerifier != null
      : _storeAvailable && _playVerifier != null;

  Future<void> _restorePlayPurchasesSilently() async {
    try {
      await restorePurchases();
    } catch (_) {
      // A transient Play outage cannot grant access.
    }
  }

  void _invalidatePlayPremium({bool forget = true}) {
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    _playVerifiedUntil = null;
    _playEntitledUntil = null;
    _playAutoRenewing = null;
    _premiumSource = null;
    _playVerifiedOwner = null;
    _verifiedPurchaseToken = null;
    _verifiedPurchaseTokenProductId = null;
    _verifiedExpiryDate = null;
    // The purchase date/product are one account's record too: leaving them
    // behind showed the previous account's plan after a switch or sign-out.
    _purchaseDate = null;
    _purchasedProductId = null;
    _isPremium = false;
    _savedWrites = _savedWrites.then((_) async {
      // A new verified purchase may have replaced the record meanwhile.
      if (_purchaseDate != null || _purchasedProductId != null) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('premium_purchase_date');
        await prefs.remove('premium_purchase_product_id');
      } catch (_) {
        // The in-memory record is already gone; the saved rights record
        // below is what decides Premium after a restart.
      }
    });
    if (forget) _saveVerified();
    notifyListeners();
  }

  /// A device flag/receipt callback alone cannot prove subscription ownership.
  bool get hasVerifiedPlayPremium {
    final now = DateTime.now();
    return _isPremium &&
        _playEntitledUntil?.isAfter(now) == true &&
        _playVerifiedOwner != null &&
        _playVerifiedOwner == _entitledAccountId;
  }

  /// Whether the verified subscription renews (false once it was cancelled
  /// and runs to its end; null when the server did not say).
  bool? get verifiedAutoRenewing =>
      hasVerifiedPlayPremium ? _playAutoRenewing : null;

  /// A server answer for [productId]. Its times are measured from the
  /// server's own clock when it sends one (`serverTimeEpochMs`), so a phone
  /// clock a few minutes off does not refuse a paid subscription; the lease
  /// is at most 16 minutes long and ends by the paid period's end.
  @visibleForTesting
  static bool isValidPlayVerification(
    Map<String, dynamic> value,
    String productId,
    DateTime now,
  ) {
    final expiry = value['expiresAtEpochMs'];
    final until = value['verifiedUntilEpochMs'];
    final serverTime = value['serverTimeEpochMs'];
    final base = serverTime is int ? serverTime : now.millisecondsSinceEpoch;
    return value['verified'] == true &&
        value['productId'] == productId &&
        expiry is int &&
        until is int &&
        expiry > base &&
        until > base &&
        until <= expiry &&
        until <= base + const Duration(minutes: 16).inMilliseconds;
  }

  void _applyVerifiedPlayPremium(
    Map<String, dynamic> response,
    String ownerId,
  ) {
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    final now = DateTime.now();
    final serverTime = response['serverTimeEpochMs'];
    // How far this device's clock is behind the server's.
    final skew = serverTime is int
        ? serverTime - now.millisecondsSinceEpoch
        : 0;
    final expiryMs = response['expiresAtEpochMs'] as int;
    final untilMs = response['verifiedUntilEpochMs'] as int;
    _verifiedExpiryDate = DateTime.fromMillisecondsSinceEpoch(expiryMs);
    _playEntitledUntil = DateTime.fromMillisecondsSinceEpoch(expiryMs - skew);
    _playVerifiedUntil = DateTime.fromMillisecondsSinceEpoch(untilMs - skew);
    final renewing = response['autoRenewing'];
    _playAutoRenewing = renewing is bool ? renewing : null;
    final source = response['source'];
    _premiumSource = source == 'microsoftStore'
        ? 'microsoftStore'
        : 'googlePlay';
    // The saved record must name this plan, never the previous one; the
    // purchase date belongs to the old plan until setPremium replaces it.
    final product = response['productId'];
    if (product is String && _productIds.contains(product)) {
      if (_purchasedProductId != product) _purchaseDate = null;
      _purchasedProductId = product;
    }
    _playVerifiedOwner = ownerId;
    _isPremium = true;
    _savedAccount = ownerId;
    _schedulePlayTimers(ownerId);
    _saveVerified();
    notifyListeners();
  }

  /// Checks the subscription again when the server's lease runs out (online
  /// it keeps the period up to date: a renewal, a cancellation, a refund),
  /// and ends Premium at the end of the paid period.
  void _schedulePlayTimers(String ownerId) {
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    final now = DateTime.now();
    final lease = _playVerifiedUntil;
    if (lease != null) {
      final wait = lease.difference(now) - const Duration(minutes: 1);
      _playRefreshTimer = Timer(
        wait > const Duration(seconds: 30) ? wait : const Duration(seconds: 30),
        () {
          if (_entitledAccountId == ownerId &&
              _boundGoogleAuth?.account?.id == ownerId) {
            unawaited(_restorePlayPurchasesSilently());
          }
        },
      );
    }
    final end = _playEntitledUntil;
    if (end == null) return;
    final remaining = end.difference(now);
    _playExpiryTimer = Timer(
      remaining > Duration.zero ? remaining : Duration.zero,
      () {
        if (_playVerifiedOwner != ownerId) return;
        // The paid period ended. A renewal is picked up when the server
        // confirms it.
        _invalidatePlayPremium();
        if (_boundGoogleAuth?.account?.id == ownerId) {
          unawaited(_restorePlayPurchasesSilently());
        }
      },
    );
  }

  // Only the authenticated backend may provide coin-purchased Premium.
  // The last verified answer is kept to its end on this device.
  DateTime? _serverCoinPremiumExpiresAt;
  // When the current coin Premium run starts (in the future while it
  // waits behind what covers it); null for runs that already started
  // before starts were recorded.
  DateTime? _serverCoinPremiumStartsAt;
  String? _serverCoinPremiumOwnerId;
  Timer? _coinPremiumExpiryTimer;
  // Single benefits from the server, for one account, each to its end.
  final Map<String, DateTime> _serverCoinBenefitExpiries = {};
  // Start of each benefit's current run, when the server gave one: a
  // benefit bought while a covering one runs waits until that ends,
  // and must not unlock anything before its own start.
  final Map<String, DateTime> _serverCoinBenefitStarts = {};
  String? _serverCoinBenefitOwner;
  GoogleAuthService? _boundGoogleAuth;
  String? _lastGoogleAccountId;

  /// The account whose verified rights apply now: the signed-in account, or,
  /// while no account is signed in but the user did not sign out (offline,
  /// a session that could not be renewed), the account the remembered rights
  /// were verified for.
  String? get _entitledAccountId {
    final auth = _boundGoogleAuth;
    final current = auth?.account?.id;
    if (current != null) return current;
    if (auth == null || auth.signedOutByUser) return null;
    return _savedAccount;
  }

  /// A purchased coin entitlement must not follow the device to another user.
  /// Bind once at app startup even when the rewards screen is never opened.
  void bindGoogleAuth(GoogleAuthService auth) {
    if (identical(_boundGoogleAuth, auth)) return;
    _boundGoogleAuth?.removeListener(_onGoogleAccountChanged);
    _boundGoogleAuth = auth;
    _lastGoogleAccountId = auth.account?.id;
    final current = auth.account?.id;
    if (current != null && _savedAccount != null && current != _savedAccount) {
      // Remembered rights of another account.
      _forgetAllRights();
    }
    auth.addListener(_onGoogleAccountChanged);
    notifyListeners();
  }

  void _onGoogleAccountChanged() {
    final auth = _boundGoogleAuth;
    final current = auth?.account?.id;
    if (current == _lastGoogleAccountId) return;
    _lastGoogleAccountId = current;
    _refreshOwner = null;
    _refreshMarker = null;
    _refreshInFlight = null;
    _verificationUnavailable = false;
    if (current == null) {
      // Signed out by the user: the rights leave with the account. A session
      // lost offline keeps the last verified rights to their end.
      if (auth?.signedOutByUser ?? true) _forgetAllRights();
      notifyListeners();
      return;
    }
    if (_savedAccount != null && current != _savedAccount) {
      _forgetAllRights();
    }
    if (_canRestoreSilently) {
      unawaited(_restorePlayPurchasesSilently());
    }
    notifyListeners();
  }

  void _forgetAllRights() {
    _coinPremiumExpiryTimer?.cancel();
    _serverCoinPremiumExpiresAt = null;
    _serverCoinPremiumStartsAt = null;
    _serverCoinPremiumOwnerId = null;
    _coinFeatureExpiryTimer?.cancel();
    _serverCoinBenefitExpiries.clear();
    _serverCoinBenefitStarts.clear();
    _serverCoinBenefitOwner = null;
    _invalidatePlayPremium(forget: false);
    _savedAccount = null;
    _saveVerified();
  }

  bool get hasCoinPremium {
    final expiresAt = _serverCoinPremiumExpiresAt;
    final now = DateTime.now();
    if (expiresAt == null || !expiresAt.isAfter(now)) return false;
    final startsAt = _serverCoinPremiumStartsAt;
    if (startsAt != null && startsAt.isAfter(now)) return false;
    final account = _entitledAccountId;
    return account != null && _serverCoinPremiumOwnerId == account;
  }

  void _scheduleCoinPremiumTimer() {
    _coinPremiumExpiryTimer?.cancel();
    final expiresAt = _serverCoinPremiumExpiresAt;
    if (expiresAt == null) return;
    final now = DateTime.now();
    final startsAt = _serverCoinPremiumStartsAt;
    // Wake at the start (a waiting run turns on by itself) and at the
    // end (it turns off), whichever comes first.
    final wake = startsAt != null && startsAt.isAfter(now)
        ? startsAt
        : expiresAt;
    if (!wake.isAfter(now)) return;
    _coinPremiumExpiryTimer = Timer(wake.difference(now), () {
      if (_serverCoinPremiumExpiresAt != null &&
          !_serverCoinPremiumExpiresAt!.isAfter(DateTime.now())) {
        _serverCoinPremiumExpiresAt = null;
        _serverCoinPremiumStartsAt = null;
        _serverCoinPremiumOwnerId = null;
        _saveVerified();
      } else {
        _scheduleCoinPremiumTimer();
      }
      notifyListeners();
    });
  }

  /// Only an account-matched, authenticated API response may update expiry.
  void applyServerCoinPremiumExpiry(
    DateTime? expiresAt, {
    String? accountId,
    DateTime? startsAt,
  }) {
    final auth = _boundGoogleAuth;
    // A full Premium grant must never be installed without a bound,
    // authenticated owner, even if a caller passes a future expiry.
    if (expiresAt != null &&
        (auth?.account == null ||
            accountId == null ||
            auth!.account!.id != accountId)) {
      return;
    }
    // A server answer for another account than the signed-in one is not
    // this account's (a slow request after switching).
    if (accountId != null && auth?.account?.id != accountId) return;
    _serverCoinPremiumExpiresAt = expiresAt;
    _serverCoinPremiumStartsAt =
        expiresAt == null || startsAt == null || !startsAt.isBefore(expiresAt)
        ? null
        : startsAt;
    _serverCoinPremiumOwnerId = expiresAt == null ? null : accountId;
    _scheduleCoinPremiumTimer();
    if (accountId != null) _savedAccount = accountId;
    _saveVerified();
    notifyListeners();
  }

  static const Set<String> _allowedCoinBenefits = {
    'endCardEdit',
    'watermark',
    'toneCurve',
    'levelAdjustment',
    'unlimitedDuration',
    'customAutomation',
    'projectListAds',
    'canvasAds',
    'timelineAds',
    'processingAds',
    'allAds',
  };

  /// Consume only an authenticated reward-state response; account mismatches
  /// are ignored so a slow request cannot unlock another signed-in user.
  /// The rights last to their ends (offline too) until the server says
  /// otherwise.
  void applyServerCoinBenefitEntitlements(
    List<dynamic>? entitlements, {
    required String accountId,
  }) {
    if (_boundGoogleAuth?.account?.id != accountId) return;
    _serverCoinBenefitExpiries.clear();
    _serverCoinBenefitStarts.clear();
    _serverCoinBenefitOwner = accountId;
    final now = DateTime.now();
    for (final row in entitlements ?? const <dynamic>[]) {
      if (row is! Map || row['status'] != 'active') continue;
      final name = row['feature'];
      final millis = row['expiresAtEpochMs'];
      if (name is! String ||
          !_allowedCoinBenefits.contains(name) ||
          millis is! int ||
          millis <= now.millisecondsSinceEpoch) {
        continue;
      }
      _serverCoinBenefitExpiries[name] = DateTime.fromMillisecondsSinceEpoch(
        millis,
      );
      final since = row['activeSinceEpochMs'];
      if (since is int && since < millis) {
        _serverCoinBenefitStarts[name] = DateTime.fromMillisecondsSinceEpoch(
          since,
        );
      }
    }
    _scheduleCoinFeatureExpiry();
    _savedAccount = accountId;
    _saveVerified();
    notifyListeners();
  }

  void _scheduleCoinFeatureExpiry() {
    _coinFeatureExpiryTimer?.cancel();
    final now = DateTime.now();
    // Wake at the next start as well as the next end, so a waiting
    // benefit turns on at its start without a reload.
    final next =
        [
              ..._serverCoinBenefitExpiries.values,
              ..._serverCoinBenefitStarts.values,
            ]
            .where((date) => date.isAfter(now))
            .fold<DateTime?>(
              null,
              (earliest, date) =>
                  earliest == null || date.isBefore(earliest) ? date : earliest,
            );
    if (next == null) return;
    _coinFeatureExpiryTimer = Timer(next.difference(now), () {
      _scheduleCoinFeatureExpiry();
      notifyListeners();
    });
  }

  /// A server grant is for one account, one known feature, to its end. A
  /// phone-side setting or an unknown benefit never unlocks anything.
  bool isServerCoinBenefitActive(String benefit) {
    if (!_allowedCoinBenefits.contains(benefit)) return false;
    final account = _entitledAccountId;
    if (account == null || account != _serverCoinBenefitOwner) return false;
    final expiry = _serverCoinBenefitExpiries[benefit];
    if (expiry == null) return false;
    final now = DateTime.now();
    final start = _serverCoinBenefitStarts[benefit];
    return (start == null || !start.isAfter(now)) && now.isBefore(expiry);
  }

  // ---- The last verified rights, kept on this device to their ends. ----

  /// Saved key of the last server-verified rights (an account's own device
  /// record: never moved by a settings transfer).
  static const verifiedRightsKey = 'premium.verifiedRights.v1';

  String? _savedAccount;
  Future<void> _savedWrites = Future.value();

  void _saveVerified() {
    final account = _savedAccount;
    final now = DateTime.now();
    // Each right is kept only under the account it was verified for:
    // a server answer for a new account must never re-file the
    // previous account's Play period, coin Premium or benefits
    // under the new account's record.
    final play =
        account != null &&
            _playVerifiedOwner == account &&
            (hasVerifiedPlayPremium || _playEntitledUntil != null)
        ? {
            'product': _purchasedProductId,
            'until': _playEntitledUntil?.millisecondsSinceEpoch,
            'expires': _verifiedExpiryDate?.millisecondsSinceEpoch,
            'renewing': _playAutoRenewing,
            'source': _premiumSource,
            'purchased': _purchaseDate?.millisecondsSinceEpoch,
          }
        : null;
    final coin = _serverCoinPremiumOwnerId == account
        ? _serverCoinPremiumExpiresAt
        : null;
    final benefits = {
      if (_serverCoinBenefitOwner == account)
        for (final e in _serverCoinBenefitExpiries.entries)
          if (e.value.isAfter(now)) e.key: e.value.millisecondsSinceEpoch,
    };
    final benefitStarts = {
      if (_serverCoinBenefitOwner == account)
        for (final e in _serverCoinBenefitStarts.entries)
          if (benefits.containsKey(e.key))
            e.key: e.value.millisecondsSinceEpoch,
    };
    final keep =
        account != null &&
        (play != null ||
            (coin != null && coin.isAfter(now)) ||
            benefits.isNotEmpty);
    final value = keep
        ? jsonEncode({
            'account': account,
            'play': ?play,
            if (coin != null && coin.isAfter(now))
              'coinPremium': coin.millisecondsSinceEpoch,
            if (coin != null &&
                coin.isAfter(now) &&
                _serverCoinPremiumStartsAt != null)
              'coinPremiumStartsAt':
                  _serverCoinPremiumStartsAt!.millisecondsSinceEpoch,
            'benefits': benefits,
            if (benefitStarts.isNotEmpty) 'benefitStarts': benefitStarts,
          })
        : null;
    _savedWrites = _savedWrites.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (value == null) {
          await prefs.remove('premium.verifiedRights.v1');
        } else {
          await prefs.setString('premium.verifiedRights.v1', value);
        }
      } catch (_) {
        // Not kept this time: the rights are checked again online.
      }
    });
  }

  /// Puts back the rights last verified for an account (at start-up, before
  /// the network answers). Only times still running are used.
  void _restoreVerified(String? raw) {
    if (raw == null) return;
    Map<String, dynamic> saved;
    try {
      saved = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final account = saved['account'];
    if (account is! String || account.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _savedAccount = account;
    final play = saved['play'];
    if (play is Map && play['until'] is int && (play['until'] as int) > now) {
      _playEntitledUntil = DateTime.fromMillisecondsSinceEpoch(
        play['until'] as int,
      );
      final expires = play['expires'];
      _verifiedExpiryDate = expires is int
          ? DateTime.fromMillisecondsSinceEpoch(expires)
          : _playEntitledUntil;
      final renewing = play['renewing'];
      _playAutoRenewing = renewing is bool ? renewing : null;
      _premiumSource = play['source'] == 'microsoftStore'
          ? 'microsoftStore'
          : 'googlePlay';
      final product = play['product'];
      if (product is String && _productIds.contains(product)) {
        _purchasedProductId = product;
      }
      final purchased = play['purchased'];
      if (purchased is int) {
        _purchaseDate = DateTime.fromMillisecondsSinceEpoch(purchased);
      }
      _playVerifiedOwner = account;
      _isPremium = true;
      _schedulePlayTimers(account);
    }
    final coin = saved['coinPremium'];
    if (coin is int && coin > now) {
      _serverCoinPremiumExpiresAt = DateTime.fromMillisecondsSinceEpoch(coin);
      final coinStart = saved['coinPremiumStartsAt'];
      _serverCoinPremiumStartsAt = coinStart is int && coinStart < coin
          ? DateTime.fromMillisecondsSinceEpoch(coinStart)
          : null;
      _serverCoinPremiumOwnerId = account;
      _scheduleCoinPremiumTimer();
    }
    final benefits = saved['benefits'];
    if (benefits is Map) {
      for (final e in benefits.entries) {
        if (e.key is String &&
            _allowedCoinBenefits.contains(e.key) &&
            e.value is int &&
            (e.value as int) > now) {
          _serverCoinBenefitExpiries[e.key as String] =
              DateTime.fromMillisecondsSinceEpoch(e.value as int);
        }
      }
      final starts = saved['benefitStarts'];
      if (starts is Map) {
        for (final e in starts.entries) {
          final expiry = _serverCoinBenefitExpiries[e.key];
          if (e.key is String &&
              expiry != null &&
              e.value is int &&
              (e.value as int) < expiry.millisecondsSinceEpoch) {
            _serverCoinBenefitStarts[e.key as String] =
                DateTime.fromMillisecondsSinceEpoch(e.value as int);
          }
        }
      }
      if (_serverCoinBenefitExpiries.isNotEmpty) {
        _serverCoinBenefitOwner = account;
        _scheduleCoinFeatureExpiry();
      }
    }
  }

  /// Waits for the saved rights to be written (tests, the factory reset).
  @visibleForTesting
  Future<void> get savedRightsWritten => _savedWrites;

  // 購入日時・商品IDは参考表示用の端末データ。
  // 請求日や更新日をこの日時から確定扱いしない。
  // 権限には、サーバー検証済みの期限と検証リースを必須とする。
  DateTime? _purchaseDate;
  String? _purchasedProductId;
  // Google Playサーバー検証で受け取った有効期限。
  // アカウント切替・失効時には同時に破棄する。
  DateTime? _verifiedExpiryDate;

  /// 実際に購入済みかどうか（課金・ストア関連の判定に使用）。
  bool get hasPurchasedPremium => hasVerifiedPlayPremium;

  /// A saved product ID alone is never proof of a paid subscription.
  String? get verifiedSubscriptionProductId =>
      hasVerifiedPlayPremium ? _purchasedProductId : null;
  DateTime? get activeCoinPremiumExpiry =>
      hasCoinPremium ? _serverCoinPremiumExpiresAt : null;

  /// 購入日時（登録日表示用）。未購入または記録前はnull。
  DateTime? get purchaseDate => _purchaseDate;

  /// Google Playで検証したサブスクリプションの有効期限。
  DateTime? get verifiedExpiryDate => _verifiedExpiryDate;

  /// 次回更新日。サーバー側レシート検証済みの有効期限があればそれを、
  /// 無ければ購入日から暦計算した推定値を返す（登録日と同じ月日（年額）／
  /// 同じ日（月額）を維持したまま、現在時刻以降で最も近い日を年・月単位で
  /// ずらして求める。暦計算のため、日数の単純な加算と違って月の日数差に
  /// よる誤差が生じない）。
  DateTime? get nextRenewalDate =>
      _verifiedExpiryDate ?? nextRenewalDateEstimate;

  DateTime? get nextRenewalDateEstimate {
    final start = _purchaseDate;
    if (start == null) return null;
    final isYearly = _purchasedProductId == yearlyProductId;
    final now = DateTime.now();
    if (isYearly) {
      var next = DateTime(
        now.year,
        start.month,
        start.day,
        start.hour,
        start.minute,
      );
      if (!next.isAfter(now)) {
        next = DateTime(
          now.year + 1,
          start.month,
          start.day,
          start.hour,
          start.minute,
        );
      }
      return next;
    } else {
      // 購入日からの経過月数を求め、そこから1か月ずつ進めて現在時刻を
      // 超える月を探す（DateTime(year, month, day)は月の日数を超える
      // dayを渡すと自動的に翌月へ繰り上がるため、31日始まりの月をまたいでも
      // 破綻しない）。
      var monthsElapsed =
          (now.year - start.year) * 12 + (now.month - start.month);
      DateTime candidate() => DateTime(
        start.year,
        start.month + monthsElapsed,
        start.day,
        start.hour,
        start.minute,
      );
      var next = candidate();
      if (!next.isAfter(now)) {
        monthsElapsed++;
        next = candidate();
      }
      // 直前の月も現在時刻を超えていないか一応確認する（うるう年2/29
      // 購入等、月初側にずれるケースの保険）。
      while (!next.isAfter(now)) {
        monthsElapsed++;
        next = candidate();
      }
      return next;
    }
  }

  /// プレミアム機能は実際に確認された権限がある場合のみ利用できる。
  bool get isPremium => hasVerifiedPlayPremium || hasCoinPremium;

  bool _storeAvailable = false;
  bool get storeAvailable => _storeAvailable;

  final _pendingProductIds = <String>{};
  bool _openingCheckout = false;
  bool get purchasePending => _openingCheckout || _pendingProductIds.isNotEmpty;

  String? _purchaseError;
  String? get purchaseError => _purchaseError;

  List<ProductDetails> _products = [];
  List<ProductDetails> get products => List.unmodifiable(_products);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    // A locally editable flag is never a billable Premium entitlement; only
    // the rights last verified by the server are put back (to their ends).
    _isPremium = false;
    final purchaseMillis = prefs.readInt('premium_purchase_date');
    if (purchaseMillis != null) {
      _purchaseDate = dateTimeFromSavedMillis(
        'premium_purchase_date',
        purchaseMillis,
      );
    }
    _purchasedProductId = prefs.readString('premium_purchase_product_id');
    _restoreVerified(prefs.readString('premium.verifiedRights.v1'));

    await refreshStoreProducts();
  }

  bool _loadingStoreProducts = false;
  Future<void>? _storeProductsRefresh;

  /// Concurrent callers share the in-flight load instead of reading a
  /// half-loaded store state (bindMsStore starts one at startup; the
  /// premium screen's retry must wait for that same load).
  Future<void> refreshStoreProducts() {
    final inFlight = _storeProductsRefresh;
    if (inFlight != null) return inFlight;
    final refresh = _refreshStoreProductsOnce().whenComplete(() {
      _storeProductsRefresh = null;
    });
    _storeProductsRefresh = refresh;
    return refresh;
  }

  Future<void> _refreshStoreProductsOnce() async {
    if (_useMsStore) {
      await _refreshMsStoreProducts();
      return;
    }
    if ((_store == null && !supportsMobilePluginRuntime) ||
        _loadingStoreProducts ||
        _disposed) {
      return;
    }
    _loadingStoreProducts = true;
    try {
      _storeAvailable = await _iap.isAvailable();
      if (_disposed || !_storeAvailable) {
        _products = [];
        return;
      }
      _subscribeToPurchases();
      final response = await _iap.queryProductDetails(_productIds);
      _products = response.productDetails;
    } catch (_) {
      _products = [];
    } finally {
      _loadingStoreProducts = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Windows版の商品読み込み。価格はMicrosoft Storeから取る（550円等を
  /// 埋め込まない）。未設定（バックエンド未構成・Store ID無し・
  /// パッケージ無しビルド）では商品なし＝購入ボタン無効で安全に止まる。
  Future<void> _refreshMsStoreProducts() async {
    if (_loadingStoreProducts || _disposed) return;
    _loadingStoreProducts = true;
    try {
      final storeIds = await _resolveMsStoreIds();
      if (storeIds == null || !await _msStore.isAvailable()) {
        _storeAvailable = false;
        _products = [];
        return;
      }
      final found = await _msStore.getProducts(storeIds.values.toList());
      final byStoreId = {for (final product in found) product.storeId: product};
      _products = [
        for (final entry in storeIds.entries)
          if (byStoreId[entry.value] case final product?
              when product.isSubscription)
            ProductDetails(
              id: entry.key,
              title: product.title,
              description: product.description,
              price: product.formattedPrice,
              rawPrice: product.rawPrice,
              currencyCode: product.currencyCode,
            ),
      ];
      _storeAvailable = _products.isNotEmpty;
    } catch (_) {
      _storeAvailable = false;
      _products = [];
    } finally {
      _loadingStoreProducts = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Plan product id -> Microsoft Store add-on Store ID, from
  /// --dart-define when given, else from the backend availability
  /// answer (which also proves server verification is configured).
  /// Null when unconfigured.
  Future<Map<String, String>?> _resolveMsStoreIds() async {
    final defined = MsStoreConfig.definedStoreIds;
    final availability = _msStoreAvailability;
    if (availability == null) return defined;
    try {
      final answer = await availability();
      if (answer['enabled'] != true) return null;
      if (defined != null) {
        _msStoreIds = defined;
        return defined;
      }
      final ids = <String, String>{};
      final products = answer['products'];
      if (products is List) {
        for (final raw in products) {
          if (raw is Map &&
              raw['productId'] is String &&
              raw['storeId'] is String &&
              _productIds.contains(raw['productId'])) {
            ids[raw['productId'] as String] = raw['storeId'] as String;
          }
        }
      }
      if (ids.length != _productIds.length) return null;
      _msStoreIds = ids;
      return ids;
    } catch (_) {
      return null;
    }
  }

  /// Verifies this device's Microsoft Store subscription with the
  /// backend (ticket -> collections ID key -> server verification) and
  /// applies the answer like a Play verification. Returns whether the
  /// check itself completed.
  Future<bool> _verifyMsStore(String ownerId) async {
    final ticket = _msStoreTicket;
    final verifier = _msStoreVerifier;
    if (ticket == null || verifier == null) return false;
    // Unconfigured backend: no ticket is requested and nothing is
    // granted, exactly like the Play preflight rule.
    if (await _resolveMsStoreIds() == null) return false;
    try {
      final grant = await ticket();
      final serviceTicket = grant['serviceTicket'];
      final publisherUserId = grant['publisherUserId'];
      if (serviceTicket is! String || publisherUserId is! String) {
        return false;
      }
      final key = await _msStore.getCustomerCollectionsId(
        serviceTicket: serviceTicket,
        publisherUserId: publisherUserId,
      );
      if (key == null) return false;
      final result = await verifier(key);
      if (_disposed || _boundGoogleAuth?.account?.id != ownerId) return false;
      if (result['verified'] == true) {
        final productId = result['productId'];
        if (productId is String &&
            isValidPlayVerification(result, productId, DateTime.now())) {
          _applyVerifiedPlayPremium(result, ownerId);
          _purchaseError = null;
          return true;
        }
        return false;
      }
      // Inactive: only a cleared record ends a Microsoft-bought term;
      // an answer from another Microsoft account must not cancel it,
      // and a Play-bought term is never touched here.
      if (result['recordCleared'] == true &&
          _premiumSource == 'microsoftStore') {
        _invalidatePlayPremium();
      }
      return true;
    } catch (_) {
      _verificationUnavailable = true;
      return false;
    }
  }

  Future<bool> _refreshMsStore(String ownerId) async {
    if (_msStoreVerifier == null) return true;
    return _verifyMsStore(ownerId);
  }

  /// Applies the unified account premium when the other store sold it.
  /// This store's own verification stays authoritative for its own
  /// purchases, so Android behaviour is unchanged apart from a
  /// Windows-bought term appearing (and the reverse on Windows).
  Future<bool> _refreshServerPremium(String ownerId) async {
    final fetch = _serverPremiumFetcher;
    if (fetch == null) return true;
    try {
      final answer = await fetch();
      if (_disposed || _boundGoogleAuth?.account?.id != ownerId) return true;
      final premium = answer['premium'];
      final crossSource = _useMsStore ? 'googlePlay' : 'microsoftStore';
      if (premium is! Map) {
        if (_premiumSource == crossSource) _invalidatePlayPremium();
        return true;
      }
      if (premium['source'] != crossSource) return true;
      final productId = premium['productId'];
      final expiry = premium['expiresAtEpochMs'];
      final serverTime = answer['serverTimeEpochMs'];
      if (productId is! String ||
          !_productIds.contains(productId) ||
          expiry is! int ||
          serverTime is! int ||
          expiry <= serverTime) {
        return true;
      }
      // Never shorten a term this store verified for longer.
      final currentEnd = _playEntitledUntil?.millisecondsSinceEpoch;
      if (hasVerifiedPlayPremium &&
          _premiumSource != crossSource &&
          currentEnd != null &&
          currentEnd >= expiry) {
        return true;
      }
      _applyVerifiedPlayPremium({
        'verified': true,
        'source': crossSource,
        'productId': productId,
        'expiresAtEpochMs': expiry,
        // The record's own lease may be old (the other platform has
        // not run since); re-read the unified record on the same
        // cadence as a verification lease instead.
        'verifiedUntilEpochMs': expiry < serverTime + 15 * 60 * 1000
            ? expiry
            : serverTime + 15 * 60 * 1000,
        'serverTimeEpochMs': serverTime,
        'autoRenewing': premium['autoRenewing'],
      }, ownerId);
      return true;
    } catch (_) {
      // Best effort beside this store's own verification.
      return true;
    }
  }

  void _subscribeToPurchases() {
    _subscription ??= _iap.purchaseStream.listen(
      (purchases) async {
        final completion = _playRefreshCompletion;
        // Google Play answered a restore with no subscription for this
        // device's account: a remembered period (refunded, revoked, ended)
        // is no longer kept.
        if (purchases.isEmpty &&
            _playEntitledUntil != null &&
            _premiumSource != 'microsoftStore' &&
            _boundGoogleAuth?.account != null) {
          _invalidatePlayPremium();
        }
        try {
          final verified = await _onPurchaseUpdate(purchases);
          if (completion != null &&
              !completion.isCompleted &&
              (purchases.isEmpty ||
                  purchases.any((p) => p.status == PurchaseStatus.restored))) {
            completion.complete(verified);
          }
        } catch (_) {
          if (completion != null && !completion.isCompleted) {
            completion.complete(false);
          }
        }
      },
      onDone: () => _subscription?.cancel(),
      onError: (_) {},
    );
  }

  /// 指定商品IDの購入フローを開始する（サブスクリプション）。
  /// 戻り値は購入フローの開始に成功したかどうか。実際の購入完了・失敗結果は
  /// purchaseStream経由で非同期に届き、isPremiumへ反映される。
  Future<bool> buy(String productId) async {
    if (_disposed || purchasePending) return false;
    // Claim the checkout synchronously, before the sign-in wait below:
    // a second tap while the login screen is opening must not start a
    // second sign-in (or drop this one's guard from its finally).
    _openingCheckout = true;
    notifyListeners();
    try {
      return await _buyOnce(productId);
    } finally {
      _openingCheckout = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> _buyOnce(String productId) async {
    final auth = _boundGoogleAuth;
    if (auth?.account == null) {
      // 未ログインならエラーを出す代わりに対話ログインへ進む（購入は
      // ユーザー操作の地点）。ログインをやめた・できないときだけ
      // 従来のエラーを出す。
      if (auth == null) {
        _purchaseError = signInRequired;
        notifyListeners();
        return false;
      }
      try {
        await auth.signInInteractively();
      } catch (_) {
        _purchaseError = signInRequired;
        notifyListeners();
        return false;
      }
      if (auth.account == null) {
        _purchaseError = signInRequired;
        notifyListeners();
        return false;
      }
    }
    if (_useMsStore) return _buyMsStore(productId);
    if (_playVerifier == null || _playPreflight == null) {
      _purchaseError = signInRequired;
      notifyListeners();
      return false;
    }
    if (!_storeAvailable) {
      _purchaseError = storeUnavailable;
      notifyListeners();
      return false;
    }
    final product = _products.where((p) => p.id == productId).firstOrNull;
    if (product == null) {
      _purchaseError = productUnavailable;
      notifyListeners();
      return false;
    }

    final startingAccount = _boundGoogleAuth!.account!.id;
    _openingCheckout = true;
    _purchaseError = null;
    notifyListeners();
    try {
      // Keep both plans disabled while checking the account with the backend.
      final obfuscatedAccountId = await Future<String?>.sync(
        _playPreflight!,
      ).onError((_, _) => null);
      if (_disposed) return false;
      if (obfuscatedAccountId == null ||
          _boundGoogleAuth?.account?.id != startingAccount) {
        _purchaseError = verifierUnavailable;
        return false;
      }
      if (_pendingProductIds.isNotEmpty) return false;
      _pendingProductIds.add(productId);
      final started = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          // Bind the purchase to this NIARIM account at checkout
          // (Billing's obfuscatedAccountId); the backend refuses a
          // purchase carrying another account's value at verify time.
          applicationUserName: obfuscatedAccountId.isEmpty
              ? null
              : obfuscatedAccountId,
        ),
      );
      if (!started) {
        _pendingProductIds.remove(productId);
        _purchaseError = checkoutStartFailed;
      }
      return started;
    } catch (_) {
      _pendingProductIds.remove(productId);
      _purchaseError = checkoutStartFailed;
      return false;
    }
  }

  /// Windows版の購入：Microsoft Storeの購入画面を開き、成功したら
  /// バックエンドで検証してから権利にする。購入画面を閉じただけ
  /// （notPurchased）はエラーにしない（Playのキャンセルと同じ）。
  Future<bool> _buyMsStore(String productId) async {
    final accountId = _boundGoogleAuth!.account!.id;
    if (_msStoreVerifier == null || _msStoreAvailability == null) {
      _purchaseError = signInRequired;
      notifyListeners();
      return false;
    }
    if (!_storeAvailable) {
      _purchaseError = storeUnavailable;
      notifyListeners();
      return false;
    }
    final product = _products.where((p) => p.id == productId).firstOrNull;
    final storeId = _msStoreIds[productId];
    if (product == null || storeId == null) {
      _purchaseError = productUnavailable;
      notifyListeners();
      return false;
    }
    _openingCheckout = true;
    _purchaseError = null;
    notifyListeners();
    try {
      // Never open the purchase dialog while server verification is
      // off (the same preflight rule as Google Play Billing).
      final ids = await _resolveMsStoreIds();
      if (_disposed) return false;
      if (ids == null || _boundGoogleAuth?.account?.id != accountId) {
        _purchaseError = verifierUnavailable;
        return false;
      }
      _pendingProductIds.add(productId);
      final status = await _msStore.requestPurchase(ids[productId]!);
      if (_disposed || _boundGoogleAuth?.account?.id != accountId) {
        return false;
      }
      switch (status) {
        case MsStorePurchaseStatus.succeeded:
        case MsStorePurchaseStatus.alreadyPurchased:
          final checked = await _verifyMsStore(accountId);
          if (!checked || !hasVerifiedPlayPremium) {
            _purchaseError = verificationFailed;
            return false;
          }
          _purchaseError = null;
          return true;
        case MsStorePurchaseStatus.notPurchased:
          return false;
        case MsStorePurchaseStatus.networkError:
          _purchaseError = storeUnavailable;
          return false;
        case MsStorePurchaseStatus.serverError:
        case MsStorePurchaseStatus.unknown:
          _purchaseError = checkoutStartFailedMicrosoft;
          return false;
      }
    } catch (_) {
      _purchaseError = checkoutStartFailedMicrosoft;
      return false;
    } finally {
      _pendingProductIds.remove(productId);
      if (!_disposed) notifyListeners();
    }
  }

  /// 「購入を復元」：Google Playの購入を読み直し、サーバーで確かめ終えて
  /// から結果を返す（以前は読み直しを頼んだだけで「復元しました」と出し、
  /// 未ログイン・購入が無いときも同じ文だった）。
  Future<PlayRestoreResult> restorePlayPurchase() async {
    if (_disposed) return PlayRestoreResult.failed;
    final accountId = _boundGoogleAuth?.account?.id;
    if (_useMsStore) {
      if (accountId == null || _msStoreVerifier == null) {
        return PlayRestoreResult.signInRequired;
      }
      if (!_storeAvailable && _serverPremiumFetcher == null) {
        return PlayRestoreResult.storeUnavailable;
      }
      final checked = await _verifyMsStore(accountId);
      await _refreshServerPremium(accountId);
      if (hasVerifiedPlayPremium) return PlayRestoreResult.restored;
      return checked
          ? PlayRestoreResult.nothingFound
          : PlayRestoreResult.failed;
    }
    if (accountId == null || _playVerifier == null) {
      return PlayRestoreResult.signInRequired;
    }
    if (!_storeAvailable) return PlayRestoreResult.storeUnavailable;
    bool checked;
    try {
      checked = await _refreshVerifiedPlay();
    } catch (_) {
      checked = false;
    }
    if (hasVerifiedPlayPremium) return PlayRestoreResult.restored;
    return checked ? PlayRestoreResult.nothingFound : PlayRestoreResult.failed;
  }

  /// 「定期購入を解約」: asks the backend to stop this subscription's renewal
  /// through Google Play. Premium stays usable until the paid period ends;
  /// the backend's fresh answer (the verify shape) is applied the same way
  /// as a verification, so the screen flips to its cancelled display.
  Future<PlayCancelResult> cancelPlaySubscription() async {
    if (_disposed || _cancellingPlaySubscription) {
      return PlayCancelResult.failed;
    }
    final accountId = _boundGoogleAuth?.account?.id;
    final canceller = _playCanceller;
    if (accountId == null || canceller == null) {
      return PlayCancelResult.signInRequired;
    }
    // Microsoft Store subscriptions are cancelled on Microsoft's
    // account page (the screen links there); there is no in-app
    // cancel API to call.
    if (_premiumSource == 'microsoftStore') {
      return PlayCancelResult.failed;
    }
    _cancellingPlaySubscription = true;
    notifyListeners();
    try {
      var productId = verifiedSubscriptionProductId;
      var token =
          productId != null && _verifiedPurchaseTokenProductId == productId
          ? _verifiedPurchaseToken
          : null;
      if (productId == null || token == null) {
        // The token is never saved on the device: read the purchase from
        // Google Play again. The restore also verifies it with the server,
        // which puts the token back in memory for this session.
        await _refreshVerifiedPlay();
        if (_disposed || _boundGoogleAuth?.account?.id != accountId) {
          return PlayCancelResult.failed;
        }
        productId = verifiedSubscriptionProductId;
        token =
            productId != null && _verifiedPurchaseTokenProductId == productId
            ? _verifiedPurchaseToken
            : null;
      }
      if (productId == null || token == null) {
        _purchaseError = noValidPurchase;
        notifyListeners();
        return PlayCancelResult.failed;
      }
      final result = await canceller(productId, token);
      if (_disposed || _boundGoogleAuth?.account?.id != accountId) {
        return PlayCancelResult.failed;
      }
      if (result['verified'] == true &&
          isValidPlayVerification(result, productId, DateTime.now())) {
        _applyVerifiedPlayPremium(result, accountId);
        _purchaseError = null;
        return PlayCancelResult.cancelled;
      }
      if (result['verified'] == false) {
        // Already over (cancelled earlier and the period has ended, or
        // revoked): nothing is left to renew, which is what was asked.
        _invalidatePlayPremium();
        return PlayCancelResult.cancelled;
      }
      _purchaseError = cancelFailed;
      notifyListeners();
      return PlayCancelResult.failed;
    } catch (_) {
      if (_disposed) return PlayCancelResult.failed;
      _purchaseError = cancelFailed;
      notifyListeners();
      return PlayCancelResult.failed;
    } finally {
      _cancellingPlaySubscription = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 購入の復元（機種変更・再インストール時）。
  Future<void> restorePurchases() async {
    if (_useMsStore) {
      final accountId = _boundGoogleAuth?.account?.id;
      if (accountId != null) {
        await _verifyMsStore(accountId);
        await _refreshServerPremium(accountId);
      }
      return;
    }
    if (!_storeAvailable) return;
    await _iap.restorePurchases();
  }

  Future<bool> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    var checked = true;
    // Play can report several subscriptions at once, and a plan change
    // reports the old plan ending beside (or just after) the new one.
    // Decide only after the whole batch: an ended plan must not cancel a
    // plan verified in the same batch, whichever order Play sends them.
    var verifiedAny = false;
    final invalidProducts = <String>{};
    var sawRestored = false;
    String? deferredError;
    for (final purchase in purchases) {
      bool verifiedAndReadyToAcknowledge = false;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (_productIds.contains(purchase.productID)) {
            _pendingProductIds.add(purchase.productID);
          }
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (purchase.status == PurchaseStatus.restored) sawRestored = true;
          _pendingProductIds.remove(purchase.productID);
          final verifier = _playVerifier;
          final accountId = _boundGoogleAuth?.account?.id;
          final purchaseToken =
              purchase.verificationData.serverVerificationData;
          if (verifier == null ||
              accountId == null ||
              purchaseToken.isEmpty ||
              !_productIds.contains(purchase.productID)) {
            checked = false;
            deferredError ??= purchaseNotConfirmed;
            break;
          }
          try {
            final result = await verifier(purchase.productID, purchaseToken);
            if (_disposed || _boundGoogleAuth?.account?.id != accountId) break;
            if (!isValidPlayVerification(
              result,
              purchase.productID,
              DateTime.now(),
            )) {
              invalidProducts.add(purchase.productID);
              break;
            }
            verifiedAny = true;
            _applyVerifiedPlayPremium(result, accountId);
            // Kept in memory only, so the in-app cancel button can name
            // this purchase to the backend later in the same session.
            _verifiedPurchaseToken = purchaseToken;
            _verifiedPurchaseTokenProductId = purchase.productID;
            _purchaseError = null;
            verifiedAndReadyToAcknowledge = true;
            final rawDate = purchase.transactionDate;
            final ms = rawDate == null ? null : int.tryParse(rawDate);
            final purchaseDate = ms == null
                ? DateTime.now()
                : DateTime.fromMillisecondsSinceEpoch(
                    rawDate!.length > 11 ? ms : ms * 1000,
                  );
            await setPremium(
              true,
              purchaseDate: purchaseDate,
              productId: purchase.productID,
            );
          } catch (_) {
            if (_disposed || _boundGoogleAuth?.account?.id != accountId) break;
            checked = false;
            _verificationUnavailable = true;
            deferredError ??= verificationFailed;
            // Leave purchase unacknowledged for a verified retry.
          }
          break;
        case PurchaseStatus.error:
          _pendingProductIds.remove(purchase.productID);
          deferredError ??= purchaseFailed;
          break;
        case PurchaseStatus.canceled:
          _pendingProductIds.remove(purchase.productID);
          break;
      }
      if (purchase.pendingCompletePurchase && verifiedAndReadyToAcknowledge) {
        await _iap.completePurchase(purchase);
      }
    }
    if (verifiedAny) {
      // A verified plan in this batch settles it: the ended or failed
      // other plan is not an error to show and does not end Premium.
      _purchaseError = null;
      _verificationUnavailable = false;
      checked = true;
    } else if (invalidProducts.isNotEmpty && deferredError == null) {
      final currentProduct =
          _verifiedPurchaseTokenProductId ?? _purchasedProductId;
      // A restore answer lists everything Play still holds: if none of it
      // verified, the remembered period is over (like an empty answer).
      // A lone purchase event for the other plan ending is the tail of a
      // plan change and leaves the verified plan running.
      if (_premiumSource != 'microsoftStore' &&
          (sawRestored ||
              currentProduct == null ||
              invalidProducts.contains(currentProduct))) {
        _invalidatePlayPremium();
        _purchaseError = noValidPurchase;
      }
    } else if (deferredError != null) {
      _purchaseError = deferredError;
    }
    if (!_disposed) notifyListeners();
    return checked;
  }

  Future<void> setPremium(
    bool value, {
    DateTime? purchaseDate,
    String? productId,
  }) async {
    _isPremium = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_premium', value);
    if (value && purchaseDate != null) {
      _purchaseDate = purchaseDate;
      _purchasedProductId = productId;
      await prefs.setInt(
        'premium_purchase_date',
        purchaseDate.millisecondsSinceEpoch,
      );
      if (productId != null) {
        await prefs.setString('premium_purchase_product_id', productId);
      }
      if (hasVerifiedPlayPremium) _saveVerified();
    } else if (!value) {
      _purchaseDate = null;
      _purchasedProductId = null;
      await prefs.remove('premium_purchase_date');
      await prefs.remove('premium_purchase_product_id');
    }
    notifyListeners();
  }

  // Google Play検証は _onPurchaseUpdate → _playVerifier 経由で実施。
  // purchaseTokenは端末の永続設定には保存しない。

  // プロジェクト最大尺：無料90秒 / Premium 2時間（7200秒）。
  // PremiumFeature.unlimitedDuration は既存IDとの互換性のため名称のみ維持。
  int get maxProjectDurationSeconds =>
      isFeatureAvailable(PremiumFeature.unlimitedDuration) ? 7200 : 90;

  bool shouldAppendOfficialEndCard({
    required bool? projectHidden,
    required bool defaultHidden,
  }) =>
      !isFeatureAvailable(PremiumFeature.endCardEdit) ||
      !(projectHidden ?? defaultHidden);

  bool isFeatureAvailable(PremiumFeature feature) =>
      isPremium || isServerCoinBenefitActive(feature.name);

  @override
  void dispose() {
    _disposed = true;
    _coinFeatureExpiryTimer?.cancel();
    _boundGoogleAuth?.removeListener(_onGoogleAccountChanged);
    _coinPremiumExpiryTimer?.cancel();
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}

/// What [PremiumService.cancelPlaySubscription] found.
enum PlayCancelResult {
  /// Renewal is stopped; Premium stays usable until the period ends (or
  /// the subscription was already over, so nothing renews either way).
  cancelled,

  /// Not signed in with a Google account (or no backend bound).
  signInRequired,

  /// The cancellation could not be carried out this time.
  failed,
}

/// What [PremiumService.restorePlayPurchase] found.
enum PlayRestoreResult {
  /// A Google Play subscription was verified and Premium is on.
  restored,

  /// Google Play returned no subscription this account can use.
  nothingFound,

  /// Not signed in with a Google account (or no verification server).
  signInRequired,

  /// Google Play could not be reached.
  storeUnavailable,

  /// The purchases could not be read or verified this time.
  failed,
}

enum PremiumFeature {
  endCardEdit,
  watermark,
  toneCurve,
  levelAdjustment,
  unlimitedDuration,
  customAutomation,
}
