import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/engine/undo_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

/// レイヤーパネルの「レイヤーを追加」のシートと、表示範囲のダイアログ。
///
/// * 追加のシートは項目（通常・共通・フォルダ・線画・自動塗り）を
///   スクロールしない列で並べていた。シートは画面の高さの9/16までしか
///   取らないので、低い画面（360x440）では列がはみ出し、下の項目
///   （自動塗り等）が縞模様で潰れて選べなかった。
/// * 表示範囲のダイアログ（共通レイヤーの追加・範囲の変更）は、開始・終了の
///   入力欄の`TextEditingController`を`showDialog(...).then()`で破棄していた。
///   `then`はダイアログを閉じた直後（閉じる動きの最中、欄がまだ画面にある
///   うち）に走るので、閉じる間に欄が作り直されると破棄済みの部品を使う。
void main() {
  useTemporaryProjectStorage();
  late List<SingleChildWidget> providers;

  Future<void> boot(WidgetTester tester, Size view) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'language': 'ja',
    });
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    providers = (await tester.runAsync(buildAppProviders))!;
  }

  Widget app(Widget home) => MultiProvider(
    providers: providers,
    child: Builder(
      builder: (context) => MaterialApp(
        theme: context.watch<ThemeService>().themeData,
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );

  /// 作品を1つ作り、レイヤーパネルを左上に載せる。
  Future<(ProjectService, String)> showPanel(
    WidgetTester tester, {
    double width = 300,
    double height = 380,
    bool docked = false,
  }) async {
    await tester.pumpWidget(app(const Scaffold(body: SizedBox.shrink())));
    final projects = tester
        .element(find.byType(Scaffold))
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'layers',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    final sceneId = projects.scenesOf(project.id).first.id;
    final layer = projects
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.type == model.LayerType.normal);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: height,
              child: LayerPanel(
                onClose: () {},
                dockedMode: docked,
                projectId: project.id,
                sceneId: sceneId,
                frameIndex: 0,
                currentLayerId: layer.id,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (projects, project.id);
  }

  testWidgets('the short dock can scroll to its layer selection controls', (
    tester,
  ) async {
    await boot(tester, const Size(1280, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final (projects, projectId) = await showPanel(
      tester,
      width: 220,
      height: 135,
      docked: true,
    );
    final panel = find.byType(LayerPanel);
    final context = tester.element(panel);
    final l10n = AppLocalizations.of(context)!;
    final sceneId = projects.scenesOf(projectId).first.id;
    final layer = projects.layersOf(projectId, sceneId, 0).single;
    final preview = find.byKey(ValueKey('layer-preview-tap-${layer.id}'));
    // 上部固定部とレイヤー一覧の2つのスクロールがある。一覧側を使う。
    final scrollable = find
        .descendant(of: panel, matching: find.byType(Scrollable))
        .last;
    await tester.scrollUntilVisible(preview, 55, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.longPress(preview);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final hide = find.byTooltip(l10n.layerPanelHideSelectedTooltip);
    await tester.scrollUntilVisible(hide, 55, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(hide.hitTestable(), findsOneWidget);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(projects.layersOf(projectId, sceneId, 0).single.isVisible, isFalse);

    final clear = find.text(l10n.layerPanelDeselectAll);
    await tester.scrollUntilVisible(clear, -55, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(clear.hitTestable(), findsOneWidget);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(clear, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('layer menu moves a drawing into a folder and back to root', (
    tester,
  ) async {
    await boot(tester, const Size(1280, 800));
    final (projects, projectId) = await showPanel(tester);
    final panel = find.byType(LayerPanel);
    final l10n = AppLocalizations.of(tester.element(panel))!;
    final sceneId = projects.scenesOf(projectId).first.id;
    final original = projects.layersOf(projectId, sceneId, 0).single;
    await tester.tap(find.byTooltip(l10n.layerPanelNewFolderButton));
    await tester.pumpAndSettle();
    final folder = projects
        .layersOf(projectId, sceneId, 0)
        .singleWhere((layer) => layer.type == model.LayerType.folder);
    await tester.tap(find.text(folder.name));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.layerPanelNewLayerButton));
    await tester.pumpAndSettle();
    expect(
      projects
          .layersOf(projectId, sceneId, 0)
          .any(
            (layer) =>
                layer.type == model.LayerType.normal &&
                layer.parentFolderId == folder.id,
          ),
      isTrue,
    );

    Future<void> move(String target) async {
      await tester.tap(find.byKey(ValueKey('canvasLayerMenu_${original.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.folderMoveToTitle));
      await tester.pumpAndSettle();
      final picker = find.byType(SimpleDialog);
      await tester.tap(
        find.descendant(of: picker, matching: find.text(target)),
      );
      await tester.pumpAndSettle();
    }

    model.Layer current() => projects
        .layersOf(projectId, sceneId, 0)
        .singleWhere((layer) => layer.id == original.id);
    await move(folder.name);
    expect(current().parentFolderId, folder.id);
    final row = find.byKey(ValueKey('canvasLayerMenu_${original.id}'));
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    await move(l10n.projectListFolderRootOption);
    expect(current().parentFolderId, isNull);
    final undo = tester.element(panel).read<UndoManager>();
    undo.undo(projectId: projectId);
    await tester.pumpAndSettle();
    expect(current().parentFolderId, folder.id);

    var savedToDisk = false;
    final saving = projects
        .saveProject(projectId)
        .then((_) => savedToDisk = true);
    for (var attempt = 0; attempt < 30 && !savedToDisk; attempt++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 100));
    }
    expect(savedToDisk, isTrue);
    await saving;
    final saved = (await tester.runAsync(() async {
      final root = await NiaproSerializer.projectsBasePath();
      return NiaproSerializer.load('$root/$projectId/$projectId.niapro');
    }))!;
    expect(
      saved.scenes.first.frames.first.layers
          .singleWhere((layer) => layer.id == original.id)
          .parentFolderId,
      folder.id,
    );
    final copy = projects.duplicateScene(projectId, sceneId)!;
    final copyLayers = copy.frames.first.layers;
    expect(
      copyLayers
          .singleWhere((layer) => layer.name == original.name)
          .parentFolderId,
      copyLayers
          .singleWhere((layer) => layer.type == model.LayerType.folder)
          .id,
    );
    expect(
      projects.moveLayerToFolder(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: 0,
        layerId: folder.id,
        folderId: folder.id,
      ),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  for (final (label, view, scale) in const [
    ('360x440', Size(360, 440), 1.0),
    ('640x360 (landscape)', Size(640, 360), 1.0),
    ('360x640 text x2', Size(360, 640), 2.0),
  ]) {
    testWidgets('$label: every entry of the add-layer sheet can be reached '
        'and chosen (the sheet scrolls instead of overflowing)', (
      tester,
    ) async {
      await boot(tester, view);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (projects, projectId) = await showPanel(tester);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(LayerPanel)),
      )!;
      final sceneId = projects.scenesOf(projectId).first.id;
      int count(model.LayerType type) => projects
          .layersOf(projectId, sceneId, 0)
          .where((l) => l.type == type)
          .length;
      // 自動塗りはパーツ選択シートが開く。組み込み設定があるとパーツ一覧に
      // なるため、設定をすべて外して「パーツなしで追加」が出る状態にする。
      final presets = tester
          .element(find.byType(LayerPanel))
          .read<AutofillPresetService>();
      for (final preset in presets.presets.toList()) {
        await tester.runAsync(() => presets.removePreset(preset.id));
      }
      final before = count(model.LayerType.autoFill);

      await tester.tap(find.byIcon(Icons.library_add).first);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      final overflow = tester.takeException();
      expect(
        overflow,
        isNull,
        reason: 'the add-layer sheet overflowed: $overflow',
      );

      // 一番下の「自動塗り」まで動かして押せる。
      final last = find.descendant(
        of: sheet,
        matching: find.text(l10n.layerPanelMenuAutofillLayer),
      );
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      final sheetRect = tester.getRect(sheet);
      final lastRect = tester.getRect(last);
      expect(
        sheetRect.top <= lastRect.top && lastRect.bottom <= sheetRect.bottom,
        isTrue,
        reason:
            'the last entry $lastRect is not inside the sheet $sheetRect '
            'after scrolling',
      );
      expect(last.hitTestable(), findsOneWidget);
      await tester.tap(last);
      await tester.pumpAndSettle();
      // パーツ選択シートで「パーツなしで追加」を選ぶと自動塗りレイヤーが増える。
      await tester.tap(find.byKey(const ValueKey('autofillPartPickerNoPart')));
      await tester.pumpAndSettle();
      expect(count(model.LayerType.autoFill), before + 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('range dialog: the start/end fields keep a live controller '
      'while the dialog is closing', (tester) async {
    await boot(tester, const Size(360, 780));
    await showPanel(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(LayerPanel)))!;
    // 共通レイヤーを追加すると、まず表示範囲のダイアログが開く。
    await tester.tap(find.byIcon(Icons.library_add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.layerPanelMenuCommonLayer));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2');
    await tester.pump();

    await tester.tap(find.text(l10n.commonCancel));
    // 閉じる動きの最中（欄はまだ画面にある）。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields, isNotEmpty, reason: 'the dialog is still closing');
    final disposed = <String>[];
    for (final field in fields) {
      try {
        ChangeNotifier.debugAssertNotDisposed(field.controller!);
      } on FlutterError catch (error) {
        disposed.add('${field.decoration?.labelText}: ${error.message}');
      }
    }
    expect(
      disposed,
      isEmpty,
      reason:
          'a field still on screen uses a disposed controller:\n'
          '${disposed.join('\n')}',
    );
    // 閉じる間に欄が作り直されても（画面の大きさが変わる等）落ちない。
    tester.view.physicalSize = const Size(360, 760);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('duplicate common layers retain numbered names, range and ink', (
    tester,
  ) async {
    await boot(tester, const Size(640, 780));
    final (projects, projectId) = await showPanel(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(LayerPanel)))!;
    final sceneId = projects.scenesOf(projectId).single.id;
    final source = projects.addLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: 0,
      type: model.LayerType.common,
      name: 'Ink',
    );
    projects.updateLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: 0,
      layer: source.copyWith(
        rangeMode: model.LayerRangeMode.frameRange,
        rangeStart: 1,
        rangeEnd: 4,
      ),
    );
    final tiles = projects.tileManagerOf(projectId);
    final sourceKey = projects.tileKeyFor(projectId, sceneId, 0, source.id);
    const rgba = [255, 0, 0, 255];
    tiles.getOrCreateTile(sourceKey, 0, 0).setRange(0, 4, rgba);
    tiles.markDirty(sourceKey, 0, 0);
    await tester.pumpAndSettle();

    Future<model.Layer> duplicate(model.Layer layer, String name) async {
      await tester.tap(find.byKey(ValueKey('canvasLayerMenu_${layer.id}')));
      await tester.pumpAndSettle();
      final action = find.text(l10n.themeDuplicateAction);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      // The common layer's duplicate asks whether it is for this frame
      // only (judgement card J1); left clear, it is a common layer again.
      await tester.tap(find.byKey(const ValueKey('commonDuplicateConfirm')));
      await tester.pumpAndSettle();
      final copy = projects
          .layersOf(projectId, sceneId, 0)
          .singleWhere((item) => item.name == name);
      expect(
        (copy.rangeMode, copy.rangeStart, copy.rangeEnd),
        (model.LayerRangeMode.frameRange, 1, 4),
      );
      final key = projects.tileKeyFor(projectId, sceneId, 0, copy.id);
      expect(tiles.getTile(key, 0, 0)?.take(4), rgba);
      return copy;
    }

    final copy = await duplicate(source, 'Ink (コピー)');
    await duplicate(copy, 'Ink (コピー 2)');
    expect(tester.takeException(), isNull);
  });

  testWidgets('common layer creation rejects invalid frame numbers', (
    tester,
  ) async {
    await boot(tester, const Size(360, 780));
    final (projects, projectId) = await showPanel(tester);
    final sceneId = projects.scenesOf(projectId).single.id;
    final l10n = AppLocalizations.of(tester.element(find.byType(LayerPanel)))!;
    await tester.tap(find.byIcon(Icons.library_add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.layerPanelMenuCommonLayer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.layerPanelRangeFrameRangeLabel));
    await tester.pumpAndSettle();

    final create = find.widgetWithText(FilledButton, l10n.commonCreate);
    final start = find.widgetWithText(
      TextField,
      l10n.layerPanelRangeStartFrameLabel,
    );
    final end = find.widgetWithText(
      TextField,
      l10n.layerPanelRangeEndFrameLabel,
    );
    for (final (first, last) in [
      ('0', '3'),
      ('2', '13'),
      ('', '5'),
      ('9', '3'),
    ]) {
      await tester.enterText(start, first);
      await tester.enterText(end, last);
      await tester.pump();
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      expect(
        find.text(
          first == '9'
              ? l10n.layerPanelRangeOrderError
              : l10n.layerPanelRangeNumberError(12),
        ),
        findsOneWidget,
      );
      expect(
        projects
            .layersOf(projectId, sceneId, 0)
            .where((layer) => layer.type == model.LayerType.common),
        isEmpty,
      );
    }

    await tester.enterText(start, '3');
    await tester.pump();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    final layer = projects
        .scenesOf(projectId)
        .single
        .frames
        .first
        .layers
        .singleWhere((layer) => layer.type == model.LayerType.common);
    expect(
      (layer.rangeMode, layer.rangeStart, layer.rangeEnd),
      (model.LayerRangeMode.frameRange, 3, 3),
    );
  });
}
