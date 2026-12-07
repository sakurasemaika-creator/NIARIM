import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/collection_card_keys.dart';

/// `CollectionCardKeyboard` の回帰テスト。報告のあった null チェック例外は
/// 現行コードには該当箇所が見当たらず、既に防御済みの可能性が高い。
/// フォーカスが無い・外れた状態でも落ちず、Space の振る舞い（本体で
/// 選ぶ／ボタンの中では選ばない）が変わらないことを見張る。
void main() {
  Widget card({
    required VoidCallback? onSelect,
    required VoidCallback onButton,
    bool autofocusBody = false,
  }) => MaterialApp(
    home: Scaffold(
      body: Center(
        child:
            InkWell(
              onTap: () {},
              child: Focus(
                autofocus: autofocusBody,
                child: const SizedBox(width: 200, height: 80),
              ),
            ).cardKeyboard(
              onSelect: onSelect,
              borderRadius: BorderRadius.circular(12),
            ),
      ),
    ),
  );

  testWidgets('フォーカスが無くても Space で落ちない', (tester) async {
    var selected = 0;
    await tester.pumpWidget(card(onSelect: () => selected++, onButton: () {}));
    await tester.pump();
    // カードの中の部品には止まっていない。Space を押しても選ばず、
    // 落ちない。
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('本体に止まっているとき Space で選ぶ', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      card(onSelect: () => selected++, onButton: () {}, autofocusBody: true),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('カードが消えた後に Space を押しても落ちない', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      card(onSelect: () => selected++, onButton: () {}, autofocusBody: true),
    );
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('x'))));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ボタンに止まっているとき Space はボタンを押す', (tester) async {
    var selected = 0;
    var pressed = 0;
    final buttonFocus = FocusNode();
    addTearDown(buttonFocus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child:
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () {},
                        child: Focus(
                          autofocus: true,
                          child: const SizedBox(width: 120, height: 80),
                        ),
                      ),
                    ),
                    IconButton(
                      focusNode: buttonFocus,
                      icon: const Icon(Icons.star),
                      onPressed: () => pressed++,
                    ),
                  ],
                ).cardKeyboard(
                  onSelect: () => selected++,
                  borderRadius: BorderRadius.circular(12),
                ),
          ),
        ),
      ),
    );
    await tester.pump();
    buttonFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(pressed, 1);
    expect(selected, 0);
    expect(tester.takeException(), isNull);
  });
}
