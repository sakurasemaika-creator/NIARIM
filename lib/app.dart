import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'l10n/app_localizations.dart';
import 'router.dart';
import 'screens/community/widgets/community_floating_preview.dart';
import 'services/home_widget_refresh.dart';
import 'services/home_widget_bridge.dart';
import 'services/home_widget_service.dart';
import 'services/ad_placement_policy.dart';
import 'services/ad_modal_visibility_observer.dart';
import 'services/brush_service.dart';
import 'services/project_service.dart';
import 'services/premium_service.dart';
import 'services/google_auth_service.dart';
import 'services/community_service.dart';
import 'services/push_notification_service.dart';
import 'services/settings_service.dart';
import 'services/theme_service.dart';
import 'utils/app_error_reporter.dart';
import 'utils/app_locale.dart';
import 'utils/runtime_platform.dart';
import 'widgets/app_scroll_behavior.dart';
import 'widgets/app_chip_theme.dart';
import 'widgets/app_toast_messenger.dart';
import 'widgets/pc_density.dart';
import 'widgets/responsive.dart';
import 'widgets/pointer_back_and_escape.dart';
import 'widgets/save_failure_notice.dart';
import 'widgets/ad_banner_mock_widget.dart';

class _AdPlacementNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class NiarimApp extends StatefulWidget {
  const NiarimApp({super.key});

  @override
  State<NiarimApp> createState() => _NiarimAppState();
}

class _NiarimAppState extends State<NiarimApp> with WidgetsBindingObserver {
  final _homeWidgetBridge = HomeWidgetBridge();
  final _AdPlacementNotifier _adPlacementRefresh = _AdPlacementNotifier();
  bool _adRefreshQueued = false;
  PushNotificationService? _pushNotifications;

  /// Router delegates may notify while a child widget is building.
  /// Rebuilding the root ad frame synchronously in that phase throws a
  /// Flutter "markNeedsBuild called during build" assertion.
  /// Coalesce route/modal updates into the next post-frame callback.
  void _scheduleAdPlacementRefresh() {
    if (_adRefreshQueued || !mounted) return;
    _adRefreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _adRefreshQueued = false;
      if (mounted) _adPlacementRefresh.refresh();
    });
  }

  /// 直近にウィジェットへ書き出した「テーマ色＋表示言語」。ウィジェットの
  /// 意匠はテーマ配色と文言の両方を焼き込んだ画像なので、どちらが変わっても
  /// 焼き直す必要がある。
  Object? _lastPushedWidgetKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appRouter.routerDelegate.addListener(_scheduleAdPlacementRefresh);
    adModalVisibilityObserver.isModalVisible.addListener(
      _scheduleAdPlacementRefresh,
    );
    adModalVisibilityObserver.hidesBanner.addListener(
      _scheduleAdPlacementRefresh,
    );
    adModalVisibilityObserver.pageTaskRunning.addListener(
      _scheduleAdPlacementRefresh,
    );
    // ホーム画面ウィジェットのタップで指定されたルートを開く。
    // go()ではなくpush()を使う（go()は履歴を丸ごと置き換えるため、
    // ウィジェット経由で入った画面から戻れなくなる）。
    _homeWidgetBridge.onRoute = (route) {
      if (!mounted) return;
      // 作品ウィジェットの行き先は起動画面（'/'）＝Routerの初期位置なので、
      // 冷たい起動では既にそこに居る。そのままpushすると起動画面が二重に
      // 積まれるため、今いる場所と同じなら何もしない。
      final current = appRouter.routerDelegate.currentConfiguration.uri
          .toString();
      if (current == route) return;
      appRouter.push(route);
    };
    // Routerが最初のルートを構築し終える前にpush()すると遷移が失われる
    // ため、最初のフレームが出てから起動時ルートを取りに行く。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _homeWidgetBridge.init();
      if (PushNotificationService.firebaseAvailable) {
        _pushNotifications = PushNotificationService(
          auth: context.read<GoogleAuthService>(),
          community: context.read<CommunityService>(),
          settings: context.read<SettingsService>(),
        )..start();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An unfocused/backgrounded editor is not active creative time.
    // Short sessions are flushed and the optional pilot sends stop=true.
    final projects = context.read<ProjectService>();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      projects.pauseWorkTracking();
      // 裏へ回ったまま終わらされても、変えたブラシの太さを失わない。
      context.read<BrushService?>()?.commitRememberedValues();
      if (state == AppLifecycleState.hidden ||
          state == AppLifecycleState.paused) {
        // Google Play Product Requirements (2027-02-15): release bitmap
        // memory while the UI is not visible.
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      }
    } else if (state == AppLifecycleState.resumed) {
      projects.resumeWorkTracking();
      _pushNotifications?.resync();
      final premium = context.read<PremiumService?>();
      if (premium != null) unawaited(premium.refreshBenefits());
    }
  }

  @override
  void didHaveMemoryPressure() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouter.routerDelegate.removeListener(_scheduleAdPlacementRefresh);
    adModalVisibilityObserver.isModalVisible.removeListener(
      _scheduleAdPlacementRefresh,
    );
    adModalVisibilityObserver.hidesBanner.removeListener(
      _scheduleAdPlacementRefresh,
    );
    adModalVisibilityObserver.pageTaskRunning.removeListener(
      _scheduleAdPlacementRefresh,
    );
    _pushNotifications?.dispose();
    _adPlacementRefresh.dispose();
    super.dispose();
  }

  /// テーマカラー・表示言語が変わったらウィジェットの見た目も追従させる
  /// （HomeWidgetServiceが「テーマ追従」設定のときだけ配色が変わるが、
  /// ショートカットウィジェットの文言はどちらの設定でも言語に追従する）。
  ///
  /// ここの`context`は`MaterialApp.router`より**上**にいるため
  /// `AppLocalizations.of(context)`はnullになる。表示言語はアプリ自身の
  /// 設定（`SettingsService.language`）で決まるので、そのロケールから
  /// 直接引く。
  void _syncHomeWidgets(
    BuildContext context,
    ThemeService themeService,
    Locale locale,
  ) {
    // ホーム画面ウィジェットはAndroid/iOSだけの仕組み。Windows等の
    // デスクトップでは置く場所が無いので、意匠PNGの焼き直し自体を行わない
    // （ネイティブ側の更新要求はHomeWidgetBridgeが握りつぶすが、画像生成の
    // 無駄な負荷まで起動直後に払わない）。
    if (!supportsMobilePluginRuntime) return;
    // 3種類とも作品のフレームを表示できるので、どの種類の選んだ作品・
    // 見た目が変わっても書き出し直す。
    final selections = context.select<HomeWidgetService, String>(
      (service) => [
        for (final kind in HomeWidgetKind.values)
          '${service.showsArtwork(kind)}:${service.artworkOf(kind)?.projectId}',
      ].join('|'),
    );
    final ids = [
      for (final kind in HomeWidgetKind.values)
        context.read<HomeWidgetService>().artworkOf(kind)?.projectId,
    ];
    final artworks = context.select<ProjectService, String>(
      (projects) => [
        for (final id in ids) homeWidgetArtworkState(projects, id).toString(),
      ].join('|'),
    );
    final key = (
      themeService.current.accentColor.toARGB32(),
      locale,
      selections,
      artworks,
    );
    if (_lastPushedWidgetKey == key) return;
    _lastPushedWidgetKey = key;
    final widgets = context.read<HomeWidgetService>();
    final projects = context.read<ProjectService>();
    // build中に非同期処理を始めないよう、フレーム確定後に回す。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastPushedWidgetKey != key) return;
      // Nobody waits for this: a picture that cannot be written (no room,
      // the folder gone) goes to the error log instead of the zone.
      refreshHomeWidgets(
        widgets: widgets,
        projects: projects,
        theme: themeService,
        l10n: lookupAppLocalizations(locale),
      ).catchError(AppErrorReporter.record);
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeService = context.watch<ThemeService>();
    // 表示言語（日本語・English・简体中文・한국어・繁體中文・Français・Españolの7言語対応）。
    final language = context.select<SettingsService, String>(
      (settings) => settings.language,
    );
    _syncHomeWidgets(context, themeService, localeFromLanguageCode(language));
    return MaterialApp.router(
      title: 'NIARIM',
      debugShowCheckedModeBanner: false,
      // 本文の書体の列は表示言語で変わる（中国語はNoto Serif SCを主に）。
      theme: themeService.themeDataFor(localeFromLanguageCode(language)),
      scrollBehavior: const AppScrollBehavior(),
      routerConfig: appRouter,
      locale: localeFromLanguageCode(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // 画面全体を覆う一番外側でポインターイベントの種類を監視し、
      // マウス・スタイラス（ペンタブ等）の接続をSettingsServiceへ伝える。
      // CommunityFloatingPreview（コミュニティのフローティング動画
      // プレビュー）は、ルーティングされる画面（child）の外側・
      // 画面遷移をまたいで常に生き続ける層にStackでかぶせることで、
      // 「他の画面を見ながら再生し続けられる」という要件を満たしている。
      builder: (context, child) => PointerBackAndEscape(
        // マウスの戻るボタンはどの画面でも戻る。Escは、Escへ別の意味を
        // 持たせている画面（ホーム・広場・キャンバス・タイムライン・
        // 制作画面・ヘルプ・ショートカット設定）とダイアログ表示中を
        // 除いて戻る。
        canEscapeBack: () {
          if (adModalVisibilityObserver.isModalVisible.value) return false;
          final route = appRouter.routerDelegate.currentConfiguration.uri.path;
          const excludedExact = {
            '/',
            '/home',
            '/shared',
            '/trash',
            '/community',
            '/help',
            '/settings/shortcuts',
          };
          if (excludedExact.contains(route)) return false;
          const excludedPrefixes = ['/canvas/', '/timeline/', '/making/'];
          return !excludedPrefixes.any(route.startsWith);
        },
        routeListenable: appRouter.routerDelegate,
        onBack: () {
          appRouter.routerDelegate.navigatorKey.currentState?.maybePop();
        },
        child: AppChipTheme(
          child: Listener(
            onPointerDown: (e) =>
                context.read<SettingsService>().notifyPointerDeviceSeen(e.kind),
            onPointerHover: (e) =>
                context.read<SettingsService>().notifyPointerDeviceSeen(e.kind),
            behavior: HitTestBehavior.translucent,
            // Keep one anchored banner on content-bearing routes, including
            // creative canvas and timeline. Menu-only, empty, legal, paywall
            // and modal alert states remain excluded for ad quality. While an
            // export or another long task runs, free users see the banner.
            child: ListenableBuilder(
              listenable: _adPlacementRefresh,
              builder: (context, _) {
                final route =
                    appRouter.routerDelegate.currentConfiguration.uri.path;
                final projects = context.watch<ProjectService>();
                final community = context.watch<CommunityService>();
                final hasLocalContent = switch (route) {
                  '/home' =>
                    projects.projects.isNotEmpty ||
                        projects.shared.isNotEmpty ||
                        projects.trash.isNotEmpty,
                  '/shared' => projects.shared.isNotEmpty,
                  '/trash' => projects.trash.isNotEmpty,
                  '/community' => community.discoverableWorks.isNotEmpty,
                  _ when route.startsWith('/community/work/') =>
                    community.byId(
                          route.substring('/community/work/'.length),
                        ) !=
                        null,
                  _ => true,
                };
                return AdPersistentRootFrame(
                  coinPlacementKey: coinAdBenefitForRoute(route),
                  route: route,
                  allowBanner: topBannerAllowed(
                    path: route,
                    // Windows版のハウスバナーは自社宣伝なので、空の
                    // 一覧でも初回フレームから枠を出して、作品が
                    // 増えたときにレイアウトが跳ねないようにする
                    // （AdMobの空画面禁止はスマホ版だけの決まり）。
                    hasLocalContent: isWindowsDesktop || hasLocalContent,
                    pageTaskRunning:
                        adModalVisibilityObserver.pageTaskRunning.value,
                    // A popup route leaves only an alert/confirmation visible;
                    // a processing popup keeps the banner.
                    popupHidesBanner:
                        adModalVisibilityObserver.hidesBanner.value,
                    releaseBuild: kReleaseMode,
                  ),
                  // 知らせ（SnackBar）の出し先は、画面とプレビューを包むこの
                  // 1つだけ（5秒以内に、少しずつ薄くなって消える）。通知を
                  // 受けたときに使うキーもここへ渡す。
                  child: AppToastMessenger(
                    key: PushNotificationService.scaffoldMessengerKey,
                    // 背景の保存の失敗は、どの画面にいてもここで知らせる。
                    child: SaveFailureNotice(
                      // ボタンの意味説明はスマホ版は長押し・PC版はホバー
                      // （アプリ内全部共通。画面・ダイアログ・シートは
                      // Navigator＝childの中なのでここで包めば届く）。
                      child: PcHoverTooltipScope(
                        // スマホアプリ版のPCモード（片側ドック幅を含む）も
                        // PCソフト版と同じホバー説明にする。
                        pcMode:
                            workspaceLayout(context) != WorkspaceLayout.phone,
                        child: Stack(
                          children: [
                            child!,
                            CommunityFloatingPreview(
                              obscured: adModalVisibilityObserver
                                  .isModalVisible
                                  .value,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
