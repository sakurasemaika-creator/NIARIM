// ホームの引き出し：未ログインのときだけ「ログインボーナス」の項目が出て、
// 押すと引き出しが閉じてお誘いの動きが呼ばれること。ログイン中は出ないこと。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/home/widgets/home_drawer.dart';
import 'package:niarim/services/community_service.dart';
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
  Future<({bool Function() called})> pumpDrawer(
    WidgetTester tester, {
    required bool signedIn,
  }) async {
    final auth = _Auth(signedIn: signedIn);
    addTearDown(auth.dispose);
    final community = CommunityService();
    addTearDown(community.dispose);
    final scaffoldKey = GlobalKey<ScaffoldState>();
    var called = false;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoogleAuthService?>.value(value: auth),
          ChangeNotifierProvider<CommunityService>.value(value: community),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            key: scaffoldKey,
            endDrawer: HomeDrawer(
              onLoginBonusTap: () async {
                called = true;
              },
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scaffoldKey.currentState!.openEndDrawer();
    await tester.pumpAndSettle();
    return (called: () => called);
  }

  testWidgets('signed out, the login bonus item opens the invite', (
    tester,
  ) async {
    final handle = await pumpDrawer(tester, signedIn: false);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.loginBonusMenuItem), findsOneWidget);
    await tester.tap(find.byKey(const Key('homeLoginBonusMenuItem')));
    await tester.pumpAndSettle();
    expect(handle.called(), isTrue);
    expect(find.text(l10n.loginBonusMenuItem), findsNothing);
  });

  testWidgets('signed in, the login bonus item is gone', (tester) async {
    await pumpDrawer(tester, signedIn: true);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.loginBonusMenuItem), findsNothing);
  });
}
