// オパール・特典（ミッション・貯める・特典交換）と会員・プレミアムの画面で、
// 操作を2つ続けたときにだけ出る不具合を探す。
//
// 本物のアプリ（起動処理とNiarimApp）を、ログインした状態と偽のサーバー
// （残高・履歴・プレゼント・クーポン・特典交換・ミッション・ログインボーナスを
// 覚えて答える）でつなぎ、ホームの引き出しから「オパール・特典」を開いて、
// 利用者と同じようにタブ・ボタン・ダイアログ・画面を押して、操作A→操作B→
// 確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない。オパール・特典の画面へ戻れる（ダイアログ・シート・画面が
//     残らない）
//   - 出ている残高がサーバーの残高と同じ。プレゼントの数の印がサーバーの
//     受け取っていない数と同じ
//   - 交換した特典が使える（PremiumServiceの判定がサーバーの権利と同じ）
//   - ミッション・ログインボーナス・毎週/毎月のミッションの「受け取る」が、
//     サーバーが受け取れると言うものにだけ出ている。受け取った物を二度
//     受け取りに行かない
//   - Aがしたこと（受け取り・交換・クーポン）が、Bで消えたり変わったり
//     しない（サーバーの記録と画面が食い違わない）
//   - 特典交換のタブは、ほかのタブから戻ると何も選んでいない状態（期間も
//     最初の1時間）から始まり、「前回の組み合わせを復元」で離れる前に
//     選んでいた組み合わせがそのまま戻る
//
// 何も指定しないと見張りの組（[_guardPairs]）だけを流す。全部の組は
// PAIRS_ALL=1。PAIRS_A・PAIRS_B・PAIRS_ONLY（a>b,…）で絞れる（-j 1）。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/coin_benefit_price_proposal.dart';
import 'package:niarim/models/coin_unlock_quote.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/premium/premium_screen.dart';
import 'package:niarim/screens/rewards/coin_benefits_screen.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/api/niarim_api_models.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/utils/coin_duration_label.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

/// The pairs run when nothing is chosen. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // The ordinary flow.
  'coupon>tabEarn',
  'present>tabExchange',
  'exchange>history',
  'missionClaim>back',
  'loginBonus>claimAll',
  'claimAll>tabExchange',
  'premium>tabMissions',
  // The exchange starts with nothing chosen each time it is opened, and the
  // last combination can be chosen again (the owner's request, 2026-12-02).
  'exchange>restoreCombo',
  'restoreCombo>tabEarn',
  'restoreCombo>membership',
};

const _couponCode = 'WELCOME2026';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'pairs-test-account';
  @override
  String get email => 'pairs@example.invalid';
  @override
  String? get displayName => 'Pairs Example';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
}

/// The server: what it holds and answers. Every claim and redemption is
/// once only, as on the real server.
class _Server {
  int balance = 60000;
  final history = <Map<String, Object?>>[];
  final entitlements = <Map<String, Object?>>[];
  final presents = <Map<String, Object?>>[
    {'id': 'p1', 'coins': 300, 'claimed': false},
    {'id': 'p2', 'coins': 200, 'claimed': false},
  ];
  bool couponUsed = false;
  bool creatorClaimed = false;
  bool dailyClaimed = false;
  bool milestoneClaimed = false;
  bool recurringClaimed = false;
  bool plazaClaimed = false;

  /// Requests the app sent that the server had to refuse as already done.
  final duplicates = <String>[];
  final redemptions = <String>[];

  int get unclaimedPresents =>
      presents.where((p) => p['claimed'] == false).length;

  bool get creatorClaimable => !creatorClaimed;

  void credit(int coins, String source) {
    balance += coins;
    history.insert(0, {
      'source': source,
      'deltaCoins': coins,
      'occurredAtEpochMs': DateTime.now().millisecondsSinceEpoch,
    });
  }

  bool hasEntitlement(String feature) => entitlements.any(
    (e) =>
        e['feature'] == feature &&
        e['status'] == 'active' &&
        (e['expiresAtEpochMs']! as int) > DateTime.now().millisecondsSinceEpoch,
  );
}

class _Api extends CommunityApi {
  _Api(this.server)
    : super(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          tokenProvider: () async => 'pairs-test-token',
          maxGetRetries: 0,
          // Anything not answered below: not found, at once.
          httpClient: MockClient(
            (_) async => http.Response(
              '{"error":"not found","code":"NOT_FOUND"}',
              404,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        ),
      );

  final _Server server;

  Never _refuse(int status, String code) =>
      throw NiarimApiException(status, code, code: code);

  @override
  Future<String?> playPurchasePreflight() async => 'pairs-obfuscated';

  @override
  Future<ApiMyWorks> myWorks({String? cursor}) async =>
      const ApiMyWorks(authorId: 'Npairs', works: []);

  @override
  Future<Map<String, dynamic>> myRewardState() async => {
    'balanceCoins': server.balance,
    'redemptionEnabled': true,
    'individualRedemptionEnabled': true,
    'rewardEarningEnabled': false,
    'entitlements': [
      for (final e in server.entitlements) {...e},
    ],
  };

  @override
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) async => {
    'entries': [
      for (final e in server.history) {...e},
    ],
    'nextCursor': null,
  };

  @override
  Future<Map<String, dynamic>> fullPremiumCoinQuote({int months = 1}) async {
    final price = months == 12
        ? CoinBenefitPriceCatalog.yearlyPremiumCoins
        : 55000;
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
  }) async => {'enabled': false};

  int _price(List<String> targets, String duration, int quantity) {
    final unit = CoinDurationUnit.values.byName(duration);
    final period = CoinUnlockDuration(quantity, unit);
    return targets.fold<int>(
      0,
      (sum, t) =>
          sum +
          CoinBenefitPriceCatalog.cost(
            CoinUnlockTarget.values.byName(t),
            period,
          ),
    );
  }

  @override
  Future<Map<String, dynamic>> selectedBenefitCoinQuote({
    required List<String> targets,
    required String duration,
    required int quantity,
  }) async {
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
    if (server.redemptions.contains(requestId)) {
      server.duplicates.add('redeem $requestId');
      return {'redeemed': true, 'duplicate': true};
    }
    final price = _price(targets, duration, quantity);
    if (server.balance < price) _refuse(409, 'COIN_BALANCE_TOO_LOW');
    server.redemptions.add(requestId);
    server.credit(-price, 'coin-redemption');
    final hours = switch (CoinDurationUnit.values.byName(duration)) {
      CoinDurationUnit.hour => 1,
      CoinDurationUnit.day => 24,
      CoinDurationUnit.week => 24 * 7,
      CoinDurationUnit.month => 24 * 30,
    };
    for (final t in targets) {
      server.entitlements.add({
        'feature': t,
        'status': 'active',
        'expiresAtEpochMs': DateTime.now()
            .add(Duration(hours: hours * quantity))
            .millisecondsSinceEpoch,
      });
    }
    return {'redeemed': true};
  }

  @override
  Future<Map<String, dynamic>> myGifts() async => {
    'niarimUserId': 'Npairs',
    'serverNowEpochMs': DateTime.now().millisecondsSinceEpoch,
    'accountCreatedAtEpochMs': 0,
    'accountAgeSeconds': 400 * 24 * 3600,
    'presents': [
      for (final p in server.presents)
        {
          ...p,
          'title': 'お詫び ${p['id']}',
          'body': 'メンテナンスのお詫びです。',
          'translations': <String, Object>{},
          'visibleFromEpochMs': 0,
          'claimUntilEpochMs': DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          'claimedAtEpochMs': null,
        },
    ],
    'unclaimedCount': server.unclaimedPresents,
  };

  @override
  Future<Map<String, dynamic>> claimPresent(String presentId) async {
    final present = server.presents.firstWhere((p) => p['id'] == presentId);
    if (present['claimed'] == true) {
      server.duplicates.add('present $presentId');
      return {
        'claimed': true,
        'alreadyClaimed': true,
        'presentId': presentId,
        'awardedCoins': 0,
      };
    }
    present['claimed'] = true;
    server.credit(present['coins']! as int, 'present');
    return {
      'claimed': true,
      'alreadyClaimed': false,
      'presentId': presentId,
      'awardedCoins': present['coins'],
    };
  }

  @override
  Future<Map<String, dynamic>> redeemCoupon({
    required String code,
    required String requestId,
  }) async {
    if (code != _couponCode) _refuse(404, 'COUPON_NOT_FOUND');
    if (server.couponUsed) _refuse(409, 'COUPON_ALREADY_REDEEMED');
    server.couponUsed = true;
    server.credit(500, 'coupon');
    return {
      'redeemed': true,
      'alreadyRedeemed': false,
      'code': code,
      'awardedCoins': 500,
    };
  }

  @override
  Future<Map<String, dynamic>> myCreatorMissionAttention() async => {
    'hasAchievedUnclaimed': server.creatorClaimable,
  };

  @override
  Future<Map<String, dynamic>> myCreatorMissions({String? workId}) async => {
    'enabled': true,
    'verifiedEditSeconds': 0,
    'candidateEditSeconds': 0,
    'editTimeVerificationReady': false,
    'followerCount': 10,
    'missions': [
      {
        'id': 'followers_10',
        'kind': 'followers',
        'required': 10,
        'perWork': false,
        'rewardEnabled': true,
        'eligible': true,
        'readyForClaim': !server.creatorClaimed,
        'claimed': server.creatorClaimed,
        'coins': 20,
        'progress': 10,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> myWorkCountMissions() async => {
    'rewardEnabled': false,
    'missions': <Object>[],
  };

  @override
  Future<Map<String, dynamic>> myWorkMissionAchievements({
    String? cursor,
  }) async => {'items': <Object>[], 'rewardEnabled': true, 'nextCursor': null};

  @override
  Future<Map<String, dynamic>> claimCreatorMission({
    required String missionId,
    String? workId,
  }) async {
    if (server.creatorClaimed) {
      server.duplicates.add('mission $missionId');
      return {'missionId': missionId, 'claimed': true, 'awardedCoins': 0};
    }
    server.creatorClaimed = true;
    server.credit(20, 'creator-mission');
    return {'missionId': missionId, 'claimed': true, 'awardedCoins': 20};
  }

  @override
  Future<Map<String, dynamic>> visitLoginBonus() async => {
    'totalDays': 3,
    'visitedToday': true,
    'newlyAchieved': <Object>[],
  };

  @override
  Future<Map<String, dynamic>> myLoginBonus() async => {
    'totalDays': 3,
    'visitedToday': true,
    'dailyClaimed': server.dailyClaimed,
    'dailyCoins': 5,
    'rewardEnabled': true,
    'milestones': [
      {
        'days': 3,
        'coins': 30,
        'eligible': true,
        'claimed': server.milestoneClaimed,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> claimLoginBonus({
    required String kind,
    int? days,
  }) async {
    if (kind == 'daily') {
      if (server.dailyClaimed) {
        server.duplicates.add('daily');
        return {'claimed': true, 'duplicate': true, 'awardedCoins': 0};
      }
      server.dailyClaimed = true;
      server.credit(5, 'login-bonus');
      return {'claimed': true, 'awardedCoins': 5};
    }
    if (server.milestoneClaimed) {
      server.duplicates.add('milestone');
      return {'claimed': true, 'duplicate': true, 'awardedCoins': 0};
    }
    server.milestoneClaimed = true;
    server.credit(30, 'login-bonus');
    return {'claimed': true, 'awardedCoins': 30};
  }

  @override
  Future<Map<String, dynamic>> myRecurringMissions() async => {
    'enabled': true,
    'missions': [
      {
        'id': 'visit_week_3',
        'period': 'week',
        'requiredDays': 3,
        'progressDays': 3,
        'coins': 10,
        'eligible': true,
        'claimed': server.recurringClaimed,
        'ready': !server.recurringClaimed,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> claimRecurringMission({
    required String missionId,
  }) async {
    if (server.recurringClaimed) {
      server.duplicates.add('recurring');
      return {'claimed': true, 'duplicate': true, 'awardedCoins': 0};
    }
    server.recurringClaimed = true;
    server.credit(10, 'recurring-mission');
    return {'claimed': true, 'awardedCoins': 10};
  }

  @override
  Future<Map<String, dynamic>> myPlazaMissions() async => {
    'enabled': true,
    'missions': [
      {
        'id': 'plaza_day_5m',
        'period': 'day',
        'requiredSeconds': 300,
        'progressSeconds': 600,
        'coins': 10,
        'eligible': true,
        'claimed': server.plazaClaimed,
        'ready': !server.plazaClaimed,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> claimPlazaMission(String missionId) async {
    if (server.plazaClaimed) {
      server.duplicates.add('plaza');
      return {'claimed': true, 'duplicate': true, 'awardedCoins': 0};
    }
    server.plazaClaimed = true;
    server.credit(10, 'plaza-mission');
    return {'claimed': true, 'awardedCoins': 10};
  }
}

class _RCtx {
  _RCtx(this.tester, this.server);

  final WidgetTester tester;
  final _Server server;

  BuildContext get _appContext => tester.element(find.byType(NiarimApp));
  PremiumService get premium => _appContext.read<PremiumService>();
  AppLocalizations get l10n => AppLocalizations.of(
    tester.element(find.byType(Scaffold, skipOffstage: false).first),
  )!;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  /// Stops the services the start-up made (their timers too).
  Future<void> Function()? stop;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  bool get onRewards {
    final f = find.byType(CoinBenefitsScreen);
    if (f.evaluate().isEmpty) return false;
    return ModalRoute.of(tester.element(f.first))?.isCurrent ?? false;
  }

  int get tab => DefaultTabController.of(
    tester.element(
      find.descendant(
        of: find.byType(CoinBenefitsScreen),
        matching: find.byType(TabBarView),
      ),
    ),
  ).index;
}

class _Op {
  const _Op(this.name, this.run);
  final String name;
  final Future<void> Function(_RCtx c) run;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  /// Pumps frames, letting what the services await in the real event loop
  /// (they were made in runAsync) run once each round.
  Future<void> settle(_RCtx c, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapF(_RCtx c, Finder f, {int rounds = 6}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Finder inRewards(Finder f) =>
      find.descendant(of: find.byType(CoinBenefitsScreen), matching: f);

  /// [f] on the page of the current tab (a page sliding away during a tab
  /// change is beside the screen). Maybe scrolled under the bar: tapF
  /// scrolls it into view.
  Finder onPage(Finder f) => _OnScreen(
    find.descendant(of: find.byType(CoinBenefitsScreen), matching: f),
  );

  /// The vertical list of the current tab's page.
  Finder pageList() => find
      .descendant(
        of: find.descendant(
          of: find.byType(CoinBenefitsScreen),
          matching: find.byType(TabBarView),
        ),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .hitTestable()
      .first;

  Future<void> reveal(_RCtx c, Finder f, {double step = 250}) async {
    await c.tester.scrollUntilVisible(f, step, scrollable: pageList());
    await settle(c, 2);
  }

  Future<void> showTab(_RCtx c, int i) async {
    final bar = inRewards(find.byType(TabBar));
    final tabs = find.descendant(of: bar, matching: find.byType(Tab));
    await c.tester.tap(tabs.at(i));
    await settle(c, 8);
  }

  /// To a tab with the wallet, scrolled up to the wallet (an earlier
  /// operation may have scrolled the list far down, where the wallet at the
  /// top is not built).
  Future<void> walletTab(_RCtx c) async {
    if (c.tab == 0) await showTab(c, 2);
    await reveal(c, find.byKey(const Key('rewardWalletCard')), step: -400);
  }

  Future<void> missionsTab(_RCtx c) async {
    if (c.tab != 0) await showTab(c, 0);
  }

  /// Every claim that pays opens a dialog with what it paid and why (the
  /// daily login bonus also offers a double-reward ad). The operation ends by
  /// closing it.
  Future<void> closeEarnedDialog(_RCtx c, String what) async {
    final close = find.byKey(const Key('opalEarnedClose'));
    for (var i = 0; i < 6 && close.evaluate().isEmpty; i++) {
      await settle(c, 1);
    }
    if (close.evaluate().isEmpty) {
      c.problem('$what showed no "Opals earned" dialog');
      return;
    }
    await tapF(c, close, rounds: 8);
  }

  /// Back to the rewards screen: closes dialogs, sheets and screens.
  Future<void> backToRewards(_RCtx c) async {
    for (var i = 0; i < 5 && !c.onRewards; i++) {
      if (find.byType(HomeScreen).evaluate().isNotEmpty &&
          find.byType(CoinBenefitsScreen).evaluate().isEmpty) {
        await tapF(c, find.byKey(const Key('homeMenuButton')));
        await tapF(
          c,
          find.byKey(const Key('homeCoinBenefitsMenuItem')),
          rounds: 10,
        );
        continue;
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }
  }

  // ─── Checks used everywhere ───────────────────────────────────────────

  void expectConsistent(_RCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (!c.onRewards) {
      c.problem('$when: the rewards screen is not the current screen');
      return;
    }
    if (find.byType(Dialog).evaluate().isNotEmpty ||
        find.byType(BottomSheet).evaluate().isNotEmpty) {
      c.problem('$when: a dialog or sheet is still open');
    }
    final s = c.server;
    if (s.duplicates.isNotEmpty) {
      c.problem('$when: the app asked again for ${s.duplicates}');
    }
    // The balance shown is the server's.
    final wallet = onPage(find.byKey(const Key('rewardWalletCard')));
    if (wallet.evaluate().isNotEmpty) {
      final want = c.l10n.coinAmount(s.balance);
      final shown = find.descendant(of: wallet, matching: find.text(want));
      if (shown.evaluate().isEmpty) {
        final texts = find
            .descendant(of: wallet, matching: find.bySubtype<Text>())
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .whereType<String>()
            .take(3)
            .toList();
        c.problem('$when: the wallet shows $texts, the server has $want');
      }
    }
    // The present mark is the server's count.
    final badge = onPage(find.byKey(const Key('opalPresentBadge')));
    if (badge.evaluate().isNotEmpty) {
      final b = c.tester.widget<Badge>(badge.first);
      final label = b.label is Text ? (b.label! as Text).data : null;
      final shown = b.isLabelVisible ? int.tryParse(label ?? '') : 0;
      if (shown != s.unclaimedPresents) {
        c.problem(
          '$when: the present mark shows $shown, '
          '${s.unclaimedPresents} are waiting',
        );
      }
    }
    // What was exchanged can be used.
    for (final (feature, target) in [
      ('toneCurve', PremiumFeature.toneCurve),
      ('levelAdjustment', PremiumFeature.levelAdjustment),
    ]) {
      if (c.premium.isFeatureAvailable(target) != s.hasEntitlement(feature)) {
        c.problem(
          '$when: $feature is ${s.hasEntitlement(feature) ? 'not ' : ''}'
          'usable, the server says ${s.hasEntitlement(feature)}',
        );
      }
    }
    // The receive buttons are where the server says one can receive.
    if (c.tab == 0) {
      final claim = find.byKey(const ValueKey('claim_followers_10_account'));
      final claimable =
          claim.evaluate().isNotEmpty &&
          c.tester.widget<FilledButton>(claim).onPressed != null;
      final rows = find.byKey(const ValueKey('mission_followers_10:template'));
      if (rows.evaluate().isNotEmpty && claimable != s.creatorClaimable) {
        c.problem(
          '$when: the mission offers receiving=$claimable, the server '
          'says ${s.creatorClaimable}',
        );
      }
      final daily = find.byKey(const Key('loginDailyClaimButton'));
      if (daily.evaluate().isNotEmpty) {
        final w = c.tester.widget(daily.first);
        final enabled = w is ButtonStyleButton && w.onPressed != null;
        if (enabled == s.dailyClaimed) {
          c.problem(
            '$when: the daily login bonus offers receiving=$enabled, '
            'claimed=${s.dailyClaimed}',
          );
        }
      }
      final recurring = find.byKey(const Key('claimRecurring_visit_week_3'));
      if (s.recurringClaimed && recurring.evaluate().isNotEmpty) {
        final w = c.tester.widget<OutlinedButton>(recurring.first);
        if (w.onPressed != null) {
          c.problem('$when: the weekly mission still offers receiving');
        }
      }
    }
  }

  // ─── The exchange tab's choice ─────────────────────────────────────────

  /// The benefits listed on the exchange tab, from the top.
  const exchangeRows = [
    'fullPremium',
    'endCardEdit',
    'watermark',
    'toneCurve',
    'levelAdjustment',
    'unlimitedDuration',
    'customAutomation',
    'projectListAds',
    'canvasAds',
    'timelineAds',
    'processingAds',
    'allAds',
  ];

  Future<void> exchangeTop(_RCtx c) =>
      reveal(c, find.byKey(const Key('rewardWalletCard')), step: -400);

  /// What is ticked on the exchange tab (the list is scrolled through and
  /// back to the top).
  Future<Set<String>> ticked(_RCtx c) async {
    if (c.tab != 2) await showTab(c, 2);
    await exchangeTop(c);
    final out = <String>{};
    for (final name in exchangeRows) {
      final tile = find.byKey(ValueKey('rewardFeature_$name'));
      await c.tester.scrollUntilVisible(tile, 250, scrollable: pageList());
      await c.tester.pump();
      final box = c.tester.widget<Checkbox>(
        find.descendant(of: onPage(tile), matching: find.byType(Checkbox)),
      );
      if (box.value == true) out.add(name);
    }
    await exchangeTop(c);
    return out;
  }

  /// The exchange tab, just shown again from another tab, has nothing
  /// chosen and the first period.
  Future<void> expectFreshExchange(_RCtx c, String when) async {
    final chosen = await ticked(c);
    if (chosen.isNotEmpty) {
      c.problem('$when: the exchange tab opened with $chosen ticked');
    }
    final period = find.descendant(
      of: onPage(find.byKey(const Key('rewardDurationButton'))),
      matching: find.bySubtype<Text>(),
    );
    final first = coinUnlockDurationLabel(
      c.l10n,
      const CoinUnlockDuration(1, CoinDurationUnit.hour),
    );
    if (period.evaluate().isNotEmpty &&
        c.tester.widget<Text>(period.first).data != first) {
      c.problem(
        '$when: the exchange tab opened with the period '
        '${c.tester.widget<Text>(period.first).data}',
      );
    }
  }

  // ─── The operations ───────────────────────────────────────────────────

  Future<void> openCoupon(_RCtx c) async {
    await walletTab(c);
    await tapF(c, onPage(find.byKey(const Key('opalCouponButton'))));
  }

  final ops = <_Op>[
    _Op('tabMissions', (c) => showTab(c, 0)),
    _Op('tabEarn', (c) => showTab(c, 1)),
    _Op('tabExchange', (c) => showTab(c, 2)),
    _Op('refresh', (c) async {
      await walletTab(c);
      await tapF(
        c,
        onPage(find.widgetWithIcon(TextButton, Icons.refresh)),
        rounds: 8,
      );
    }),
    _Op('history', (c) async {
      if (c.tab != 2) await showTab(c, 2);
      await reveal(c, find.byKey(const Key('rewardWalletCard')), step: -400);
      // The list may be scrolled so the button is under the bar: tapF
      // scrolls it into view first.
      final button = find.byKey(const Key('coinHistoryButton'));
      if (button.evaluate().isEmpty) {
        c.problem('no history button on the exchange tab');
        return;
      }
      await tapF(c, button, rounds: 8);
      final rows = find.byKey(const Key('coinHistoryAmount'));
      final n = rows.evaluate().length;
      final want = c.server.history.length;
      if (n != want && n < 8) {
        c.problem('the history lists $n entries, the server has $want');
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 6);
    }),
    _Op('coupon', (c) async {
      await openCoupon(c);
      final field = find.byKey(const Key('opalCouponField'));
      if (field.evaluate().isEmpty) {
        c.problem('the coupon dialog did not open');
        return;
      }
      await c.tester.enterText(field, _couponCode);
      await c.tester.pump();
      final was = c.server.couponUsed;
      await tapF(c, find.byKey(const Key('opalCouponSubmit')), rounds: 8);
      if (was) {
        if (find.byKey(const Key('opalCouponError')).evaluate().isEmpty) {
          c.problem('a used coupon showed no reason');
        }
        await tapF(c, find.byKey(const Key('opalCouponCancel')));
      } else if (find
          .byKey(const Key('opalCouponDialog'))
          .evaluate()
          .isNotEmpty) {
        c.problem('the coupon dialog stayed after a good code');
        await tapF(c, find.byKey(const Key('opalCouponCancel')));
      } else {
        await closeEarnedDialog(c, 'the coupon');
      }
    }),
    _Op('couponBad', (c) async {
      await openCoupon(c);
      final field = find.byKey(const Key('opalCouponField'));
      if (field.evaluate().isEmpty) {
        c.problem('the coupon dialog did not open');
        return;
      }
      await c.tester.enterText(field, 'NOPE1234');
      await c.tester.pump();
      await tapF(c, find.byKey(const Key('opalCouponSubmit')), rounds: 8);
      if (find.byKey(const Key('opalCouponError')).evaluate().isEmpty) {
        c.problem('an unknown coupon showed no reason');
      }
      await tapF(c, find.byKey(const Key('opalCouponCancel')));
    }),
    _Op('present', (c) async {
      await walletTab(c);
      await tapF(
        c,
        onPage(find.byKey(const Key('opalPresentBoxButton'))),
        rounds: 8,
      );
      final claim = find.byKey(const Key('opalPresentClaim'));
      if (claim.evaluate().isEmpty) {
        c.log.add('present: nothing to receive');
      } else {
        await tapF(c, claim.first, rounds: 8);
        await closeEarnedDialog(c, 'the present');
      }
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }),
    _Op('presentBox', (c) async {
      await walletTab(c);
      await tapF(
        c,
        onPage(find.byKey(const Key('opalPresentBoxButton'))),
        rounds: 8,
      );
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
    }),
    for (final (name, target, confirm) in [
      ('exchange', 'toneCurve', true),
      ('exchangeCancel', 'levelAdjustment', false),
    ])
      _Op(name, (c) async {
        if (c.tab != 2) await showTab(c, 2);
        final tile = onPage(find.byKey(ValueKey('rewardFeature_$target')));
        final list = pageList();
        final any = find.byKey(ValueKey('rewardFeature_$target'));
        await c.tester.scrollUntilVisible(any, 250, scrollable: list);
        await settle(c, 2);
        if (tile.evaluate().isEmpty) {
          c.problem('no $target to choose');
          return;
        }
        await tapF(c, tile);
        final redeem = find.byKey(const Key('rewardRedeemButton'));
        await c.tester.scrollUntilVisible(redeem, 250, scrollable: list);
        await settle(c, 2);
        if (c.tester.widget<OutlinedButton>(redeem).onPressed == null) {
          c.log.add('$name: the exchange button is off');
          // Take the choice back.
          await c.tester.scrollUntilVisible(any, -250, scrollable: list);
          await tapF(c, onPage(any));
          return;
        }
        await tapF(c, redeem, rounds: 8);
        final dialog = find.byType(AlertDialog);
        if (dialog.evaluate().isEmpty) {
          c.problem('$name: no confirmation');
        } else {
          await tapF(
            c,
            find.descendant(
              of: dialog,
              matching: confirm
                  ? find.byType(FilledButton)
                  : find.byType(TextButton),
            ),
            rounds: 10,
          );
        }
        // Take the choice back (the screen keeps what is ticked).
        await c.tester.scrollUntilVisible(any, -250, scrollable: list);
        await settle(c, 2);
        await tapF(c, onPage(any));
      }),
    // Leave the exchange tab with something chosen (two ad places when
    // nothing is), come back to nothing chosen, and choose the last
    // combination again. What it chose stays ticked.
    _Op('restoreCombo', (c) async {
      var chosen = await ticked(c);
      if (chosen.isEmpty) {
        for (final name in const ['canvasAds', 'timelineAds']) {
          final tile = find.byKey(ValueKey('rewardFeature_$name'));
          await c.tester.scrollUntilVisible(tile, 250, scrollable: pageList());
          await tapF(c, onPage(tile), rounds: 2);
        }
        chosen = await ticked(c);
      }
      await showTab(c, 1);
      await showTab(c, 2);
      await expectFreshExchange(c, 'restoreCombo, back on the exchange tab');
      final button = onPage(
        find.byKey(const Key('rewardRestoreLastCombination')),
      );
      if (button.evaluate().isEmpty) {
        c.problem('restoreCombo: no way to choose $chosen again');
        return;
      }
      await tapF(c, button, rounds: 2);
      final restored = await ticked(c);
      if (restored.length != chosen.length || !restored.containsAll(chosen)) {
        c.problem('restoreCombo: $chosen was chosen, $restored came back');
      }
      if (onPage(
        find.byKey(const Key('rewardRestoreLastCombination')),
      ).evaluate().isNotEmpty) {
        c.problem('restoreCombo: the button stays after choosing it');
      }
    }),
    _Op('missionClaim', (c) async {
      await missionsTab(c);
      await reveal(
        c,
        find.byKey(const ValueKey('mission_followers_10:template')),
        step: 300,
      );
      final claim = find.byKey(const ValueKey('claim_followers_10_account'));
      if (claim.evaluate().isEmpty) {
        c.log.add('missionClaim: nothing to receive');
        return;
      }
      await tapF(c, claim, rounds: 10);
      await closeEarnedDialog(c, 'the mission');
    }),
    _Op('loginBonus', (c) async {
      await missionsTab(c);
      final claim = find.byKey(const Key('loginDailyClaimButton'));
      if (claim.evaluate().isEmpty) {
        c.problem('no daily login bonus row');
        return;
      }
      if (c.server.dailyClaimed) {
        c.log.add('loginBonus: received already');
        return;
      }
      await tapF(c, claim, rounds: 10);
      await closeEarnedDialog(c, 'the daily login bonus');
    }),
    _Op('recurringClaim', (c) async {
      await missionsTab(c);
      final claim = find.byKey(const Key('claimRecurring_visit_week_3'));
      if (claim.evaluate().isEmpty) {
        c.log.add('recurringClaim: received already');
        return;
      }
      await tapF(c, claim, rounds: 10);
      await closeEarnedDialog(c, 'the weekly mission');
    }),
    _Op('claimAll', (c) async {
      await missionsTab(c);
      final s = c.server;
      final balanceBefore = s.balance;
      await tapF(c, find.byKey(const Key('missionClaimAllButton')), rounds: 14);
      if (s.balance != balanceBefore) {
        // One summary for everything received.
        final rows = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('opalEarnedRow_'),
        );
        final reason = find.byKey(const Key('opalEarnedReason'));
        for (var i = 0; i < 6 && find.byType(Dialog).evaluate().isEmpty; i++) {
          await settle(c, 1);
        }
        if (find.byType(Dialog).evaluate().length > 1) {
          c.problem(
            'claimAll stacked ${find.byType(Dialog).evaluate().length} '
            'dialogs',
          );
        }
        if (rows.evaluate().isEmpty && reason.evaluate().isEmpty) {
          c.problem('claimAll showed no reasons');
        }
        await closeEarnedDialog(c, 'claimAll');
        await settle(c, 6);
      }
    }),
    _Op('membership', (c) async {
      if (c.tab != 2) await showTab(c, 2);
      final button = onPage(
        find.widgetWithText(TextButton, c.l10n.rewardNavigationMembership),
      );
      if (button.evaluate().isEmpty) {
        await reveal(
          c,
          find.widgetWithText(TextButton, c.l10n.rewardNavigationMembership),
          step: 400,
        );
      }
      await tapF(
        c,
        find.widgetWithText(TextButton, c.l10n.rewardNavigationMembership),
        rounds: 8,
      );
      if (find.byType(MembershipBenefitsScreen).evaluate().isEmpty) {
        c.problem('the membership screen did not open');
      }
      await backToRewards(c);
    }),
    _Op('premium', (c) async {
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
      await tapF(c, find.byKey(const Key('homeMenuButton')));
      await tapF(
        c,
        find.byKey(const Key('homeMembershipBenefitsMenuItem')),
        rounds: 8,
      );
      final learn = find.byKey(const Key('membershipLearnPremiumButton'));
      if (learn.evaluate().isEmpty) {
        c.problem('no way to the premium page on the membership screen');
      } else {
        await tapF(c, learn, rounds: 8);
        if (find.byType(PremiumScreen).evaluate().isEmpty) {
          c.problem('the premium page did not open');
        }
      }
      // Back home, then to the rewards again.
      for (
        var i = 0;
        i < 3 && find.byType(HomeScreen).evaluate().isEmpty;
        i++
      ) {
        await c.tester.binding.handlePopRoute();
        await settle(c, 6);
      }
      for (var i = 0; i < 3; i++) {
        if (find.byType(HomeScreen).hitTestable().evaluate().isNotEmpty) break;
        await c.tester.binding.handlePopRoute();
        await settle(c, 6);
      }
      await backToRewards(c);
    }),
    _Op('back', (c) async {
      await c.tester.binding.handlePopRoute();
      await settle(c, 8);
      if (find.byType(HomeScreen).evaluate().isEmpty) {
        c.problem('back did not return home');
        return;
      }
      // The drawer marks the rewards while a mission waits to be received.
      await tapF(c, find.byKey(const Key('homeMenuButton')), rounds: 8);
      final mark = find
          .byKey(const Key('homeCreatorMissionAttention'))
          .evaluate()
          .isNotEmpty;
      if (mark != c.server.creatorClaimable) {
        c.problem(
          'the drawer marks a waiting mission=$mark, the server says '
          '${c.server.creatorClaimable}',
        );
      }
      await tapF(
        c,
        find.byKey(const Key('homeCoinBenefitsMenuItem')),
        rounds: 10,
      );
    }),
  ];

  Future<void> drive(_RCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e, stack) {
      if (e is! StateError && e is! FlutterError) rethrow;
      final at = '$stack'
          .split('\n')
          .where((l) => l.contains('rewards_operation_pairs_test'))
          .take(2)
          .map((l) => l.replaceAll(RegExp(r'^#\d+\s+'), '').trim())
          .join(' < ');
      c.log.add(
        '(could not drive ${op.name} here: ${'$e'.split('\n').first} at $at)',
      );
      for (var i = 0; i < 3; i++) {
        if (find.byType(Dialog).evaluate().isEmpty &&
            find.byType(BottomSheet).evaluate().isEmpty) {
          break;
        }
        await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(c, 3);
      }
    }
    if (!c.onRewards) {
      c.log.add('(after ${op.name} the rewards are not current: back to it)');
      await backToRewards(c);
    }
    // Let the notices go, so they do not cover the next buttons.
    for (var i = 0; i < 6; i++) {
      await c.tester.pump(const Duration(milliseconds: 800));
    }
    await settle(c, 2);
  }

  // ─── The probe ────────────────────────────────────────────────────────

  Future<void> probe(_RCtx c, String when) async {
    if (!c.onRewards) return;
    // Every tab shows the server's state.
    for (final t in [2, 1, 0]) {
      await showTab(c, t);
      expectConsistent(c, '$when, on tab $t');
    }
    // The mission row is further down the missions tab.
    await reveal(
      c,
      find.byKey(const ValueKey('mission_followers_10:template')),
      step: 300,
    );
    expectConsistent(c, '$when, at the mission row');
    // Back from another tab, the exchange starts with nothing chosen.
    await showTab(c, 2);
    await expectFreshExchange(c, '$when, back on the exchange tab');
    // A present received now shows on the balance at once.
    final before = c.server.balance;
    await tapF(
      c,
      onPage(find.byKey(const Key('opalPresentBoxButton'))),
      rounds: 8,
    );
    final claim = find.byKey(const Key('opalPresentClaim'));
    if (claim.evaluate().isNotEmpty) {
      await tapF(c, claim, rounds: 8);
      if (c.server.balance == before) {
        c.problem('$when: receiving a present did nothing');
      } else {
        await closeEarnedDialog(c, '$when, the present');
      }
    }
    await c.tester.binding.handlePopRoute();
    await settle(c, 8);
    expectConsistent(c, '$when, after receiving a present');
  }

  // ─── The pairs ────────────────────────────────────────────────────────

  List<String>? listFrom(String name) {
    final v = Platform.environment[name];
    if (v == null || v.trim().isEmpty) return null;
    return v
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  final sequenceOnly = Platform.environment['PAIRS_SEQ'] != null;
  final onlyA = sequenceOnly ? const <String>[] : listFrom('PAIRS_A');
  final onlyB = listFrom('PAIRS_B');
  final only = listFrom('PAIRS_ONLY');
  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final guard =
      !runAll &&
      !sequenceOnly &&
      onlyA == null &&
      onlyB == null &&
      only == null;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  Future<_RCtx> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      'language': Platform.environment['PAIRS_LANG'] ?? 'ja',
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = Size(
      double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 412,
      double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 915,
    );
    tester.view.devicePixelRatio = 1;
    final textScale = double.tryParse(
      Platform.environment['PAIRS_SCALE'] ?? '',
    );
    if (textScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final server = _Server();
    appRouter.go('/home');
    Future<void> Function()? stop;
    final providers = await tester.runAsync(
      () => buildAppProviders(
        debugGoogleAuth: _Auth.new,
        debugCommunityApi: () => _Api(server),
        onStarted: (s) => stop = s,
      ),
    );
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    final c = _RCtx(tester, server)..stop = stop;
    await settle(c, 10);
    await tapF(c, find.byKey(const Key('homeMenuButton')), rounds: 8);
    await tapF(
      c,
      find.byKey(const Key('homeCoinBenefitsMenuItem')),
      rounds: 12,
    );
    expect(find.byType(CoinBenefitsScreen), findsOneWidget);
    return c;
  }

  final sequenceCount =
      int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '') ?? 0;
  if (sequenceCount > 0) {
    final sequenceLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 10;
    final random = math.Random(
      int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1,
    );
    for (var index = 0; index < sequenceCount; index++) {
      final sequenceNumber = index + 1;
      final sequence = [
        for (var step = 0; step < sequenceLength; step++)
          ops[random.nextInt(ops.length)],
      ];
      final name = sequence.map((op) => op.name).join(' > ');
      testWidgets('random sequence $sequenceNumber: $name', (tester) async {
        final c = await open(tester);
        expectConsistent(c, 'at the start of sequence $sequenceNumber');
        for (var step = 0; step < sequence.length; step++) {
          final op = sequence[step];
          c.log.add('step ${step + 1}: ${op.name}');
          await drive(c, op);
          expectConsistent(c, 'after step ${step + 1} (${op.name})');
        }
        c.log.add('probe');
        await probe(c, 'after random sequence $sequenceNumber');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        c.log.add(
          'server: balance ${c.server.balance}, history ${c.server.history.length}',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        final stop = c.stop;
        if (stop != null) await tester.runAsync(stop);
        await tester.pump(const Duration(milliseconds: 100));
        debugPrint('NOTES sequence $sequenceNumber: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('sequence $sequenceNumber:\n${c.log.join('\n')}');
        }
      });
    }
  }

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        expectConsistent(c, 'at the start');
        c.log.add('A: ${a.name}');
        await drive(c, a);
        expectConsistent(c, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        expectConsistent(c, 'after ${a.name} > ${b.name}');

        c.log.add('probe');
        await probe(c, 'after ${a.name} > ${b.name}');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        c.log.add(
          'server: balance ${c.server.balance}, history '
          '${c.server.history.length}',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        // The services keep timers (a benefit's end): stop them.
        final stop = c.stop;
        if (stop != null) await tester.runAsync(stop);
        await tester.pump(const Duration(milliseconds: 100));
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }
}

/// Elements whose middle is across the screen's width (the current page).
class _OnScreen extends ChainedFinder {
  _OnScreen(super.parent);

  @override
  String get description => 'on the shown page';

  @override
  String describeMatch(Plurality plurality) =>
      '${parent.describeMatch(plurality)} (on the shown page)';

  @override
  Iterable<Element> filter(Iterable<Element> parentCandidates) sync* {
    for (final e in parentCandidates) {
      final box = e.renderObject;
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final x = box.localToGlobal(box.size.center(Offset.zero)).dx;
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final width = view.physicalSize.width / view.devicePixelRatio;
      if (x >= 0 && x <= width) yield e;
    }
  }
}
