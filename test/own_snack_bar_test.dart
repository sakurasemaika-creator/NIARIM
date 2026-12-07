// 自分の知らせを、同じキーの前の知らせと置き換えて出す（`showOwnSnackBar`）。
//
// 設定の「機能の説明をもう一度表示」・エラーの記録の「コピー」は、前の知らせを
// `hideCurrentSnackBar`で閉じてから出していた（ゴミ箱の「元に戻す」の知らせ
// まで閉じた、DISC092）。2026-12-02からは新しい知らせがいつもすぐ出る
// （所有者の判断）ので、画面は前の知らせを閉じない（押さえている知らせを
// 指の下で閉じない・閉じた理由を変えない）。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/app_toast_messenger.dart';

void main() {
  Widget app(GlobalKey<ScaffoldMessengerState> messengerKey) => MaterialApp(
    builder: (context, child) =>
        AppToastMessenger(key: messengerKey, child: child!),
    home: const Scaffold(body: Center(child: Text('page'))),
  );

  BuildContext page(WidgetTester tester) => tester.element(find.text('page'));

  testWidgets('the own notice shows at once; only the last one is shown', (
    tester,
  ) async {
    // 所有者の判断（2026-12-02）：前の知らせが消えるまで待たずに最新の知らせを
    // 出す。以前はゴミ箱の知らせが消えるまで待ってから出していた。
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(app(messengerKey));

    // ホームでゴミ箱へ移した知らせ（元に戻す）。
    SnackBarClosedReason? trash;
    messengerKey.currentState!
        .showSnackBar(
          SnackBar(
            content: const Text('Moved to the trash'),
            action: SnackBarAction(label: 'Undo', onPressed: () {}),
            persist: false,
          ),
        )
        .closed
        .then((reason) => trash = reason);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 設定で2回押す。
    final visible = <int>[];
    for (var i = 0; i < 2; i++) {
      final shown = i;
      showOwnSnackBar(
        page(tester),
        SnackBar(
          key: const ValueKey('settingsTipsResetNotice'),
          content: Text('Tips will show again $i'),
          onVisible: () => visible.add(shown),
        ),
      );
      await tester.pump();
    }
    // ゴミ箱の知らせの時間切れを待たずに、2回目の自分の知らせが出る
    // （1回目は取り下げられて重ならない）。
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Moved to the trash'), findsNothing);
    expect(find.text('Tips will show again 1'), findsOneWidget);
    expect(find.text('Tips will show again 0'), findsNothing);
    expect(trash, SnackBarClosedReason.hide);
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tips will show again 0'), findsNothing);
    expect(visible, [1]);
  });

  // Every screen (DISC092): closing the notice on show closed the notices of
  // other features (the Trash's "Undo"). Only the messenger itself, which
  // implements them, may call them.
  test('no screen closes notices it did not show', () {
    final paths = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path
                .replaceAll('\\', '/')
                .endsWith('lib/widgets/app_toast_messenger.dart'))
          file.path,
    ];
    expect(paths, contains(endsWith('settings_screen.dart')));
    for (final path in paths) {
      final source = File(path).readAsStringSync();
      expect(
        source.contains('hideCurrentSnackBar()') ||
            source.contains('removeCurrentSnackBar()') ||
            source.contains('clearSnackBars()'),
        isFalse,
        reason: '$path closes notices it did not show',
      );
    }
  });
}
