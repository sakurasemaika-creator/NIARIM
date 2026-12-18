import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/widgets/ellipsized_name_text.dart';
import 'package:niarim/widgets/name_entry_dialog.dart';

void main() {
  Widget wrap(Widget child, {double width = 80}) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  const longName = 'とても長いブラシの名前ですこれは省略されます';

  testWidgets('省略される名前は長押しでフル名称が出る', (tester) async {
    await tester.pumpWidget(
      wrap(
        const EllipsizedNameText(
          text: longName,
          child: Text(
            longName,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, longName);
    await tester.longPress(find.byType(EllipsizedNameText));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(longName), findsNWidgets(2));
  });

  testWidgets('入る名前には吹き出しを付けない', (tester) async {
    await tester.pumpWidget(
      wrap(
        const EllipsizedNameText(
          text: 'ペン',
          child: Text(
            'ペン',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        width: 200,
      ),
    );
    expect(find.byType(Tooltip), findsNothing);
  });

  testWidgets('名前入力は100字まで', (tester) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NameEntryDialog(
            title: '名前の変更',
            confirmLabel: '変更',
            cancelLabel: 'キャンセル',
            onSubmit: (name) async => submitted = name,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'あ' * 150);
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.maxLength, kNameMaxLength);
    expect(field.controller!.text.characters.length, kNameMaxLength);
    await tester.tap(find.text('変更'));
    await tester.pump();
    expect(submitted!.characters.length, kNameMaxLength);
  });
}
