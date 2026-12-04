import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/opal_gifts.dart';
import 'package:niarim/screens/rewards/opal_earned_dialog.dart';
import 'package:niarim/screens/rewards/login_bonus_panel.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/icon_notice.dart';

import 'helpers/login_ad_double_fakes.dart';

// ログインボーナスの後の、報酬が2倍の広告の流れ（所有者の依頼、2026-12-04）：
// 受け取り→ダイアログ（下に広告のボタン）→広告→受け取りを確かめる→
// ダイアログの額が変わり、また広告のボタン…→その日の15回目の後は閉じる
// だけ。閉じたら次の日の受け取りまで出す手段は無い。広告が出なかった・
// 途中で閉じた・つながらないときはダイアログを残し、中で知らせる。

class _Harness {
  final server = LoginAdDoubleServer();
  late final api = LoginAdDoubleApi(server);
  late final community = CommunityService(api: api);
  final premium = PremiumService();
  final themes = ThemeService();
  late final ads = LoginAdDoubleAds(premiumService: premium, server: server);
  final auth = LoginAdDoubleSignedIn();

  Future<void> pump(WidgetTester tester, {Widget? home}) async {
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
            body:
                home ??
                Builder(
                  builder: (context) => TextButton(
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
    );
    await tester.pump();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
  }

  void dispose() {
    ads.dispose();
    community.dispose();
    premium.dispose();
    themes.dispose();
  }
}

String _title(WidgetTester tester) => _text(tester, 'opalEarnedTitle');
String _text(WidgetTester tester, String key) {
  final finder = find.descendant(
    of: find.byKey(Key(key)),
    matching: find.byWidgetPredicate((w) => w is RichText),
  );
  return tester
      .widgetList<RichText>(finder)
      .map((w) => w.text.toPlainText())
      .join()
      .replaceAll('⁠', '')
      .replaceAll('​', '');
}

Finder get _watch => find.byKey(const Key('loginAdDoubleWatch'));
Finder get _close => find.byKey(const Key('opalEarnedClose'));
Finder get _notice => find.byKey(const Key('loginAdDoubleNotice'));

/// Watches the ad and lets the settlement checks run (they wait 1, 2, 3…
/// seconds between checks).
Future<void> _watchAd(WidgetTester tester) async {
  await tester.tap(_watch);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('ja'));
  });

  testWidgets('pays fifteen double rewards in one dialog, then offers only '
      'close', (tester) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);
    expect(_title(tester), '10オパールを獲得しました');
    expect(_text(tester, 'opalEarnedReason'), l10n.loginBonusDaily);
    expect(
      _text(tester, 'loginAdDoubleOffer'),
      '広告を見ると、通常の広告の2倍の20オパールをさらに獲得できます',
    );
    expect(_text(tester, 'loginAdDoubleRemaining'), '報酬が2倍の広告は今日あと15回見られます');
    expect(_close, findsOneWidget);
    final revision = opalWalletRevision.value;

    for (var step = 1; step <= 15; step++) {
      await _watchAd(tester);
      expect(h.server.granted, step);
      expect(_title(tester), '20オパールを獲得しました', reason: 'step $step');
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.rewardUnlockHistoryAdDouble,
      );
      expect(opalWalletRevision.value, revision + step);
      if (step < 15) {
        expect(_watch, findsOneWidget, reason: 'step $step');
        expect(
          _text(tester, 'loginAdDoubleRemaining'),
          '報酬が2倍の広告は今日あと${15 - step}回見られます',
        );
      }
    }
    // The fifteenth: only the close button.
    expect(_watch, findsNothing);
    expect(find.byKey(const Key('loginAdDoubleOffer')), findsNothing);
    expect(find.byKey(const Key('loginAdDoubleRemaining')), findsNothing);
    expect(_close, findsOneWidget);
    expect(h.server.sessions, 15);
    expect(h.ads.shown, 15);
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalEarnedDialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an ad that did not show, was closed early or could not start '
      'keeps the dialog, the offer and the day\'s count', (tester) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);

    h.ads.results.add(RewardedAdResult.notShown);
    await _watchAd(tester);
    expect(find.byKey(const Key('opalEarnedDialog')), findsOneWidget);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.rewardUnlockRewardUnavailable,
    );
    expect(tester.widget<IconNotice>(_notice).severity, NoticeSeverity.caution);
    expect(_watch, findsOneWidget);

    h.ads.results.add(RewardedAdResult.closedEarly);
    await _watchAd(tester);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.rewardUnlockRewardClosedEarly,
    );
    expect(_watch, findsOneWidget);

    h.server.startErrors.add(const NiarimApiException.network('offline'));
    await _watchAd(tester);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.rewardUnlockRewardUnavailable,
    );
    expect(_watch, findsOneWidget);
    expect(h.server.granted, 0);

    // The same ticket still pays.
    await _watchAd(tester);
    expect(h.server.granted, 1);
    expect(_title(tester), '20オパールを獲得しました');
    expect(_notice, findsNothing);
    expect(_text(tester, 'loginAdDoubleRemaining'), '報酬が2倍の広告は今日あと14回見られます');
  });

  testWidgets('a refused start explains itself inside the dialog', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);

    // The server's amount changed: the offer shows the new amount.
    h.server.rewardCoins = 30;
    h.server.offerVersion = 'regional-v1-15-3333333333';
    await _watchAd(tester);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.loginAdDoubleOfferChanged,
    );
    expect(_text(tester, 'loginAdDoubleOffer'), contains('30オパール'));
    expect(h.ads.shown, 0);
    await _watchAd(tester);
    expect(h.server.granted, 1);
    expect(_title(tester), '30オパールを獲得しました');

    h.server.startErrors.add(
      const NiarimApiException(429, 'busy', code: 'RATE_LIMITED'),
    );
    await _watchAd(tester);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.apiErrorTooManyActions,
    );
    expect(_watch, findsOneWidget);

    h.server.startErrors.add(
      const NiarimApiException(403, 'paused', code: 'REWARDED_AD_DISABLED'),
    );
    await _watchAd(tester);
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.loginAdDoublePaused,
    );
    expect(_watch, findsNothing);
    expect(_close, findsOneWidget);
  });

  testWidgets('a used ticket ends the chain with a note', (tester) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);
    h.server.ticket = loginAdDoubleTestUuid(999);
    await _watchAd(tester);
    expect(tester.widget<IconNotice>(_notice).message, l10n.loginAdDoubleEnded);
    expect(tester.widget<IconNotice>(_notice).severity, NoticeSeverity.info);
    expect(_watch, findsNothing);
    expect(_close, findsOneWidget);
  });

  testWidgets('waits for a late confirmation and checks again', (tester) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);
    h.server.pendingChecks = 100;
    await tester.tap(_watch);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(
      tester.widget<IconNotice>(_notice).message,
      l10n.rewardUnlockRewardPending,
    );
    expect(_title(tester), '10オパールを獲得しました');
    final again = find.byKey(const Key('loginAdDoubleCheckAgain'));
    expect(again, findsOneWidget);
    expect(_watch, findsNothing);

    h.server.pendingChecks = 0;
    await tester.tap(again);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(_title(tester), '20オパールを獲得しました');
    expect(again, findsNothing);
    expect(_watch, findsOneWidget);
    expect(h.ads.shown, 1);
  });

  testWidgets('closing ends the chain, also while a confirmation is awaited', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(tester);
    await h.open(tester);
    h.server.pendingChecks = 2;
    await tester.tap(_watch);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(_close);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalEarnedDialog')), findsNothing);
    expect(tester.takeException(), isNull);
    // Nothing in the app reopens it: the next offer comes with the next
    // day's claim.
    expect(find.byKey(const Key('loginAdDoubleWatch')), findsNothing);
  });

  testWidgets('shows no ad offer where rewarded ads cannot be shown', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.dispose);
    h.ads.canShow = false;
    await h.pump(tester);
    await h.open(tester);
    expect(_title(tester), '10オパールを獲得しました');
    expect(_watch, findsNothing);
    expect(find.byKey(const Key('loginAdDoubleOffer')), findsNothing);
    expect(_close, findsOneWidget);
  });

  testWidgets('the daily claim on the login bonus panel opens the dialog', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.dispose);
    await h.pump(
      tester,
      home: const SingleChildScrollView(child: LoginBonusPanel()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('loginDailyClaimButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalEarnedDialog')), findsOneWidget);
    expect(_title(tester), '10オパールを獲得しました');
    expect(_watch, findsOneWidget);
    await _watchAd(tester);
    expect(_title(tester), '20オパールを獲得しました');
    await tester.tap(_close);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalEarnedDialog')), findsNothing);
  });

  test('reads only a well-formed offer', () {
    expect(LoginAdDoubleOffer.fromJson(null), isNull);
    expect(LoginAdDoubleOffer.fromJson({'ticket': 'x'}), isNull);
    final offer = LoginAdDoubleOffer.fromJson({
      'ticket': loginAdDoubleTestUuid(1),
      'rewardCoins': 20,
      'offerVersion': 'v',
      'remaining': 3,
    })!;
    expect(offer.rewardCoins, 20);
    expect(
      LoginAdDoubleOffer.fromJson({
        'ticket': loginAdDoubleTestUuid(1),
        'rewardCoins': 20,
        'offerVersion': 'v',
        'remaining': 0,
      }),
      isNull,
    );
    expect(
      offer.requoted({'rewardCoins': 40, 'offerVersion': 'w'})!.rewardCoins,
      40,
    );
    expect(offer.requoted({'rewardCoins': 'x'}), isNull);
  });
}
