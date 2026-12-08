import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/creative_folder_sheets.dart';
import 'package:niarim/widgets/drag_handle_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpOpener(
    WidgetTester tester,
    void Function(BuildContext context) open,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => open(context),
              child: const Text('開く'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
  }

  const folders = [
    (id: 'f1', name: 'フォルダ1', isFavorite: false),
    (id: 'f2', name: 'フォルダ2', isFavorite: true),
  ];

  testWidgets('フォルダ管理シートにドラッグハンドルと閉じる×がある', (tester) async {
    await pumpOpener(
      tester,
      (context) => showFolderManagementSheet(
        context,
        getFolders: () => folders,
        onCreate: (_) async {},
        onRename: (_, _) async {},
        onToggleFavorite: (_) {},
        onReorder: (_, _) {},
        onDelete: (_) async {},
      ),
    );
    expect(find.text('フォルダ管理'), findsOneWidget);
    expect(find.byType(DragHandleBar), findsOneWidget);

    await tester.tap(find.byTooltip('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('フォルダ管理'), findsNothing);
  });

  testWidgets('PCのフォルダ管理は36pxのポインター操作に詰める', (tester) async {
    await pumpOpener(
      tester,
      (context) => showFolderManagementSheet(
        context,
        desktopMode: true,
        getFolders: () => folders,
        onCreate: (_) async {},
        onRename: (_, _) async {},
        onToggleFavorite: (_) {},
        onReorder: (_, _) {},
        onDelete: (_) async {},
      ),
    );

    for (final icon in [
      Icons.star_outline,
      Icons.star,
      Icons.edit_outlined,
      Icons.delete_outline,
      Icons.close,
    ]) {
      final buttons = find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(IconButton),
      );
      expect(buttons, findsWidgets, reason: icon.toString());
      for (final button in buttons.evaluate()) {
        expect(
          tester.getSize(find.byWidget(button.widget)),
          const Size(36, 36),
          reason: icon.toString(),
        );
      }
    }
    final handles = find.byType(ReorderableDragStartListener);
    expect(handles, findsNWidgets(2));
    for (final handle in handles.evaluate()) {
      expect(tester.getSize(find.byWidget(handle.widget)), const Size(36, 36));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('並べ替えハンドルの当たり判定は48px', (tester) async {
    await pumpOpener(
      tester,
      (context) => showFolderManagementSheet(
        context,
        getFolders: () => folders,
        onCreate: (_) async {},
        onRename: (_, _) async {},
        onToggleFavorite: (_) {},
        onReorder: (_, _) {},
        onDelete: (_) async {},
      ),
    );
    final handles = find.byType(ReorderableDragStartListener);
    expect(handles, findsNWidgets(2));
    for (final handle in handles.evaluate()) {
      expect(tester.getSize(find.byWidget(handle.widget)), const Size(48, 48));
    }
  });

  testWidgets('PCのフォルダ移動先は40px行高に詰める', (tester) async {
    await pumpOpener(
      tester,
      (context) => showMoveToCreativeFolderSheet(
        context,
        desktopMode: true,
        folders: const [(id: 'f1', name: 'フォルダ1')],
        onSelect: (_) {},
      ),
    );
    for (final label in ['フォルダなし', 'フォルダ1']) {
      final tile = find.ancestor(
        of: find.text(label),
        matching: find.byType(ListTile),
      );
      expect(tile, findsOneWidget, reason: label);
      expect(tester.getSize(tile).height, 40);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('スマホのフォルダ移動先は56px行高を維持する', (tester) async {
    await pumpOpener(
      tester,
      (context) => showMoveToCreativeFolderSheet(
        context,
        folders: const [(id: 'f1', name: 'フォルダ1')],
        onSelect: (_) {},
      ),
    );
    for (final label in ['フォルダなし', 'フォルダ1']) {
      final tile = find.ancestor(
        of: find.text(label),
        matching: find.byType(ListTile),
      );
      expect(tile, findsOneWidget, reason: label);
      expect(tester.getSize(tile).height, 56);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('素材名ダイアログに既定名のヒントがあり、外タップでは閉じない', (tester) async {
    String? result;
    await pumpOpener(tester, (context) async {
      result = await promptCreativeAssetName(context, title: '自作スタンプ');
    });
    expect(find.text('空のまま作成すると「自作スタンプ」になります'), findsOneWidget);

    // 外タップでは閉じない（フォルダ名変更と統一）。
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(find.text('自作スタンプ'), findsOneWidget);

    await tester.tap(find.text('作成'));
    await tester.pumpAndSettle();
    expect(result, '');
  });

  testWidgets('素材名ダイアログのキャンセルはnullを返す', (tester) async {
    String? result = 'unset';
    await pumpOpener(tester, (context) async {
      result = await promptCreativeAssetName(context, title: '自作トーン');
    });
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
