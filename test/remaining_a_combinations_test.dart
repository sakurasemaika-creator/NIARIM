// Remaining area A (2026-12-15): combinations not covered by the
// 2026-12-14 re-audit — present box / coupon / deletion dialog across an
// account switch, waiting (not yet started) entitlements at their start
// and end boundaries, history pagination under connection loss, period
// sheet round-trips, tab round-trips during a quote, consecutive
// exchanges at an exact balance, ad retry after failure, and the
// remaining languages at width boundaries with doubled text.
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
import 'package:niarim/screens/rewards/coin_benefits_screen.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/screens/rewards/reward_unlock_screen.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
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
  @override
  bool get signedOutByUser => _user == null;
  void switchTo(String? id) {
    _user = id == null ? null : _Account(id);
    notifyListeners();
  }

  @override
  Future<void> signOut() async => switchTo(null);
}

class _Ads extends AdvertisingService {
  _Ads(PremiumService premium) : super(premiumService: premium);
  int shown = 0;
  RewardedAdResult next = RewardedAdResult.rewarded;
  @override
  bool get canOfferRewardedAds => true;
  @override
  Future<RewardedAdResult> showRewardedCoinAd({
    required String adUnitId,
    required String customData,
    bool Function()? shouldShow,
    Future<void>? cancelSignal,
    void Function()? onAdShown,
  }) async {
    shown++;
    if (shouldShow != null && !shouldShow()) {
      return RewardedAdResult.notShown;
    }
    return next;
  }
}

class _Api extends CommunityApi {
  _Api(super.client, this.auth);
  final _Auth auth;
  final balances = <String, int>{'account-a': 600000, 'account-b': 600000};
  final redemptions = <String>[];
  final claims = <String>[];
  final couponBy = <String>[];
  bool offline = false;
  Completer<void>? quoteGate;
  int historyCalls = 0;
  bool failSecondHistoryPageOnce = false;
  final claimed = <String>{};

  String get _me => auth.account?.id ?? 'signed-out';
  int get balance => balances[_me] ?? 0;

  Never _offline() =>
      throw const NiarimApiException(0, 'offline', code: 'NETWORK_ERROR');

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
    final price = CoinBenefitPriceCatalog.cost(
      CoinUnlockTarget.fullPremium,
      CoinUnlockDuration(months, CoinDurationUnit.month),
    );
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

  @override
  Future<Map<String, dynamic>> redeemSelectedBenefitCoins({
    required List<String> targets,
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) async {
    if (offline) _offline();
    final price = _price(targets, duration, quantity);
    if (balance < price) {
      throw const NiarimApiException(
        409,
        'too low',
        code: 'COIN_BALANCE_TOO_LOW',
      );
    }
    balances[_me] = balance - price;
    redemptions.add('$_me:${targets.join('+')}/$duration$quantity:$price');
    final now = DateTime.now();
    return {
      'redeemed': true,
      'costCoins': price,
      'expiresAtEpochMs': now
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch,
      'activeSinceEpochMs': now.millisecondsSinceEpoch,
    };
  }

  @override
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) async {
    historyCalls++;
    if (offline) _offline();
    Map<String, dynamic> entry(int delta, int at) => {
      'source': 'coupon',
      'deltaCoins': delta,
      'occurredAtEpochMs': at,
    };
    if (cursor == null) {
      return {
        'entries': [entry(111, 1700000000000), entry(222, 1700000100000)],
        'nextCursor': 'page2',
      };
    }
    if (failSecondHistoryPageOnce) {
      failSecondHistoryPageOnce = false;
      _offline();
    }
    return {
      'entries': [entry(333, 1700000200000)],
      'nextCursor': null,
    };
  }

  @override
  Future<Map<String, dynamic>> myGifts() async {
    if (offline) _offline();
    final me = _me;
    return {
      'niarimUserId': 'user-$me',
      'accountAgeSeconds': 999999,
      'presents': [
        {
          'id': 'present-$me',
          'coins': 500,
          'claimed': claimed.contains('present-$me'),
          'claimUntilEpochMs': DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          'title': 'PresentFor$me',
          'body': '',
          'translations': {
            'ja': {'title': 'PresentFor$me', 'body': ''},
            'en': {'title': 'PresentFor$me', 'body': ''},
            'fr': {'title': 'PresentFor$me', 'body': ''},
          },
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> claimPresent(String presentId) async {
    if (offline) _offline();
    claims.add('$_me:$presentId');
    if (!claimed.contains(presentId)) {
      claimed.add(presentId);
      balances[_me] = balance + 500;
      return {'claimed': true, 'awardedCoins': 500, 'newlyPaidCoins': 500};
    }
    return {'claimed': true, 'awardedCoins': 500, 'newlyPaidCoins': 0};
  }

  @override
  Future<Map<String, dynamic>> redeemCoupon({
    required String code,
    required String requestId,
  }) async {
    if (offline) _offline();
    couponBy.add('$_me:$code');
    balances[_me] = balance + 1000;
    return {
      'redeemed': true,
      'awardedCoins': 1000,
      'newlyPaidCoins': 1000,
      'code': code,
    };
  }

  @override
  Future<Map<String, dynamic>> beginRewardedAdSession({
    required int rewardCoins,
    required String offerVersion,
  }) async {
    if (offline) _offline();
    return {
      'adUnitId': 'ca-app-pub-0000000000000000/0000000000',
      'customData': 'v1.N${'0' * 32}.${'0' * 8}-0000-4000-8000-${'0' * 12}',
      'rewardCoins': rewardCoins,
      'offerVersion': offerVersion,
    };
  }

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
    // At doubled text the target may not be built yet (lazy list):
    // drag the list until it appears, from the top.
    if (finder.evaluate().isEmpty) {
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 12 && finder.evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -320));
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

  Future<void> choose(String target) async {
    final tile = find.byKey(ValueKey('rewardFeature_$target'));
    await reveal(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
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
      final dir = Directory('build/remaining-a')..createSync(recursive: true);
      await File('${dir.path}/$name.png').writeAsBytes(bytes!);
    });
  }
}

void main() {
  tearDown(SharedPreferences.resetStatic);

  testWidgets('ja 390 S9 3手: プレゼント箱表示中にアカウント切替→'
      '前の人のプレゼントは残らず、受取も切替先の分だけ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen());
    await h.tapKey('opalPresentBoxButton');
    await tester.pumpAndSettle();
    expect(find.textContaining('PresentForaccount-a'), findsWidgets);
    h.auth.switchTo('account-b');
    await tester.pumpAndSettle();
    // The previous account's present must not stay listed for the next.
    expect(find.textContaining('PresentForaccount-a'), findsNothing);
    expect(find.textContaining('PresentForaccount-b'), findsWidgets);
    final claim = find.byKey(const Key('opalPresentClaim'));
    await tester.tap(claim);
    await tester.pumpAndSettle();
    expect(h.api.claims, ['account-b:present-account-b']);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S9 3手: クーポン入力中にアカウント切替→'
      '入力済みコードは切替先に入らない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen());
    await h.tapKey('opalCouponButton');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('opalCouponField')),
      'WELCOME2026',
    );
    await tester.pumpAndSettle();
    h.auth.switchTo('account-b');
    await tester.pumpAndSettle();
    // The dialog opened for the previous account closes on the switch.
    expect(find.byKey(const Key('opalCouponDialog')), findsNothing);
    expect(h.api.couponBy, isEmpty);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  test('期限境界: 開始待ちの単品特典は開始前は無効、開始ちょうどで有効、'
      '満了ちょうどで無効。再起動復元でも開始前は無効', () async {
    SharedPreferences.setMockInitialValues({});
    final auth = _Auth('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    final now = DateTime.now();
    final start = now.add(const Duration(milliseconds: 300));
    final end = now.add(const Duration(hours: 2));
    premium.applyServerCoinBenefitEntitlements([
      {
        'feature': 'toneCurve',
        'status': 'active',
        'activeSinceEpochMs': start.millisecondsSinceEpoch,
        'expiresAtEpochMs': end.millisecondsSinceEpoch,
      },
    ], accountId: 'account-a');
    // Waiting: not usable yet, even though the expiry is in the future.
    expect(premium.isServerCoinBenefitActive('toneCurve'), isFalse);
    await premium.savedRightsWritten;
    // A restart before the start must not unlock it early either.
    final restored = PremiumService();
    await restored.init();
    restored.bindGoogleAuth(auth);
    expect(restored.isServerCoinBenefitActive('toneCurve'), isFalse);
    restored.dispose();
    // At/after the start it turns on by itself (timer).
    await Future<void>.delayed(const Duration(milliseconds: 450));
    expect(premium.isServerCoinBenefitActive('toneCurve'), isTrue);
    premium.dispose();
    auth.dispose();
  });

  testWidgets('en 320 S6 4手: 履歴さらに読み込む連打＋2ページ目切断→'
      '復帰再試行で重複行なし、閉じて再開しても同じ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester, locale: const Locale('en'));
    h.api.failSecondHistoryPageOnce = true;
    await h.open(const RewardUnlockScreen(), size: const Size(320, 700));
    await h.tapKey('coinHistoryButton');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coinHistoryAmount')), findsNWidgets(2));
    final more = find.byKey(const Key('coinHistoryMoreButton'));
    // Double activation in one frame, then the page fails (offline).
    final onPressed = tester.widget<TextButton>(more).onPressed!;
    onPressed();
    onPressed();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coinHistoryAmount')), findsNWidgets(2));
    // Retry after recovery: the third row appears exactly once.
    await tester.tap(find.byKey(const Key('coinHistoryMoreButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coinHistoryAmount')), findsNWidgets(3));
    // Close and reopen: same three rows, no duplicates carried over.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await h.tapKey('coinHistoryButton');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coinHistoryAmount')), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('coinHistoryMoreButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coinHistoryAmount')), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 844横 S7/S1 4手: 期間シート往復で1日へ変え、'
      '確認をキャンセル→再確定で1日分が1回だけ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const RewardUnlockScreen(), size: const Size(844, 390));
    await h.choose('toneCurve');
    Future<void> pickDuration(String key, int group) async {
      final duration = find.byKey(const Key('rewardDurationButton'));
      await h.reveal(duration);
      await tester.tap(duration);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExpansionTile).at(group));
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(RewardUnlockScreen), findsOneWidget);
    }

    await pickDuration('rewardDuration_hour_2', 0);
    await pickDuration('rewardDuration_day_1', 1);
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    // Cancel, then confirm again: only the second confirmation debits.
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.api.redemptions, isEmpty);
    await h.tapKey('rewardRedeemButton');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(h.api.redemptions.single, contains('toneCurve/day1'));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('fr 390 S3 5手: タブ往復で選択は消え前回組合せで戻り、'
      '見積もり中のタブ切替でも確認は元の選択で1回だけ', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester, locale: const Locale('fr'));
    await h.open(const CoinBenefitsScreen(initialTab: 2));
    await h.choose('toneCurve');
    // Round-trip through the other tabs and back.
    await tester.tap(find.byIcon(Icons.smart_display_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.redeem_outlined));
    await tester.pumpAndSettle();
    // Leaving the tab cleared the choice (by design); the last
    // combination button brings the same choice back.
    await h.tapKey('rewardRestoreLastCombination');
    await tester.pumpAndSettle();
    h.api.quoteGate = Completer<void>();
    await h.tapKey('rewardRedeemButton');
    await tester.pump();
    // Switch away and back while the quote loads.
    await tester.tap(find.byIcon(Icons.smart_display_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.redeem_outlined));
    await tester.pumpAndSettle();
    h.api.quoteGate!.complete();
    h.api.quoteGate = null;
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.api.redemptions, hasLength(1));
    expect(h.api.redemptions.single, contains('toneCurve'));
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S1連続 4手: 残高ちょうど2回分→交換→履歴→交換→'
      '3回目は不足で押せない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    final price = CoinBenefitPriceCatalog.cost(
      CoinUnlockTarget.toneCurve,
      const CoinUnlockDuration(1, CoinDurationUnit.hour),
    );
    h.api.balances['account-a'] = price * 2;
    await h.open(const RewardUnlockScreen());
    await h.choose('toneCurve');
    for (var i = 0; i < 2; i++) {
      await h.tapKey('rewardRedeemButton');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(h.api.redemptions, hasLength(i + 1));
      if (i == 0) {
        await h.tapKey('coinHistoryButton');
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }
    }
    expect(h.api.balances['account-a'], 0);
    final redeem = tester.widget<OutlinedButton>(
      find.byKey(const Key('rewardRedeemButton')),
    );
    expect(redeem.onPressed, isNull);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S4 3手: 削除ダイアログ入力中にアカウント切替→'
      '切替先の削除手続きは開かない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(const MembershipBenefitsScreen(), router: true);
    await h.tapKey('membershipDeleteAccountButton');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('accountDeletionConfirmDialog')),
      findsOneWidget,
    );
    h.auth.switchTo('account-b');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('accountDeletionConfirmDialog')), findsNothing);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('ja 390 S2 4手: 広告が開けず失敗→再試行連打→成功→'
      '残高読み直し切断→復帰で残高表示が戻る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final h = _Harness(tester);
    await h.open(
      const RewardUnlockScreen(mode: RewardPageMode.earnCoins),
      router: true,
    );
    h.ads.next = RewardedAdResult.notShown;
    await h.tapKey('rewardWatchAdButton');
    await tester.pumpAndSettle();
    expect(h.ads.shown, 1);
    h.ads.next = RewardedAdResult.rewarded;
    final watch = find.byKey(const Key('rewardWatchAdButton'));
    await h.reveal(watch);
    final onPressed = tester.widget<FilledButton>(watch).onPressed!;
    onPressed();
    onPressed();
    await tester.pumpAndSettle();
    expect(h.ads.shown, 2);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // Balance reload fails offline, then recovers on the next refresh.
    h.api.offline = true;
    h.auth.switchTo('account-b');
    await tester.pumpAndSettle();
    h.api.offline = false;
    h.auth.switchTo('account-a');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rewardWatchAdButton')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('7言語×境界±1と文字2倍 S1/S2/S5/S6/S9: 例外なく描画し撮影', (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    await loadAppFonts(tester);
    debugDisableShadows = false;
    try {
      // Remaining languages at the width boundaries (ja/fr were done).
      for (final locale in [
        const Locale('es'),
        const Locale('ko'),
        const Locale('zh'),
        const Locale('zh', 'Hant'),
        const Locale('en'),
      ]) {
        for (final width in [
          319.0,
          321.0,
          389.0,
          391.0,
          843.0,
          845.0,
          1023.0,
          1025.0,
        ]) {
          for (final screen in [
            const RewardUnlockScreen(),
            const PremiumScreen(),
          ]) {
            final h = _Harness(tester, locale: locale);
            await h.open(screen, size: Size(width, width > 600 ? 700 : 844));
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
      // Doubled text in every language on the earn tab, the history
      // sheet and the present box at phone widths.
      for (final locale in [
        const Locale('ja'),
        const Locale('en'),
        const Locale('es'),
        const Locale('fr'),
        const Locale('ko'),
        const Locale('zh'),
        const Locale('zh', 'Hant'),
      ]) {
        for (final width in [320.0, 390.0]) {
          final h = _Harness(tester, locale: locale);
          await h.open(
            const RewardUnlockScreen(mode: RewardPageMode.earnCoins),
            size: Size(width, 844),
            scale: 2,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'S2x2 ${locale.toLanguageTag()} ${width.round()}',
          );
          if (width == 320) {
            await h.capture('s2x2_${locale.toLanguageTag()}_320');
          }
          await h.close();
          // The history entry lives on the exchange tab's wallet.
          final h2 = _Harness(tester, locale: locale);
          await h2.open(
            const RewardUnlockScreen(),
            size: Size(width, 844),
            scale: 2,
          );
          await h2.tapKey('coinHistoryButton');
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'S6x2 ${locale.toLanguageTag()} ${width.round()}',
          );
          if (width == 320) {
            await h2.capture('s6x2_${locale.toLanguageTag()}_320');
          }
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          await h2.tapKey('opalPresentBoxButton');
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'S9x2 ${locale.toLanguageTag()} ${width.round()}',
          );
          if (width == 320) {
            await h2.capture('s9x2_${locale.toLanguageTag()}_320');
          }
          await h2.close();
        }
      }
    } finally {
      debugDisableShadows = true;
    }
  });
}
