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
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/app_scroll_behavior.dart';

import '../helpers/cut_controls.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/login_ad_double_fakes.dart';

// The "Opals earned" popup for each way of earning (the daily login bonus
// with its double-reward ad, a mission, "Collect all" with several rows, a
// present, a coupon, a rewarded ad), ja/fr/ko/zh × 360/320 px × text 1×/2×.
// Written to $NIARIM_OPAL_EARNED_CAPTURE_DIR (build/opal-earned/ when unset);
// overflows (exceptions) and cut buttons are checked here too.

final _captureKey = GlobalKey();

String get _dir {
  final root = Platform.environment['NIARIM_OPAL_EARNED_CAPTURE_DIR'];
  return root == null || root.isEmpty ? 'build/opal-earned' : root;
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary =
        _captureKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$_dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// The operator writes a present's title in each language.
const _presentTitles = {
  'ja': '12月1日のメンテナンスのお詫び',
  'fr': 'Excuses pour la maintenance du 1er décembre',
  'ko': '12월 1일 점검 보상',
  'zh': '12月1日维护补偿',
};

AppLocalizations l10nOf(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byKey(const Key('open'))))!;

typedef _Scene = ({
  String name,
  List<OpalCredit> Function(AppLocalizations l10n, String language) credits,
  bool offer,
});

final List<_Scene> _scenes = [
  (
    name: '1_login_bonus_offer',
    credits: (l10n, _) => [
      OpalCredit(reason: OpalCreditReasons.loginDaily(l10n), coins: 10),
    ],
    offer: true,
  ),
  (
    name: '2_mission',
    credits: (l10n, _) => [
      OpalCredit(
        reason: OpalCreditReasons.mission(
          l10n,
          l10n.creatorMissionGenericBookmark(100),
        ),
        coins: 60,
      ),
    ],
    offer: false,
  ),
  (
    name: '3_collect_all',
    credits: (l10n, _) => [
      OpalCredit(reason: OpalCreditReasons.loginDaily(l10n), coins: 10),
      OpalCredit(reason: OpalCreditReasons.loginMilestone(l10n, 50), coins: 50),
      OpalCredit(
        reason: OpalCreditReasons.recurringMission(
          l10n,
          period: 'week',
          days: 3,
        ),
        coins: 10,
      ),
      OpalCredit(
        reason: OpalCreditReasons.plazaMission(
          l10n,
          period: 'month',
          seconds: 36000,
        ),
        coins: 20,
      ),
      OpalCredit(
        reason: OpalCreditReasons.mission(
          l10n,
          l10n.creatorMissionFollowers(100),
        ),
        coins: 20,
      ),
      OpalCredit(
        reason: OpalCreditReasons.mission(
          l10n,
          l10n.creatorMissionWorksGoal(3, 10),
        ),
        coins: 30,
      ),
    ],
    offer: true,
  ),
  (
    name: '4_present',
    credits: (l10n, language) => [
      OpalCredit(
        reason: OpalCreditReasons.present(l10n, _presentTitles[language]!),
        coins: 300,
      ),
    ],
    offer: false,
  ),
  (
    name: '5_coupon',
    credits: (l10n, _) => [
      OpalCredit(
        reason: OpalCreditReasons.coupon(l10n, 'WXYZ-2345-ABCD'),
        coins: 500,
        keep: const ['WXYZ-2345-ABCD'],
      ),
    ],
    offer: false,
  ),
  (
    name: '6_ad',
    credits: (l10n, _) => [
      OpalCredit(reason: OpalCreditReasons.ad(l10n), coins: 10),
    ],
    offer: false,
  ),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final language in const ['ja', 'fr', 'ko', 'zh']) {
    for (final width in const [360.0, 320.0]) {
      for (final scale in const [1.0, 2.0]) {
        final cell = '${language}_${width.toInt()}_x${scale.toInt()}';
        testWidgets('Opals earned popup $cell', (tester) async {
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
          var scene = _scenes.first;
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
                            owner: auth.account.id,
                            credits: scene.credits(
                              AppLocalizations.of(context)!,
                              language,
                            ),
                            api: scene.offer ? api : null,
                            offer: scene.offer
                                ? LoginAdDoubleOffer.fromJson(
                                    server.offerJson(),
                                  )
                                : null,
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
          for (final next in _scenes) {
            scene = next;
            await tester.tap(find.byKey(const Key('open')));
            await tester.pumpAndSettle();
            expect(find.byType(OpalEarnedDialog), findsOneWidget);
            expect(
              tester.takeException(),
              isNull,
              reason: '$cell ${next.name}',
            );
            expect(cutControls(tester), isEmpty, reason: '$cell ${next.name}');
            // Every row puts its amount the same way (beside or under the
            // reason), whatever the length of its reason.
            final rows = next.credits(l10nOf(tester), language).length;
            if (rows > 1) {
              final under = {
                for (var i = 0; i < rows; i++)
                  tester
                          .getTopLeft(find.byKey(Key('opalEarnedRowAmount_$i')))
                          .dy >=
                      tester
                              .getBottomLeft(
                                find.byKey(Key('opalEarnedRowReason_$i')),
                              )
                              .dy -
                          0.5,
              };
              expect(under, hasLength(1), reason: '$cell ${next.name}');
            }
            await _capture(tester, '${cell}_${next.name}');
            final scroll = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Scrollable),
            );
            final position = tester
                .state<ScrollableState>(scroll.first)
                .position;
            if (position.maxScrollExtent > 0) {
              position.jumpTo(position.maxScrollExtent);
              await tester.pumpAndSettle();
              await _capture(tester, '${cell}_${next.name}_end');
            }
            await tester.tap(find.byKey(const Key('opalEarnedClose')));
            await tester.pumpAndSettle();
          }
          debugDisableShadows = true;
          community.dispose();
          ads.dispose();
          premium.dispose();
          themes.dispose();
        });
      }
    }
  }
}
