import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'services/ad_modal_visibility_observer.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/community/community_screen.dart';
import 'screens/community/community_follow_notifications_screen.dart';
import 'services/community_notice.dart';
import 'screens/community/community_work_detail_screen.dart';
import 'screens/community/community_my_works_screen.dart';
import 'screens/settings/community_notification_settings_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/project/new_project_screen.dart';
import 'screens/project/project_detail_screen.dart';
import 'screens/project/making_screen.dart';
import 'screens/canvas/canvas_screen.dart';
import 'screens/timeline/timeline_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/settings/irodori_voice_setup_screen.dart';
import 'screens/settings/irodori_read_aloud_editor_screen.dart';
import 'screens/settings/gesture_settings_screen.dart';
import 'screens/settings/shortcut_settings_screen.dart';
import 'screens/settings/performance_settings_screen.dart';
import 'screens/settings/pen_settings_screen.dart';
import 'screens/settings/bucket_fill_settings_screen.dart';
import 'screens/settings/workspace_settings_screen.dart';
import 'screens/settings/transfer_screen.dart';
import 'screens/settings/theme_settings_screen.dart';
import 'screens/settings/watermark_settings_screen.dart';
import 'screens/export/export_screen.dart';
import 'screens/help/guide_hub_screen.dart';
import 'screens/premium/premium_screen.dart';
import 'screens/premium/release_campaign_screen.dart';
import 'services/premium_service.dart';
import 'screens/rewards/coin_benefits_screen.dart';
import 'screens/rewards/membership_benefits_screen.dart';
import 'screens/autofill/autofill_preset_screen.dart';
import 'screens/save_tree/save_management_screen.dart';
import 'screens/materials/material_list_screen.dart';
import 'screens/settings/font_settings_screen.dart';
import 'screens/settings/license_screen.dart';
import 'screens/settings/privacy_policy_screen.dart';
import 'screens/settings/error_log_screen.dart';
import 'screens/settings/storage_screen.dart';
import 'widgets/ad_banner_mock_widget.dart';
import 'widgets/hidden_route_project_gate.dart';
import 'widgets/menu_surface.dart';
import 'services/home_widget_service.dart';
import 'screens/settings/widget_settings_screen.dart';
import 'screens/settings/widget_artwork_picker_screen.dart';

// The Canvas and Timeline are two modes of the same workspace. Finish the
// route replacement immediately so the outgoing modal barrier cannot cover
// the new toolbar after it has been painted.
NoTransitionPage<void> _workspacePage(GoRouterState state, Widget child) =>
    NoTransitionPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{
        ...state.pathParameters,
        ...state.uri.queryParameters,
      },
      restorationId: state.pageKey.value,
      child: MenuSurfaceRouteScope(child: AdMockPageFrame(child: child)),
    );

final appRouter = GoRouter(
  initialLocation: '/',
  observers: [adModalVisibilityObserver],
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const AdMockPageFrame(child: SplashScreen()),
    ),
    GoRoute(
      path: '/home',
      // 作品を開くとキャンバス等の下に残るので、覆われている間は作品の
      // 変更で組み立て直さない（戻るときに1回だけ）。
      builder: (context, state) => AdMockPageFrame(
        child: HiddenRouteProjectGate(
          child: HomeScreen(
            openWorks: state.uri.queryParameters['tab'] == 'works',
          ),
        ),
      ),
    ),
    GoRoute(
      path: '/shared',
      builder: (context, state) => const AdMockPageFrame(child: SharedScreen()),
    ),
    GoRoute(
      path: '/trash',
      builder: (context, state) => const AdMockPageFrame(child: TrashScreen()),
    ),
    GoRoute(
      path: '/community',
      builder: (context, state) => AdMockPageFrame(
        child: CommunityScreen(initialTagFilter: state.extra as String?),
      ),
    ),
    GoRoute(
      path: communityNotificationsRoute,
      builder: (context, state) =>
          const AdMockPageFrame(child: CommunityFollowNotificationsScreen()),
    ),
    GoRoute(
      path: communityMyWorksRoute,
      builder: (context, state) =>
          const AdMockPageFrame(child: CommunityMyWorksScreen()),
    ),
    GoRoute(
      path: communityNotificationSettingsRoute,
      builder: (context, state) =>
          const AdMockPageFrame(child: CommunityNotificationSettingsScreen()),
    ),
    GoRoute(
      path: '/community/work/:id',
      builder: (context, state) => AdMockPageFrame(
        child: CommunityWorkDetailScreen(workId: state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/new-project',
      builder: (context, state) => AdMockPageFrame(
        child: NewProjectScreen(folderId: state.uri.queryParameters['folder']),
      ),
    ),
    GoRoute(
      path: '/project/:id',
      builder: (context, state) => AdMockPageFrame(
        child: HiddenRouteProjectGate(
          child: ProjectDetailScreen(projectId: state.pathParameters['id']!),
        ),
      ),
    ),
    GoRoute(
      path: '/making/:id',
      builder: (context, state) => AdMockPageFrame(
        child: MakingScreen(
          projectId: state.pathParameters['id']!,
          playOnOpen: state.uri.queryParameters['play'] == '1',
        ),
      ),
    ),
    GoRoute(
      path: '/canvas/:id',
      pageBuilder: (context, state) => _workspacePage(
        state,
        CanvasScreen(
          projectId: state.pathParameters['id']!,
          initialSceneId: state.uri.queryParameters['scene'],
          initialFrame:
              int.tryParse(state.uri.queryParameters['frame'] ?? '') ?? 0,
        ),
      ),
    ),
    GoRoute(
      path: '/timeline/:id',
      pageBuilder: (context, state) => _workspacePage(
        state,
        TimelineScreen(
          projectId: state.pathParameters['id']!,
          initialSceneId: state.uri.queryParameters['scene'],
          initialFrame:
              int.tryParse(state.uri.queryParameters['frame'] ?? '') ?? 0,
        ),
      ),
    ),
    GoRoute(
      path: '/export/:id',
      builder: (context, state) => AdMockPageFrame(
        child: ExportScreen(
          projectId: state.pathParameters['id']!,
          // Opened from the Work Plaza post screen: the finished video goes
          // back to it.
          forPost: state.uri.queryParameters['for'] == 'post',
        ),
      ),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) =>
          const AdMockPageFrame(child: SettingsScreen()),
    ),
    GoRoute(
      path: '/settings/irodori-voice',
      builder: (context, state) =>
          const AdMockPageFrame(child: IrodoriVoiceSetupScreen()),
    ),
    GoRoute(
      path: '/read-aloud-editor',
      builder: (context, state) =>
          const AdMockPageFrame(child: IrodoriReadAloudEditorScreen()),
    ),
    GoRoute(
      path: '/settings/gestures',
      builder: (context, state) =>
          const AdMockPageFrame(child: GestureSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/shortcuts',
      builder: (context, state) =>
          const AdMockPageFrame(child: ShortcutSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/performance',
      builder: (context, state) =>
          const AdMockPageFrame(child: PerformanceSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/pen',
      builder: (context, state) =>
          const AdMockPageFrame(child: PenSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/bucket',
      builder: (context, state) =>
          const AdMockPageFrame(child: BucketFillSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/workspace',
      builder: (context, state) =>
          const AdMockPageFrame(child: WorkspaceSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/transfer',
      builder: (context, state) =>
          const AdMockPageFrame(child: TransferScreen()),
    ),
    GoRoute(
      path: '/settings/widget',
      builder: (context, state) =>
          const AdMockPageFrame(child: WidgetSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/widget/artwork',
      builder: (context, state) => AdMockPageFrame(
        child: WidgetArtworkPickerScreen(
          kind: _homeWidgetKindOf(state.uri.queryParameters['kind']),
        ),
      ),
    ),
    GoRoute(
      path: '/settings/widget/artwork/:id',
      builder: (context, state) => AdMockPageFrame(
        child: WidgetArtworkFramePickerScreen(
          projectId: state.pathParameters['id']!,
          kind: _homeWidgetKindOf(state.uri.queryParameters['kind']),
        ),
      ),
    ),
    GoRoute(
      path: '/settings/theme',
      builder: (context, state) =>
          const AdMockPageFrame(child: ThemeSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/watermark',
      builder: (context, state) =>
          const AdMockPageFrame(child: WatermarkSettingsScreen()),
    ),
    GoRoute(
      path: '/help',
      builder: (context, state) => AdMockPageFrame(
        child: GuideHubScreen(initialTopic: state.uri.queryParameters['topic']),
      ),
    ),
    GoRoute(
      path: '/tips',
      builder: (context, state) =>
          const AdMockPageFrame(child: GuideHubScreen(initialTab: 0)),
    ),
    GoRoute(
      path: '/premium',
      builder: (context, state) {
        // キャンペーン中は購入ボタンのあるプレミアム画面を出さず、案内画面
        // を出す（購入フロー自体も PremiumService が受け付けない）。
        final campaignActive = context
            .watch<PremiumService>()
            .releaseCampaignActive;
        return AdMockPageFrame(
          child: campaignActive
              ? const ReleaseCampaignScreen()
              : const PremiumScreen(),
        );
      },
    ),
    GoRoute(
      path: '/rewards',
      builder: (context, state) =>
          const AdMockPageFrame(child: CoinBenefitsScreen()),
    ),
    GoRoute(
      path: '/earn-coins',
      builder: (context, state) =>
          const AdMockPageFrame(child: CoinBenefitsScreen(initialTab: 1)),
    ),
    GoRoute(
      path: '/membership',
      builder: (context, state) =>
          const AdMockPageFrame(child: MembershipBenefitsScreen()),
    ),
    GoRoute(
      path: '/creator-missions',
      builder: (context, state) => AdMockPageFrame(
        child: CoinBenefitsScreen(
          initialTab: 0,
          workId: state.uri.queryParameters['workId'],
        ),
      ),
    ),
    GoRoute(
      path: '/autofill-presets',
      builder: (context, state) =>
          const AdMockPageFrame(child: AutofillPresetScreen()),
    ),
    GoRoute(
      path: '/save-tree/:id',
      builder: (context, state) => AdMockPageFrame(
        child: SaveManagementScreen(
          projectId: state.pathParameters['id']!,
          entryMode: parseSaveTreeEntryMode(state.uri.queryParameters['entry']),
          startWithAutosaves: state.uri.queryParameters['source'] == 'autosave',
          // キャンバス・タイムラインの「保存して戻る」から開いた（保存の
          // ダイアログに「保存して戻る」も出す）。
          returnAfterSave: state.uri.queryParameters['then'] == 'back',
        ),
      ),
    ),
    GoRoute(
      path: '/materials/:id',
      builder: (context, state) => AdMockPageFrame(
        child: MaterialListScreen(projectId: state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/settings/fonts',
      builder: (context, state) =>
          const AdMockPageFrame(child: FontSettingsScreen()),
    ),
    GoRoute(
      path: '/settings/error-log',
      builder: (context, state) =>
          const AdMockPageFrame(child: ErrorLogScreen()),
    ),
    GoRoute(
      path: '/settings/license',
      builder: (context, state) =>
          const AdMockPageFrame(child: LicenseScreen()),
    ),
    GoRoute(
      path: '/settings/privacy-policy',
      builder: (context, state) =>
          const AdMockPageFrame(child: PrivacyPolicyScreen()),
    ),
    GoRoute(
      path: '/storage',
      builder: (context, state) =>
          const AdMockPageFrame(child: StorageScreen()),
    ),
  ],
);

/// `?kind=`の名前からウィジェットの種類（無い・知らない名前は起動画面）。
HomeWidgetKind _homeWidgetKindOf(String? name) => HomeWidgetKind.values
    .firstWhere((k) => k.name == name, orElse: () => HomeWidgetKind.artwork);
