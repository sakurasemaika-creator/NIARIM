// Windows版（PCソフト版）はプッシュ通知自体が無いため、通知設定の項目も
// 入口も利用できない旨の表示も出さない（2026-12-18）。スマホ版の通知
// スイッチは従来どおり残す。
// NIARIM_PC_NOTIFY_HIDE_CAPTURE に出力先を指定すると実画面を撮る。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_follow_notifications_screen.dart';
import 'package:niarim/screens/settings/community_notification_settings_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/first_use_tooltip_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';

import 'helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final captureDirectory =
      Platform.environment['NIARIM_PC_NOTIFY_HIDE_CAPTURE'];

  Future<GlobalKey> pumpSettings(
    WidgetTester tester, {
    required bool supported,
    required Size size,
    bool capture = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    final premium = PremiumService();
    final firstUse = FirstUseTooltipService();
    final themes = ThemeService();
    await themes.init();
    addTearDown(settings.dispose);
    addTearDown(premium.dispose);
    addTearDown(firstUse.dispose);
    addTearDown(themes.dispose);
    if (capture) await loadAppFonts(tester);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final root = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: root,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<FirstUseTooltipService>.value(
              value: firstUse,
            ),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: themes.themeData,
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) =>
                      SettingsScreen(pushNotificationsSupported: supported),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return root;
  }

  Future<void> capture(
    GlobalKey root,
    String filename,
    WidgetTester tester,
  ) async {
    if (captureDirectory == null) return;
    expect(tester.takeException(), isNull, reason: filename);
    await tester.runAsync(() async {
      final render =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      Directory(captureDirectory).createSync(recursive: true);
      File(
        '$captureDirectory/$filename.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('PCソフト版の設定一覧に通知設定の項目が出ない', (tester) async {
    final root = await pumpSettings(
      tester,
      supported: false,
      size: const Size(1440, 900),
      capture: captureDirectory != null,
    );
    final l = lookupAppLocalizations(const Locale('ja'));
    // 一覧そのものは出ている（一般のまとまりの前後の項目が見える）。
    expect(find.text(l.settingsBasicTitle), findsWidgets);
    expect(find.text(l.settingsWatermarkTitle), findsWidgets);
    expect(find.text(l.communityNotificationSettingsTitle), findsNothing);
    expect(find.text(l.settingsNotificationsSubtitle), findsNothing);
    await capture(root, 'pc_settings_no_notification', tester);
    // 検索しても出てこない（項目自体が無い）。
    await tester.enterText(find.byKey(const Key('settingsSearchInput')), '通知');
    await tester.pumpAndSettle();
    expect(find.text(l.communityNotificationSettingsTitle), findsNothing);
    expect(find.text(l.settingsNotificationsSubtitle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('スマホ版の設定一覧には通知設定の項目が残る', (tester) async {
    final root = await pumpSettings(
      tester,
      supported: true,
      size: const Size(390, 844),
      capture: captureDirectory != null,
    );
    final l = lookupAppLocalizations(const Locale('ja'));
    final row = find.text(l.communityNotificationSettingsTitle);
    await tester.scrollUntilVisible(row, 180);
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    expect(find.text(l.settingsNotificationsSubtitle), findsOneWidget);
    await capture(root, 'phone_settings_notification_row', tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('スマホ版の通知設定にはスイッチが残る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    final themes = ThemeService();
    await themes.init();
    addTearDown(settings.dispose);
    addTearDown(themes.dispose);
    if (captureDirectory != null) await loadAppFonts(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final root = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: root,
        child: ChangeNotifierProvider<SettingsService>.value(
          value: settings,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: themes.themeData,
            home: const CommunityNotificationSettingsScreen(
              pushNotificationsSupported: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pushNotificationsOnDevice')), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(3));
    await capture(root, 'phone_notification_settings_switches', tester);
    expect(tester.takeException(), isNull);
  });

  for (final supported in [false, true]) {
    testWidgets('広場の通知画面の歯車は${supported ? 'スマホ版で出る' : 'PCソフト版で出ない'}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsService();
      addTearDown(settings.dispose);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider(create: (_) => CommunityService()),
            ChangeNotifierProvider(create: (_) => GoogleAuthService()),
          ],
          child: MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CommunityFollowNotificationsScreen(
              pushNotificationsSupported: supported,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('plazaNotificationSettings')),
        supported ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
