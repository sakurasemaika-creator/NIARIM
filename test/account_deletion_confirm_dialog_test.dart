// アカウント削除の確かめ（「全データを削除」と同じ決まり）：
// 決めた言葉を打つまで削除のボタンは押せず、打つと押せるようになり、
// 押すと真で閉じること。取り消しは偽で閉じること。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/account_deletion_confirm_dialog.dart';

void main() {
  Future<({bool? Function() result})> pumpDialog(WidgetTester tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              key: const Key('openDialog'),
              onPressed: () async {
                result = await showDialog<bool>(
                  context: context,
                  builder: (_) => const AccountDeletionConfirmDialog(),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openDialog')));
    await tester.pumpAndSettle();
    return (result: () => result);
  }

  Finder confirmButton() => find.byKey(AccountDeletionConfirmDialog.confirmKey);

  testWidgets('confirm is disabled until the word is typed', (tester) async {
    final handle = await pumpDialog(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.accountDeletionConfirmTitle), findsOneWidget);
    final button = tester.widget<FilledButton>(confirmButton());
    expect(button.onPressed, isNull);
    await tester.enterText(
      find.byKey(AccountDeletionConfirmDialog.wordFieldKey),
      'さくじょ',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNull);
    await tester.enterText(
      find.byKey(AccountDeletionConfirmDialog.wordFieldKey),
      l10n.storageEraseAllConfirmWord,
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNotNull);
    await tester.tap(confirmButton());
    await tester.pumpAndSettle();
    expect(handle.result(), isTrue);
  });

  testWidgets('cancel returns false', (tester) async {
    final handle = await pumpDialog(tester);
    final l10n = lookupAppLocalizations(const Locale('ja'));
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(handle.result(), isFalse);
  });
}
