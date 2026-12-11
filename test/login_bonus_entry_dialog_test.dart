// Entering the Works Plaza on a new Japan day offers today's login bonus
// there, before any mission-completion popup from the same visit:
// claim -> "Opals earned" dialog with the double-reward ad button.
// A duplicate visit, an already-claimed day, or payouts switched off show
// nothing (the bonus stays claimable on the rewards page).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_entry_dialog.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/theme_service.dart';

import 'helpers/login_ad_double_fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Map<String, dynamic> visit) async {
    final server = LoginAdDoubleServer();
    final api = LoginAdDoubleApi(server);
    final community = CommunityService(api: api);
    final premium = PremiumService();
    final themes = ThemeService();
    final ads = LoginAdDoubleAds(premiumService: premium, server: server);
    final auth = LoginAdDoubleSignedIn();
    addTearDown(() {
      ads.dispose();
      community.dispose();
      premium.dispose();
      themes.dispose();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider<AdvertisingService>.value(value: ads),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          theme: themes.themeDataFor(const Locale('ja')),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () => showLoginBonusEntryDialog(
                  context,
                  owner: auth.account.id,
                  api: api,
                  visit: visit,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
  }

  const visit = {
    'newlyVisited': true,
    'rewardEnabled': true,
    'dailyClaimed': false,
    'dailyCoins': 10,
  };

  testWidgets('new day: claim shows earned amount and the ad button', (
    tester,
  ) async {
    await pump(tester, visit);
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsOneWidget);
    // 「今日のログインボーナス」「10オパール」（毎日なし）＋オパールアイコン、
    // ボタンは受け取るだけ（閉じるなし）。
    expect(find.text('今日のログインボーナス'), findsOneWidget);
    expect(find.text('10オパール'), findsOneWidget);
    expect(find.textContaining('毎日'), findsNothing);
    expect(find.textContaining('ログイン報酬'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('loginBonusEntryAmount')),
        matching: find.byIcon(Icons.diamond_outlined),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('loginBonusEntryClose')), findsNothing);
    expect(find.text('閉じる'), findsNothing);
    expect(find.byKey(const Key('loginBonusMilestoneFrame')), findsNothing);
    await tester.tap(find.byKey(const Key('loginBonusEntryClaim')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
    expect(find.byKey(const Key('opalEarnedDialog')), findsOneWidget);
    expect(find.byKey(const Key('loginAdDoubleWatch')), findsOneWidget);
  });

  testWidgets('ready milestone shows in a frame under today and claims '
      'together', (tester) async {
    await pump(tester, {
      ...visit,
      'dailyCoins': 20,
      'milestones': [
        {'days': 5, 'coins': 10, 'eligible': true, 'claimed': true},
        {'days': 10, 'coins': 10, 'eligible': true, 'claimed': false},
        {'days': 15, 'coins': 10, 'eligible': false, 'claimed': false},
      ],
    });
    expect(find.text('20オパール'), findsOneWidget);
    final frame = find.byKey(const Key('loginBonusMilestoneFrame'));
    expect(frame, findsOneWidget);
    // 追加枠は今日のログインボーナスの下。
    expect(
      tester.getTopLeft(frame).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const Key('loginBonusEntryAmount'))).dy,
      ),
    );
    expect(
      find.descendant(of: frame, matching: find.text('節目の追加ボーナス')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: frame, matching: find.text('累計10日達成')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: frame, matching: find.text('10オパール')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: frame, matching: find.byIcon(Icons.diamond_outlined)),
      findsOneWidget,
    );
    expect(find.text('累計15日達成'), findsNothing);
    await tester.tap(find.byKey(const Key('loginBonusEntryClaim')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
    expect(find.byKey(const Key('opalEarnedDialog')), findsOneWidget);
    // 今日の分と節目の分が理由つきで並ぶ。
    expect(find.byKey(const Key('opalEarnedRow_0')), findsOneWidget);
    expect(find.byKey(const Key('opalEarnedRow_1')), findsOneWidget);
    expect(find.text('累計ログイン10日の達成ボーナス'), findsOneWidget);
    expect(find.byKey(const Key('loginAdDoubleWatch')), findsOneWidget);
  });

  testWidgets('duplicate visit shows nothing', (tester) async {
    await pump(tester, {...visit, 'newlyVisited': false});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  testWidgets('already claimed shows nothing', (tester) async {
    await pump(tester, {...visit, 'dailyClaimed': true});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  testWidgets('payouts off shows nothing', (tester) async {
    await pump(tester, {...visit, 'rewardEnabled': false});
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
  });

  test('login bonus is shown before mission completions on plaza entry', () {
    final source = File(
      'lib/screens/community/community_screen.dart',
    ).readAsStringSync();
    final bonus = source.indexOf('await showLoginBonusEntryDialog(');
    final mission = source.indexOf('await showServerMissionCompletions(');
    expect(bonus, greaterThanOrEqualTo(0));
    expect(mission, greaterThan(bonus));
  });
}
