import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/asset_tag_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpOpener(
    WidgetTester tester, {
    required List<String> currentTags,
    required void Function(List<String> tags) onSave,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAssetTagDialog(
                context,
                assetName: 'テスト素材',
                currentTags: currentTags,
                suggestions: const [],
                onSave: onSave,
              ),
              child: const Text('開く'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
  }

  Finder confirmCancelButton() => find.descendant(
    of: find.byType(AlertDialog).last,
    matching: find.text('キャンセル'),
  );

  testWidgets('外タップでは編集中のタグが破棄されない', (tester) async {
    await pumpOpener(tester, currentTags: const ['a'], onSave: (_) {});
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(find.text('タグ'), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('全タグ除去の保存は確認を挟み、取り消すと保存されない', (tester) async {
    List<String>? saved;
    await pumpOpener(
      tester,
      currentTags: const ['a', 'b'],
      onSave: (tags) => saved = tags,
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('すべてのタグを外しますか'), findsOneWidget);
    expect(saved, isNull);

    await tester.tap(confirmCancelButton());
    await tester.pumpAndSettle();
    expect(find.text('すべてのタグを外しますか'), findsNothing);
    expect(find.text('タグ'), findsOneWidget);
    expect(saved, isNull);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('すべて外す'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text('タグ'), findsNothing);
  });

  testWidgets('タグを残しての保存は確認なしで保存される', (tester) async {
    List<String>? saved;
    await pumpOpener(
      tester,
      currentTags: const ['a'],
      onSave: (tags) => saved = tags,
    );
    await tester.enterText(find.byType(TextField), 'c');
    await tester.pump();

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('すべてのタグを外しますか'), findsNothing);
    expect(saved, ['c']);
  });

  testWidgets('元々タグがない場合の空保存は確認なしで保存される', (tester) async {
    List<String>? saved;
    await pumpOpener(
      tester,
      currentTags: const [],
      onSave: (tags) => saved = tags,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('すべてのタグを外しますか'), findsNothing);
    expect(saved, isEmpty);
  });
}
