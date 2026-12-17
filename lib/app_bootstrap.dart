import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'engine/niapro_serializer.dart';
import 'engine/undo_manager.dart' as app_undo;
import 'services/advertising_service.dart';
import 'services/making_recorder.dart';
import 'services/premium_service.dart';
import 'services/project_service.dart';
import 'services/local_file_trash_service.dart';
import 'services/creator_edit_session_reporter.dart';
import 'services/settings_service.dart';
import 'services/performance_service.dart';
import 'services/brush_service.dart';
import 'services/autosave_service.dart';
import 'services/tone_service.dart';
import 'services/stamp_service.dart';
import 'services/filter_service.dart';
import 'services/theme_service.dart';
import 'services/save_tree_service.dart';
import 'services/autofill_preset_service.dart';
import 'services/material_service.dart';
import 'services/quick_tool_service.dart';
import 'services/custom_automation_service.dart';
import 'services/shortcut_service.dart';
import 'services/workspace_preset_service.dart';
import 'services/watermark_service.dart';
import 'services/share_intent_service.dart';
import 'services/font_service.dart';
import 'services/first_use_tooltip_service.dart';
import 'services/palette_service.dart';
import 'services/pixel_art_palette_service.dart';
import 'services/work_folder_service.dart';
import 'services/api/community_api.dart';
import 'services/api/niarim_api_config.dart';
import 'services/community_service.dart';
import 'services/community_preview_service.dart';
import 'services/google_auth_service.dart';
import 'services/home_widget_service.dart';
import 'services/storage_info_service.dart';
import 'services/export_storage.dart';
import 'utils/app_error_reporter.dart';

/// 起動処理のどこかが失敗したことを表す。[step]は失敗した初期化処理の
/// 名前で、起動失敗画面の詳細とエラー記録に出す。
class AppStartupException implements Exception {
  AppStartupException({
    required this.step,
    required this.error,
    required this.stackTrace,
    this.languageCode,
  });

  final String step;
  final Object error;
  final StackTrace stackTrace;

  /// 失敗する前に読めていた表示言語の設定。読めていなければnull
  /// （起動失敗画面は端末の言語で出す）。
  final String? languageCode;

  @override
  String toString() => 'Startup failed at $step: $error';
}

/// 各初期化処理の直前に、その処理の名前で呼ばれる。テストとデバッグ
/// ビルドが特定の処理を失敗させ、それまでに作ったServiceが片付くことと
/// 起動失敗画面からやり直せることを確かめるために使う。
typedef StartupStepHook = FutureOr<void> Function(String step);

/// アプリ全体で使う各Serviceを初期化し、`MultiProvider`へ渡す
/// プロバイダー一覧を組み立てる。main()と、アプリ全体を実際に起動して
/// 動作確認する自動テスト（test/app_smoke_test.dart）の両方から
/// 呼び出せるよう共通化している（2箇所で初期化手順が個別に食い違う
/// のを防ぐため）。
///
/// 途中の初期化が例外を投げた場合は、それまでに作ったServiceを作った順の
/// 逆に破棄してから[AppStartupException]を投げる。破棄しないまま
/// 起動をやり直すと、課金の購入通知の購読やService間のリスナーが
/// 二重に残り、同じ購入を二度処理する等の副作用が出るため。
///
/// 起動できたときは[onStarted]へ、作ったServiceを止める処理を渡す（全データを
/// 削除して起動し直す前に呼ぶ。並んでいる作品の保存を書き終えてから、作った
/// 順の逆に破棄する）。
Future<List<SingleChildWidget>> buildAppProviders({
  StartupStepHook? beforeStep,
  @visibleForTesting void Function(ChangeNotifier service)? debugOnCreated,
  void Function(Future<void> Function() stop)? onStarted,
  // テストだけ：ログインした状態とバックエンドを偽物にして、本物の起動処理で
  // つなぐ（オパール・ミッション・作品広場の画面を本物のアプリで動かす）。
  @visibleForTesting GoogleAuthService Function()? debugGoogleAuth,
  @visibleForTesting CommunityApi Function()? debugCommunityApi,
}) async {
  final disposers = <void Function()>[];
  final settlers = <Future<void> Function()>[];
  T own<T extends ChangeNotifier>(T service) {
    disposers.add(service.dispose);
    debugOnCreated?.call(service);
    return service;
  }

  var step = 'settings';
  String? languageCode;
  Future<void> enter(String name) async {
    step = name;
    final hook = beforeStep?.call(name);
    if (hook is Future<void>) await hook;
  }

  try {
    final providers = await _buildAppProviders(
      own,
      enter,
      disposers,
      settlers,
      (code) {
        languageCode = code;
      },
      debugGoogleAuth: debugGoogleAuth,
      debugCommunityApi: debugCommunityApi,
    );
    onStarted?.call(() async {
      for (final settle in settlers) {
        try {
          await settle();
        } catch (error, stackTrace) {
          AppErrorReporter.record(error, stackTrace);
        }
      }
      for (final dispose in disposers.reversed) {
        try {
          dispose();
        } catch (error, stackTrace) {
          AppErrorReporter.record(error, stackTrace);
        }
      }
      // 破棄の中で書き出した保存（ブラシの太さ等）も書き終えてから戻る。
      for (final settle in settlers) {
        try {
          await settle();
        } catch (error, stackTrace) {
          AppErrorReporter.record(error, stackTrace);
        }
      }
    });
    return providers;
  } catch (error, stackTrace) {
    for (final dispose in disposers.reversed) {
      try {
        dispose();
      } catch (disposeError, disposeStack) {
        debugPrint(
          'Could not dispose a service after startup failed: '
          '$disposeError',
        );
        debugPrintStack(stackTrace: disposeStack);
      }
    }
    throw AppStartupException(
      step: step,
      error: error,
      stackTrace: stackTrace,
      languageCode: languageCode,
    );
  }
}

Future<List<SingleChildWidget>> _buildAppProviders(
  T Function<T extends ChangeNotifier>(T service) own,
  Future<void> Function(String step) enter,
  List<void Function()> disposers,
  List<Future<void> Function()> settlers,
  void Function(String languageCode) languageLoaded, {
  GoogleAuthService Function()? debugGoogleAuth,
  CommunityApi Function()? debugCommunityApi,
}) async {
  await enter('settings');
  final settingsService = own(SettingsService());
  await settingsService.init();
  languageLoaded(settingsService.language);
  // 容量削減の画面が、起動して最初に開いたときも前回と同じ高さの欄を
  // 取っておけるように、前の起動で覚えた並びの見込みを読む（投げない）。
  await StorageInfoService().restoreSavedLayout();

  await enter('performance');
  final performanceService = own(PerformanceService());
  await performanceService.detectDeviceCapability();

  await enter('premium');
  final premiumService = own(PremiumService());
  await premiumService.init();

  await enter('advertising');
  final advertisingService = own(
    AdvertisingService(premiumService: premiumService),
  );
  await advertisingService.init();

  await enter('autosave');
  final autosaveService = own(AutosaveService());
  await autosaveService.init();

  await enter('project');
  final projectService = own(ProjectService(autosaveService));
  settlers
    ..add(projectService.settleWrites)
    ..add(NiaproSerializer.settlePendingSaves);
  projectService.configureTileCacheBudget(
    switch (performanceService.qualityLevel) {
      QualityLevel.low => 6,
      QualityLevel.medium => 10,
      QualityLevel.high => 16,
      QualityLevel.custom => 10,
    },
  );
  await projectService.init();
  await projectService.sweepExpiredTrash(settingsService.trashAutoDeleteDays);
  await LocalFileTrashService.sweepExpired(settingsService.trashAutoDeleteDays);
  await ExportStorage.cleanInterruptedImageExports();
  // 容量削減の画面の並びの見込みを覚えていなければ（入れたばかり等）、
  // 中身のある分類だけを軽く調べる（待たない）。初めて開いた画面も2回目と
  // 同じ高さの欄を取れるように。
  StorageInfoService().probeLayoutIfUnknown({
    for (final project in projectService.trash) project.id,
  });

  await enter('brush');
  final brushService = own(BrushService());
  await brushService.init();

  await enter('tone');
  final toneService = own(ToneService());
  await toneService.init();

  await enter('stamp');
  final stampService = own(StampService());
  await stampService.init();

  await enter('filter');
  final filterService = own(FilterService());
  await filterService.init();

  await enter('theme');
  final themeService = own(ThemeService());
  await themeService.init();

  await enter('save_tree');
  final saveTreeService = own(SaveTreeService());
  if (performanceService.saveMode == SaveMode.slot) {
    saveTreeService.setSlotMax(performanceService.slotCount);
  }
  saveTreeService.setTreeMode(performanceService.saveMode == SaveMode.tree);
  // 方式とスロット数が決まってから、保存の一覧を読む（一覧に無いファイルを
  // 空いているスロットへ戻すため）。
  await saveTreeService.init();
  // 保存先を読めなかった起動では、ホームの「再試行」で作品を読めたときに、
  // その作品の保存の一覧も読む。
  projectService.onProjectsReloaded = saveTreeService.loadUnread;
  await enter('autofill_preset');
  final autofillPresetService = own(AutofillPresetService());
  await autofillPresetService.init();
  await enter('material');
  final materialService = own(MaterialService());
  await enter('quick_tool');
  final quickToolService = own(QuickToolService());
  await quickToolService.init();
  await enter('custom_automation');
  final customAutomationService = own(CustomAutomationService());
  await customAutomationService.init();
  await enter('shortcut');
  final shortcutService = own(ShortcutService());
  await shortcutService.init();

  await enter('workspace_preset');
  final workspacePresetService = own(WorkspacePresetService());
  await workspacePresetService.init();

  await enter('watermark');
  final watermarkService = own(WatermarkService());
  await watermarkService.init();

  await enter('font');
  final fontService = own(FontService());
  await fontService.init();

  await enter('first_use_tooltip');
  final firstUseTooltipService = own(FirstUseTooltipService());
  await firstUseTooltipService.init();

  await enter('palette');
  final paletteService = own(PaletteService());
  await paletteService.init();

  await enter('pixel_art_palette');
  final pixelArtPaletteService = own(PixelArtPaletteService());
  await pixelArtPaletteService.init();

  await enter('work_folder');
  final workFolderService = own(WorkFolderService());
  await workFolderService.init();

  await enter('home_widget');
  final homeWidgetService = own(HomeWidgetService());
  await homeWidgetService.init();

  await enter('google_auth');
  final googleAuthService = own(
    debugGoogleAuth?.call() ??
        GoogleAuthService(
          desktopOAuthLanguageCode: () => settingsService.language,
        ),
  );
  await googleAuthService.init();
  // Drop coin Premium on account change across the entire application.
  premiumService.bindGoogleAuth(googleAuthService);

  await enter('community');
  final communityService = own(
    CommunityService(
      api:
          debugCommunityApi?.call() ??
          NiarimApiConfig.createApi(
            tokenProvider: googleAuthService.backendIdToken,
            refreshToken: googleAuthService.refreshRejectedBackendIdToken,
            onAccountErased: googleAuthService.signOutDeletedAccount,
          ),
    ),
  );
  // Login sessions: exchange a verified Google ID token for a long-lived
  // NIARIM session so the last account stays signed in across restarts
  // without Google's account chooser. The identity itself was already
  // restored from secure storage during googleAuthService.init() above.
  final sessionApi = communityService.api;
  if (sessionApi != null) {
    googleAuthService.bindSessionExchange(
      exchanger: (googleIdToken) async {
        final grant = await sessionApi.createAuthSession(googleIdToken);
        return AuthSessionGrant(
          sessionToken: grant['sessionToken'] as String,
          niarimUserId: grant['niarimUserId'] as String,
          expiresAtEpochMs: (grant['expiresAtEpochMs'] as num).toInt(),
        );
      },
      revoker: sessionApi.revokeAuthSession,
    );
  }
  // The purchase token is verified through Google Play on the NIARIM backend.
  // Client-side Billing callbacks and local preferences never mint access.
  premiumService.bindPlayVerifier(
    (productId, purchaseToken) async {
      final api = communityService.api;
      if (api == null) throw StateError('NIARIM backend unavailable');
      return api.verifyMyPlaySubscription(
        productId: productId,
        purchaseToken: purchaseToken,
      );
    },
    canPurchase: () async {
      final api = communityService.api;
      if (api == null) return null;
      return api.playPurchasePreflight();
    },
  );
  // The in-app cancel button goes through the same authenticated API: the
  // backend checks the purchase is the caller's own before it asks Google
  // Play to stop the renewal.
  // Microsoft Store premium (Windows) beside Play, and the unified
  // account premium read so a purchase on either store premiums both.
  premiumService.bindMsStore(
    availability: () async {
      final api = communityService.api;
      if (api == null) return {'enabled': false, 'products': []};
      return api.msStoreAvailability();
    },
    ticket: () async {
      final api = communityService.api;
      if (api == null) throw StateError('NIARIM backend unavailable');
      return api.msStoreCollectionsTicket();
    },
    verify: (storeIdKey) async {
      final api = communityService.api;
      if (api == null) throw StateError('NIARIM backend unavailable');
      return api.verifyMyMsStoreSubscription(storeIdKey: storeIdKey);
    },
  );
  premiumService.bindServerPremiumRefresher(() async {
    final api = communityService.api;
    if (api == null) return {'premium': null};
    return api.myPremium();
  });
  premiumService.bindPlayCanceller((productId, purchaseToken) async {
    final api = communityService.api;
    if (api == null) throw StateError('NIARIM backend unavailable');
    return api.cancelMyPlaySubscription(
      productId: productId,
      purchaseToken: purchaseToken,
    );
  });
  // Optional low-write edit-time pilot. Default builds have zero new network
  // traffic; the server must independently enable the same pilot flag.
  final editReporter = CreatorEditSessionReporter(
    api: communityService.api,
    accountId: () => googleAuthService.account?.id,
  );
  projectService.attachCreatorEditReporter(editReporter);
  // Both save tree and save slot reuse this one explicit-success hook.
  // AutosaveService and internal saveProject() calls remain untouched.
  saveTreeService.onManualSaveCommitted = projectService.onManualSaveCommitted;

  await enter('community_preview');
  final communityPreviewService = own(CommunityPreviewService());
  // The poster's identity follows the signed-in Google account: signing out
  // or switching accounts forgets it, and signing in learns it again.
  String? signedInAccountId = googleAuthService.account?.id;
  // The remembered poster id is restored first so their own works and
  // settings are theirs from the start; GET /me/works then confirms it, and
  // their bookmarks, follows and reposts follow.
  Future<bool> refreshCoinPremium(String accountId) async {
    final api = communityService.api;
    if (api == null) return true;
    try {
      final state = await api.myRewardState();
      if (googleAuthService.account?.id != accountId) return false;
      DateTime? expiresAt;
      DateTime? startsAt;
      for (final raw in (state['entitlements'] as List? ?? const [])) {
        if (raw is Map &&
            raw['feature'] == 'fullPremium' &&
            raw['status'] == 'active' &&
            raw['expiresAtEpochMs'] is num) {
          final value = (raw['expiresAtEpochMs'] as num).toInt();
          if (value > DateTime.now().millisecondsSinceEpoch) {
            expiresAt = DateTime.fromMillisecondsSinceEpoch(value);
            final since = raw['activeSinceEpochMs'];
            startsAt = since is num
                ? DateTime.fromMillisecondsSinceEpoch(since.toInt())
                : null;
          }
        }
      }
      premiumService.applyServerCoinPremiumExpiry(
        expiresAt,
        accountId: accountId,
        startsAt: startsAt,
      );
      premiumService.applyServerCoinBenefitEntitlements(
        state['entitlements'] as List<dynamic>?,
        accountId: accountId,
      );
      return true;
    } catch (error) {
      // Offline projects remain usable; never invent a successful coin grant.
      debugPrint('Coin Premium entitlement read unavailable: $error');
      return false;
    }
  }

  premiumService.bindCoinRefresher(refreshCoinPremium);

  Future<void> learnPoster(String accountId) async {
    try {
      await communityService.restoreOwner(accountId);
      if (googleAuthService.account?.id != accountId) return;
      final page = await communityService.loadOwnWorks(accountKey: accountId);
      if (page == null || googleAuthService.account?.id != accountId) return;
      await communityService.loadSocial();
    } catch (error) {
      debugPrint('Could not load the poster\'s community data: $error');
    }
  }

  void followSignedInAccount() {
    final accountId = googleAuthService.account?.id;
    if (accountId == signedInAccountId) return;
    signedInAccountId = accountId;
    // PremiumService follows the account itself: it keeps the last verified
    // rights while a session is lost offline, and drops them when the user
    // signs out or another account signs in.
    communityService.forgetOwner();
    if (accountId != null && communityService.isBackendConnected) {
      editReporter.retryPendingAfterSignIn();
      unawaited(premiumService.refreshBenefits());
      learnPoster(accountId);
    }
  }

  googleAuthService.addListener(followSignedInAccount);
  if (signedInAccountId case final accountId?
      when communityService.isBackendConnected) {
    editReporter.retryPendingAfterSignIn();
    unawaited(premiumService.refreshBenefits());
    learnPoster(accountId);
  }

  // Refresh the short-lived server entitlement lease while the app stays
  // open; expiry still fails closed if the backend becomes unreachable.
  final coinEntitlementRefreshTimer = Timer.periodic(
    const Duration(minutes: 10),
    (_) {
      final accountId = googleAuthService.account?.id;
      if (accountId != null && communityService.isBackendConnected) {
        unawaited(premiumService.refreshBenefits());
      }
    },
  );
  disposers.add(coinEntitlementRefreshTimer.cancel);

  await enter('share_intent');
  final shareIntentService = ShareIntentService();
  disposers.add(shareIntentService.dispose);
  await shareIntentService.init();
  final undoManager = app_undo.UndoManager();
  undoManager.setMaxUndoCount(settingsService.undoLimit);
  projectService.setUndoManager(undoManager);
  // The making of the works that record it: each change of the history
  // becomes a step, stored in the background.
  final makingRecorder = MakingRecorder(projectService, undoManager);
  disposers.add(makingRecorder.dispose);
  settlers.add(makingRecorder.flush);
  // 前回の起動で描いている途中に閉じた作品は、作品ファイルより新しい自動保存の
  // 内容にする（開くまでホームの絵と最終保存の日時が古いままだった）。読むのは
  // その作品の絵だけで、最初の画面を描いてから行う。
  // 一覧に出した作品の絵（タイル）は、最初の画面を描いてから裏のisolateで
  // 1作品ずつ確かめる（使う前にもその作品を確かめる）。
  SchedulerBinding.instance.addPostFrameCallback((_) {
    unawaited(projectService.settleNewerAutosaves());
    projectService.checkListedTilesInBackground();
  });

  return [
    ChangeNotifierProvider.value(value: settingsService),
    ChangeNotifierProvider.value(value: performanceService),
    ChangeNotifierProvider.value(value: premiumService),
    ChangeNotifierProvider.value(value: advertisingService),
    ChangeNotifierProvider.value(value: projectService),
    ChangeNotifierProvider.value(value: brushService),
    ChangeNotifierProvider.value(value: toneService),
    ChangeNotifierProvider.value(value: stampService),
    ChangeNotifierProvider.value(value: filterService),
    ChangeNotifierProvider.value(value: themeService),
    ChangeNotifierProvider.value(value: autosaveService),
    ChangeNotifierProvider.value(value: saveTreeService),
    ChangeNotifierProvider.value(value: autofillPresetService),
    ChangeNotifierProvider.value(value: materialService),
    ChangeNotifierProvider.value(value: quickToolService),
    ChangeNotifierProvider.value(value: customAutomationService),
    ChangeNotifierProvider.value(value: shortcutService),
    ChangeNotifierProvider.value(value: workspacePresetService),
    ChangeNotifierProvider.value(value: watermarkService),
    ChangeNotifierProvider.value(value: fontService),
    ChangeNotifierProvider.value(value: firstUseTooltipService),
    ChangeNotifierProvider.value(value: paletteService),
    ChangeNotifierProvider.value(value: pixelArtPaletteService),
    ChangeNotifierProvider.value(value: workFolderService),
    ChangeNotifierProvider.value(value: homeWidgetService),
    ChangeNotifierProvider.value(value: googleAuthService),
    ChangeNotifierProvider.value(value: communityService),
    ChangeNotifierProvider.value(value: communityPreviewService),
    Provider<ShareIntentService>.value(value: shareIntentService),
    ChangeNotifierProvider<app_undo.UndoManager>.value(value: undoManager),
  ];
}
