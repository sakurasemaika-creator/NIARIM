// The login-bonus dialog's only button is Claim, so it must close by
// itself when the account changes underneath it: otherwise it can never
// succeed, and tapping Claim would claim under the new account while
// journaling the Opals to the old one.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_entry_dialog.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/login_ad_double_fakes.dart';

class _Account extends Fake implements GoogleSignInAccount {
  _Account(this.id);
  @override
  final String id;
}

class _Auth extends GoogleAuthService {
  String? currentId = 'owner-a';

  @override
  GoogleSignInAccount? get account =>
      currentId == null ? null : _Account(currentId!);

  void changeTo(String? id) {
    currentId = id;
    notifyListeners();
  }
}

class _CountingApi extends LoginAdDoubleApi {
  _CountingApi(super.server);
  int claims = 0;

  @override
  Future<Map<String, dynamic>> claimLoginBonus({
    required String kind,
    int? days,
  }) {
    claims++;
    return super.claimLoginBonus(kind: kind, days: days);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switching accounts closes the dialog without claiming', (
    tester,
  ) async {
    final server = LoginAdDoubleServer();
    final api = _CountingApi(server);
    final community = CommunityService(api: api);
    final auth = _Auth();
    addTearDown(() {
      community.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () => showLoginBonusEntryDialog(
                  context,
                  owner: 'owner-a',
                  api: api,
                  visit: const {
                    'newlyVisited': true,
                    'rewardEnabled': true,
                    'dailyClaimed': false,
                    'dailyCoins': 10,
                    'milestones': [],
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsOneWidget);

    auth.changeTo('owner-b');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
    expect(api.claims, 0);
  });

  testWidgets('signing out closes the dialog without claiming', (tester) async {
    final server = LoginAdDoubleServer();
    final api = _CountingApi(server);
    final community = CommunityService(api: api);
    final auth = _Auth();
    addTearDown(() {
      community.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () => showLoginBonusEntryDialog(
                  context,
                  owner: 'owner-a',
                  api: api,
                  visit: const {
                    'newlyVisited': true,
                    'rewardEnabled': true,
                    'dailyClaimed': false,
                    'dailyCoins': 10,
                    'milestones': [],
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginBonusEntryDialog')), findsOneWidget);

    auth.changeTo(null);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('loginBonusEntryDialog')), findsNothing);
    expect(api.claims, 0);
  });
}
