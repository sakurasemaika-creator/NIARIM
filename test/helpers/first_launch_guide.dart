import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/app_tutorial.dart';

/// 初回案内（[AppTutorial]）は、ホームへの遷移アニメーションが終わって
/// ホームが前面に出てから開く（home_screen.dartの_scheduleFirstLaunchCheck）。
/// 固定時間だけpumpして「出ていれば閉じる」と、案内がまだ開いていない
/// うちに先へ進んでしまい、あとから開いたモーダルが次のタップを覆う
/// （ドロワーの項目・追加ボタン等が押せない形の失敗になる）。
///
/// そのため、案内が出るまで刻んでpumpしてから閉じる。出るはずの起動で
/// 出なければ、その場で失敗させる（見逃して先へ進まない）。
Future<void> waitForFirstLaunchGuide(WidgetTester tester) async {
  final skip = find.byKey(const Key('tutorialSkip'));
  for (var i = 0; i < 50 && skip.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (skip.evaluate().isEmpty) {
    fail('初回案内（AppTutorial）がホーム遷移の完了後も表示されなかった');
  }
}

/// 初回案内が出るまで待って「スキップ」で閉じ、続けて出るログインボーナスの
/// ログインのお誘いも閉じる。閉じ終わるまで待つので、戻った直後から
/// ホームの操作ができる。
///
/// [expectGuide]がfalseのときは、案内が出ていれば閉じるだけにする
/// （初回起動でない起動では案内は出ないため、待ち続けない）。
Future<void> dismissFirstLaunchGuide(
  WidgetTester tester, {
  bool expectGuide = true,
}) async {
  final skip = find.byKey(const Key('tutorialSkip'));
  if (expectGuide) {
    await waitForFirstLaunchGuide(tester);
  } else {
    for (var i = 0; i < 10 && skip.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (skip.evaluate().isEmpty) return;
  }
  await tester.tap(skip);
  // 「見た」の保存（SharedPreferences）が終わってから閉じる。閉じ終わる
  // まで刻む（固定時間待ちだと、閉じる途中の幕が次のタップを覆う）。
  for (
    var i = 0;
    i < 50 && find.byType(AppTutorial).evaluate().isNotEmpty;
    i++
  ) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(AppTutorial), findsNothing, reason: 'スキップで初回案内が閉じる');
  await dismissFirstLaunchLoginBonusInvite(tester);
}

/// 初回案内のあとに1度だけ出るログインボーナスのログインのお誘いを
/// 「ログインしない」で閉じる。お誘いは設定の読み込みを待ってから出る
/// ため、少し刻んで待ってから判定する。出なければ何もしない
/// （すでに出した・ログイン済みの起動）。
Future<void> dismissFirstLaunchLoginBonusInvite(WidgetTester tester) async {
  final dialog = find.byKey(const Key('loginBonusSignInInviteDialog'));
  // お誘いはSharedPreferencesの読み込み（実時間の非同期）を待ってから
  // 出る。偽の時計のpumpだけでは、CIのように遅い環境で読み込みが
  // 終わる前に判定してしまい、あとから開いた幕が次のタップを覆う。
  // 実時間と偽の時計を交互に進めて待つ。
  for (var i = 0; i < 50 && dialog.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (dialog.evaluate().isEmpty) return;
  await tester.tap(find.byKey(const Key('loginBonusSignInInviteSkip')));
  for (var i = 0; i < 50 && dialog.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(dialog, findsNothing, reason: 'ログインのお誘いが閉じる');
}
