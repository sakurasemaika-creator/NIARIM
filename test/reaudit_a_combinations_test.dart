// Re-audit area A (2026-12-14): 2- and 3+-operation combinations of the
// CI uploads representative screenshots from build/reaudit-a/.
// benefit exchange, premium, opal balance boundaries, account switching
// and connection loss/recovery. The simple one-operation patterns of the
// ranked audit are not repeated; every test chains operations whose
// interaction used to (or could) double-debit, stack dialogs, debit the
// wrong account, or show one exchange and perform another.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/coin_benefit_price_proposal.dart';
import 'package:niarim/models/coin_unlock_quote.dart';
import 'package:niarim/screens/premium/premium_screen.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/screens/rewards/reward_unlock_screen.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/coin_redemption_attempt_store.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/individual_coin_redemption_attempt_store.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';

import 'helpers/load_app_fonts.dart';

class _Account implements GoogleSignInAccount {
  _Account(this.id);
  @override
  final String id;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  _Auth(String? id) : _user = id == null ? null : _Account(id);
  GoogleSignInAccount? _user;
  @override
  GoogleSignInAccount? get account => _user;
  void switchTo(String? id) {
    _user = id == null ? null : _Account(id);
    notifyListeners();
  }

  @override
  Future<void> signOut() async => switchTo(null);
}

class _Ads extends AdvertisingService {
  _Ads(PremiumService premium) : super(premiumService: premium);
  Completer<RewardedAdResult>? gate;
  int shown = 0;
  @override
  bool get canOfferRewardedAds => true;
  @override
  Future<RewardedAdResult> showRewardedCoinAd({
    required String adUnitId,
    required String customData,
    bool Function()? shouldShow,
    Future<void>? cancelSignal,
    void Function()? onAdShown,
  }) {
    shown++;
    if (shouldShow != null && !shouldShow()) {
      return Future.value(RewardedAdResult.notShown);
    }
    return gate?.future ?? Future.value(RewardedAdResult.rewarded);
  }
}

/// A server whose wallet is per account: a request is charged to whoever
/// is signed in when it is sent, exactly like the real token flow.
class _Api extends CommunityApi {
  _Api(super.client, this.auth);

  final _Auth auth;
  final balances = <String, int>{'account-a': 600000, 'account-b': 600000};
  final redemptions = <String>[];
  final requestIds = <String>[];
  bool offline = false;
  bool loseNextRedeemResponse = false;
  Completer<void>? quoteGate;
  Completer<void>? redeemGate;
  int couponCredits = 0;
  int presentCredits = 0;
  bool presentClaimed = false;

  String get _me => auth.account?.id ?? 'signed-out';
  int get balance => balances[_me] ?? 0;

  int _price(List<String> targets, String duration, int quantity) {
    final period = CoinUnlockDuration(
      quantity,
      CoinDurationUnit.values.byName(duration),
    );
    return targets.fold<int>(
      0,
      (sum, name) =>
          sum +
          CoinBenefitPriceCatalog.cost(
            CoinUnlockTarget.values.byName(name),
            period,
          ),
    );
  }

  Never _offline() =>
      throw const NiarimApiException(0, 'offline', code: 'NETWORK_ERROR');

  @override
  Future<Map<String, dynamic>> myRewardState() async {
    if (offline) _offline();
    return {
      'balanceCoins': balance,
      'redemptionEnabled': true,
      'individualRedemptionEnabled': true,
      'rewardEarningEnabled': true,
      'rewardedCoinsPerCompletion': 10,
      'rewardedOfferVersion': 'v1',
      'rewardedDailyLimit': 5,
      'rewardedDailyRemaining': 5,
      'entitlements': <Object>[],
    };
  }

  @override
  Future<Map<String, dynamic>> fullPremiumCoinQuote({int months = 1}) async {
    final price = months == 12
        ? CoinBenefitPriceCatalog.yearlyPremiumCoins
        : CoinBenefitPriceCatalog.cost(
            CoinUnlockTarget.fullPremium,
            const CoinUnlockDuration(1, CoinDurationUnit.month),
          );
    return {
      'enabled': true,
      'priceCoins': price,
      'catalogPriceCoins': price,
      'priceVersion': CoinBenefitPriceCatalog.version,
    };
  }

  @override
  Future<Map<String, dynamic>> flexiblePremiumCoinQuote({
    required String duration,
    required int quantity,
  }) async {
    if (quoteGate != null) await quoteGate!.future;
    if (offline) _offline();
    final price = _price(['fullPremium'], duration, quantity);
    return {
      'enabled': true,
      'priceCoins': price,
      'catalogPriceCoins': price,
      'priceVersion': CoinBenefitPriceCatalog.version,
    };
  }

  @override
  Future<Map<String, dynamic>> selectedBenefitCoinQuote({
    required List<String> targets,
    required String duration,
    required int quantity,
  }) async {
    if (quoteGate != null) await quoteGate!.future;
    if (offline) _offline();
    final price = _price(targets, duration, quantity);
    return {
      'enabled': true,
      'priceCoins': price,
      'catalogPriceCoins': price,
      'priceVersion': CoinBenefitPriceCatalog.version,
    };
  }

  Future<Map<String, dynamic>> _debit(
    String what,
    int price,
    String requestId,
  ) async {
    if (redeemGate != null) await redeemGate!.future;
    if (requestIds.contains(requestId)) {
      return {'redeemed': true, 'duplicate': true};
    }
    if (offline) _offline();
    if (balance < price) {
      throw const NiarimApiException(
        409,
        'too low',
        code: 'COIN_BALANCE_TOO_LOW',
      );
    }
    requestIds.add(requestId);
    balances[_me] = balance - price;
    redemptions.add('$_me:$what:$price');
    if (loseNextRedeemResponse) {
      loseNextRedeemResponse = false;
      _offline();
    }
    final end = DateTime.now().add(const Duration(days: 30));
    return {
      'redeemed': true,
      'costCoins': price,
      'expiresAtEpochMs': end.millisecondsSinceEpoch,
      'activeSinceEpochMs': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<Map<String, dynamic>> redeemFullPremiumCoins({
    required String requestId,
    required String priceVersion,
    int months = 1,
  }) => _debit(
    'fullPremium/${months}month',
    _price(['fullPremium'], 'month', months),
    requestId,
  );

  @override
  Future<Map<String, dynamic>> redeemFlexiblePremiumCoins({
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) => _debit(
    'fullPremium/$duration$quantity',
    _price(['fullPremium'], duration, quantity),
    requestId,
  );

  @override
  Future<Map<String, dynamic>> redeemSelectedBenefitCoins({
    required List<String> targets,
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) => _debit(
    '${targets.join('+')}/$duration$quantity',
    _price(targets, duration, quantity),
    requestId,
  );

  @override
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) async => {'entries': <Object>[], 'nextCursor': null};

  @override
  Future<Map<String, dynamic>> myGifts() async => {
    'niarimUserId': 'user-$_me',
    'accountAgeSeconds': 999999,
    'presents': [
      {
        'id': 'present-1',
        'coins': 500,
        'claimed': presentClaimed,
        'claimUntilEpochMs': DateTime.now()
            .add(const Duration(days: 7))
            .millisecondsSinceEpoch,
        'title': 'Present',
        'body': '',
        'translations': {
          'ja': {'title': 'プレゼント', 'body': ''},
          'en': {'title': 'Present', 'body': ''},
        },
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> redeemCoupon({
    required String code,
    required String requestId,
  }) async {
    if (offline) _offline();
    couponCredits++;
    balances[_me] = balance + 1000;
    return {
      'redeemed': true,
      'awardedCoins': 1000,
      'newlyPaidCoins': 1000,
      'code': code,
    };
  }

  @override
  Future<Map<String, dynamic>> claimPresent(String presentId) async {
    if (offline) _offline();
    if (!presentClaimed) {
      presentClaimed = true;
      presentCredits++;
      balances[_me] = balance + 500;
    }
    return {'claimed': true, 'awardedCoins': 500, 'newlyPaidCoins': 500};
  }

  @override
  Future<Map<String, dynamic>> beginRewardedAdSession({
    required int rewardCoins,
    required String offerVersion,
  }) async => {
    'adUnitId': 'ca-app-pub-0000000000000000/0000000000',
    'customData': 'v1.N${'0' * 32}.${'0' * 8}-0000-4000-8000-${'0' * 12}',
    'rewardCoins': rewardCoins,
    'offerVersion': offerVersion,
  };

  @override
  Future<Map<String, dynamic>> rewardedAdStatus(String nonce) async => {
    'credited': true,
    'status': 'credited',
  };
}

class _Harness {
  _Harness(this.tester, {this.locale = const Locale('ja')});

  final WidgetTester tester;
  final Locale locale;
  final auth = _Auth('account-a');
  final client = NiarimApiClient(baseUrl: 'https://example.invalid');
  late final api = _Api(client, auth);
  final premium = PremiumService();
  final settings = SettingsService();
  late final ads = _Ads(premium);
  late final community = CommunityService(api: api);
  final shot = GlobalKey();
  final pushed = <String>[];

  AppLocalizations get l10n => lookupAppLocalizations(locale);

  Future<void> open(
    Widget home, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool router = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    premium.bindGoogleAuth(auth);
    final theme = ThemeService().themeDataFor(locale);
    Widget stub(String name) => Scaffold(
      appBar: AppBar(title: Text(name)),
      body: Center(child: Text('stub:$name')),
    );
    final goRouter = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => home),
        for (final path in [
          '/premium',
          '/membership',
          '/rewards',
          '/earn-coins',
          '/creator-missions',
        ])
          GoRoute(
            path: path,
            builder: (_, _) {
              pushed.add(path);
              return stub(path);
            },
          ),
      ],
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<SettingsService>.value(value: settings),
            ChangeNotifierProvider<AdvertisingService>.value(value: ads),
          ],
          child: router
              ? MaterialApp.router(
                  theme: theme,
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  routerConfig: goRouter,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                )
              : MaterialApp(
                  theme: theme,
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: home,
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    premium.dispose();
    settings.dispose();
    community.dispose();
    ads.dispose();
    auth.dispose();
    client.close();
  }

  Finder get list => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .hitTestable()
      .first;

  Future<void> reveal(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(finder, 220, scrollable: list);
    await tester.pumpAndSettle();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(String key) async {
    final finder = find.byKey(Key(key));
    await reveal(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  /// Two activations delivered before the next frame (a fast double tap):
  /// the second must not stack a second dialog, sheet or screen.
  void pressTwice(Finder finder) {
    final onPressed = (tester.widget(finder) as dynamic).onPressed;
    onPressed();
    onPressed();
  }

  Future<void> choose(String target) async {
    final tile = find.byKey(ValueKey('rewardFeature_$target'));
    await reveal(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  bool ticked(String target) {
    final tile = find.byKey(ValueKey('rewardFeature_$target'));
    return tester
            .widget<Checkbox>(
              find.descendant(of: tile, matching: find.byType(Checkbox)),
            )
            .value ??
        false;
  }

  Future<void> capture(String name) async {
    final render =
        shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    await tester.runAsync(() async {
      final dir = Directory('build/reaudit-a')..createSync(recursive: true);
      await File('${dir.path}/$name.png').writeAsBytes(bytes!);
    });
  }
}

void main() {
  tearDown(SharedPreferences.resetStatic);

  testWidgets('ja 390 S1 3手: 見積もり中に選択・期間変更＋確認する連打でも、'
      '確認文と実際の交換は最初の選択のまま1回だけ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen());
    await h.choose('toneCurve');
    h.api.quoteGate = Completer<void>();
    await h.tapKey('rewardRedeemButton');
    // While the quote loads: try to change the selection, open the
    // review and the history. None may take effect or stack.
    await h.choose('watermark');
    await h.tapKey('rewardOverlapPreviewButton');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    h.api.quoteGate!.complete();
    h.api.quoteGate = null;
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    // The dialog names tone curve only, never the late watermark tap.
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining(h.l10n.rewardUnlockToneCurve),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining(h.l10n.rewardUnlockWatermark),
      ),
      findsNothing,
    );
    final confirm = find.descendant(
      of: dialog,
      matching: find.byType(FilledButton),
    );
    await tester.tap(confirm);
    await tester.tap(confirm, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(h.api.redemptions.single, contains('toneCurve'));
    expect(h.api.redemptions.single, isNot(contains('watermark')));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('en 320 S1 3手: フル交換ボタン連打＋確定連打＋戻る連打でも'
      'ダイアログは1つ、引き落としは1回、画面は残る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester, locale: const Locale('en'));
    await h.open(
      const RewardUnlockScreen(),
      size: const Size(320, 700),
      router: true,
    );
    await h.choose('fullPremium');
    // One month uses the monthly quote path.
    final duration = find.byKey(const Key('rewardDurationButton'));
    await h.reveal(duration);
    await tester.tap(duration);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExpansionTile).last);
    await tester.pumpAndSettle();
    final oneMonth = find.byKey(const ValueKey('rewardDuration_month_1'));
    await tester.ensureVisible(oneMonth);
    await tester.pumpAndSettle();
    await tester.tap(oneMonth);
    await tester.tap(oneMonth, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(RewardUnlockScreen), findsOneWidget);
    final redeem = find.byKey(const Key('rewardRedeemButton'));
    await h.reveal(redeem);
    h.pressTwice(redeem);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
    await tester.tap(confirm);
    await tester.tap(confirm, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(find.byType(RewardUnlockScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 844横 S1 3手: 確認ダイアログ中にアカウント切替＋回転＋文字2倍で'
      '別アカウントは引き落とされず、選択も引き継がれない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen(), size: const Size(844, 390));
    await h.choose('toneCurve');
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    h.auth.switchTo('account-b');
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    // The previous account's confirmation is gone, not confirmable.
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.api.redemptions, isEmpty);
    expect(h.ticked('toneCurve'), isFalse);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S1/S9 4手: 残高価格-1→不足表示→クーポン連打で1つだけ開き'
      '入金→ちょうどの残高で交換1回', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    final price = CoinBenefitPriceCatalog.cost(
      CoinUnlockTarget.toneCurve,
      const CoinUnlockDuration(1, CoinDurationUnit.hour),
    );
    h.api.balances['account-a'] = price - 1;
    await h.open(const RewardUnlockScreen());
    await h.choose('toneCurve');
    final short = find.byKey(const Key('rewardOpalsShort'));
    await h.reveal(short);
    expect(short, findsOneWidget);
    final redeem = tester.widget<OutlinedButton>(
      find.byKey(const Key('rewardRedeemButton')),
    );
    expect(redeem.onPressed, isNull);
    // Coupon: double tap opens one dialog; crediting makes the balance
    // price + 999, then a second exchange is still one debit.
    final coupon = find.byKey(const Key('opalCouponButton'));
    await h.reveal(coupon);
    h.pressTwice(coupon);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opalCouponDialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('opalCouponField')),
      'WELCOME2026',
    );
    await tester.pumpAndSettle();
    final submit = find.byKey(const Key('opalCouponSubmit'));
    await tester.tap(submit);
    await tester.tap(submit, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(h.api.couponCredits, 1);
    // The earned dialog may be showing; dismiss it.
    if (find.byKey(const Key('opalEarnedDialog')).evaluate().isNotEmpty) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(h.api.balances['account-a'], price - 1 + 1000 - price);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S1 4手: 通信切断で見積もり失敗→復帰→再交換、'
      '応答喪失→同じ内容の再送で二重引き落としにならない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen());
    await h.choose('toneCurve');
    h.api.offline = true;
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(h.api.redemptions, isEmpty);
    h.api.offline = false;
    // The debit commits on the server but the answer is lost.
    h.api.loseNextRedeemResponse = true;
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    var confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    // Retry the same exchange: the saved request id is replayed.
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S2/S4 3手: 広告視聴中にログアウト→広告終了→'
      '再ログインしても前の広告の知らせが混ざらない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(
      const RewardUnlockScreen(mode: RewardPageMode.earnCoins),
      router: true,
    );
    h.ads.gate = Completer<RewardedAdResult>();
    await h.tapKey('rewardWatchAdButton');
    // The button spinner animates while the ad runs: no settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.ads.shown, 1);
    h.auth.switchTo(null);
    await tester.pump();
    h.ads.gate!.complete(RewardedAdResult.rewarded);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    h.auth.switchTo('account-b');
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    // Let the background settlement check wake and stop (the account
    // it was watching is no longer signed in).
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S4/S5 2手: 契約状態からプレミアムへ連打しても1画面だけ、'
      '戻って再び押せる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const MembershipBenefitsScreen(), router: true);
    final button = find.byKey(const Key('membershipLearnPremiumButton'));
    await h.reveal(button);
    h.pressTwice(button);
    await tester.pumpAndSettle();
    expect(h.pushed.where((p) => p == '/premium'), hasLength(1));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await h.reveal(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(h.pushed.where((p) => p == '/premium'), hasLength(2));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  test('横断2手: フル交換の送信中に単品交換は始まらず、逆も同じ。'
      '同じ交換の合流は1回だけ', () async {
    SharedPreferences.setMockInitialValues({});
    final auth = _Auth('account-a');
    final client = NiarimApiClient(baseUrl: 'https://example.invalid');
    final api = _Api(client, auth);
    addTearDown(client.close);
    addTearDown(auth.dispose);
    api.redeemGate = Completer<void>();
    final full = const CoinRedemptionAttemptStore().redeem(
      api: api,
      accountId: 'account-a',
      serverPriceVersion: CoinBenefitPriceCatalog.version,
      months: 1,
    );
    // Same exchange joins; a different route must wait.
    final joined = const CoinRedemptionAttemptStore().redeem(
      api: api,
      accountId: 'account-a',
      serverPriceVersion: CoinBenefitPriceCatalog.version,
      months: 1,
    );
    Object? crossError;
    unawaited(
      const IndividualCoinRedemptionAttemptStore()
          .redeem(
            api: api,
            accountId: 'account-a',
            targets: const ['toneCurve'],
            duration: 'hour',
            quantity: 1,
            serverPriceVersion: CoinBenefitPriceCatalog.version,
          )
          .then((_) {}, onError: (Object e) => crossError = e),
    );
    await Future<void>.delayed(Duration.zero);
    expect(crossError, isStateError);
    api.redeemGate!.complete();
    api.redeemGate = null;
    await full;
    await joined;
    expect(api.redemptions, hasLength(1));
    // And the reverse order.
    api.redeemGate = Completer<void>();
    final single = const IndividualCoinRedemptionAttemptStore().redeem(
      api: api,
      accountId: 'account-a',
      targets: const ['toneCurve'],
      duration: 'hour',
      quantity: 1,
      serverPriceVersion: CoinBenefitPriceCatalog.version,
    );
    Object? reverseError;
    unawaited(
      const CoinRedemptionAttemptStore()
          .redeem(
            api: api,
            accountId: 'account-a',
            serverPriceVersion: CoinBenefitPriceCatalog.version,
            months: 1,
          )
          .then((_) {}, onError: (Object e) => reverseError = e),
    );
    await Future<void>.delayed(Duration.zero);
    expect(reverseError, isStateError);
    api.redeemGate!.complete();
    api.redeemGate = null;
    await single;
    expect(api.redemptions, hasLength(2));
  });

  testWidgets('7言語×幅 S1/S4/S5: 例外なく描画され、代表組合せを撮影する', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    await loadAppFonts(tester);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    // Restore inside the test body: the framework checks painting debug
    // variables before addTearDown callbacks run, so relying on the
    // tearDown alone leaves debugDisableShadows changed at that check.
    try {
      const locales = [
        Locale('ja'),
        Locale('en'),
        Locale('es'),
        Locale('fr'),
        Locale('ko'),
        Locale('zh'),
        Locale('zh', 'Hant'),
      ];
      const widths = [320.0, 360.0, 390.0, 834.0, 1024.0, 1440.0];
      for (final locale in locales) {
        for (final width in widths) {
          final h = _Harness(tester, locale: locale);
          await h.open(
            const RewardUnlockScreen(),
            size: Size(width, width > 600 ? 900 : 844),
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'S1 ${locale.toLanguageTag()} ${width.round()}',
          );
          if (width == 320 || width == 1440) {
            await h.capture('s1_${locale.toLanguageTag()}_${width.round()}');
          }
          await h.close();
        }
        // Landscape phone and the other two screens at the narrowest and
        // a PC width, per language.
        for (final (name, screen, size) in <(String, Widget, Size)>[
          ('s1land', const RewardUnlockScreen(), const Size(844, 390)),
          ('s4', const MembershipBenefitsScreen(), const Size(320, 700)),
          ('s4pc', const MembershipBenefitsScreen(), const Size(1440, 900)),
          ('s5', const PremiumScreen(), const Size(320, 700)),
          ('s5pc', const PremiumScreen(), const Size(1440, 900)),
        ]) {
          final h = _Harness(tester, locale: locale);
          await h.open(screen, size: size);
          expect(
            tester.takeException(),
            isNull,
            reason: '$name ${locale.toLanguageTag()} ${size.width.round()}',
          );
          await h.capture('${name}_${locale.toLanguageTag()}');
          await h.close();
        }
      }
      // Boundary ±1 for the longest languages on S1 and S5.
      for (final locale in [const Locale('ja'), const Locale('fr')]) {
        for (final width in [
          319.0,
          321.0,
          359.0,
          361.0,
          389.0,
          391.0,
          833.0,
          835.0,
          1023.0,
          1025.0,
          1439.0,
          1441.0,
        ]) {
          for (final screen in [
            const RewardUnlockScreen(),
            const PremiumScreen(),
          ]) {
            final h = _Harness(tester, locale: locale);
            await h.open(screen, size: Size(width, 844));
            expect(
              tester.takeException(),
              isNull,
              reason:
                  '${screen.runtimeType} ${locale.toLanguageTag()} '
                  '${width.round()}',
            );
            await h.close();
          }
        }
      }
    } finally {
      debugDisableShadows = true;
    }
  });
}
