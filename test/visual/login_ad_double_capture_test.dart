import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/opal_earned_dialog.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/app_scroll_behavior.dart';

import '../helpers/cut_controls.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/login_ad_double_fakes.dart';

// ログインボーナスの後のダイアログ（報酬が2倍の広告の案内つき）を、
// ja/fr/ko × 幅320/390 × 文字1倍/2倍で撮る（build/login-ad-double/）。
// はみ出し（例外）とボタンの切れをここでも見張る。

final _captureKey = GlobalKey();

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary =
        _captureKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('build/login-ad-double/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _advance(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final language in const ['ja', 'fr', 'ko']) {
    for (final width in const [320.0, 390.0]) {
      for (final scale in const [1.0, 2.0]) {
        final cell = '${language}_${width.toInt()}_x${scale.toInt()}';
        testWidgets('login bonus double-reward dialog $cell', (tester) async {
          await loadAppFonts(tester);
          debugDisableShadows = false;
          tester.view.physicalSize = Size(width, 760);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final server = LoginAdDoubleServer();
          final api = LoginAdDoubleApi(server);
          final community = CommunityService(api: api);
          final premium = PremiumService();
          final themes = ThemeService();
          final ads = LoginAdDoubleAds(premiumService: premium, server: server);
          final auth = LoginAdDoubleSignedIn();
          final locale = Locale(language);
          await tester.pumpWidget(
            RepaintBoundary(
              key: _captureKey,
              child: MultiProvider(
                providers: [
                  ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
                  ChangeNotifierProvider<CommunityService>.value(
                    value: community,
                  ),
                  ChangeNotifierProvider<PremiumService>.value(value: premium),
                  ChangeNotifierProvider<AdvertisingService>.value(value: ads),
                ],
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: locale,
                  theme: themes.themeDataFor(locale),
                  scrollBehavior: const AppScrollBehavior(),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Scaffold(
                    body: Builder(
                      builder: (context) => Center(
                        child: TextButton(
                          key: const Key('open'),
                          onPressed: () => showOpalEarnedDialog(
                            context,
                            api: api,
                            owner: auth.account.id,
                            credits: [
                              OpalCredit(
                                reason: AppLocalizations.of(
                                  context,
                                )!.loginBonusDaily,
                                coins: 10,
                              ),
                            ],
                            offer: LoginAdDoubleOffer.fromJson(
                              server.offerJson(),
                            ),
                          ),
                          child: const Text('open'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.byKey(const Key('open')));
          await tester.pumpAndSettle();
          final watch = find.byKey(const Key('loginAdDoubleWatch'));

          Future<void> shot(String state) async {
            expect(tester.takeException(), isNull, reason: '$cell $state');
            expect(cutControls(tester), isEmpty, reason: '$cell $state');
            await _capture(tester, '${cell}_$state');
          }

          await shot('1_claimed');
          // A failed ad keeps the offer and says so inside the dialog.
          ads.results.add(RewardedAdResult.notShown);
          await tester.tap(watch);
          await _advance(tester, 2);
          await shot('2_ad_failed');
          await tester.tap(watch);
          await _advance(tester, 8);
          await shot('3_doubled');
          // A confirmation that is late.
          server.pendingChecks = 100;
          await tester.tap(watch);
          await _advance(tester, 40);
          await shot('4_pending');
          server.pendingChecks = 0;
          await tester.tap(find.byKey(const Key('loginAdDoubleCheckAgain')));
          await _advance(tester, 10);
          // The rest of the day's fifteen.
          while (server.granted < 15) {
            await tester.tap(watch);
            await _advance(tester, 8);
          }
          expect(watch, findsNothing);
          await shot('5_fifteenth_close_only');
          debugDisableShadows = true;
          community.dispose();
          ads.dispose();
          premium.dispose();
          themes.dispose();
        });
      }
    }
  }

  testWidgets('the chain-ended note fits too', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = LoginAdDoubleServer();
    final api = LoginAdDoubleApi(server);
    final community = CommunityService(api: api);
    final premium = PremiumService();
    final themes = ThemeService();
    final ads = LoginAdDoubleAds(premiumService: premium, server: server);
    final auth = LoginAdDoubleSignedIn();
    const locale = Locale('fr');
    server.startErrors.add(
      const NiarimApiException(409, 'ended', code: 'LOGIN_AD_DOUBLE_ENDED'),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: _captureKey,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<AdvertisingService>.value(value: ads),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: locale,
            theme: themes.themeDataFor(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    key: const Key('open'),
                    onPressed: () => showOpalEarnedDialog(
                      context,
                      api: api,
                      owner: auth.account.id,
                      credits: [
                        OpalCredit(
                          reason: AppLocalizations.of(context)!.loginBonusDaily,
                          coins: 10,
                        ),
                      ],
                      offer: LoginAdDoubleOffer.fromJson(server.offerJson()),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loginAdDoubleWatch')));
    await _advance(tester, 2);
    expect(tester.takeException(), isNull);
    expect(cutControls(tester), isEmpty);
    await _capture(tester, 'fr_320_x2_6_ended');
    community.dispose();
    ads.dispose();
    premium.dispose();
    themes.dispose();
  });
}
