import 'package:niarim/services/theme_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:provider/provider.dart';

import '../services/ad_placement_policy.dart';
import '../services/premium_service.dart';
import '../services/admob_provider.dart';
import '../services/advertising_service.dart';
import 'ad_live_slot_widget.dart';
import 'house_ad_banner.dart';
import '../utils/runtime_platform.dart';
import '../l10n/app_localizations.dart';

/// Map exactly the three editable app areas that offer scoped coin ad removal.
/// All other routes retain the normal advertising policy; allAds is global.
String? coinAdBenefitForRoute(String route) {
  if (route == '/home' ||
      route == '/shared' ||
      route == '/trash' ||
      route.startsWith('/home/')) {
    return 'projectListAds';
  }
  if (route == '/canvas' || route.startsWith('/canvas/')) return 'canvasAds';
  if (route == '/timeline' || route.startsWith('/timeline/')) {
    return 'timelineAds';
  }
  return null;
}

/// SafeAreaの上端を除いた、横長広告専用領域の高さ。
const double kPersistentHorizontalAdMockExtent = 74;
const double _fixedBannerWidth = 320;

/// Widget-test-only visual evidence switch; cannot affect release builds.
/// Shows the *mock* banner in production screen geometry without requesting
/// AdMob SDK ads or changing premium/consent checks in shipped builds.
const bool kNiarimAdSnapshotPreview =
    !kReleaseMode &&
    bool.fromEnvironment('NIARIM_AD_AUDIT_PREVIEW', defaultValue: false);
const double _minimumPageHeightWithBanner = 320;

/// Supported Google fixed-size units (dp), chosen conservatively by physical
/// form factor. Full-banner and leaderboard are tablet/DeX widths only.
/// Never scale the Google ad: keep its container at exactly the requested size.
Size? bannerSizeForViewport({
  required double availableWidth,
  required double availableHeight,
  required bool tabletLayout,
}) {
  final banner = tabletLayout && availableWidth >= 728
      ? const Size(728, 90)
      : tabletLayout && availableWidth >= 468
      ? const Size(468, 60)
      : availableWidth >= _fixedBannerWidth
      ? const Size(320, 50)
      : null;
  if (banner == null ||
      availableHeight < banner.height + 24 + _minimumPageHeightWithBanner) {
    return null;
  }
  return banner;
}

/// アプリ全体で上部バナーを1つ保持する共通フレーム。
///
/// MaterialApp.router.builderに配置することで、GoRouterの画面遷移時や
/// ダイアログ表示中にも同じ広告ウィジェットを保持する。
/// 既存のAdMockPageFrameで個別にラップされたルートは、
/// [_PersistentAdRootMarker]を検出すると二重の広告枠を作らない。
/// UI単体テストでAdMockPageFrameだけを構築した場合は、
/// 従来どおり単独のレイアウト検証ができる。
class AdPersistentRootFrame extends StatelessWidget {
  final Widget child;
  final String? route;
  final bool allowBanner;
  final String? coinPlacementKey;

  const AdPersistentRootFrame({
    super.key,
    required this.child,
    this.allowBanner = true,
    this.route,
    this.coinPlacementKey,
  });

  @override
  Widget build(BuildContext context) {
    return AdMockPageFrame(
      allowBanner: allowBanner,
      route: route,
      coinPlacementKey: coinPlacementKey,
      child: _PersistentAdRootMarker(
        allowBanner: allowBanner,
        route: route,
        coinPlacementKey: coinPlacementKey,
        child: child,
      ),
    );
  }
}

/// ルート側フレームの判定を、左レール画面の本文側バナー枠
/// （[PcRailBannerSlot]）へ渡す。バナーの可否（空画面・ポップアップ等）は
/// ルート側の1か所で決め、枠の置き場所だけ画面側が選ぶ。
class _PersistentAdRootMarker extends InheritedWidget {
  const _PersistentAdRootMarker({
    required this.allowBanner,
    required this.route,
    required this.coinPlacementKey,
    required super.child,
  });

  final bool allowBanner;
  final String? route;
  final String? coinPlacementKey;

  @override
  bool updateShouldNotify(_PersistentAdRootMarker oldWidget) =>
      allowBanner != oldWidget.allowBanner ||
      route != oldWidget.route ||
      coinPlacementKey != oldWidget.coinPlacementKey;
}

/// PC幅で左レールを持つ画面の、レール右の本文側に置く上部バナー枠。
///
/// 画面全体の上にバナーを置くと、バナーの有無でレールの開始位置が
/// 跳ねる（Windows版UI監査2026-12-21）。Windows版のハウスバナーも、
/// Android版PCモード（タブレット・DeX等）のAdMobバナーも、同じく
/// 本文側の固定枠へ入れてレールを全高に保つ。可否の判定はルート側
/// フレーム（空画面ではAdMobを出さない等）をそのまま使う。ルート側
/// フレームの無い単体テスト等では、Windows版だけ従来どおり
/// ルートの対象判定で出す（Android版は枠を作らない）。
class PcRailBannerSlot extends StatelessWidget {
  const PcRailBannerSlot({super.key, required this.route});

  final String? route;

  @override
  Widget build(BuildContext context) {
    final marker = context
        .dependOnInheritedWidgetOfExactType<_PersistentAdRootMarker>();
    final route = this.route ?? marker?.route;
    if (route == null || !isPcRailRoute(route)) {
      return const SizedBox.shrink();
    }
    if (marker == null) {
      if (!isWindowsDesktop || !isBannerEligibleRoute(route)) {
        return const SizedBox.shrink();
      }
    } else if (!marker.allowBanner) {
      return const SizedBox.shrink();
    }
    final premium = context.watch<PremiumService?>();
    final coinKey = marker?.coinPlacementKey ?? coinAdBenefitForRoute(route);
    final adFree =
        premium != null &&
        (premium.isPremium ||
            premium.isServerCoinBenefitActive('allAds') ||
            (coinKey != null && premium.isServerCoinBenefitActive(coinKey)));
    final houseAd = isWindowsDesktop;
    final ads = context.watch<AdvertisingService?>();
    final media = MediaQuery.of(context);
    if (media.viewInsets.bottom > 0) return const SizedBox.shrink();
    if (!houseAd &&
        (adFree ||
            (ads != null && !ads.shouldShowAds && !kNiarimAdSnapshotPreview) ||
            (ads != null &&
                !kNiarimAdSnapshotPreview &&
                AdMobProvider.bannerAdUnitId.isEmpty))) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = bannerSizeForViewport(
          availableWidth: constraints.maxWidth,
          availableHeight: media.size.height - media.padding.vertical,
          tabletLayout: media.size.shortestSide >= 600,
        );
        if (size == null) return const SizedBox.shrink();
        return _AdBannerMockSlot(
          live: ads != null && !kNiarimAdSnapshotPreview,
          size: size,
          hidePremiumPromotion: adFree,
        );
      },
    );
  }
}

/// 横長広告を配置できる通常画面に専用領域を確保するフレーム。
///
/// 広告を各画面のAppBar・FAB・ツールバーへ直接置くと、画面ごとの実装漏れや
/// 操作ボタンとの近接が起きるため、ページ本体とは別の固定領域へ分離する。
/// 画面最上部のステータスバー／切り欠き領域は[SafeArea]で避け、ページ側
/// からは上部paddingを取り除いて二重の余白が生じないようにする。
/// 実機ではGoogleテスト広告を使い、widget testにはモックを残す。
class AdMockPageFrame extends StatefulWidget {
  final Widget child;
  final String? route;
  final bool allowBanner;
  final String? coinPlacementKey;

  const AdMockPageFrame({
    super.key,
    required this.child,
    this.allowBanner = true,
    this.route,
    this.coinPlacementKey,
  });

  @override
  State<AdMockPageFrame> createState() => _AdMockPageFrameState();
}

class _AdMockPageFrameState extends State<AdMockPageFrame> {
  String? _lastRoute;
  bool _wasAdFree = false;

  @override
  Widget build(BuildContext context) {
    // The persistent root owns the only banner for the entire app.
    // Individual GoRouter/MaterialPageRoute wrappers remain for isolated
    // tests and legacy call sites, but must not create duplicate ads.
    if (context.dependOnInheritedWidgetOfExactType<_PersistentAdRootMarker>() !=
        null) {
      return widget.child;
    }
    final premium = context.watch<PremiumService>();
    final adFree =
        premium.isPremium ||
        premium.isServerCoinBenefitActive('allAds') ||
        (widget.coinPlacementKey != null &&
            premium.isServerCoinBenefitActive(widget.coinPlacementKey!));
    final route = widget.route;
    if (route != _lastRoute) {
      _lastRoute = route;
      _wasAdFree = false;
    }
    // Once the editor has no banner, a right expiring must not move its canvas.
    final editing =
        route != null &&
        (route.startsWith('/canvas/') || route.startsWith('/timeline/'));
    _wasAdFree = editing && (_wasAdFree || adFree);
    // Standalone widget tests omit AdvertisingService; production always
    // provides it, and canRequestAds gates real SDK requests.
    final ads = context.watch<AdvertisingService?>();
    final safe = MediaQuery.paddingOf(context);
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep the fixed banner at its intended size and leave enough room
        // for the page to scroll and expose its controls in short windows.
        final bannerSize = bannerSizeForViewport(
          availableWidth: constraints.maxWidth - safe.horizontal,
          availableHeight: constraints.maxHeight - safe.vertical,
          tabletLayout: media.size.shortestSide >= 600,
        );
        // A keyboard, accessibility IME or other system input surface can
        // put an ad beside rapidly touched text/controls; suppress it.
        final live = ads != null && !kNiarimAdSnapshotPreview;
        // PCソフト版（Windows）はAdMobの代わりに同じ枠へ自社宣伝を出す。
        // プレミアム加入者にも枠は出し、プレミアム宣伝だけを除く。
        final houseAd = isWindowsDesktop;
        // 左レールを持つ画面（PC幅）は、バナーをレール右の本文側の
        // 固定枠（PcRailShell）へ入れる。ここで出すとレールごと
        // 押し下げて、バナーの無い画面との遷移で跳ねる。Windows版の
        // ハウスバナーもAndroid版PCモードのAdMobも同じ扱い。
        final inRailContent =
            constraints.maxWidth >= 1024 && isPcRailRoute(route);
        final showSlot =
            !inRailContent &&
            widget.allowBanner &&
            (houseAd || !adFree) &&
            (houseAd || !_wasAdFree) &&
            media.viewInsets.bottom <= 0 &&
            (houseAd ||
                ads == null ||
                ads.shouldShowAds ||
                kNiarimAdSnapshotPreview) &&
            // A build without the banner unit keeps no empty band.
            (houseAd || !live || AdMobProvider.bannerAdUnitId.isNotEmpty) &&
            bannerSize != null;
        return Column(
          children: [
            if (showSlot)
              _AdBannerMockSlot(
                live: live,
                size: bannerSize,
                hidePremiumPromotion: adFree,
              )
            else
              const SizedBox.shrink(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: showSlot,
                child: widget.child,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// [MaterialPageRoute]で開く、ルーター外の画面にも広告フレームを適用する。
MaterialPageRoute<T> adMockMaterialPageRoute<T>({
  required WidgetBuilder builder,
}) {
  return MaterialPageRoute<T>(
    builder: (context) => AdMockPageFrame(child: builder(context)),
  );
}

class _AdBannerMockSlot extends StatelessWidget {
  const _AdBannerMockSlot({
    required this.live,
    required this.size,
    this.hidePremiumPromotion = false,
  });

  final bool live;
  final Size size;
  final bool hidePremiumPromotion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final houseAd = isWindowsDesktop;
    return Material(
      // ハウスバナーの左右の空白帯はテーマの背景と同色にして、
      // バナー左右端の境界を消す（作業画面を圧迫して見えた）。
      color: houseAd
          ? Theme.of(context).scaffoldBackgroundColor
          : scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: houseAd
              ? null
              : Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            // ステータスバーとはSafeAreaに加えて8dp、直下のAppBarや
            // 戻るボタンとは16dp離し、広告の誤タップを防ぐ。
            // 320dp幅の端末でもAdSize.bannerの実寸を確保できるよう、
            // 左右にはpaddingを置かない。実広告で利用可能幅が320dp未満に
            // なる場合は縮小せず、適応型バナーへ切り替えること。
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
            child: SizedBox(
              key: const Key('persistent-horizontal-ad-mock'),
              width: double.infinity,
              height: size.height,
              child: Center(
                child: isWindowsDesktop
                    ? HouseAdBanner(
                        size: size,
                        hidePremiumPromotion: hidePremiumPromotion,
                      )
                    : live
                    ? AdMobLiveSlot(
                        key: ValueKey('top-${size.width}x${size.height}'),
                        rectangle: false,
                        bannerSize: size,
                      )
                    : AdBannerMockWidget(bannerSize: size),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 広告バナー設置場所の検討用モック（試験配置）。
/// 実際のAdMob広告（AdvertisingService/AdBannerWidget）とは無関係で、
/// SDKの読み込みも課金も発生しない、見た目とサイズだけを模した
/// プレースホルダー。実際のAdSize.banner（320×50dp、非アダプティブ固定
/// サイズ）と同じ比率で表示し、実配置時の窮屈さ・干渉を事前に見た目で
/// 判断できるようにする。設置場所を正式決定したら、このモックは
/// 実際のAdBannerWidget（またはネイティブ広告等）へ置き換えること。
class AdBannerMockWidget extends StatelessWidget {
  const AdBannerMockWidget({super.key, this.bannerSize = const Size(320, 50)});

  final Size bannerSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: Key('fixed-banner-ad-mock'),
      width: bannerSize.width,
      height: bannerSize.height,
      decoration: BoxDecoration(
        color: ThemeService.activeColorScheme.onSurfaceVariant,
        border: Border.all(
          color: ThemeService.activeColorScheme.tertiary,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        l10n.adMockPlaceholderLabel,
        style: TextStyle(
          color: ThemeService.activeColorScheme.onSurface.withValues(
            alpha: 0.70,
          ),
          fontSize: 12,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// 書き出し・フィルター等の処理中画面に置く中型レクタングル広告。
/// 実際のAdSize.mediumRectangleと同じ300×250dpで、縮小せずに表示する
/// （AdvertisingServiceの無いwidget testではモック）。
class AdMediumRectangleMockWidget extends StatefulWidget {
  const AdMediumRectangleMockWidget({super.key});

  @override
  State<AdMediumRectangleMockWidget> createState() =>
      _AdMediumRectangleMockWidgetState();
}

class _AdMediumRectangleMockWidgetState
    extends State<AdMediumRectangleMockWidget> {
  bool _wasAdFree = false;

  @override
  Widget build(BuildContext context) {
    final ads = context.watch<AdvertisingService?>();
    final premium = context.watch<PremiumService>();
    _wasAdFree =
        _wasAdFree ||
        premium.isPremium ||
        premium.isServerCoinBenefitActive('allAds') ||
        premium.isServerCoinBenefitActive('processingAds');
    // PCソフト版（Windows）はプレミアム加入者にも自社宣伝を出す
    // （プレミアム宣伝だけ除く）。
    if (!isWindowsDesktop &&
        (_wasAdFree ||
            (ads != null && !ads.shouldShowAds && !kNiarimAdSnapshotPreview))) {
      return const SizedBox.shrink();
    }
    // AlertDialog uses intrinsic sizing, so LayoutBuilder cannot be placed
    // within its scrolling content. Compute from the actual logical viewport
    // instead: 4dp dialog insets + 6dp content insets on BOTH sides.
    // Never shrink or crop a 300x250 ad on narrow SP/DeX floating windows.
    final media = MediaQuery.of(context);
    final safeWidth = media.size.width - media.padding.horizontal;
    if (safeWidth < 320 || media.size.height - media.viewInsets.bottom < 360) {
      return const SizedBox.shrink();
    }
    if (isWindowsDesktop) {
      return Center(
        child: HouseAdBanner(
          size: const Size(300, 250),
          hidePremiumPromotion: _wasAdFree,
        ),
      );
    }
    return _mediumRectangleForAvailableSpace(context, ads);
  }

  Widget _mediumRectangleForAvailableSpace(
    BuildContext context,
    AdvertisingService? ads,
  ) {
    // Free users see the ad while they wait, in release builds too (NIARIM's
    // rectangle unit; Google's TEST unit in debug). A build without the
    // rectangle unit shows no ad and keeps no empty box, and an ad that
    // cannot be filled gives its room back to the progress.
    if (ads != null && !kNiarimAdSnapshotPreview) {
      if (AdMobProvider.mediumRectangleAdUnitId.isEmpty) {
        return const SizedBox.shrink();
      }
      return const Center(
        child: AdMobLiveSlot(rectangle: true, collapseWhenUnfilled: true),
      );
    }
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Container(
        key: Key('medium-rectangle-ad-mock'),
        width: 300,
        height: 250,
        decoration: BoxDecoration(
          color: ThemeService.activeColorScheme.onSurfaceVariant,
          border: Border.all(
            color: ThemeService.activeColorScheme.tertiary,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          l10n.adMediumRectangleMockPlaceholderLabel,
          style: TextStyle(
            color: ThemeService.activeColorScheme.onSurface.withValues(
              alpha: 0.70,
            ),
            fontSize: 12,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
