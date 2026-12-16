// PC=大画面は開閉なし一覧表示ですぐ操作、スマホ=小画面は主コンテンツを
// 大きく、という観点の修正バッチのテスト。
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/workspace_settings_screen.dart';
import 'package:niarim/screens/community/community_followers_screen.dart';
import 'package:niarim/screens/community/community_following_list_screen.dart';
import 'package:niarim/screens/community/widgets/community_work_description.dart';
import 'package:niarim/screens/project/canvas_size_preset_manage_screen.dart';
import 'package:niarim/screens/community/widgets/community_youtube_comments_section.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_banner.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/widgets/bottom_action_bar.dart';
import 'package:niarim/widgets/responsive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends GoogleAuthService {
  @override
  GoogleSignInAccount? get account => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpAt(
    WidgetTester tester,
    Size size,
    Widget home, {
    Locale locale = const Locale('ja'),
    List<ChangeNotifierProvider<dynamic>> providers = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
    await tester.pumpWidget(
      providers.isEmpty ? app : MultiProvider(providers: providers, child: app),
    );
    await tester.pump();
  }

  test('trackpad counts as a non-touch pointer', () async {
    final s = SettingsService();
    await s.init();
    s.notifyPointerDeviceSeen(PointerDeviceKind.trackpad);
    expect(s.hasNonTouchPointer, isTrue);
  });

  test('canvas bar open state persists per orientation', () async {
    final s = SettingsService();
    await s.init();
    expect(s.canvasFrameStripOpen(landscape: true), isNull);
    await s.setCanvasFrameStripOpen(landscape: true, open: true);
    await s.setCanvasToolbarOpen(landscape: false, open: false);
    final restored = SettingsService();
    await restored.init();
    expect(restored.canvasFrameStripOpen(landscape: true), isTrue);
    expect(restored.canvasFrameStripOpen(landscape: false), isNull);
    expect(restored.canvasToolbarOpen(landscape: false), isFalse);
    expect(restored.canvasToolbarOpen(landscape: true), isNull);
  });

  testWidgets('auto PC mode needs height 520, manual PC still allowed', (
    tester,
  ) async {
    final settings = SettingsService();
    await settings.init();
    settings.notifyPointerDeviceSeen(PointerDeviceKind.mouse);
    bool? wide;
    Widget probe() => Builder(
      builder: (context) {
        wide = isWideScreen(context);
        return const SizedBox.expand();
      },
    );
    final providers = [
      ChangeNotifierProvider<SettingsService>.value(value: settings),
    ];
    // 横向きスマホ（高さ400）: マウス検知でもPC化しない。
    await pumpAt(tester, const Size(800, 400), probe(), providers: providers);
    expect(wide, isFalse);
    // 高さ600の横画面はPC化する。
    await pumpAt(tester, const Size(1000, 600), probe(), providers: providers);
    expect(wide, isTrue);
    // 手動PC固定は低い横画面でも従来どおり許可。
    await settings.setForcePcMode(true);
    await pumpAt(tester, const Size(800, 400), probe(), providers: providers);
    expect(wide, isTrue);
  });

  // Windows版はスマホ版UIへの切り替えが無い：保存済み・取り込んだ
  // スマホ固定（forcePcMode=false）が残っていてもPCの作業画面になり、
  // ワークスペース設定に切り替えの選択肢自体を出さない。Android
  // （スマホ／DeX）では従来どおり切り替えられる。
  testWidgets('Windows always uses the PC workspace and hides the switch', (
    tester,
  ) async {
    final settings = SettingsService();
    await settings.init();
    await settings.setForcePcMode(false);
    WorkspaceLayout? layout;
    bool? pan;
    Widget probe() => Builder(
      builder: (context) {
        layout = workspaceLayout(context, windowsDesktop: true);
        pan = canShowPanTool(context, windowsDesktop: true);
        return const SizedBox.expand();
      },
    );
    final providers = [
      ChangeNotifierProvider<SettingsService>.value(value: settings),
    ];
    await pumpAt(tester, const Size(1280, 800), probe(), providers: providers);
    expect(layout, WorkspaceLayout.desktop);
    expect(pan, isTrue);
    // 同じスマホ固定でも、Windowsでなければスマホの並びのまま。
    Widget androidProbe() => Builder(
      builder: (context) {
        layout = workspaceLayout(context, windowsDesktop: false);
        pan = canShowPanTool(context, windowsDesktop: false);
        return const SizedBox.expand();
      },
    );
    await pumpAt(
      tester,
      const Size(1280, 800),
      androidProbe(),
      providers: providers,
    );
    expect(layout, WorkspaceLayout.phone);
    expect(pan, isFalse);

    final appProviders = (await tester.runAsync(buildAppProviders))!;
    final ja = lookupAppLocalizations(const Locale('ja'));
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    for (final show in [false, true]) {
      await tester.pumpWidget(
        MultiProvider(
          providers: appProviders,
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WorkspaceSettingsScreen(showPcModeSwitch: show),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text(ja.workspacePcModeSection),
        show ? findsOneWidget : findsNothing,
        reason: 'showPcModeSwitch=$show',
      );
      expect(
        find.text(ja.workspacePcModeAlwaysMobile),
        show ? findsOneWidget : findsNothing,
        reason: 'showPcModeSwitch=$show',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom action bar follows desktopCentered width', (
    tester,
  ) async {
    Widget bar({double? maxWidth}) => Scaffold(
      bottomNavigationBar: BottomActionBar(
        maxWidth: maxWidth,
        child: const SizedBox(key: Key('barChild'), height: 48),
      ),
      body: const SizedBox.expand(),
    );
    await pumpAt(tester, const Size(1500, 900), bar());
    expect(tester.getSize(find.byKey(const Key('barChild'))).width, 880 - 32);
    await pumpAt(tester, const Size(1000, 700), bar());
    expect(tester.getSize(find.byKey(const Key('barChild'))).width, 720 - 32);
    // 書き出し画面のように本文1040pxに揃える指定。
    await pumpAt(tester, const Size(1280, 800), bar(maxWidth: 1040));
    expect(tester.getSize(find.byKey(const Key('barChild'))).width, 1040 - 32);
  });

  testWidgets('login banner is one compact row on a phone', (tester) async {
    final auth = _Auth();
    addTearDown(auth.dispose);
    for (final locale in const [Locale('ja'), Locale('es'), Locale('fr')]) {
      await pumpAt(
        tester,
        const Size(390, 844),
        const Scaffold(body: LoginBonusSignInBanner()),
        locale: locale,
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
        ],
      );
      final banner = find.byKey(const Key('loginBonusSignInBanner'));
      expect(banner, findsOneWidget);
      // 文とボタンが同じ行で、約48px（2行許容でも64px以下）。
      expect(tester.getSize(banner).height, lessThanOrEqualTo(64));
      final prompt = tester.getRect(find.bySubtype<Text>().first);
      final button = tester.getRect(
        find.byKey(const Key('rewardsSignInButton')),
      );
      expect(prompt.center.dy, closeTo(button.center.dy, 24));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('description starts fully shown when initiallyExpanded', (
    tester,
  ) async {
    final longText = List.filled(12, '概要欄の文章です。').join('\n');
    CommunityWorkDescription.debugDescriptionBuilder = (_) => longText;
    addTearDown(() => CommunityWorkDescription.debugDescriptionBuilder = null);
    final service = CommunityService();
    addTearDown(service.dispose);
    final providers = [
      ChangeNotifierProvider<CommunityService>.value(value: service),
    ];
    await pumpAt(
      tester,
      const Size(1200, 800),
      const Scaffold(
        body: CommunityWorkDescription(workId: 'w1', initiallyExpanded: true),
      ),
      providers: providers,
    );
    await tester.pump();
    expect(find.text(longText), findsOneWidget);

    // 単一カラム（既定）は従来どおり3行に折る。
    await pumpAt(
      tester,
      const Size(390, 844),
      const Scaffold(body: CommunityWorkDescription(workId: 'w2')),
      providers: providers,
    );
    await tester.pump();
    final folded = tester.widget<Text>(
      find
          .descendant(
            of: find.byType(CommunityWorkDescription),
            matching: find.bySubtype<Text>(),
          )
          .first,
    );
    expect(folded.maxLines, 3);
  });

  testWidgets('comments start expanded and load when initiallyExpanded', (
    tester,
  ) async {
    final service = CommunityService();
    addTearDown(service.dispose);
    await pumpAt(
      tester,
      const Size(1200, 800),
      Scaffold(
        body: CommunityYoutubeCommentsSection(
          workId: 'w1',
          onOpenYouTube: () {},
          initiallyExpanded: true,
        ),
      ),
      providers: [
        ChangeNotifierProvider<CommunityService>.value(value: service),
      ],
    );
    await tester.pumpAndSettle();
    final tile = tester.widget<ExpansionTile>(
      find.byKey(const Key('communityYoutubeCommentsExpansion')),
    );
    expect(tile.initiallyExpanded, isTrue);
    // 開いた状態なので中身が見え、自動で読み込みが走る（APIなしでは
    // 読み込み失敗の表示と再試行が出る）。
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(ja.communityYoutubeCommentAttribution), findsOneWidget);
    expect(find.text(ja.communityYoutubeCommentRetry), findsOneWidget);
  });

  test('PC mode auto description mentions mouse, pen and trackpad', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.workspacePcModeAuto, isNot(contains('画面幅')));
      expect(l10n.workspacePcModeHint, isNotEmpty);
    }
    final ja = lookupAppLocalizations(const Locale('ja'));
    expect(ja.workspacePcModeHint, contains('マウス・ペン・トラックパッド'));
    expect(ja.workspacePcModeAuto, contains('マウス・ペン・トラックパッド'));
  });

  testWidgets('followers, following and preset lists are desktopCentered', (
    tester,
  ) async {
    final service = CommunityService();
    addTearDown(service.dispose);
    final settings = SettingsService();
    await settings.init();
    final providers = [
      ChangeNotifierProvider<CommunityService>.value(value: service),
      ChangeNotifierProvider<SettingsService>.value(value: settings),
    ];
    // 1500px幅では本文880pxで中央に置かれる。
    await pumpAt(
      tester,
      const Size(1500, 900),
      const CommunityFollowingListScreen(),
      providers: providers,
    );
    await tester.pumpAndSettle();
    final following = find.byKey(const Key('communityOwnFollowingList'));
    expect(tester.getSize(following).width, 880);
    expect(tester.getRect(following).left, closeTo((1500 - 880) / 2, 1));

    await pumpAt(
      tester,
      const Size(1500, 900),
      const CommunityFollowersScreen(ownerId: 'someone'),
      providers: providers,
    );
    await tester.pumpAndSettle();
    // 本文の中央カラム（880px）の中に案内文が真ん中で出る。
    final ja = lookupAppLocalizations(const Locale('ja'));
    final note = tester.getRect(find.text(ja.communityErrorSignInRequired));
    expect(note.center.dx, closeTo(750, 1));

    await pumpAt(
      tester,
      const Size(1500, 900),
      const CanvasSizePresetManageScreen(),
      providers: providers,
    );
    await tester.pumpAndSettle();
    final empty = find.text(ja.canvasSizePresetEmpty);
    expect(tester.getRect(empty).center.dx, closeTo(750, 1));
    expect(tester.takeException(), isNull);
  });
}
