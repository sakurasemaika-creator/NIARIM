import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/rewards/rewarded_ad_loading.dart';

// リワード広告の読み込み中表示（所有者の依頼、2026-12-21）：全画面で
// 「広告を読み込んでいます」と理由を出し、キャンセルで抜けられる。
// 広告が出たら読み込み画面は消える。

Widget _app(Future<void> Function(BuildContext) onTap) => MaterialApp(
  locale: const Locale('ja'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        key: const Key('start'),
        onPressed: () => onTap(context),
        child: const Text('start'),
      ),
    ),
  ),
);

void main() {
  testWidgets('shows the loading screen and cancel ends the wait', (
    tester,
  ) async {
    final gate = Completer<String>();
    Object? outcome = 'pending';
    var sawCancel = false;
    await tester.pumpWidget(
      _app((context) async {
        outcome = await showRewardedAdLoading<String>(context, (loading) {
          unawaited(loading.cancelSignal.then((_) => sawCancel = true));
          return gate.future;
        });
      }),
    );
    await tester.tap(find.byKey(const Key('start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('rewardedAdLoadingTitle')), findsOneWidget);
    expect(find.text('広告を読み込んでいます'), findsOneWidget);
    expect(find.textContaining('広告ブロックアプリ'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rewardedAdLoadingCancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('rewardedAdLoadingTitle')), findsNothing);
    expect(outcome, isNull);
    expect(sawCancel, isTrue);
    gate.complete('late');
    await tester.pump();
  });

  testWidgets('dismiss takes the loading screen away when the ad shows', (
    tester,
  ) async {
    final gate = Completer<String>();
    Object? outcome = 'pending';
    late RewardedAdLoadingHandle handle;
    await tester.pumpWidget(
      _app((context) async {
        outcome = await showRewardedAdLoading<String>(context, (loading) {
          handle = loading;
          return gate.future;
        });
      }),
    );
    await tester.tap(find.byKey(const Key('start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('rewardedAdLoadingTitle')), findsOneWidget);
    handle.dismiss();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('rewardedAdLoadingTitle')), findsNothing);
    gate.complete('shown');
    await tester.pump();
    expect(outcome, 'shown');
  });
}
