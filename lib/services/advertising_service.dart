import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../utils/runtime_platform.dart';
import 'premium_service.dart';
import 'ad_provider.dart';
import 'admob_provider.dart';

/// 広告表示の窓口。画面側はこのサービス経由でのみ広告を扱い、
/// 広告SDK（AdMob）へ直接依存しない。プレミアム時は全広告を非表示にする。
/// EEA・英国・スイスのユーザーへ広告を配信するには、IAB TCF準拠の
/// 同意管理プラットフォーム（CMP）の導入がGoogleのポリシーで必須と
/// なっている（2024年1月16日以降。Google AdMob Help「Google consent
/// management requirements for serving ads in the EEA, the UK, and
/// Switzerland」参照）。`google_mobile_ads`パッケージに同梱されている
/// UMP（User Messaging Platform）SDKを使い、広告SDK自体の初期化前に
/// 必ず同意フローを済ませる（`_canRequestAds`がtrueになるまで広告を
/// 一切リクエストしない）。追加のパッケージ依存は不要。
class AdvertisingService extends ChangeNotifier {
  final PremiumService premiumService;
  late AdProvider _provider;
  bool _initialized = false;
  // UMP（同意管理）フローの結果、広告をリクエストしてよいかどうか。
  // 同意フロー未実施・EEA等で同意未取得の間はfalseのままとし、
  // shouldShowAdsをfalseに固定して広告を一切表示しない。
  bool _canRequestAds = false;
  // One rewarded ad at a time: the login double-reward dialog and the
  // rewards screen can both offer one, and two loads racing would show
  // two full-screen ads (the second session settling as an ordinary ad
  // or not at all).
  bool _rewardedInFlight = false;

  AdvertisingService({required this.premiumService});

  Future<void> init() async {
    if (_initialized) return;

    _provider = AdMobProvider(onAdEvent: notifyListeners);
    // google_mobile_adsのUMPはAndroid/iOS専用。Windows上のwidget testや
    // Flutter WebでMethodChannelを呼ぶとMissingPluginExceptionが非同期に
    // 投げられ、アプリの起動自体が完了しなくなるため、対応OSでのみ実行する。
    // defaultTargetPlatformはwidget testでもAndroidを返すため、条件付き
    // import先で実際の実行OSを判定する（Webではdart:ioを読み込まない）。
    if (supportsMobilePluginRuntime) {
      await _requestConsentThenInitialize();
    }
    premiumService.addListener(_onPremiumChanged);
    _initialized = true;
  }

  /// UMP SDKで同意情報を取得・必要なら同意フォームを表示し、
  /// リクエスト可能と判定できた場合のみAdMob SDKを初期化する。
  Future<void> _requestConsentThenInitialize() async {
    final completer = Completer<void>();
    Future<void> finishUpConsentFlow() async {
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      if (_canRequestAds) {
        await _provider.initialize();
      }
      if (!completer.isCompleted) completer.complete();
    }

    // 本アプリは13歳未満のお子様を主な対象として意図的に情報を収集する
    // ものではない（プライバシーポリシー第5条）ため、
    // tagForUnderAgeOfConsentはfalseで要求する。
    final params = ConsentRequestParameters(tagForUnderAgeOfConsent: false);
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        } catch (_) {
          // フォームの読み込み・表示に失敗しても、以降の
          // canRequestAds()判定でリクエスト可否を最終確認する。
        }
        await finishUpConsentFlow();
      },
      (_) async {
        // 同意情報の更新自体に失敗した場合（通信エラー等）でも、
        // 既に同意取得済み・同意不要な地域であればcanRequestAds()が
        // trueを返すため、その場合のみ広告を有効化する
        // （Googleの公式サンプル実装と同じフォールバック方針）。
        await finishUpConsentFlow();
      },
    );
    return completer.future;
  }

  /// 広告の同意の記録（UMP SDKが端末に残すもの）を消す。全データを削除して
  /// 入れたばかりの状態に戻すとき、次の起動で同意フォームを出し直す
  /// （対象の地域だけ。対象外の地域では何も起こらない）。
  static Future<void> forgetConsent() async {
    if (!supportsMobilePluginRuntime) return;
    await ConsentInformation.instance.reset();
  }

  /// 設定画面等から「広告の同意設定を変更」ボタンを出すべきかどうか
  /// （EEA・英国等、同意管理の対象ユーザーにのみtrueを返す）。
  Future<PrivacyOptionsRequirementStatus> privacyOptionsRequirementStatus() {
    // UMP is Android/iOS only. On Windows (no advertisements) the plugin is
    // absent, so never call it: the consent button simply does not appear.
    if (!supportsMobilePluginRuntime) {
      return Future.value(PrivacyOptionsRequirementStatus.notRequired);
    }
    return ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
  }

  /// 同意設定（パーソナライズ広告の可否等）を後からユーザー自身が
  /// 変更できるようにするための、Googleの同意プライバシーオプション
  /// フォームを表示する（CMPとして必須の導線）。
  Future<void> showPrivacyOptionsForm() {
    if (!supportsMobilePluginRuntime) return Future.value();
    final completer = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) async {
      // 変更後、広告リクエスト可否が変わりうるため再判定する。
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      notifyListeners();
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  bool get shouldShowAds =>
      !premiumService.isPremium &&
      !premiumService.isServerCoinBenefitActive("allAds") &&
      _canRequestAds;

  /// Rewarded ads are USER-INITIATED and separate from normal placements.
  /// A paying Premium member may choose to accumulate coins for later use.
  /// Being Premium hides normal ads, but does not prevent optional rewards.
  bool get canOfferRewardedAds => _canRequestAds && supportsMobilePluginRuntime;

  /// Voluntary rewarded ad: the SDK callback never grants coins locally.
  /// Spendable coins are credited ONLY after Google signs the SSV event.
  /// Tells apart an ad watched long enough for the reward, an ad closed
  /// before that, and an ad that could not be loaded or shown.
  Future<RewardedAdResult> showRewardedCoinAd({
    required String adUnitId,
    required String customData,
    // Checked again once the ad has loaded, before it is shown: a caller
    // that was closed, left, or switched account while loading must not
    // have a full-screen ad appear over whatever is on screen now.
    bool Function()? shouldShow,
    // Completes when the viewer cancels on the loading screen. The load
    // then ends at once as [RewardedAdResult.cancelled] and an ad that
    // finishes loading afterwards is disposed without showing. A cancel
    // after the ad is already showing has no effect.
    Future<void>? cancelSignal,
    // Called just before the ad takes the screen, so the caller can take
    // its loading screen away.
    void Function()? onAdShown,
  }) async {
    if (_rewardedInFlight ||
        !canOfferRewardedAds ||
        !RegExp(r'^ca-app-pub-[0-9]{16}/[0-9]{10}$').hasMatch(adUnitId) ||
        !RegExp(
          r'^v[12][.]N[0-9a-f]{32}[.][0-9a-f-]{36}$',
        ).hasMatch(customData)) {
      return RewardedAdResult.notShown;
    }
    _rewardedInFlight = true;
    final completed = Completer<RewardedAdResult>();
    var earned = false;
    var shown = false;
    final loadDeadline = Timer(const Duration(seconds: 20), () {
      if (!completed.isCompleted) completed.complete(RewardedAdResult.notShown);
    });
    if (cancelSignal != null) {
      unawaited(
        cancelSignal.then((_) {
          if (!shown && !completed.isCompleted) {
            loadDeadline.cancel();
            completed.complete(RewardedAdResult.cancelled);
          }
        }),
      );
    }
    final load = RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) async {
          loadDeadline.cancel();
          if (completed.isCompleted || !(shouldShow?.call() ?? true)) {
            ad.dispose();
            if (!completed.isCompleted) {
              completed.complete(RewardedAdResult.notShown);
            }
            return;
          }
          try {
            await ad.setServerSideOptions(
              ServerSideVerificationOptions(customData: customData),
            );
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                ad.dispose();
                if (!completed.isCompleted) {
                  completed.complete(
                    earned
                        ? RewardedAdResult.rewarded
                        : RewardedAdResult.closedEarly,
                  );
                }
              },
              onAdFailedToShowFullScreenContent: (ad, error) {
                ad.dispose();
                if (!completed.isCompleted) {
                  completed.complete(RewardedAdResult.notShown);
                }
              },
            );
            if (completed.isCompleted) {
              // Cancelled while preparing: never show the ad.
              ad.dispose();
              return;
            }
            shown = true;
            onAdShown?.call();
            await ad.show(
              onUserEarnedReward: (ad, reward) {
                earned = true; // SSV, NOT this callback, credits the wallet.
              },
            );
          } catch (error) {
            ad.dispose();
            if (!completed.isCompleted) {
              completed.complete(RewardedAdResult.notShown);
            }
          }
        },
        onAdFailedToLoad: (error) {
          loadDeadline.cancel();
          if (!completed.isCompleted) {
            completed.complete(RewardedAdResult.notShown);
          }
        },
      ),
    );
    unawaited(
      load.catchError((Object _) {
        loadDeadline.cancel();
        if (!completed.isCompleted) {
          completed.complete(RewardedAdResult.notShown);
        }
      }),
    );
    return completed.future.whenComplete(() => _rewardedInFlight = false);
  }

  /// ロード済みバナー広告。未ロード・プレミアム時はnull（AdBannerWidgetが描画に使う）。
  BannerAd? get bannerAd => shouldShowAds ? _provider.currentBanner : null;

  /// ロード済み正方形広告。未ロード・プレミアム時はnull（処理中ダイアログが描画に使う）。
  BannerAd? get squareAd =>
      shouldShowAds &&
          !premiumService.isServerCoinBenefitActive("processingAds")
      ? _provider.currentSquareAd
      : null;

  void _onPremiumChanged() {
    if (premiumService.isPremium ||
        premiumService.isServerCoinBenefitActive("allAds")) {
      hideAllAds();
    }
    notifyListeners();
  }

  Future<void> showBanner(AdPosition position) async {
    if (!shouldShowAds) return;
    await _provider.showBanner(position);
  }

  Future<void> showSquareAd() async {
    if (!shouldShowAds ||
        premiumService.isServerCoinBenefitActive("processingAds")) {
      return;
    }
    await _provider.showSquareAd();
  }

  Future<void> hideAllAds() async {
    await _provider.hideAllAds();
    notifyListeners();
  }

  @override
  void dispose() {
    if (_initialized) {
      premiumService.removeListener(_onPremiumChanged);
      _provider.hideAllAds();
    }
    super.dispose();
  }
}

enum AdPosition { top, bottom }

/// How a rewarded ad ended. Only Google's signed server-side event credits
/// Opals; this says what to tell the viewer meanwhile.
enum RewardedAdResult {
  /// Watched long enough for the reward: Opals follow after Google confirms.
  rewarded,

  /// Closed before the reward: no Opals.
  closedEarly,

  /// Could not be loaded or shown.
  notShown,

  /// The viewer cancelled on the loading screen before the ad showed.
  cancelled,
}
