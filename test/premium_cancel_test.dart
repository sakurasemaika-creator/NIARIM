// アプリ内解約（所有者の判断、2026-12-05）：プレミアム画面の解約ボタンから
// サーバー経由でGoogle Playの定期購入を解約する。解約しても支払い済みの
// 期間の終わりまでは使える。購入トークンは端末に保存せず、検証のたびに
// 覚え直したものをメモリの中だけで使う。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/premium/premium_screen.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';

class _Account extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'buyer';
}

class _Auth extends GoogleAuthService {
  _Auth({this.signedIn = true});
  final bool signedIn;

  @override
  GoogleSignInAccount? get account => signedIn ? _Account() : null;
}

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  final completed = <String>[];
  List<PurchaseDetails> owned = const [];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids)
            ProductDetails(
              id: id,
              title: id,
              description: '',
              price: id == PremiumService.yearlyProductId ? '¥5,500' : '¥550',
              rawPrice: id == PremiumService.yearlyProductId ? 5500 : 550,
              currencyCode: 'JPY',
            ),
        ],
        notFoundIDs: [],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async =>
      true;

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    updates.add(owned);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase.productID);
  }
}

PurchaseDetails _purchase(PurchaseStatus status) => PurchaseDetails(
  productID: PremiumService.monthlyProductId,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: 'token-0123456789abcdef',
    source: 'google_play',
  ),
  transactionDate: '${DateTime(2026, 12, 1, 14, 3).millisecondsSinceEpoch}',
  status: status,
)..pendingCompletePurchase = true;

Map<String, dynamic> _answer({required bool autoRenewing}) {
  final server = DateTime.now().millisecondsSinceEpoch;
  return {
    'verified': true,
    'productId': PremiumService.monthlyProductId,
    'expiresAtEpochMs': server + const Duration(days: 30).inMilliseconds,
    'verifiedUntilEpochMs': server + const Duration(minutes: 15).inMilliseconds,
    'serverTimeEpochMs': server,
    'autoRenewing': autoRenewing,
  };
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PremiumService.cancelPlaySubscription', () {
    late _Store store;
    late PremiumService premium;
    late _Auth auth;
    late List<(String, String)> cancelCalls;
    var cancelFails = false;

    Future<void> start({bool signedIn = true}) async {
      SharedPreferences.setMockInitialValues({});
      cancelCalls = [];
      cancelFails = false;
      store = _Store();
      auth = _Auth(signedIn: signedIn);
      premium = PremiumService(store)..bindGoogleAuth(auth);
      premium.bindPlayVerifier(
        (_, _) async => _answer(autoRenewing: true),
        canPurchase: () async => 'test-obfuscated-account',
      );
      premium.bindPlayCanceller((productId, purchaseToken) async {
        cancelCalls.add((productId, purchaseToken));
        if (cancelFails) throw StateError('backend unavailable');
        return _answer(autoRenewing: false);
      });
      await premium.refreshStoreProducts();
    }

    tearDown(() async {
      premium.dispose();
      auth.dispose();
      await store.updates.close();
    });

    test('cancels with the token of the verified purchase and stays '
        'Premium until the period ends', () async {
      await start();
      store.updates.add([_purchase(PurchaseStatus.purchased)]);
      await _settle();
      expect(premium.verifiedAutoRenewing, isTrue);

      final result = await premium.cancelPlaySubscription();

      expect(result, PlayCancelResult.cancelled);
      expect(cancelCalls, [
        (PremiumService.monthlyProductId, 'token-0123456789abcdef'),
      ]);
      expect(premium.verifiedAutoRenewing, isFalse);
      expect(premium.isPremium, isTrue);
      expect(premium.purchaseError, isNull);
    });

    test('a fresh session re-reads the purchase from Google Play before '
        'cancelling (the token is never saved on the device)', () async {
      await start();
      store.updates.add([_purchase(PurchaseStatus.purchased)]);
      await _settle();
      await premium.savedRightsWritten;
      premium.dispose();
      auth.dispose();
      await store.updates.close();

      // A new session: the saved rights come back, the token does not.
      store = _Store();
      store.owned = [_purchase(PurchaseStatus.restored)];
      auth = _Auth();
      premium = PremiumService(store)..bindGoogleAuth(auth);
      premium.bindPlayVerifier(
        (_, _) async => _answer(autoRenewing: true),
        canPurchase: () async => 'test-obfuscated-account',
      );
      premium.bindPlayCanceller((productId, purchaseToken) async {
        cancelCalls.add((productId, purchaseToken));
        return _answer(autoRenewing: false);
      });
      await premium.init();
      expect(premium.verifiedAutoRenewing, isTrue);

      final result = await premium.cancelPlaySubscription();

      expect(result, PlayCancelResult.cancelled);
      expect(cancelCalls, [
        (PremiumService.monthlyProductId, 'token-0123456789abcdef'),
      ]);
      expect(premium.verifiedAutoRenewing, isFalse);
    });

    test(
      'a failed cancellation keeps the renewal and names the failure',
      () async {
        await start();
        store.updates.add([_purchase(PurchaseStatus.purchased)]);
        await _settle();
        cancelFails = true;

        final result = await premium.cancelPlaySubscription();

        expect(result, PlayCancelResult.failed);
        expect(premium.purchaseError, PremiumService.cancelFailed);
        expect(premium.verifiedAutoRenewing, isTrue);
        expect(premium.isPremium, isTrue);
      },
    );

    test('cancelling needs a signed-in account', () async {
      await start(signedIn: false);
      expect(
        await premium.cancelPlaySubscription(),
        PlayCancelResult.signInRequired,
      );
      expect(cancelCalls, isEmpty);
    });
  });

  group('PremiumScreen cancel button', () {
    Future<AppLocalizations> show(WidgetTester tester, _Member member) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(member.dispose);
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PremiumService>.value(value: member),
            ChangeNotifierProvider(create: (_) => SettingsService()),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PremiumScreen(),
          ),
        ),
      );
      await tester.pump();
      return AppLocalizations.of(tester.element(find.byType(PremiumScreen)))!;
    }

    testWidgets('shows next to the manage button while auto-renewal runs', (
      tester,
    ) async {
      final member = _Member(renewing: true);
      await show(tester, member);
      expect(
        find.byKey(const Key('premiumManageSubscriptionButton')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
        findsOneWidget,
      );
    });

    testWidgets('is hidden once the subscription no longer renews', (
      tester,
    ) async {
      final member = _Member(renewing: false);
      final words = await show(tester, member);
      expect(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
        findsNothing,
      );
      // The card itself tells the end date instead.
      expect(find.textContaining('Available until'), findsOneWidget);
      expect(words.premiumEndsDateLabel('x'), contains('Available until'));
    });

    testWidgets('is hidden for a free member', (tester) async {
      final member = _Member(renewing: true, purchased: false);
      await show(tester, member);
      expect(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
        findsNothing,
      );
    });

    testWidgets('asks first, and only the confirm button cancels', (
      tester,
    ) async {
      final member = _Member(renewing: true);
      final words = await show(tester, member);
      await tester.tap(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
      );
      await tester.pumpAndSettle();
      expect(find.text(words.premiumCancelDialogTitle), findsOneWidget);
      expect(find.textContaining('keep using Premium until'), findsOneWidget);

      // Going back changes nothing.
      await tester.tap(find.text(words.premiumCancelDialogBack));
      await tester.pumpAndSettle();
      expect(member.cancelCalls, 0);
      expect(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
        findsOneWidget,
      );

      // Confirming cancels through the service and flips the card.
      await tester.tap(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('premiumCancelSubscriptionConfirmButton')),
      );
      await tester.pumpAndSettle();
      expect(member.cancelCalls, 1);
      expect(find.text(words.premiumCancelCompleted), findsOneWidget);
      expect(
        find.byKey(const Key('premiumCancelSubscriptionButton')),
        findsNothing,
      );
    });
  });
}

/// A PremiumService that already holds a verified subscription, for the
/// screen tests (the service tests above cover the real one).
class _Member extends PremiumService {
  _Member({required this.renewing, this.purchased = true});

  bool renewing;
  final bool purchased;
  int cancelCalls = 0;

  @override
  bool get hasPurchasedPremium => purchased;

  @override
  bool? get verifiedAutoRenewing => purchased ? renewing : null;

  @override
  String? get verifiedSubscriptionProductId =>
      purchased ? PremiumService.monthlyProductId : null;

  @override
  DateTime? get purchaseDate => purchased ? DateTime(2026, 12, 1, 14, 3) : null;

  @override
  DateTime? get nextRenewalDate =>
      purchased ? DateTime(2026, 12, 31, 14, 3) : null;

  @override
  Future<PlayCancelResult> cancelPlaySubscription() async {
    cancelCalls++;
    renewing = false;
    notifyListeners();
    return PlayCancelResult.cancelled;
  }
}
