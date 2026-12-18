import 'helpers/project_storage.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart' show LayerType;
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// レイヤーパネル上部の4ボタン（新規レイヤー・新規フォルダ・追加・画像読込）が
/// **1文字ずつ縦に折り返さない**ことを検証する。
///
/// 4つをExpandedで等分するため、標準的な端末幅（360dp、パネルは約250dp）では
/// 1ボタンあたり約60dpしかない。日本語ラベルはそのままだと1文字ずつ改行され、
/// 6行の縦棒のような塊になって読めなくなる（`build/dialog-screenshots/`の
/// レイヤーパネルを目視して発覚。既存の
/// `build/visual-reaudit/canvas-panels/03_layer_panel.png`にも同じ状態が
/// 写っていたが気付かれていなかった）。
void main() {
  useTemporaryProjectStorage();

  test(
    'default layer names separate the number in English, Spanish and French',
    () async {
      for (final (language, expected) in [
        ('en', 'Layer 1'),
        ('es', 'Capa 1'),
        ('fr', 'Calque 1'),
      ]) {
        final l10n = await AppLocalizations.delegate.load(Locale(language));
        expect(l10n.layerPanelDefaultLayerName(1), expected);
      }
    },
  );
  testWidgets('レイヤーパネル上部のボタンラベルが1行に収まる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = (await tester.runAsync(buildAppProviders))!;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SizedBox()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final service = tester
        .element(find.byType(Scaffold))
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => service.createProject(
        name: 'layer-panel-row',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    final sceneId = service.scenesOf(project.id).first.id;

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              // 実機でパネルが開く幅に近い250dpで載せる。
              body: SizedBox(
                width: 250,
                height: 700,
                child: LayerPanel(
                  onClose: () {},
                  projectId: project.id,
                  sceneId: sceneId,
                  frameIndex: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final l10n = await AppLocalizations.delegate.load(const Locale('ja'));
    var checked = 0;
    for (final label in [
      l10n.layerPanelNewLayerButton,
      l10n.layerPanelNewFolderButton,
      l10n.layerPanelAddTooltip,
      l10n.layerPanelImportImageButton,
    ]) {
      // 名前が全部1行に入らない幅では、どのボタンもアイコンだけになり、名前は
      // 吹き出しと読み上げで伝える（DISC148、所有者の判断3）。
      final finder = find.text(label);
      if (finder.evaluate().isEmpty) {
        if (find.byTooltip(label).evaluate().isNotEmpty) checked++;
        continue;
      }
      checked++;
      final size = tester.getSize(finder.first);
      // fontSize 11 なので1行なら高さは20px程度。2行以上になっていれば
      // （まして1文字ずつ縦に並んでいれば）ここで確実に落ちる。
      expect(
        size.height,
        lessThan(26),
        reason:
            '"$label" が${size.height.toStringAsFixed(0)}pxの高さになっている'
            '（折り返している）',
      );
    }
    expect(checked, 4, reason: '4つのボタン（名前かアイコン）が見つからない');

    // レイヤー名も同じ理由で縦積みになっていた（既定名「レイヤー1」が
    // 1文字ずつ4行に積まれ、行の高さが3倍になっていた）。ListTileの
    // leading/trailingに幅を取られて名前へ約30dpしか残らないのが原因。
    // 余白を詰めたうえで1行に省略する形にしてある。
    final layerName = l10n.layerPanelDefaultLayerName(1);
    final nameFinder = find.text(layerName);
    expect(nameFinder, findsOneWidget, reason: 'レイヤー名が見つからない');
    final nameSize = tester.getSize(nameFinder);
    expect(
      nameSize.height,
      lessThan(26),
      reason:
          'レイヤー名が${nameSize.height.toStringAsFixed(0)}pxの高さになっている'
          '（縦に折り返している）',
    );
    // 省略記号だらけにならず、名前が読める幅を確保できていること。
    expect(
      nameSize.width,
      greaterThan(40),
      reason:
          'レイヤー名の表示幅が${nameSize.width.toStringAsFixed(0)}pxしかない'
          '（アイコン群に押し出されて名前がほぼ省略記号になる）',
    );

    // 行の操作の押せる所は40×40以上（以前は22×40で、指では隣を押した）。
    // 名前の欄を残すため、幅250の行では結合・削除を三点のメニューへ移し、
    // 広い行（タブレットの浮かぶパネル等）では行に並べる。
    final layerId = service.layersOf(project.id, sceneId, 0).first.id;
    Size sizeOf(Finder finder) => tester.getSize(finder);
    for (final target in [
      find.byKey(ValueKey('canvasLayerMenu_$layerId')),
      find
          .ancestor(
            of: find.byIcon(Icons.visibility),
            matching: find.byType(GestureDetector),
          )
          .first,
      find.byType(ReorderableDragStartListener).first,
    ]) {
      final size = sizeOf(target);
      expect(size.width, greaterThanOrEqualTo(40), reason: '$target');
      expect(size.height, greaterThanOrEqualTo(40), reason: '$target');
    }
    expect(find.byKey(ValueKey('canvasLayerMerge_$layerId')), findsNothing);
    expect(find.byKey(ValueKey('canvasLayerDelete_$layerId')), findsNothing);

    tester.view.physicalSize = const Size(1500, 2280);
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SizedBox(
                width: 420,
                height: 700,
                child: LayerPanel(
                  onClose: () {},
                  projectId: project.id,
                  sceneId: sceneId,
                  frameIndex: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      'canvasLayerMerge_$layerId',
      'canvasLayerDelete_$layerId',
    ]) {
      final size = sizeOf(find.byKey(ValueKey(key)));
      expect(size.width, greaterThanOrEqualTo(40), reason: key);
      expect(size.height, greaterThanOrEqualTo(40), reason: key);
    }

    // PC dock: the same layer actions use compact desktop targets instead of
    // inheriting the larger phone hit areas.
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: DockedPanelScope(
                child: SizedBox(
                  width: 420,
                  height: 700,
                  child: LayerPanel(
                    onClose: () {},
                    projectId: project.id,
                    sceneId: sceneId,
                    frameIndex: 0,
                    dockedMode: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pcMenu = find.byKey(ValueKey('canvasLayerMenu_$layerId'));
    expect(pcMenu, findsOneWidget);
    // 上部の三点は1行目と同じ7列グリッドの1列ぶん（幅420・左右余白
    // 6ずつで (420-12)/7）、高さは26。
    expect(sizeOf(pcMenu).width, closeTo((420 - 12) / 7, 0.1));
    expect(sizeOf(pcMenu).height, closeTo(26, 0.1));
    expect(tester.takeException(), isNull);
  });

  // 行が狭く、結合・削除を行に置かないときは、その行の三点のメニューの
  // 始め（名前の変更・複製の下）から同じように結合・削除できる。
  testWidgets('narrow rows merge and delete from the row menu', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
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
    await tester.pumpWidget(app(const Scaffold(body: SizedBox())));
    await tester.pumpAndSettle();
    final service = tester
        .element(find.byType(Scaffold))
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => service.createProject(
        name: 'layer-row-menu',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    final sceneId = service.scenesOf(project.id).first.id;
    final top = service.addLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      type: LayerType.normal,
      name: 'top',
    );
    int count() => service.layersOf(project.id, sceneId, 0).length;
    final before = count();
    await tester.pumpWidget(
      app(
        Scaffold(
          body: SizedBox(
            width: 280,
            height: 700,
            child: LayerPanel(
              onClose: () {},
              projectId: project.id,
              sceneId: sceneId,
              frameIndex: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('canvasLayerMerge_${top.id}')), findsNothing);
    await tester.tap(find.byKey(ValueKey('canvasLayerMenu_${top.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('layerOptionsDelete')), findsOneWidget);
    final merge = find.byKey(const ValueKey('layerOptionsMergeDown'));
    expect(merge.hitTestable(), findsOneWidget);
    await tester.tap(merge);
    // 結合は画素を本当に合成する（偽の時計では進まない）。
    for (var i = 0; i < 20 && count() == before; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(count(), before - 1);
    expect(tester.takeException(), isNull);
  });
}
