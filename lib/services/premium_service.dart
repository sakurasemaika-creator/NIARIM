import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_auth_service.dart';
import '../utils/runtime_platform.dart';
import '../utils/tolerant_preferences.dart';

/// プレミアム加入状態・課金処理を管理する。
/// 実際の課金はGoogle Play Billing（in_app_purchase）経由で行い、
/// 購入・復元通知をNIARIMバックエンドからGoogle Play Developer APIで
/// 検証できた場合に限り、購入権限を短時間保持する。端末保存値だけでは
/// Premiumを有効にしない。
///
/// 無料版とPremium版を通常どおり区別する。Premiumの権限はGoogle Playで
/// サーバー検証された購入、またはサーバー発行の有効なコイン権限のみ。
/// 日付やビルドフラグによる全ユーザーへの自動無料開放は行わない。
class PremiumService extends ChangeNotifier {
  PremiumService([this._store]);

  static const checkoutStartFailed = 'Google Playの購入画面を開けませんでした';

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

  // ストアに登録するサブスクリプション商品ID
  static const String monthlyProductId = 'niarim_premium_monthly';
  static const String yearlyProductId = 'niarim_premium_yearly';
  static const Set<String> _productIds = {monthlyProductId, yearlyProductId};

  // Billing Clientをサポートしない環境のテストで初期化しないよう遅延生成する。
  final InAppPurchase? _store;
  InAppPurchase get _iap => _store ?? InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isPremium = false;
  DateTime? _playVerifiedUntil;
  String? _playVerifiedOwner;
  Timer? _playExpiryTimer;
  Timer? _playRefreshTimer;
  Future<Map<String, dynamic>> Function(String, String)? _playVerifier;
  Future<bool> Function()? _playPreflight;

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
          if (_storeAvailable && _playVerifier != null) _refreshVerifiedPlay(),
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
    required Future<bool> Function() canPurchase,
  }) {
    _playVerifier = verify;
    _playPreflight = canPurchase;
    if (_storeAvailable && _boundGoogleAuth?.account != null) {
      unawaited(_restorePlayPurchasesSilently());
    }
  }

  Future<void> _restorePlayPurchasesSilently() async {
    try {
      await restorePurchases();
    } catch (_) {
      // A transient Play outage cannot grant access.
    }
  }

  void _invalidatePlayPremium() {
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    _playVerifiedUntil = null;
    _playVerifiedOwner = null;
    _verifiedExpiryDate = null;
    _isPremium = false;
    notifyListeners();
  }

  /// A device flag/receipt callback alone cannot prove subscription ownership.
  bool get hasVerifiedPlayPremium {
    final now = DateTime.now();
    return _isPremium &&
        _verifiedExpiryDate?.isAfter(now) == true &&
        _playVerifiedUntil?.isAfter(now) == true &&
        _playVerifiedOwner != null &&
        _playVerifiedOwner == _boundGoogleAuth?.account?.id;
  }

  @visibleForTesting
  static bool isValidPlayVerification(
    Map<String, dynamic> value,
    String productId,
    DateTime now,
  ) {
    final expiry = value['expiresAtEpochMs'];
    final until = value['verifiedUntilEpochMs'];
    final nowMs = now.millisecondsSinceEpoch;
    return value['verified'] == true &&
        value['productId'] == productId &&
        expiry is int &&
        until is int &&
        expiry > nowMs &&
        until > nowMs &&
        until <= expiry &&
        until <= nowMs + const Duration(minutes: 16).inMilliseconds;
  }

  void _applyVerifiedPlayPremium(
    Map<String, dynamic> response,
    String ownerId,
  ) {
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    final expiry = DateTime.fromMillisecondsSinceEpoch(
      response['expiresAtEpochMs'] as int,
    );
    final until = DateTime.fromMillisecondsSinceEpoch(
      response['verifiedUntilEpochMs'] as int,
    );
    _verifiedExpiryDate = expiry;
    _playVerifiedUntil = until;
    _playVerifiedOwner = ownerId;
    _isPremium = true;
    final remaining = until.difference(DateTime.now());
    if (remaining > const Duration(minutes: 1)) {
      _playRefreshTimer = Timer(remaining - const Duration(minutes: 1), () {
        if (_boundGoogleAuth?.account?.id == ownerId) {
          unawaited(_restorePlayPurchasesSilently());
        }
      });
    }
    _playExpiryTimer = Timer(
      remaining > Duration.zero ? remaining : Duration.zero,
      () {
        if (_playVerifiedOwner == ownerId && _playVerifiedUntil == until) {
          final paidTermStillActive =
              _verifiedExpiryDate?.isAfter(DateTime.now()) == true;
          _verificationUnavailable |= paidTermStillActive;
          _invalidatePlayPremium();
        }
      },
    );
    notifyListeners();
  }

  // Only the authenticated backend may provide coin-purchased Premium.
  // This is intentionally not an editable SharedPreferences entitlement.
  DateTime? _serverCoinPremiumExpiresAt;
  String? _serverCoinPremiumOwnerId;
  Timer? _coinPremiumExpiryTimer;
  // Valid only for the currently verified account and a short online lease.
  // A cached/local setting can never turn these rights on.
  final Map<String, DateTime> _serverCoinBenefitExpiries = {};
  String? _serverCoinBenefitOwner;
  DateTime? _serverCoinBenefitsVerifiedUntil;
  Timer? _coinBenefitsLeaseTimer;
  GoogleAuthService? _boundGoogleAuth;
  String? _lastGoogleAccountId;

  /// A purchased coin entitlement must not follow the device to another user.
  /// Bind once at app startup even when the rewards screen is never opened.
  void bindGoogleAuth(GoogleAuthService auth) {
    if (identical(_boundGoogleAuth, auth)) return;
    _boundGoogleAuth?.removeListener(_onGoogleAccountChanged);
    _boundGoogleAuth = auth;
    _lastGoogleAccountId = auth.account?.id;
    _coinPremiumExpiryTimer?.cancel();
    _serverCoinPremiumExpiresAt = null;
    _serverCoinPremiumOwnerId = null;
    _clearServerCoinBenefits();
    _invalidatePlayPremium();
    auth.addListener(_onGoogleAccountChanged);
    notifyListeners();
  }

  void _onGoogleAccountChanged() {
    final current = _boundGoogleAuth?.account?.id;
    if (current == _lastGoogleAccountId) return;
    _lastGoogleAccountId = current;
    _refreshOwner = null;
    _refreshMarker = null;
    _refreshInFlight = null;
    _verificationUnavailable = false;
    applyServerCoinPremiumExpiry(null);
    _clearServerCoinBenefits();
    _invalidatePlayPremium();
    if (current != null && _storeAvailable && _playVerifier != null) {
      unawaited(_restorePlayPurchasesSilently());
    }
  }

  bool get hasCoinPremium {
    final expiresAt = _serverCoinPremiumExpiresAt;
    if (expiresAt == null || !expiresAt.isAfter(DateTime.now())) return false;
    final account = _boundGoogleAuth?.account;
    return account != null && _serverCoinPremiumOwnerId == account.id;
  }

  /// Only an account-matched, authenticated API response may update expiry.
  void applyServerCoinPremiumExpiry(DateTime? expiresAt, {String? accountId}) {
    final auth = _boundGoogleAuth;
    // A full Premium grant must never be installed without a bound,
    // authenticated owner, even if a caller passes a future expiry.
    if (expiresAt != null &&
        (auth?.account == null ||
            accountId == null ||
            auth!.account!.id != accountId)) {
      return;
    }
    _coinPremiumExpiryTimer?.cancel();
    _serverCoinPremiumExpiresAt = expiresAt;
    _serverCoinPremiumOwnerId = expiresAt == null ? null : accountId;
    if (expiresAt != null && expiresAt.isAfter(DateTime.now())) {
      _coinPremiumExpiryTimer = Timer(expiresAt.difference(DateTime.now()), () {
        _serverCoinPremiumExpiresAt = null;
        _serverCoinPremiumOwnerId = null;
        notifyListeners();
      });
    }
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

  void _clearServerCoinBenefits() {
    _coinFeatureExpiryTimer?.cancel();
    _coinBenefitsLeaseTimer?.cancel();
    _coinBenefitsLeaseTimer = null;
    _serverCoinBenefitExpiries.clear();
    _serverCoinBenefitOwner = null;
    _serverCoinBenefitsVerifiedUntil = null;
    notifyListeners();
  }

  /// Consume only an authenticated reward-state response; account mismatches
  /// are ignored so a slow request cannot unlock another signed-in user.
  /// Rights expire locally after 15 minutes unless renewed by the backend.
  void applyServerCoinBenefitEntitlements(
    List<dynamic>? entitlements, {
    required String accountId,
  }) {
    if (_boundGoogleAuth?.account?.id != accountId) return;
    _coinBenefitsLeaseTimer?.cancel();
    _serverCoinBenefitExpiries.clear();
    _serverCoinBenefitOwner = accountId;
    final now = DateTime.now();
    final verifiedUntil = now.add(const Duration(minutes: 15));
    _serverCoinBenefitsVerifiedUntil = verifiedUntil;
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
      final expiry = DateTime.fromMillisecondsSinceEpoch(millis);
      _serverCoinBenefitExpiries[name] = expiry;
    }
    _scheduleCoinFeatureExpiry();
    _coinBenefitsLeaseTimer = Timer(const Duration(minutes: 15), () {
      if (_serverCoinBenefitExpiries.values.any(
        (d) => d.isAfter(DateTime.now()),
      )) {
        _verificationUnavailable = true;
      }
      _clearServerCoinBenefits();
    });
    notifyListeners();
  }

  void _scheduleCoinFeatureExpiry() {
    _coinFeatureExpiryTimer?.cancel();
    final now = DateTime.now();
    final next = _serverCoinBenefitExpiries.values
        .where((date) => date.isAfter(now))
        .fold<DateTime?>(
          null,
          (earliest, date) =>
              earliest == null || date.isBefore(earliest) ? date : earliest,
        );
    if (next == null || !next.isBefore(_serverCoinBenefitsVerifiedUntil!)) {
      return;
    }
    _coinFeatureExpiryTimer = Timer(next.difference(now), () {
      _scheduleCoinFeatureExpiry();
      notifyListeners();
    });
  }

  /// A server grant is for one account, one known feature and one bounded
  /// lease. A phone-side saved value, unknown benefit or expired grant fails.
  bool isServerCoinBenefitActive(String benefit) {
    if (!_allowedCoinBenefits.contains(benefit)) return false;
    final account = _boundGoogleAuth?.account?.id;
    if (account == null || account != _serverCoinBenefitOwner) return false;
    final now = DateTime.now();
    final until = _serverCoinBenefitsVerifiedUntil;
    final expiry = _serverCoinBenefitExpiries[benefit];
    return until != null &&
        now.isBefore(until) &&
        expiry != null &&
        now.isBefore(expiry);
  }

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
    // A locally editable preference is never a billable Premium entitlement.
    _isPremium = false;
    final purchaseMillis = prefs.readInt('premium_purchase_date');
    if (purchaseMillis != null) {
      _purchaseDate = dateTimeFromSavedMillis(
        'premium_purchase_date',
        purchaseMillis,
      );
    }
    _purchasedProductId = prefs.readString('premium_purchase_product_id');

    await refreshStoreProducts();
  }

  bool _loadingStoreProducts = false;

  Future<void> refreshStoreProducts() async {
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

  void _subscribeToPurchases() {
    _subscription ??= _iap.purchaseStream.listen(
      (purchases) async {
        final completion = _playRefreshCompletion;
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
    if (_boundGoogleAuth?.account == null ||
        _playVerifier == null ||
        _playPreflight == null) {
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
      final ready = await Future<bool>.sync(
        _playPreflight!,
      ).onError((_, _) => false);
      if (_disposed) return false;
      if (!ready || _boundGoogleAuth?.account?.id != startingAccount) {
        _purchaseError = verifierUnavailable;
        return false;
      }
      if (_pendingProductIds.isNotEmpty) return false;
      _pendingProductIds.add(productId);
      final started = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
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
    } finally {
      _openingCheckout = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 「購入を復元」：Google Playの購入を読み直し、サーバーで確かめ終えて
  /// から結果を返す（以前は読み直しを頼んだだけで「復元しました」と出し、
  /// 未ログイン・購入が無いときも同じ文だった）。
  Future<PlayRestoreResult> restorePlayPurchase() async {
    if (_disposed) return PlayRestoreResult.failed;
    if (_boundGoogleAuth?.account == null || _playVerifier == null) {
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

  /// 購入の復元（機種変更・再インストール時）。
  Future<void> restorePurchases() async {
    if (!_storeAvailable) return;
    await _iap.restorePurchases();
  }

  Future<bool> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    var checked = true;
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
            _purchaseError = purchaseNotConfirmed;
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
              _invalidatePlayPremium();
              _purchaseError = noValidPurchase;
              break;
            }
            _applyVerifiedPlayPremium(result, accountId);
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
            _purchaseError = verificationFailed;
            // Leave purchase unacknowledged for a verified retry.
          }
          break;
        case PurchaseStatus.error:
          _pendingProductIds.remove(purchase.productID);
          _purchaseError = purchaseFailed;
          break;
        case PurchaseStatus.canceled:
          _pendingProductIds.remove(purchase.productID);
          break;
      }
      if (purchase.pendingCompletePurchase && verifiedAndReadyToAcknowledge) {
        await _iap.completePurchase(purchase);
      }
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
    _coinBenefitsLeaseTimer?.cancel();
    _playExpiryTimer?.cancel();
    _playRefreshTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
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
