// 設定子画面の全画面・ヘルプ・テーマ軸の残りセル（2026-12-15）。
// reaudit-20261214/D は設定/通知/ミッション等の7画面を7言語×幅で見たが、
// 設定子画面は代表3画面のみ、ヘルプとダーク/カスタムテーマは未実施だった。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' hide UndoManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/screens/help/guide_hub_screen.dart';
import 'package:niarim/screens/help/help_screen.dart';
import 'package:niarim/screens/settings/bucket_fill_settings_screen.dart';
import 'package:niarim/screens/settings/error_log_screen.dart';
import 'package:niarim/screens/settings/font_settings_screen.dart';
import 'package:niarim/screens/settings/gesture_settings_screen.dart';
import 'package:niarim/screens/settings/license_screen.dart';
import 'package:niarim/screens/settings/pc_workspace_layout_settings_screen.dart';
import 'package:niarim/screens/settings/pen_settings_screen.dart';
import 'package:niarim/screens/settings/performance_settings_screen.dart';
import 'package:niarim/screens/settings/privacy_policy_screen.dart';
import 'package:niarim/screens/settings/shortcut_settings_screen.dart';
import 'package:niarim/screens/settings/storage_screen.dart';
import 'package:niarim/screens/settings/theme_preview_gallery_screen.dart';
import 'package:niarim/screens/settings/theme_settings_screen.dart';
import 'package:niarim/screens/settings/transfer_screen.dart';
import 'package:niarim/screens/settings/watermark_settings_screen.dart';
import 'package:niarim/screens/settings/widget_artwork_picker_screen.dart';
import 'package:niarim/screens/settings/widget_settings_screen.dart';
import 'package:niarim/screens/settings/workspace_settings_screen.dart';
import 'package:niarim/screens/tips/tips_screen.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/autosave_service.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/custom_automation_service.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/font_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/home_widget_service.dart';
import 'package:niarim/services/material_service.dart';
import 'package:niarim/services/palette_service.dart';
import 'package:niarim/services/performance_service.dart';
import 'package:niarim/services/pixel_art_palette_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/quick_tool_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/share_intent_service.dart';
import 'package:niarim/services/shortcut_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/services/watermark_service.dart';
import 'package:niarim/services/work_folder_service.dart';
import 'package:niarim/services/workspace_preset_service.dart';
import 'package:niarim/widgets/app_toast_messenger.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/cut_controls.dart';
import 'helpers/load_app_fonts.dart';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'remaining-d-account';
  @override
  String get email => 'example.invalid';
  @override
  String get displayName => 'Example';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _SignedIn extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
}

const _headers = {'content-type': 'application/json; charset=utf-8'};
http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: _headers);

/// mode: ok / empty / error / adLimit
String _mode = 'ok';
final _counts = <String, int>{};

CommunityService _service() => CommunityService(
  api: CommunityApi(
    NiarimApiClient(
      baseUrl: 'https://example.invalid',
      maxGetRetries: 0,
      tokenProvider: () async => 'test-token',
      httpClient: MockClient((request) async {
        final path = request.url.path;
        _counts[path] = (_counts[path] ?? 0) + 1;
        if (_mode == 'error') return _json({'error': 'boom'}, 500);
        final now = DateTime.now().millisecondsSinceEpoch;
        switch (path) {
          case '/me/missions/activity/sync':
            return _json({'hadMore': false, 'nextWorkCursor': null});
          case '/me/missions/activity':
            return _json({
              'events': _mode == 'empty'
                  ? const []
                  : [
                      for (var i = 0; i < 6; i++)
                        {
                          'eventId': 'e$i',
                          'kind': 'workBookmarks',
                          'workTitle': 'とても長い作品タイトルです通知行の折り返し確認用です$i',
                          'required': 10,
                          'occurredAt': '2026-12-14T00:00:00.000Z',
                          'targetRoute': null,
                        },
                    ],
              'nextCursor': null,
            });
          case '/me/login-bonus':
            return _json({
              'totalDays': 31,
              'visitedToday': true,
              'dailyClaimed': false,
              'dailyCoins': 10,
              'rewardEnabled': true,
              'milestones': [
                {'days': 30, 'coins': 10, 'eligible': true, 'claimed': false},
              ],
            });
          case '/me/missions/recurring':
            return _json({'enabled': true, 'missions': const []});
          case '/me/missions/plaza':
            return _json({'enabled': true, 'missions': const []});
          case '/me/missions':
            return _json({'enabled': true, 'missions': const []});
          case '/me/missions/grid':
            return _json({'rewardEnabled': true, 'missions': const []});
          case '/me/missions/work-achievements':
            return _json({
              'rewardEnabled': true,
              'items': const [],
              'nextCursor': null,
            });
          case '/me/rewards':
            return _json({
              'balanceCoins': 12345,
              'redemptionEnabled': true,
              'individualRedemptionEnabled': true,
              'rewardEarningEnabled': _mode != 'adLimit',
              'rewardedCoinsPerCompletion': 5,
              'rewardedOfferVersion': 'v1',
              'rewardedDailyLimit': 10,
              'rewardedDailyRemaining': _mode == 'adLimit' ? 0 : 7,
              'rewardedDailyResetAtEpochMs': now + 3600000,
              'entitlements': const [],
            });
          default:
            if (request.method == 'POST') {
              return _json({
                'ok': true,
                'coins': 10,
                'awardedCoins': 10,
                'balanceCoins': 12355,
                'claimed': true,
                'credited': true,
              });
            }
            return _json({});
        }
      }),
    ),
  ),
);

class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  final settings = SettingsService();
  final premium = PremiumService();
  final theme = ThemeService();
  late final ads = AdvertisingService(premiumService: premium);
  final community = _service();
  final boundary = GlobalKey();
  final problems = <String>[];
  double textScale = 1;
  double keyboard = 0;

  Locale get _locale => settings.language == 'zh_Hant'
      ? const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')
      : Locale(settings.language);

  List<SingleChildWidget> get _providers => [
    ChangeNotifierProvider<GoogleAuthService>.value(value: _SignedIn()),
    ChangeNotifierProvider<CommunityService>.value(value: community),
    ChangeNotifierProvider<SettingsService>.value(value: settings),
    ChangeNotifierProvider<PremiumService>.value(value: premium),
    ChangeNotifierProvider<AdvertisingService>.value(value: ads),
    ChangeNotifierProvider<ThemeService>.value(value: theme),
    ChangeNotifierProvider(create: (_) => FontService()),
    ChangeNotifierProvider(create: (_) => PerformanceService()),
    ChangeNotifierProvider(create: (_) => AutosaveService()),
    ChangeNotifierProvider(create: (_) => ProjectService(AutosaveService())),
    ChangeNotifierProvider(create: (_) => SaveTreeService()),
    ChangeNotifierProvider(create: (_) => UndoManager()),
    ChangeNotifierProvider(create: (_) => BrushService()),
    ChangeNotifierProvider(create: (_) => ToneService()),
    ChangeNotifierProvider(create: (_) => StampService()),
    ChangeNotifierProvider(create: (_) => FilterService()),
    ChangeNotifierProvider(create: (_) => FirstUseTooltipService()),
    ChangeNotifierProvider(create: (_) => QuickToolService()),
    ChangeNotifierProvider(create: (_) => WatermarkService()),
    ChangeNotifierProvider(create: (_) => WorkspacePresetService()),
    ChangeNotifierProvider(create: (_) => AutofillPresetService()),
    ChangeNotifierProvider(create: (_) => MaterialService()),
    ChangeNotifierProvider(create: (_) => CustomAutomationService()),
    ChangeNotifierProvider(create: (_) => ShortcutService()),
    ChangeNotifierProvider(create: (_) => PaletteService()),
    ChangeNotifierProvider(create: (_) => PixelArtPaletteService()),
    ChangeNotifierProvider(create: (_) => WorkFolderService()),
    ChangeNotifierProvider(create: (_) => HomeWidgetService()),
    ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
    Provider<ShareIntentService>.value(value: ShareIntentService()),
  ];

  Widget app(Widget home) => MultiProvider(
    providers: _providers,
    child: Consumer2<SettingsService, ThemeService>(
      builder: (context, s, t, _) => MaterialApp(
        theme: t.themeDataFor(_locale),
        locale: _locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: AppToastMessenger(child: child!),
        ),
        home: home,
      ),
    ),
  );

  Widget routerApp(GoRouter router) => MultiProvider(
    providers: _providers,
    child: Consumer2<SettingsService, ThemeService>(
      builder: (context, s, t, _) => MaterialApp.router(
        theme: t.themeDataFor(_locale),
        locale: _locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: AppToastMessenger(child: child!),
        ),
        routerConfig: router,
      ),
    ),
  );

  Future<void> settle([int rounds = 1]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  void check(String label, {bool cut = false}) {
    final ex = tester.takeException();
    if (ex != null) problems.add('$label EXCEPTION $ex');
    if (cut) {
      for (final c in cutControls(tester)) {
        problems.add('$label CUT $c');
      }
    }
  }

  Future<void> capture(String name) async {
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/remaining-d/captures')
          ..createSync(recursive: true);
        File(
          '${dir.path}/$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }

  Future<void> show(
    String label,
    Widget screen, {
    bool scroll = true,
    String? captureName,
  }) async {
    await tester.pumpWidget(RepaintBoundary(key: boundary, child: app(screen)));
    await settle();
    check('$label top', cut: true);
    if (captureName != null) await capture(captureName);
    if (scroll) {
      final scrollables = find.byType(Scrollable);
      if (scrollables.evaluate().isNotEmpty) {
        for (var i = 0; i < 2; i++) {
          await tester.drag(scrollables.first, const Offset(0, -900));
          await tester.pump(const Duration(milliseconds: 80));
        }
        check('$label scrolled');
        for (var i = 0; i < 2; i++) {
          await tester.drag(scrollables.first, const Offset(0, 900));
          await tester.pump(const Duration(milliseconds: 80));
        }
        await settle(1);
        check('$label back-top');
      }
    }
  }

  void report(String name) {
    final dir = Directory('build/remaining-d')..createSync(recursive: true);
    File(
      '${dir.path}/$name.txt',
    ).writeAsStringSync(problems.isEmpty ? 'PASS\n' : problems.join('\n'));
    // ignore: avoid_print
    print('REMAINING-D $name problems=${problems.length}');
    for (final p in problems.take(60)) {
      // ignore: avoid_print
      print('REMAINING-D $p');
    }
  }
}

Map<String, Widget> _subScreens() => {
  'gesture': const GestureSettingsScreen(),
  'pen': const PenSettingsScreen(),
  'bucket': const BucketFillSettingsScreen(),
  'shortcut': const ShortcutSettingsScreen(),
  'theme': const ThemeSettingsScreen(),
  'themeGallery': const ThemePreviewGalleryScreen(),
  'watermark': const WatermarkSettingsScreen(),
  'widget': const WidgetSettingsScreen(),
  'widgetPicker': const WidgetArtworkPickerScreen(),
  'transfer': const TransferScreen(),
  'storage': const StorageScreen(),
  'errorLog': const ErrorLogScreen(),
  'license': const LicenseScreen(),
  'privacy': const PrivacyPolicyScreen(),
  'pcWorkspace': const PcWorkspaceLayoutSettingsScreen(),
  'performance': const PerformanceSettingsScreen(),
  'workspace': const WorkspaceSettingsScreen(),
  'fonts': const FontSettingsScreen(),
  'autofill': const AutofillPresetScreen(),
};

Map<String, Widget> _helpScreens() => {
  'guideHubTips': const GuideHubScreen(initialTab: 0),
  'guideHubHelp': const GuideHubScreen(initialTab: 1),
  'help': const HelpScreen(),
  'tips': const TipsScreen(),
  'helpTopic': const HelpScreen(initialTopic: 'ペンツール'),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory sandbox;
  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('niarim_remaining_d_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, (_) async => sandbox.path);
    SharedPreferences.setMockInitialValues({});
    _counts.clear();
    _mode = 'ok';
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, null);
    if (sandbox.existsSync()) await sandbox.delete(recursive: true);
  });

  // 設定子画面の全画面とヘルプは、reaudit-20261214/D の
  // 7言語×幅マトリクスで代表3画面しか入っていなかった残りのセル。
  // 最も厳しい条件（320px・文字2倍・仏語/日本語）で全画面が
  // 溢れ・例外・ボタン切れなく出ることを見張る。
  for (final locale in ['ja', 'en', 'es', 'fr', 'ko', 'zh', 'zh_Hant']) {
    testWidgets('settings sub-screens and help fit 320px x2 ($locale)', (
      tester,
    ) async {
      final h = _Harness(tester);
      addTearDown(h.community.dispose);
      await loadAppFonts(tester);
      await h.theme.init();
      await h.settings.setLanguage(locale);
      h.textScale = 2;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final s in {..._subScreens(), ..._helpScreens()}.entries) {
        await h.show(
          '$locale 320 ${s.key} x2.0',
          s.value,
          captureName: '${locale}_${s.key}_320_x2',
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      expect(h.problems, isEmpty, reason: h.problems.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 6)));
  }

  // トーストはテーマの差し色の下地＋ボタンの文字色（固定ピンクにしない）。
  // ライト/ダーク/カスタムで色が追随し、連打しても1枚で消える。
  testWidgets('toast follows theme accent and button text color', (
    tester,
  ) async {
    final h = _Harness(tester);
    addTearDown(h.community.dispose);
    await loadAppFonts(tester);
    await h.theme.init();
    await h.settings.setLanguage('ja');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final custom = AppThemePreset.defaultLight.copyWith(
      id: ThemeService.customCurrentId,
      accentColor: const Color(0xFF00E5FF),
      buttonTextColor: const Color(0xFF102030),
    );
    for (final preset in [
      AppThemePreset.defaultLight,
      AppThemePreset.defaultDark,
      custom,
    ]) {
      h.theme.restoreCurrent(preset);
      await tester.pumpWidget(
        h.app(
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('toast'),
                      duration: Duration(seconds: 2),
                    ),
                  ),
                  child: const Text('show'),
                ),
              ),
            ),
          ),
        ),
      );
      await h.settle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('show'));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SnackBar), findsOneWidget);
      final themeData = h.theme.themeDataFor(const Locale('ja'));
      expect(
        themeData.snackBarTheme.backgroundColor,
        themeData.colorScheme.primary,
      );
      expect(
        themeData.snackBarTheme.contentTextStyle?.color,
        preset.buttonTextColor,
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(SnackBar), findsNothing);
      h.check('toast ${preset.id}');
    }
    expect(h.problems, isEmpty, reason: h.problems.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
