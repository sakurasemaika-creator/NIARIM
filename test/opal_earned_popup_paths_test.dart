// Whatever adds Opals shows the "Opals earned" popup with the reason and the
// amount the server confirmed (owner's request, 2026-12-04: missions,
// rewarded ads, presents, coupons and every other way, so that one can see
// why and by how much the Opals grew). "Collect all" shows one popup with a
// row per reason. Spending and failures show none. A credit that reached the
// wallet without an answer the app could show at once (a rewarded ad Google
// confirmed after its screen was left, a lost answer) is announced from the
// coin history, and nothing is announced twice.
//
// The present and coupon paths are checked in opal_gifts_test.dart, the
// daily login bonus with its double-reward ad in opal_earned_dialog_test.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/opal_gifts.dart';
import 'package:niarim/screens/rewards/creator_missions_screen.dart';
import 'package:niarim/screens/rewards/opal_credit_catch_up.dart';
import 'package:niarim/screens/rewards/opal_earned_dialog.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/opal_credit_journal.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/login_ad_double_fakes.dart';

const _accountId = 'opal-popup-account';

class _Account implements GoogleSignInAccount {
  @override
  String get id => _accountId;
  @override
  String get email => 'example.invalid';
  @override
  String get displayName => 'Example';
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedIn extends GoogleAuthService {
  final _user = _Account();
  @override
  GoogleSignInAccount? get account => _user;
  @override
  bool get isConfigured => true;
}

String _japanDay() {
  final japan = DateTime.now().toUtc().add(const Duration(hours: 9));
  return '${japan.year}'
      '${japan.month.toString().padLeft(2, '0')}'
      '${japan.day.toString().padLeft(2, '0')}';
}

/// The server's rules for the claims (each pays once, writes the wallet and
/// the coin history in the same step) and the coin history it keeps.
class _Server {
  final history = <Map<String, Object?>>[];
  var _tick = 0;
  bool dailyClaimed = false;
  bool milestoneClaimed = false;
  bool recurringClaimed = false;
  bool plazaClaimed = false;
  bool creatorClaimed = false;

  /// The phone-and-Windows link mission is ready only when a test asks.
  bool crossReady = false;
  bool crossClaimed = false;
  Map<String, Object?>? dailyOffer;

  /// Refuses the next creator claim before paying.
  Object? creatorError;

  /// Pays the next creator claim, then loses the answer.
  bool loseCreatorAnswer = false;

  /// Holds the creator claim's answer after paying.
  Completer<void>? creatorGate;
  int historyReads = 0;

  /// The rewarded ad Google confirms after this many status checks.
  int adPendingChecks = 0;

  void credit(
    int coins,
    String source, {
    String? missionId,
    String? workId,
    int? at,
  }) {
    history.insert(0, {
      'source': source,
      'deltaCoins': coins,
      'occurredAtEpochMs':
          at ?? DateTime.now().millisecondsSinceEpoch + _tick++,
      'missionId': missionId,
      'workId': workId,
      'target': null,
    });
  }
}

class _Api extends CommunityApi {
  _Api(this.server)
    : super(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          tokenProvider: () async => 'popup-test-token',
          maxGetRetries: 0,
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
      );

  final _Server server;

  @override
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) async {
    server.historyReads++;
    return {
      'entries': [
        for (final e in server.history.take(limit)) {...e},
      ],
      'nextCursor': null,
    };
  }

  @override
  Future<Map<String, dynamic>> visitLoginBonus() async => {
    'visitedToday': true,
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
      server.dailyClaimed = true;
      final id = 'login_daily_${_japanDay()}';
      server.credit(5, 'login-bonus', missionId: id);
      return {
        'claimed': true,
        'awardedCoins': 5,
        'missionId': id,
        'kind': 'daily',
        'adDouble': server.dailyOffer,
      };
    }
    server.milestoneClaimed = true;
    server.credit(30, 'login-bonus', missionId: 'login_total_$days');
    return {
      'claimed': true,
      'awardedCoins': 30,
      'missionId': 'login_total_$days',
      'kind': 'milestone',
      'days': days,
    };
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
    server.recurringClaimed = true;
    server.credit(10, 'recurring-mission', missionId: missionId);
    return {
      'claimed': true,
      'duplicate': false,
      'awardedCoins': 10,
      'missionId': missionId,
    };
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
        'coins': 15,
        'eligible': true,
        'claimed': server.plazaClaimed,
        'ready': !server.plazaClaimed,
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> claimPlazaMission(String missionId) async {
    server.plazaClaimed = true;
    server.credit(15, 'plaza-mission', missionId: missionId);
    return {
      'claimed': true,
      'duplicate': false,
      'awardedCoins': 15,
      'missionId': missionId,
    };
  }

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
    final error = server.creatorError;
    if (error != null) {
      server.creatorError = null;
      throw error;
    }
    server.creatorClaimed = true;
    server.credit(20, 'creator-mission', missionId: missionId);
    await server.creatorGate?.future;
    if (server.loseCreatorAnswer) {
      server.loseCreatorAnswer = false;
      throw const NiarimApiException.network('lost');
    }
    return {
      'missionId': missionId,
      'workId': null,
      'claimed': true,
      'awardedCoins': 20,
    };
  }

  @override
  Future<Map<String, dynamic>> myCrossPlatformMission() async => {
    'enabled': true,
    'missionId': 'cross_platform_link',
    'coins': 50,
    'mobileVisited': server.crossReady,
    'windowsVisited': server.crossReady,
    'eligible': server.crossReady,
    'claimed': server.crossClaimed,
    'ready': server.crossReady && !server.crossClaimed,
  };

  @override
  Future<Map<String, dynamic>> claimCrossPlatformMission() async {
    server.crossClaimed = true;
    server.credit(
      50,
      'cross-platform-mission',
      missionId: 'cross_platform_link',
    );
    return {
      'claimed': true,
      'duplicate': false,
      'awardedCoins': 50,
      'missionId': 'cross_platform_link',
    };
  }

  @override
  Future<Map<String, dynamic>> rewardedAdStatus(String nonce) async {
    if (server.adPendingChecks > 0) {
      server.adPendingChecks--;
      return {'credited': false, 'status': 'pending'};
    }
    server.credit(12, 'rewarded-ad');
    return {'credited': true, 'status': 'credited'};
  }
}

class _Harness {
  final server = _Server();
  late final api = _Api(server);
  late final community = CommunityService(api: api);
  final premium = PremiumService();
  late final ads = LoginAdDoubleAds(
    premiumService: premium,
    server: LoginAdDoubleServer(),
  );
  final auth = _SignedIn();

  Future<void> pump(WidgetTester tester, {Widget? home}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 6000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider<PremiumService>.value(value: premium),
          ChangeNotifierProvider<AdvertisingService>.value(value: ads),
          ChangeNotifierProvider<ProjectService>.value(value: ProjectService()),
          ChangeNotifierProvider<SettingsService>.value(
            value: SettingsService(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OpalCreditCatchUp(child: home ?? const CreatorMissionsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void dispose() {
    ads.dispose();
    community.dispose();
    premium.dispose();
  }
}

String _text(WidgetTester tester, String key) => tester
    .widgetList<RichText>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byWidgetPredicate((w) => w is RichText),
      ),
    )
    .map((w) => w.text.toPlainText())
    .join()
    .replaceAll('⁠', '')
    .replaceAll('​', '');

Finder get _popup => find.byType(OpalEarnedDialog);

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('opalEarnedClose')));
  await tester.pumpAndSettle();
}

/// Asks the Opals screen to look at the coin history again (as after a
/// wallet change).
Future<void> _walletChanged(WidgetTester tester) async {
  opalWalletRevision.value++;
  await tester.pumpAndSettle();
}

/// Lets the answers and the dialogs arrive while a spinner keeps running
/// ("Collect all" stays busy until its summary is closed).
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapKey(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('ja'));
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({'language': 'ja'});
    OpalCreditJournal.instance.debugReset();
    opalWalletRevision.value = 0;
  });

  group('each way of earning shows the popup with its reason', () {
    testWidgets('a creator mission names its goal', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      await _tapKey(tester, const ValueKey('claim_followers_10_account'));
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(20)),
      );
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedMission(l10n.creatorMissionFollowers(10)),
      );
      // The popup replaces the success notice.
      expect(find.byType(SnackBar), findsNothing);
      expect(opalWalletRevision.value, greaterThan(0));
      await _close(tester);
      // The coin history does not announce it again.
      await _walletChanged(tester);
      expect(_popup, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('weekly and Works Plaza missions name their goal and period', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      await _tapKey(tester, const Key('claimRecurring_visit_week_3'));
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(10)),
      );
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedMission(l10n.recurringMissionGoalWeek(3)),
      );
      expect(find.byType(SnackBar), findsNothing);
      await _close(tester);

      await _tapKey(tester, const ValueKey('claimPlaza_plaza_day_5m'));
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(15)),
      );
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedPeriodicMission(
          l10n.plazaMissionGoal(l10n.missionDurationMinutes(5)),
          'day',
        ),
      );
      expect(_text(tester, 'opalEarnedReason'), contains('デイリー'));
      expect(find.byType(SnackBar), findsNothing);
      await _close(tester);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('a login milestone names the days', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      await _tapKey(tester, const Key('loginMilestoneExpansion'));
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('loginMilestone3')),
          matching: find.byType(OutlinedButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(30)),
      );
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedLoginMilestone(3),
      );
      // Only the day's bonus brings the double-reward ad.
      expect(find.byKey(const Key('loginAdDoubleWatch')), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await _close(tester);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('a failed claim shows its notice and no popup', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      h.server.creatorError = const NiarimApiException(
        409,
        'changed',
        code: 'MISSION_STATE_CHANGED',
      );
      await _tapKey(tester, const ValueKey('claim_followers_10_account'));
      expect(_popup, findsNothing);
      expect(find.text(l10n.creatorMissionClaimFailed), findsOneWidget);
      expect(h.server.history, isEmpty);
    });
  });

  group('collect all', () {
    testWidgets('shows one summary with the total, a row per reason and the '
        'double-reward ad of the day\'s bonus', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      h.server.crossReady = true;
      h.server.dailyOffer = {
        'ticket': loginAdDoubleTestUuid(1),
        'rewardCoins': 20,
        'offerVersion': 'launch-v1-10-coins',
        'remaining': 15,
      };
      await h.pump(tester);
      await tester.ensureVisible(
        find.byKey(const Key('missionClaimAllButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('missionClaimAllButton')));
      await _frames(tester);
      // One popup, not one per claim.
      expect(_popup, findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(5 + 30 + 10 + 15 + 50 + 20)),
      );
      final want = [
        (l10n.loginBonusDaily, 5),
        (l10n.opalEarnedLoginMilestone(3), 30),
        (l10n.opalEarnedMission(l10n.recurringMissionGoalWeek(3)), 10),
        (
          l10n.opalEarnedPeriodicMission(
            l10n.plazaMissionGoal(l10n.missionDurationMinutes(5)),
            'day',
          ),
          15,
        ),
        (l10n.crossPlatformMissionGoal, 50),
        (l10n.opalEarnedMission(l10n.creatorMissionFollowers(10)), 20),
      ];
      for (final (index, (reason, coins)) in want.indexed) {
        expect(_text(tester, 'opalEarnedRowReason_$index'), reason);
        expect(
          _text(tester, 'opalEarnedRowAmount_$index'),
          l10n.coinAmount(coins),
        );
      }
      expect(find.byKey(Key('opalEarnedRow_${want.length}')), findsNothing);
      expect(find.byKey(const Key('loginAdDoubleWatch')), findsOneWidget);
      // No success notice besides the popup.
      expect(find.byType(SnackBar), findsNothing);
      await _close(tester);
      expect(find.byType(SnackBar), findsNothing);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('a failed claim is told by a notice after the summary', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.dispose);
      h.server
        ..dailyClaimed = true
        ..milestoneClaimed = true
        ..plazaClaimed = true
        ..creatorError = const NiarimApiException(
          409,
          'changed',
          code: 'MISSION_STATE_CHANGED',
        );
      await h.pump(tester);
      await tester.ensureVisible(
        find.byKey(const Key('missionClaimAllButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('missionClaimAllButton')));
      await _frames(tester);
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedMission(l10n.recurringMissionGoalWeek(3)),
      );
      await _close(tester);
      expect(find.text(l10n.creatorMissionClaimAllResult(1, 1)), findsWidgets);
    });

    testWidgets('nothing to collect shows no popup', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      h.server
        ..dailyClaimed = true
        ..milestoneClaimed = true
        ..recurringClaimed = true
        ..plazaClaimed = true
        ..creatorClaimed = true;
      await h.pump(tester);
      await tester.ensureVisible(
        find.byKey(const Key('missionClaimAllButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('missionClaimAllButton')));
      await _frames(tester);
      expect(_popup, findsNothing);
      expect(find.text(l10n.creatorMissionClaimAllResult(0, 0)), findsWidgets);
    });
  });

  group('credits found in the coin history', () {
    testWidgets('an ad confirmed after its screen was left is announced once '
        'with its reason; spending is not', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      // Older entries are there when the Opals screen opens for the first
      // time on this device: they are only remembered.
      h.server.credit(
        40,
        'present',
        at: DateTime.now().millisecondsSinceEpoch - 60000,
      );
      await h.pump(
        tester,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('watchAd'),
              onPressed: () => watchRewardedAdSettlement(
                api: h.api,
                nonce: loginAdDoubleTestUuid(7),
                stillSignedIn: () => true,
              ),
              child: const Text('ad watched'),
            ),
          ),
        ),
      );
      expect(_popup, findsNothing);
      expect(h.server.historyReads, 1);

      // Google confirms the ad on the third check, a few seconds later.
      h.server.adPendingChecks = 2;
      await tester.tap(find.byKey(const Key('watchAd')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(12)),
      );
      expect(_text(tester, 'opalEarnedReason'), l10n.rewardUnlockHistoryAd);
      await _close(tester);

      await _walletChanged(tester);
      expect(_popup, findsNothing);

      // Spending Opals is not announced.
      h.server.credit(-500, 'coin-redemption');
      await _walletChanged(tester);
      expect(_popup, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('several credits found together make one summary', (
      tester,
    ) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester, home: const Scaffold());
      h.server
        ..credit(12, 'rewarded-ad-double')
        ..credit(300, 'present')
        ..credit(10, 'creator-grid', missionId: 'works_3_x_10');
      await _walletChanged(tester);
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedTitle'),
        l10n.loginAdDoubleEarned(l10n.coinAmount(322)),
      );
      expect(
        _text(tester, 'opalEarnedRowReason_0'),
        l10n.rewardUnlockHistoryAdDouble,
      );
      expect(
        _text(tester, 'opalEarnedRowReason_1'),
        l10n.rewardUnlockHistoryPresent,
      );
      expect(
        _text(tester, 'opalEarnedRowReason_2'),
        l10n.opalEarnedMission(l10n.creatorMissionWorksGoal(3, 10)),
      );
      expect(_text(tester, 'opalEarnedRowAmount_1'), l10n.coinAmount(300));
      await _close(tester);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('a credit is not announced while its claim waits for the '
        'answer; the claim announces it once', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      h.server.creatorGate = Completer<void>();
      await tester.ensureVisible(
        find.byKey(const ValueKey('claim_followers_10_account')),
      );
      await tester.tap(
        find.byKey(const ValueKey('claim_followers_10_account')),
      );
      await tester.pump();
      // The server has paid; the answer has not arrived. The history is
      // looked at meanwhile.
      expect(h.server.history, hasLength(1));
      final reads = h.server.historyReads;
      opalWalletRevision.value++;
      await _frames(tester);
      expect(h.server.historyReads, greaterThan(reads));
      expect(_popup, findsNothing);

      h.server.creatorGate!.complete();
      await tester.pumpAndSettle();
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedMission(l10n.creatorMissionFollowers(10)),
      );
      await _close(tester);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('a lost answer is announced from the history', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(tester);
      h.server.loseCreatorAnswer = true;
      await _tapKey(tester, const ValueKey('claim_followers_10_account'));
      // The claim could not tell; the history does, with the goal of the
      // mission it names.
      expect(_popup, findsOneWidget);
      expect(
        _text(tester, 'opalEarnedReason'),
        l10n.opalEarnedMission(l10n.creatorMissionFollowers(10)),
      );
      await _close(tester);
      await _walletChanged(tester);
      expect(_popup, findsNothing);
    });

    testWidgets('waits until no dialog covers the screen', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      await h.pump(
        tester,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('openOther'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  content: const Text('other'),
                  actions: [
                    TextButton(
                      key: const Key('closeOther'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('close'),
                    ),
                  ],
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('openOther')));
      await tester.pumpAndSettle();
      h.server.credit(12, 'rewarded-ad');
      await _walletChanged(tester);
      expect(_popup, findsNothing);
      await tester.tap(find.byKey(const Key('closeOther')));
      await tester.pumpAndSettle();
      expect(_popup, findsOneWidget);
      expect(_text(tester, 'opalEarnedReason'), l10n.rewardUnlockHistoryAd);
    });
  });

  group('reasons from the coin history', () {
    OpalHistoryCredit entry(String source, [String? missionId]) =>
        OpalHistoryCredit(
          source: source,
          coins: 10,
          occurredAt: DateTime(2026, 12, 4),
          missionId: missionId,
        );
    // 2026-12-04 10:00 in Japan.
    final now = DateTime.utc(2026, 12, 4, 1);
    String reason(String source, [String? missionId]) =>
        OpalCreditReasons.fromHistory(l10n, entry(source, missionId), now: now);

    test('names each way of earning', () {
      expect(
        reason('login-bonus', 'login_daily_20261204'),
        l10n.loginBonusDaily,
      );
      expect(
        reason('login-bonus', 'login_daily_20261203'),
        l10n.opalEarnedLoginDaily,
      );
      expect(
        reason('login-bonus', 'login_total_30'),
        l10n.opalEarnedLoginMilestone(30),
      );
      expect(reason('rewarded-ad'), l10n.rewardUnlockHistoryAd);
      expect(reason('rewarded-ad-double'), l10n.rewardUnlockHistoryAdDouble);
      expect(
        reason('recurring-mission', 'visit_month_20'),
        l10n.opalEarnedMission(l10n.recurringMissionGoalMonth(20)),
      );
      expect(
        reason('plaza-mission', 'plaza_week_3h'),
        l10n.opalEarnedPeriodicMission(
          l10n.plazaMissionGoal(l10n.missionDurationHours(3)),
          'week',
        ),
      );
      expect(reason('plaza-mission', 'plaza_month_40h'), contains('マンスリー'));
      expect(
        reason('creator-mission', 'followers_100'),
        l10n.opalEarnedMission(l10n.creatorMissionFollowers(100)),
      );
      expect(
        reason('creator-mission', 'work_posted'),
        l10n.opalEarnedMission(l10n.creatorMissionGenericPublished),
      );
      expect(
        reason('creator-mission', 'work_bookmarks_50'),
        l10n.opalEarnedMission(l10n.creatorMissionGenericBookmark(50)),
      );
      expect(
        reason('creator-mission', 'work_reposts_10'),
        l10n.opalEarnedMission(l10n.creatorMissionGenericRepost(10)),
      );
      expect(
        reason('creator-mission', 'bookmark_rank_1'),
        l10n.opalEarnedMission(l10n.creatorMissionRankOne),
      );
      expect(
        reason('creator-mission', 'bookmark_rank_10'),
        l10n.opalEarnedMission(l10n.creatorMissionRank(10)),
      );
      expect(
        reason('creator-grid', 'works_5_x_0'),
        l10n.opalEarnedMission(l10n.creatorMissionWorksPublished(5)),
      );
      expect(reason('present'), l10n.rewardUnlockHistoryPresent);
      expect(reason('coupon'), l10n.rewardUnlockHistoryCoupon);
      // What this version does not know still says something true.
      expect(
        reason('creator-mission', 'new_kind_7'),
        l10n.rewardUnlockHistoryMission,
      );
      expect(reason('recurring-mission', 'x'), l10n.recurringMissionsTitle);
      expect(reason('something-new'), l10n.rewardUnlockHistoryOther);
    });
  });

  group('journal', () {
    Future<List<OpalHistoryCredit>> look(
      List<Map<String, Object?>> history, {
      bool canAnnounce = true,
    }) => OpalCreditJournal.instance.catchUp(
      accountId: _accountId,
      fetch: ({String? cursor, int limit = 50}) async => {
        'entries': history,
        'nextCursor': null,
      },
      canAnnounce: () => canAnnounce,
    );
    Map<String, Object?> row(String source, int coins, int at) => {
      'source': source,
      'deltaCoins': coins,
      'occurredAtEpochMs': at,
      'missionId': null,
      'workId': null,
      'target': null,
    };

    test('remembers what was there at the first look, announces each later '
        'credit once, keeps what could not be shown', () async {
      final t = DateTime.now().millisecondsSinceEpoch;
      final history = [row('present', 100, t - 1000)];
      expect(await look(history), isEmpty);
      history.insert(0, row('rewarded-ad', 10, t));
      // Not shown now: looked at again next time.
      expect(await look(history, canAnnounce: false), isEmpty);
      final found = await look(history);
      expect(found.single.source, 'rewarded-ad');
      expect(found.single.coins, 10);
      expect(await look(history), isEmpty);
      // A noted credit is not announced from the history.
      await OpalCreditJournal.instance.told(_accountId, [
        const OpalCreditTrace(sources: {'coupon'}, coins: 500),
      ]);
      history.insert(0, row('coupon', 500, t + 1));
      expect(await look(history), isEmpty);
      // Spending is never announced.
      history.insert(0, row('coin-redemption', -300, t + 2));
      expect(await look(history), isEmpty);
    });

    test('leaves the entry of a running claim for later', () async {
      final t = DateTime.now().millisecondsSinceEpoch;
      final history = <Map<String, Object?>>[];
      expect(await look(history), isEmpty);
      final done = OpalCreditJournal.instance.expect(_accountId, {
        'plaza-mission',
      });
      history.insert(0, row('plaza-mission', 15, t));
      final asked = OpalCreditJournal.instance.lookAgain.value;
      expect(await look(history), isEmpty);
      done();
      // The claim ended without a note (its answer was lost): look again.
      expect(OpalCreditJournal.instance.lookAgain.value, asked + 1);
      expect((await look(history)).single.coins, 15);
    });
  });
}
