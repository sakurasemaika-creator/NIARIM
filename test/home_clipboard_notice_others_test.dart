import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/widgets/project_trash_dialog.dart';

import 'helpers/home_clipboard_harness.dart';

// コピー・切り取り・貼り付けの知らせは、ホーム自身の前の知らせだけを
// 取り下げ、他の機能の知らせ（ゴミ箱へ移した知らせとその「元に戻す」、
// 保存の失敗の知らせ等）を自分では閉じない（DISC092）。2026-12-02からは、
// 新しい知らせは前の知らせを待たずにすぐ出る（所有者の判断「お知らせとか
// トーストは前のものを消えるまで待たないで最新のやつ表示しちゃっていい
// ですよ。」）。ゴミ箱へ移したものは、知らせが入れ替わった後もCtrl+Zで戻せる。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const frame = Duration(milliseconds: 16);

  void setTalkBack(WidgetTester tester, bool on) {
    if (!on) return;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Future<void> trashFromMenu(HomeClipboardHarness home, String name) async {
    await home.tester.tap(home.card(name), buttons: kSecondaryMouseButton);
    await home.settle();
    await home.tester.tap(find.text(home.l10n.projectDetailTrashMenuItem));
    final moved = home.l10n.homeMovedToTrashSnackbar(1);
    await home.waitFor(() => home.snackText() == moved);
    await home.settle();
  }

  /// 知らせが全部消えるまで1フレームずつ描き、出た知らせを出た順に返す。
  Future<List<String?>> watchUntilGone(
    WidgetTester tester,
    HomeClipboardHarness home, {
    Duration limit = const Duration(seconds: 20),
  }) async {
    final seen = <String?>[home.snackText()];
    var elapsed = Duration.zero;
    while (find.byType(SnackBar).evaluate().isNotEmpty && elapsed < limit) {
      await tester.pump(frame);
      elapsed += frame;
      final text = home.snackText();
      if (seen.last != text) seen.add(text);
    }
    return seen;
  }

  for (final talkBack in [false, true]) {
    for (final cut in [false, true]) {
      final kind = cut ? 'cut' : 'copy';
      testWidgets('a $kind notice replaces the moved-to-Trash notice at once; '
          'Ctrl+Z still brings the work back '
          '(TalkBack ${talkBack ? 'on' : 'off'})', (tester) async {
        setTalkBack(tester, talkBack);
        final home = await HomeClipboardHarness.open(tester);
        await home.addWork('apple');
        await home.addWork('banana');
        await trashFromMenu(home, 'banana');
        final moved = home.l10n.homeMovedToTrashSnackbar(1);
        final text = cut
            ? home.l10n.homeCutSnackbar(1)
            : home.l10n.homeCopiedSnackbar(1);
        if (cut) {
          await home.cut(['apple']);
        } else {
          await home.copy(['apple']);
        }
        await home.settle();
        expect(
          home.snackText(),
          text,
          reason: 'the $kind notice waited behind the moved-to-Trash notice',
        );
        // 入れ替わった「元に戻す」の代わりに、Ctrl+Zで戻せる。
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await home.waitFor(() => home.projects.projects.length == 2);
        expect(home.projects.trash, isEmpty);
        final seen = await watchUntilGone(tester, home);
        debugPrint('notices after Ctrl+Z: $seen');
        expect(seen, isNot(contains(moved)));
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);
        await home.close();
      });
    }
  }

  // お気に入り等の保存に失敗した知らせは、出てから入れ替わる（黙って下げ
  // ない）。
  for (final cut in [false, true]) {
    final kind = cut ? 'cut' : 'copy';
    testWidgets(
      'a failure notice shows at once, then the $kind notice replaces it',
      (tester) async {
        final home = await HomeClipboardHarness.open(tester);
        await home.addWork('apple');
        final messenger = ScaffoldMessenger.of(
          tester.element(find.byType(HomeScreen)),
        );
        messenger.showSnackBar(const SnackBar(content: Text('first notice')));
        showProjectActionFailure(messenger, home.l10n, StateError('save'));
        await home.settle();
        expect(home.snackText(), home.l10n.homeTrashOperationFailed);
        if (cut) {
          await home.cut(['apple']);
        } else {
          await home.copy(['apple']);
        }
        await home.settle();
        final text = cut
            ? home.l10n.homeCutSnackbar(1)
            : home.l10n.homeCopiedSnackbar(1);
        expect(home.snackText(), text);
        final seen = await watchUntilGone(tester, home);
        debugPrint('notices after the $kind: $seen');
        expect(seen, isNot(contains('first notice')));
        expect(seen, isNot(contains(home.l10n.homeTrashOperationFailed)));
        expect(tester.takeException(), isNull);
        await home.close();
      },
    );
  }

  // ホーム自身の前の知らせは、待たせずに入れ替える（以前と同じ）。
  testWidgets('a second copy replaces the first copy notice at once', (
    tester,
  ) async {
    final home = await HomeClipboardHarness.open(tester);
    await home.addWork('apple');
    await home.addWork('banana');
    await home.copy(['apple', 'banana']);
    expect(home.snackText(), home.l10n.homeCopiedSnackbar(2));
    await home.select(['apple']);
    await tester.tap(find.byTooltip(home.l10n.commonCopy));
    var elapsed = Duration.zero;
    while (home.snackText() != home.l10n.homeCopiedSnackbar(1) &&
        elapsed < const Duration(seconds: 6)) {
      await tester.pump(frame);
      elapsed += frame;
    }
    debugPrint(
      'the second copy notice came ${elapsed.inMilliseconds} ms later',
    );
    expect(elapsed, lessThanOrEqualTo(const Duration(milliseconds: 700)));
    final seen = await watchUntilGone(tester, home);
    expect(seen, isNot(contains(home.l10n.homeCopiedSnackbar(2))));
    expect(tester.takeException(), isNull);
    await home.close();
  });

  // Escで切り取りをやめると、切り取りの知らせだけを下げる（入れ替わった
  // 前の知らせは戻らない）。
  testWidgets('Esc on a cut closes only its notice', (tester) async {
    final home = await HomeClipboardHarness.open(tester);
    await home.addWork('apple');
    final messenger = ScaffoldMessenger.of(
      tester.element(find.byType(HomeScreen)),
    );
    messenger
      ..showSnackBar(const SnackBar(content: Text('first notice')))
      ..showSnackBar(const SnackBar(content: Text('waiting notice')));
    await home.settle();
    expect(home.snackText(), 'waiting notice');
    await home.cut(['apple']);
    await home.settle();
    final text = home.l10n.homeCutSnackbar(1);
    expect(home.snackText(), text);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await home.settle();
    expect(home.pasteButton, findsNothing);
    final seen = await watchUntilGone(tester, home);
    debugPrint('notices after Esc: $seen');
    expect(seen.whereType<String>(), everyElement(text));
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
    await home.close();
  });
}
