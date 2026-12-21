// 未ログインのときだけホーム・作品広場の上にログインボーナスへの案内が出て、
// ログインすれば消えること（2026-12-07の実機報告：冷間起動では未ログインの
// ため、作品広場・作品をつくる画面にログインボーナスが何も表示されなかった）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_banner.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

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

  // 2026-12-15全画面撮影：320〜360px・日本語でボタンの名前が2行に折れて
  // 帯が62pxに伸び、文が3行に潰れていた。ボタンの文字は見出し書体で
  // 描かれるのに、幅の判定が本文書体のlabelLargeで測っていたため。
  // 実テーマ・実書体で、狭い幅では印だけ・広い幅では文字入り1行になる。
  testWidgets('narrow widths use the icon-only button, wide keeps the label', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await loadAppFonts(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    for (final width in [320.0, 360.0, 430.0]) {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = _Auth();
      final themes = ThemeService();
      addTearDown(auth.dispose);
      addTearDown(themes.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<GoogleAuthService>.value(
          value: auth,
          child: MaterialApp(
            locale: const Locale('ja'),
            theme: themes.themeDataFor(const Locale('ja')),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: LoginBonusSignInBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('rewardsSignInButton'));
      final banner = find.byKey(const Key('loginBonusSignInBanner'));
      expect(tester.getSize(banner).height, lessThanOrEqualTo(48));
      // 閉じる印は18pxのまま、押せる所は48×48（36pxではスマホの
      // 48px基準に足りず、ホームの全画面確かめで大量に引っかかった）。
      expect(
        tester.getSize(find.byKey(const Key('loginBonusSignInBannerClose'))),
        const Size(48, 48),
      );
      if (width < 430) {
        expect(tester.getSize(button), const Size(48, 48));
        expect(find.text(l10n.communitySignInPromptConnect), findsNothing);
      } else {
        expect(find.text(l10n.communitySignInPromptConnect), findsOneWidget);
        expect(tester.getSize(button).height, 48);
      }
    }
  });
}
