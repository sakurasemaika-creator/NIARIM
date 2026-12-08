// キャンバス監査（2026-12-07）の項目1・6・18の直しを確認する。
// 項目1：スタンプ／トーン／ブラシ一覧のお気に入り星の当たり判定は 48×48。
// 項目18：スタンプ／トーン一覧の並べ替えハンドルの当たり判定は 48×48。
// 項目6：スタンプ編集シートで変えた設定（回転・不透明度・密度・散布・
// ピクセルモード）は保存まで残り、画像の差し替えは保存時に
// withReplacementImage で行われる（ID・設定はそのまま。サービス側の
// テストで確認）。画像選択そのものは FilePicker の実機ダイアログを
// 使うため、ウィジェットテストでは踏まない。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/stamp_panel.dart';
import 'package:niarim/screens/canvas/widgets/tone_panel.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

// 1×1 の RGBA PNG。copyCreativeImageAsPng は既に正規化された PNG を
// そのまま通すので、デコードなしで取り込める。
final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// 決まった回数だけ進めて止める。編集シートを開いたあと pumpAndSettle()
/// が返らず10分タイムアウトする（#1113）ため、シートのアニメーションが
/// 終わる分だけ進める。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  useTemporaryProjectStorage();
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget appFor({
    required StampService stamps,
    required ToneService tones,
    required BrushService brushes,
    required Widget panel,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: stamps),
        ChangeNotifierProvider.value(value: tones),
        ChangeNotifierProvider.value(value: brushes),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: panel),
      ),
    );
  }

  testWidgets('favorite stars are 48x48 in stamp, tone and brush lists', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final stamps = StampService();
    final tones = ToneService();
    final brushes = BrushService();
    addTearDown(stamps.dispose);
    addTearDown(tones.dispose);
    addTearDown(brushes.dispose);
    await tester.runAsync(stamps.init);
    await tester.runAsync(tones.init);
    await tester.runAsync(brushes.init);

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: StampPanel(onClose: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithIcon(IconButton, Icons.star_outline).first),
      const Size(48, 48),
    );

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: TonePanel(onClose: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithIcon(IconButton, Icons.star_outline).first),
      const Size(48, 48),
    );

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: BrushPanel(onClose: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithIcon(IconButton, Icons.star_outline).first),
      const Size(48, 48),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reorder handles are 48x48 in stamp and tone lists', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final stamps = StampService();
    final tones = ToneService();
    final brushes = BrushService();
    addTearDown(stamps.dispose);
    addTearDown(tones.dispose);
    addTearDown(brushes.dispose);
    await tester.runAsync(stamps.init);
    await tester.runAsync(tones.init);
    await tester.runAsync(brushes.init);

    Size handleSize() {
      final handle = find.ancestor(
        of: find.byIcon(Icons.drag_indicator).first,
        matching: find.byType(ReorderableDragStartListener),
      );
      return tester.getSize(handle);
    }

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: StampPanel(onClose: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(handleSize(), const Size(48, 48));

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: TonePanel(onClose: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(handleSize(), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });

  test(
    'withReplacementImage keeps settings, folder and id, swaps only the image',
    () async {
      SharedPreferences.setMockInitialValues({});
      final stamps = StampService();
      addTearDown(stamps.dispose);
      await stamps.init();
      final dir = await Directory.systemTemp.createTemp('niarim-stamp-test-');
      addTearDown(() => dir.delete(recursive: true));
      final first = File('${dir.path}/first.png')..writeAsBytesSync(_tinyPng);
      final second = File('${dir.path}/second.png')..writeAsBytesSync(_tinyPng);
      final folder = await stamps.createFolder('フォルダ');
      final created = await stamps.createStampFromImage(
        first.path,
        name: 'テストスタンプ',
      );
      stamps.moveToFolder(created.id, folder.id);
      // フォルダへ移した後のものを元に設定を変える（作った直後のものは
      // まだフォルダが付いていないので、そのまま写すと移した先が消える）。
      final moved = stamps.stamps.singleWhere((s) => s.id == created.id);
      stamps.updateStamp(
        moved.copyWith(
          rotation: true,
          opacity: 50,
          density: 2.5,
          scatter: 0.4,
          pixelMode: true,
          isFavorite: true,
        ),
      );
      final before = stamps.stamps.singleWhere((s) => s.id == created.id);
      final countBefore = stamps.stamps.length;

      final replaced = await stamps.withReplacementImage(before, second.path);

      expect(replaced.id, before.id);
      expect(replaced.name, before.name);
      expect(replaced.rotation, isTrue);
      expect(replaced.opacity, 50);
      expect(replaced.density, 2.5);
      expect(replaced.scatter, 0.4);
      expect(replaced.pixelMode, isTrue);
      expect(replaced.isFavorite, isTrue);
      expect(replaced.folderId, folder.id);
      expect(replaced.imagePath, isNot(before.imagePath));
      expect(await File(replaced.imagePath!).exists(), isTrue);
      // 差し替えは一覧への追加でも削除でもない。
      expect(stamps.stamps.length, countBefore);
    },
  );

  testWidgets('editing a stamp in the sheet keeps draft settings on save', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final stamps = StampService();
    final tones = ToneService();
    final brushes = BrushService();
    addTearDown(stamps.dispose);
    addTearDown(tones.dispose);
    addTearDown(brushes.dispose);
    await tester.runAsync(stamps.init);
    await tester.runAsync(brushes.init);
    // testWidgets の中では実IOの完了を待つと、偽の時計を進める pump が
    // 走らないまま止まる（10分タイムアウトの原因）。同期版で作る。
    final dir = Directory.systemTemp.createTempSync('niarim-stamp-sheet-test-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final first = File('${dir.path}/first.png')..writeAsBytesSync(_tinyPng);
    final created = (await tester.runAsync(
      () => stamps.createStampFromImage(first.path, name: 'テストスタンプ'),
    ))!;
    stamps.reorderStamp(stamps.stamps.length - 1, 0);

    await tester.pumpWidget(
      appFor(
        stamps: stamps,
        tones: tones,
        brushes: brushes,
        panel: StampPanel(onClose: () {}),
      ),
    );
    await _settle(tester);
    await tester.longPress(find.text('テストスタンプ'));
    await _settle(tester);
    expect(find.text('スタンプを編集'), findsOneWidget);

    final rotation = find.widgetWithText(SwitchListTile, '回転');
    await tester.tap(rotation);
    await _settle(tester);
    expect(tester.widget<SwitchListTile>(rotation).value, isTrue);
    final pixelMode = find.widgetWithText(SwitchListTile, 'ドット絵モード');
    await tester.tap(pixelMode);
    await _settle(tester);
    expect(tester.widget<SwitchListTile>(pixelMode).value, isTrue);

    // 保存すると、同じ ID・同じ画像のまま、変えた設定が残る。
    // 画像の差し替え自体は保存時に withReplacementImage で行われ、
    // 上のサービス側テストで設定が残ることを確認している。
    final countBefore = stamps.stamps.length;
    final oldPath = stamps.stamps
        .singleWhere((s) => s.id == created.id)
        .imagePath;
    // The sheet is a lazy ListView: the save button at its end is not
    // built until the sheet is scrolled to it.
    // シートの中には名前の欄（TextField）の Scrollable もあるので、
    // 保存ボタンもスクロール先もシートの中に絞り、スクロール先は
    // シート本体の ListView（最初の Scrollable）を指す。
    final sheet = find.byType(DraggableScrollableSheet);
    final save = find.descendant(
      of: sheet,
      matching: find.widgetWithText(FilledButton, '保存'),
    );
    await tester.scrollUntilVisible(
      save,
      100,
      scrollable: find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first,
    );
    await _settle(tester);
    await tester.tap(save);
    await _settle(tester);
    expect(find.text('スタンプを編集'), findsNothing);
    final saved = stamps.stamps.singleWhere((s) => s.id == created.id);
    expect(saved.rotation, isTrue);
    expect(saved.pixelMode, isTrue);
    expect(saved.imagePath, oldPath);
    expect(stamps.stamps.length, countBefore);
    expect(tester.takeException(), isNull);
  });
}
