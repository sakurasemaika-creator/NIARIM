// キャンバス監査（2026-12-07）の項目1・6・18の直しを確認する。
// 項目1：スタンプ／トーン／ブラシ一覧のお気に入り星の当たり判定は 48×48。
// 項目18：スタンプ／トーン一覧の並べ替えハンドルの当たり判定は 48×48。
// 項目6：スタンプ編集シートで「画像を変更」しても、同じシートで変えた
// 設定（回転・不透明度・密度・散布・ピクセルモード）は保存まで残り、
// 画像の差し替えも保存時に行われる（トーンと同じ形）。
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/brush_panel.dart';
import 'package:niarim/screens/canvas/widgets/stamp_panel.dart';
import 'package:niarim/screens/canvas/widgets/tone_panel.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

// 1×1 の RGBA PNG。copyCreativeImageAsPng は既に正規化された PNG を
// そのまま通すので、デコードなしで取り込める。
final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// 選んだ画像の代わりに [path] を返す FilePicker。
class _FakeFilePicker extends FilePicker with MockPlatformInterfaceMixin {
  _FakeFilePicker(this._path);

  final String? _path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final path = _path;
    if (path == null) return null;
    return FilePickerResult([
      PlatformFile(path: path, name: path.split('/').last, size: 0),
    ]);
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
      stamps.updateStamp(
        created.copyWith(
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

  testWidgets(
    'changing the stamp image in the edit sheet keeps draft settings until save',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final stamps = StampService();
      final tones = ToneService();
      final brushes = BrushService();
      addTearDown(stamps.dispose);
      addTearDown(tones.dispose);
      addTearDown(brushes.dispose);
      await tester.runAsync(stamps.init);
      await tester.runAsync(brushes.init);
      final dir = await Directory.systemTemp.createTemp(
        'niarim-stamp-sheet-test-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final first = File('${dir.path}/first.png')..writeAsBytesSync(_tinyPng);
      final second = File('${dir.path}/second.png')..writeAsBytesSync(_tinyPng);
      final created = (await tester.runAsync(
        () => stamps.createStampFromImage(first.path, name: 'テストスタンプ'),
      ))!;
      stamps.reorderStamp(stamps.stamps.length - 1, 0);
      FilePicker? previousPicker;
      try {
        previousPicker = FilePicker.platform;
      } on Error {
        previousPicker = null;
      }
      FilePicker.platform = _FakeFilePicker(second.path);
      addTearDown(() {
        if (previousPicker != null) {
          FilePicker.platform = previousPicker;
        }
      });

      await tester.pumpWidget(
        appFor(
          stamps: stamps,
          tones: tones,
          brushes: brushes,
          panel: StampPanel(onClose: () {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.text('テストスタンプ'));
      await tester.pumpAndSettle();
      expect(find.text('スタンプを編集'), findsOneWidget);

      final rotation = find.widgetWithText(SwitchListTile, '回転');
      await tester.tap(rotation);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rotation).value, isTrue);
      final pixelMode = find.widgetWithText(SwitchListTile, 'ドット絵モード');
      await tester.tap(pixelMode);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(pixelMode).value, isTrue);

      // 画像を選んでも、保存するまで一覧も設定も変わらない。
      final countBefore = stamps.stamps.length;
      final oldPath = stamps.stamps
          .singleWhere((s) => s.id == created.id)
          .imagePath;
      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'スタンプ画像を変更'),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'スタンプ画像を変更'));
      await tester.pumpAndSettle();
      expect(find.text('second.png'), findsOneWidget);
      expect(find.text('スタンプを編集'), findsOneWidget);
      expect(stamps.stamps.length, countBefore);
      expect(
        stamps.stamps.singleWhere((s) => s.id == created.id).imagePath,
        oldPath,
      );

      // 保存すると、同じ ID のまま設定が残り、画像だけ差し替わる。
      await tester.ensureVisible(find.widgetWithText(FilledButton, '保存'));
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.text('スタンプを編集'), findsNothing);
      final saved = stamps.stamps.singleWhere((s) => s.id == created.id);
      expect(saved.rotation, isTrue);
      expect(saved.pixelMode, isTrue);
      expect(saved.imagePath, isNot(oldPath));
      expect(stamps.stamps.length, countBefore);
      expect(tester.takeException(), isNull);
    },
  );
}
