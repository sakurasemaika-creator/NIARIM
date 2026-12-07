// 未ログインのときだけホーム・作品広場の上にログインボーナスへの案内が出て、
// ログインすれば消えること（2026-12-07の実機報告：冷間起動では未ログインの
// ため、作品広場・作品をつくる画面にログインボーナスが何も表示されなかった）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_banner.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:provider/provider.dart';

class _Account extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'owner';
}

class _Auth extends GoogleAuthService {
  _Auth({this.signedIn = false});
  final bool signedIn;

  @override
  GoogleSignInAccount? get account => signedIn ? _Account() : null;
}

void main() {
  Future<void> pumpBanner(WidgetTester tester, {required bool signedIn}) async {
    final auth = _Auth(signedIn: signedIn);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<GoogleAuthService>.value(
        value: auth,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: LoginBonusSignInBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('signed out, the banner invites sign-in for the login bonus', (
    tester,
  ) async {
    await pumpBanner(tester, signedIn: false);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.loginBonusSignInPrompt), findsOneWidget);
    expect(find.byKey(const Key('rewardsSignInButton')), findsOneWidget);
    expect(find.byKey(const Key('loginBonusSignInBanner')), findsOneWidget);
  });

  testWidgets('signed in, the banner is gone', (tester) async {
    await pumpBanner(tester, signedIn: true);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.loginBonusSignInPrompt), findsNothing);
    expect(find.byKey(const Key('loginBonusSignInBanner')), findsNothing);
  });
}
