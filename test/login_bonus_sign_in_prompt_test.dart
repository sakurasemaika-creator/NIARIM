// 初回起動と引き出しで出すログインボーナスのログインのお誘い：
// 「Googleでログイン」を押すと真、「ログインしない」を押すと偽になること。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/login_bonus_sign_in_prompt.dart';

void main() {
  Future<({bool? Function() result})> pumpInvite(WidgetTester tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              key: const Key('openInvite'),
              onPressed: () async {
                result = await showLoginBonusSignInInvite(context);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openInvite')));
    await tester.pumpAndSettle();
    return (result: () => result);
  }

  testWidgets('tapping sign-in returns true', (tester) async {
    final handle = await pumpInvite(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.loginBonusSignInInviteTitle), findsOneWidget);
    expect(find.text(l10n.loginBonusSignInInviteBody), findsOneWidget);
    await tester.tap(find.byKey(const Key('loginBonusSignInInviteSignIn')));
    await tester.pumpAndSettle();
    expect(handle.result(), isTrue);
    expect(find.byKey(const Key('loginBonusSignInInviteDialog')), findsNothing);
  });

  testWidgets('tapping skip returns false', (tester) async {
    final handle = await pumpInvite(tester);
    await tester.tap(find.byKey(const Key('loginBonusSignInInviteSkip')));
    await tester.pumpAndSettle();
    expect(handle.result(), isFalse);
    expect(find.byKey(const Key('loginBonusSignInInviteDialog')), findsNothing);
  });

  // 答えられないまま画面ごと取り除かれても、次に開けること。
  // （showDialogのFutureが完了しないため、連打ガードが残り続けると
  // その後二度と出せなくなる。）
  testWidgets('invite opens again after being removed unanswered', (
    tester,
  ) async {
    await pumpInvite(tester);
    expect(
      find.byKey(const Key('loginBonusSignInInviteDialog')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final handle = await pumpInvite(tester);
    expect(
      find.byKey(const Key('loginBonusSignInInviteDialog')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('loginBonusSignInInviteSkip')));
    await tester.pumpAndSettle();
    expect(handle.result(), isFalse);
    expect(find.byKey(const Key('loginBonusSignInInviteDialog')), findsNothing);
  });
}
