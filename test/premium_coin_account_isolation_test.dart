import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';

class _FakeAccount implements GoogleSignInAccount {
  _FakeAccount(this.id);
  @override
  final String id;
  @override
  String get email => '$id@example.invalid';
  @override
  String get displayName => id;
  @override
  String? get photoUrl => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends GoogleAuthService {
  GoogleSignInAccount? _current;
  bool _byUser = false;
  @override
  GoogleSignInAccount? get account => _current;
  @override
  bool get signedOutByUser => _byUser;

  /// Signs in [id], or signs out (by the user) with null.
  void switchAccount(String? id) {
    _current = id == null ? null : _FakeAccount(id);
    _byUser = id == null;
    notifyListeners();
  }

  /// The session could not be renewed (offline): no account, not signed out.
  void loseSession() {
    _current = null;
    _byUser = false;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'coin Premium is revoked immediately on account switch and sign-out',
    () {
      final auth = _FakeAuth();
      final premium = PremiumService();
      premium.bindGoogleAuth(auth);
      final expiry = DateTime.now().add(const Duration(days: 7));
      auth.switchAccount('account-a');
      premium.applyServerCoinPremiumExpiry(expiry, accountId: 'account-a');
      expect(premium.hasCoinPremium, isTrue);

      auth.switchAccount('account-b');
      expect(premium.hasCoinPremium, isFalse);
      premium.applyServerCoinPremiumExpiry(expiry, accountId: 'account-a');
      expect(premium.hasCoinPremium, isFalse);

      premium.applyServerCoinPremiumExpiry(expiry, accountId: 'account-b');
      expect(premium.hasCoinPremium, isTrue);
      auth.switchAccount(null);
      expect(premium.hasCoinPremium, isFalse);

      premium.dispose();
      auth.dispose();
    },
  );

  test('unattributed entitlements cannot unlock a bound account', () {
    final auth = _FakeAuth()..switchAccount('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    premium.applyServerCoinPremiumExpiry(
      DateTime.now().add(const Duration(days: 1)),
    );
    expect(premium.hasCoinPremium, isFalse);
    premium.dispose();
    auth.dispose();
  });
  test(
    'individual coin rights activate only their selected feature for the authenticated account',
    () {
      final auth = _FakeAuth()..switchAccount('account-a');
      final premium = PremiumService()..bindGoogleAuth(auth);
      final expiry = DateTime.now()
          .add(const Duration(hours: 2))
          .millisecondsSinceEpoch;
      premium.applyServerCoinBenefitEntitlements([
        {
          'feature': 'toneCurve',
          'status': 'active',
          'expiresAtEpochMs': expiry,
        },
        {
          'feature': 'watermark',
          'status': 'paused',
          'expiresAtEpochMs': expiry,
        },
        {'feature': 'allAds', 'status': 'active', 'expiresAtEpochMs': expiry},
        {
          'feature': 'unknownBenefit',
          'status': 'active',
          'expiresAtEpochMs': expiry,
        },
      ], accountId: 'account-a');
      expect(premium.isFeatureAvailable(PremiumFeature.toneCurve), isTrue);
      expect(premium.isFeatureAvailable(PremiumFeature.watermark), isFalse);
      expect(premium.isFeatureAvailable(PremiumFeature.endCardEdit), isFalse);
      expect(premium.isServerCoinBenefitActive('allAds'), isTrue);
      expect(premium.isServerCoinBenefitActive('unknownBenefit'), isFalse);
      expect(premium.isPremium, isFalse);
      auth.switchAccount('account-b');
      expect(premium.isFeatureAvailable(PremiumFeature.toneCurve), isFalse);
      expect(premium.isServerCoinBenefitActive('allAds'), isFalse);
      premium.dispose();
      auth.dispose();
    },
  );

  test(
    'expired, paused, and cross-account feature grants never unlock tools',
    () {
      final auth = _FakeAuth()..switchAccount('account-a');
      final premium = PremiumService()..bindGoogleAuth(auth);
      final valid = DateTime.now()
          .add(const Duration(minutes: 20))
          .millisecondsSinceEpoch;
      final stale = DateTime.now()
          .subtract(const Duration(seconds: 1))
          .millisecondsSinceEpoch;
      premium.applyServerCoinBenefitEntitlements([
        {
          'feature': 'endCardEdit',
          'status': 'active',
          'expiresAtEpochMs': stale,
        },
        {'feature': 'toneCurve', 'status': 'paused', 'expiresAtEpochMs': valid},
      ], accountId: 'account-a');
      expect(premium.isFeatureAvailable(PremiumFeature.endCardEdit), isFalse);
      expect(premium.isFeatureAvailable(PremiumFeature.toneCurve), isFalse);
      premium.applyServerCoinBenefitEntitlements([
        {'feature': 'toneCurve', 'status': 'active', 'expiresAtEpochMs': valid},
      ], accountId: 'account-b');
      expect(premium.isFeatureAvailable(PremiumFeature.toneCurve), isFalse);
      premium.dispose();
      auth.dispose();
    },
  );

  test('every individual tool entitlement unlocks only its own feature', () {
    final auth = _FakeAuth()..switchAccount('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    final expiry = DateTime.now()
        .add(const Duration(hours: 1))
        .millisecondsSinceEpoch;
    for (final target in PremiumFeature.values) {
      premium.applyServerCoinBenefitEntitlements([
        {
          'feature': target.name,
          'status': 'active',
          'expiresAtEpochMs': expiry,
        },
      ], accountId: 'account-a');
      for (final other in PremiumFeature.values) {
        expect(
          premium.isFeatureAvailable(other),
          other == target,
          reason: '${target.name} must not unlock ${other.name}',
        );
      }
      expect(premium.isPremium, isFalse);
    }
    premium.dispose();
    auth.dispose();
  });

  test('advertising entitlements are scoped, expired and account-bound', () {
    final auth = _FakeAuth()..switchAccount('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    const placementKeys = [
      'projectListAds',
      'canvasAds',
      'timelineAds',
      'processingAds',
      'allAds',
    ];
    final expiry = DateTime.now()
        .add(const Duration(hours: 1))
        .millisecondsSinceEpoch;
    for (final target in placementKeys) {
      premium.applyServerCoinBenefitEntitlements([
        {'feature': target, 'status': 'active', 'expiresAtEpochMs': expiry},
      ], accountId: 'account-a');
      for (final other in placementKeys) {
        expect(
          premium.isServerCoinBenefitActive(other),
          other == target,
          reason: '$target must not unlock $other',
        );
      }
    }
    premium.applyServerCoinBenefitEntitlements([
      {
        'feature': 'allAds',
        'status': 'active',
        'expiresAtEpochMs': expiry - const Duration(days: 1).inMilliseconds,
      },
      {'feature': 'canvasAds', 'status': 'paused', 'expiresAtEpochMs': expiry},
      {
        'feature': 'projectListAds',
        'status': 'active',
        'expiresAtEpochMs': expiry,
      },
    ], accountId: 'account-a');
    expect(premium.isServerCoinBenefitActive('allAds'), isFalse);
    expect(premium.isServerCoinBenefitActive('canvasAds'), isFalse);
    expect(premium.isServerCoinBenefitActive('projectListAds'), isTrue);
    auth.switchAccount('account-b');
    for (final target in placementKeys) {
      expect(premium.isServerCoinBenefitActive(target), isFalse);
    }
    premium.dispose();
    auth.dispose();
  });

  test('unbound and unattributed coin Premium grants fail closed', () {
    final premium = PremiumService();
    final expiry = DateTime.now().add(const Duration(days: 1));
    premium.applyServerCoinPremiumExpiry(expiry, accountId: 'account-a');
    expect(premium.hasCoinPremium, isFalse);

    final auth = _FakeAuth()..switchAccount('account-a');
    premium.bindGoogleAuth(auth);
    premium.applyServerCoinPremiumExpiry(expiry);
    expect(premium.hasCoinPremium, isFalse);
    premium.applyServerCoinPremiumExpiry(expiry, accountId: 'account-a');
    expect(premium.hasCoinPremium, isTrue);
    auth.switchAccount(null);
    expect(premium.hasCoinPremium, isFalse);
    premium.dispose();
    auth.dispose();
  });

  // The owner's decision (2026-12-01): the last verified rights are kept on
  // this device to their ends, offline too, and leave with the account.
  test('a session lost offline keeps the verified rights to their ends', () {
    final auth = _FakeAuth()..switchAccount('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    final end = DateTime.now().add(const Duration(days: 3));
    premium.applyServerCoinPremiumExpiry(end, accountId: 'account-a');
    premium.applyServerCoinBenefitEntitlements([
      {
        'feature': 'toneCurve',
        'status': 'active',
        'expiresAtEpochMs': end.millisecondsSinceEpoch,
      },
    ], accountId: 'account-a');
    auth.loseSession();
    expect(premium.hasCoinPremium, isTrue);
    expect(premium.isServerCoinBenefitActive('toneCurve'), isTrue);
    // The same account comes back: still there.
    auth.switchAccount('account-a');
    expect(premium.hasCoinPremium, isTrue);
    // Another account: gone.
    auth.switchAccount('account-b');
    expect(premium.hasCoinPremium, isFalse);
    expect(premium.isServerCoinBenefitActive('toneCurve'), isFalse);
    premium.dispose();
    auth.dispose();
  });

  test(
    'the verified rights come back after a restart, for that account only',
    () async {
      final end = DateTime.now().add(const Duration(days: 3));
      final auth = _FakeAuth()..switchAccount('account-a');
      final first = PremiumService()..bindGoogleAuth(auth);
      first.applyServerCoinPremiumExpiry(end, accountId: 'account-a');
      first.applyServerCoinBenefitEntitlements([
        {
          'feature': 'allAds',
          'status': 'active',
          'expiresAtEpochMs': end.millisecondsSinceEpoch,
        },
      ], accountId: 'account-a');
      await first.savedRightsWritten;
      first.dispose();
      auth.dispose();

      // Started offline: no account signed in yet, not signed out.
      final offline = _FakeAuth();
      final again = PremiumService();
      await again.init();
      again.bindGoogleAuth(offline);
      expect(again.hasCoinPremium, isTrue);
      expect(again.isServerCoinBenefitActive('allAds'), isTrue);
      again.dispose();
      offline.dispose();

      // Another account signed in at start-up: not theirs.
      final other = _FakeAuth()..switchAccount('account-b');
      final third = PremiumService();
      await third.init();
      third.bindGoogleAuth(other);
      expect(third.hasCoinPremium, isFalse);
      expect(third.isServerCoinBenefitActive('allAds'), isFalse);
      third.dispose();
      other.dispose();
    },
  );

  test('signing out forgets the saved rights', () async {
    final end = DateTime.now().add(const Duration(days: 3));
    final auth = _FakeAuth()..switchAccount('account-a');
    final premium = PremiumService()..bindGoogleAuth(auth);
    premium.applyServerCoinPremiumExpiry(end, accountId: 'account-a');
    await premium.savedRightsWritten;
    auth.switchAccount(null);
    await premium.savedRightsWritten;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PremiumService.verifiedRightsKey), isNull);
    premium.dispose();
    auth.dispose();
  });
}
