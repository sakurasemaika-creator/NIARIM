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

/// レイヤーウィンドウ上部は固定し、スクロールするのはレイヤー一覧だけ
/// （所有者の依頼、2026-12-18）。窓名の下の2段のボタンは1行にまとめ、
/// 検索欄は虫眼鏡を押したときにその1つ下へ出る。表示・ロック・
/// 不透明度ロック・クリッピングは各レイヤーの行のアイコンで入切し、
/// 上部には不透明度スライダーと合成モードだけ残り、レイヤー名の行は無い。
/// 各行は名前1行＋アイコン群2行目で、プレビューは2行分の高さ。
/// クリッピングのまとまりは左の括弧線と字下げで示す。オニオンスキンの
/// 行は無い（ヘッダーで設定する）。
void main() {
  useTemporaryProjectStorage();

  testWidgets('上部ボタンは1行で、一覧をスクロールしても上部は動かない', (tester) async {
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
        name: 'layer-fixed-header',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 320,
        exportHeight: 180,
      ),
    ))!;
    final sceneId = service.scenesOf(project.id).first.id;
    for (var i = 0; i < 30; i++) {
      service.addLayer(
        projectId: project.id,
        sceneId: sceneId,
        frameIndex: 0,
        type: LayerType.normal,
        name: 'layer-$i',
      );
    }
    final currentId = service.layersOf(project.id, sceneId, 0).first.id;

    await tester.pumpWidget(
      app(
        Scaffold(
          body: DockedPanelScope(
            child: SizedBox(
              width: 262,
              height: 700,
              child: LayerPanel(
                onClose: () {},
                projectId: project.id,
                sceneId: sceneId,
                frameIndex: 0,
                dockedMode: true,
                currentLayerId: currentId,
                onSelectSelectionLayer: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final l10n = await AppLocalizations.delegate.load(const Locale('ja'));
    // 結合・ヘルプ・検索と追加系4つが同じ行（中心の縦位置がそろう）。
    final rowCenters = <double>[
      for (final tooltip in [
        l10n.layerPanelMergeAllVisibleTooltip,
        l10n.layerPanelHelpTooltip,
        l10n.creativePanelSearchTooltip,
        l10n.layerPanelNewLayerButton,
        l10n.layerPanelNewFolderButton,
        l10n.layerPanelAddTooltip,
        l10n.layerPanelImportImageButton,
      ])
        tester.getCenter(find.byTooltip(tooltip)).dy,
    ];
    for (final dy in rowCenters) {
      expect(dy, closeTo(rowCenters.first, 1));
    }
    // 検索欄は最初は出ていない。
    expect(find.byType(TextField), findsNothing);

    final inspector = find.byKey(
      const ValueKey('layerPanelCurrentLayerInspector'),
    );
    final selectionRow = find.byKey(
      const ValueKey('layerPanelSelectionLayer'),
    );
    // 上部は名前・不透明度・合成モードだけ。旧トグルとオニオン行は無い。
    expect(find.byKey(const ValueKey('pcInspectorLayerName')), findsNothing);
    expect(find.byKey(const ValueKey('pcInspectorLayerOpacity')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcInspectorBlendMode')), findsOneWidget);
    for (final key in [
      'pcInspectorLayerVisible',
      'pcInspectorLayerLock',
      'pcInspectorOpacityLock',
      'pcInspectorClipping',
      'pcOnionToggle',
      'pcOnionPrevPlus',
      'pcOnionNextPlus',
      'pcOnionSettings',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    expect(find.text(l10n.onionSkinPrevFrame), findsNothing);
    expect(find.text(l10n.onionSkinNextFrame), findsNothing);

    // 状態アイコンは各行にあり、選んでいないレイヤーも直接入切できる。
    final layers = service.layersOf(project.id, sceneId, 0);
    final other = layers.firstWhere((l) => l.id != currentId);
    for (final prefix in [
      'layerRowVisible',
      'layerRowLock',
      'layerRowOpacityLock',
      'layerRowClipping',
    ]) {
      expect(
        find.byKey(ValueKey('${prefix}_${other.id}')),
        findsOneWidget,
        reason: prefix,
      );
    }
    // 名前は1行目、アイコン群は2行目。プレビューは2行分の高さで、
    // 目のすぐ右にある。
    final nameTop = tester.getTopLeft(find.text(other.name)).dy;
    final lockTop =
        tester.getTopLeft(find.byKey(ValueKey('layerRowLock_${other.id}'))).dy;
    expect(lockTop, greaterThan(nameTop + 10));
    final preview = find.byKey(ValueKey('layer-preview-tap-${other.id}'));
    expect(tester.getSize(preview).height, 44);
    expect(tester.getSize(preview).width, 40);
    final eyeRight =
        tester.getTopRight(find.byKey(ValueKey('layerRowVisible_${other.id}'))).dx;
    expect(tester.getTopLeft(preview).dx - eyeRight, lessThan(20));
    await tester.tap(find.byKey(ValueKey('layerRowLock_${other.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('layerRowOpacityLock_${other.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('layerRowClipping_${other.id}')));
    await tester.pumpAndSettle();
    final changed = service
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.id == other.id);
    expect(changed.isLocked, isTrue);
    expect(changed.opacityLocked, isTrue);
    expect(changed.hasClipping, isTrue);
    // クリッピング中は行の左端に縦線が出る。
    expect(
      find.byKey(ValueKey('layerRowClippingBar_${other.id}')),
      findsOneWidget,
    );
    // クリッピング行は字下げされ、元の行には括弧線の終わりが出る。
    final otherIndex = layers.indexWhere((l) => l.id == other.id);
    final base = layers[otherIndex + 1];
    expect(
      find.byKey(ValueKey('layerRowClippingBase_${base.id}')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text(other.name)).dx,
      greaterThan(tester.getTopLeft(find.text(base.name)).dx),
    );
    // 現在のレイヤーは変わっていない。
    final current = service
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.id == currentId);
    expect(current.isLocked, isFalse);
    expect(current.opacityLocked, isFalse);
    expect(current.hasClipping, isFalse);

    final headerTop = tester.getTopLeft(inspector).dy;
    final selectionTop = tester.getTopLeft(selectionRow).dy;

    // 一覧だけをスクロールする。
    await tester.drag(
      find.byType(ReorderableListView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(inspector).dy, closeTo(headerTop, 0.1));
    expect(tester.getTopLeft(selectionRow).dy, closeTo(selectionTop, 0.1));

    // 虫眼鏡を押すと検索欄がボタンの行の1つ下に出る。
    await tester.tap(find.byTooltip(l10n.creativePanelSearchTooltip));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    expect(
      tester.getTopLeft(field).dy,
      greaterThan(rowCenters.first),
    );
    expect(
      tester.getTopLeft(field).dy,
      lessThan(tester.getTopLeft(inspector).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
