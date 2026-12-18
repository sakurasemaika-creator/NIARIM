import 'helpers/project_storage.dart';

import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart' show LayerType;
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:niarim/widgets/layer_state_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// レイヤーウィンドウ上部は固定し、スクロールするのはレイヤー一覧だけ
/// （所有者の依頼、2026-12-18）。窓名の下の2段のボタンは1行にまとめ、
/// 検索欄は虫眼鏡を押したときにその1つ下へ出る。操作ボタン（ロック・
/// 不透明度ロック・クリッピング・結合・削除・描画内容をクリア・︙）と
/// 不透明度
/// スライダー・合成モードは上部にまとめ（CLIP STUDIO PAINT方式）、
/// 各行には名前・不透明度・合成モードなどの情報だけを書く。名前は
/// 広く見え、プレビューは2行分の高さ。クリッピングは1つ下に掛かり、
/// その下もクリッピングなら大元に掛かる。括弧線は大元までつながり、
/// 一番下のレイヤーではクリッピングボタンはdisabled。オニオンスキンの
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
    // 2行目（選択中レイヤーへの操作）も同じ7列グリッドで、1行目と
    // 列の中心がそろう（ボタンサイズと間隔の統一）。
    final row1CentersX = <double>[
      for (final tooltip in [
        l10n.layerPanelMergeAllVisibleTooltip,
        l10n.layerPanelHelpTooltip,
        l10n.creativePanelSearchTooltip,
        l10n.layerPanelNewLayerButton,
        l10n.layerPanelNewFolderButton,
        l10n.layerPanelAddTooltip,
        l10n.layerPanelImportImageButton,
      ])
        tester.getCenter(find.byTooltip(tooltip)).dx,
    ];
    // PCドックの1行目は7等分で、アイコンの中心間隔が均等。
    for (var i = 1; i < row1CentersX.length; i++) {
      expect(
        row1CentersX[i] - row1CentersX[i - 1],
        closeTo((262 - 12) / 7, 0.5),
        reason: 'PC列$iの間隔',
      );
    }
    final currentIdForRow2 = currentId;
    final row2CentersX = <double>[
      for (final key in [
        'pcInspectorLayerLock',
        'pcInspectorOpacityLock',
        'pcInspectorClipping',
        'canvasLayerMerge_$currentIdForRow2',
        'canvasLayerDelete_$currentIdForRow2',
        'canvasLayerClear_$currentIdForRow2',
        'canvasLayerMenu_$currentIdForRow2',
      ])
        tester.getCenter(find.byKey(ValueKey(key)).first).dx,
    ];
    for (var i = 0; i < 7; i++) {
      expect(row2CentersX[i], closeTo(row1CentersX[i], 1), reason: '列$i');
    }
    // 全統合と下と結合は別の印。
    expect(find.byType(MergeAllLayersIcon), findsOneWidget);
    // 描画内容クリアは「パッと消える」印（フレーム内初期化と共通）。
    expect(
      find.descendant(
        of: find.byKey(ValueKey('canvasLayerClear_$currentIdForRow2')),
        matching: find.byType(ClearDrawingIcon),
      ),
      findsOneWidget,
    );
    expect(find.byType(MergeDownLayerIcon), findsWidgets);
    // 不透明度はアイコン＋スライダー＋パーセントで1行。文字の
    // 「不透明度」は出ない。
    final opacityIconDy = tester.getCenter(find.byIcon(Icons.opacity)).dy;
    final opacitySliderDy = tester
        .getCenter(find.byKey(const ValueKey('pcInspectorLayerOpacity')))
        .dy;
    expect(opacityIconDy, closeTo(opacitySliderDy, 2));
    expect(find.text(l10n.layerPanelOpacityLabel), findsNothing);
    // 検索欄は最初は出ていない。
    expect(find.byType(TextField), findsNothing);

    final inspector = find.byKey(
      const ValueKey('layerPanelCurrentLayerInspector'),
    );
    final selectionRow = find.byKey(const ValueKey('layerPanelSelectionLayer'));
    // 選択レイヤーの行の右には︙メニューではなく「選択範囲をリセット」
    // 「選択範囲を反転」の直接ボタンが並ぶ（PCドック・スマホのPC UI共通、
    // 2026-12-18）。押せる所は行の操作と同じ24px。
    expect(
      find.byKey(const ValueKey('layerPanelSelectionLayerMenu')),
      findsNothing,
    );
    for (final (key, tooltip) in [
      ('selectionLayerReset', l10n.layerPanelSelectionReset),
      ('selectionLayerInvert', l10n.canvasInvertSelectionTooltip),
    ]) {
      final button = find.descendant(
        of: selectionRow,
        matching: find.byKey(ValueKey(key)),
      );
      expect(button, findsOneWidget, reason: key);
      expect(
        find.descendant(of: selectionRow, matching: find.byTooltip(tooltip)),
        findsOneWidget,
        reason: tooltip,
      );
      expect(tester.getSize(button), const Size(24, 24), reason: key);
    }
    expect(
      tester.getRect(find.byKey(const ValueKey('selectionLayerReset'))).right,
      lessThanOrEqualTo(
        tester
                .getRect(find.byKey(const ValueKey('selectionLayerInvert')))
                .left +
            1,
      ),
    );
    // 上部に操作ボタンと不透明度・合成モード。名前の行とオニオン行は無い。
    expect(find.byKey(const ValueKey('pcInspectorLayerName')), findsNothing);
    expect(
      find.byKey(const ValueKey('pcInspectorLayerOpacity')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pcInspectorBlendMode')), findsOneWidget);
    // 表示/非表示の目は各行にあるので上部には無い。
    expect(find.byKey(const ValueKey('pcInspectorLayerVisible')), findsNothing);
    for (final key in [
      'pcInspectorLayerLock',
      'pcInspectorOpacityLock',
      'pcInspectorClipping',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    for (final key in [
      'pcOnionToggle',
      'pcOnionPrevPlus',
      'pcOnionNextPlus',
      'pcOnionSettings',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    expect(find.text(l10n.onionSkinPrevFrame), findsNothing);
    expect(find.text(l10n.onionSkinNextFrame), findsNothing);

    // 各行には操作アイコンが無く、名前が広く見える。2行目は情報
    // （不透明度・合成モード）。
    final layers = service.layersOf(project.id, sceneId, 0);
    final other = layers.firstWhere((l) => l.id != currentId);
    expect(find.byKey(ValueKey('layerRowVisible_${other.id}')), findsOneWidget);
    for (final prefix in [
      'layerRowLock',
      'layerRowOpacityLock',
      'layerRowClipping',
    ]) {
      expect(
        find.byKey(ValueKey('${prefix}_${other.id}')),
        findsNothing,
        reason: prefix,
      );
    }
    const longName = 'とても長いレイヤー名のテストです';
    service.updateLayer(
      projectId: project.id,
      sceneId: sceneId,
      frameIndex: 0,
      layer: other.copyWith(name: longName),
    );
    await tester.pumpAndSettle();
    // 数文字で切れず、名前の欄が右端近くまで広い。
    expect(tester.getSize(find.text(longName)).width, greaterThan(120));
    expect(find.textContaining('100%'), findsWidgets);
    final preview = find.byKey(ValueKey('layer-preview-tap-${other.id}'));
    expect(tester.getSize(preview).height, 44);
    expect(tester.getSize(preview).width, 40);
    final eyeRight = tester
        .getTopRight(find.byKey(ValueKey('layerRowVisible_${other.id}')))
        .dx;
    expect(tester.getTopLeft(preview).dx - eyeRight, lessThan(20));

    // 選択レイヤーの行は、名前・プレビュー・右端まで描くレイヤーの
    // 行と左右の位置がそろう（所有者の依頼、2026-12-18）。
    final selectionPreview = find.byKey(
      const ValueKey('selectionLayerPreview'),
    );
    expect(tester.getSize(selectionPreview), tester.getSize(preview));
    expect(
      tester.getTopLeft(selectionPreview).dx,
      closeTo(tester.getTopLeft(preview).dx, 0.5),
      reason: 'プレビューの左端',
    );
    expect(
      tester.getTopLeft(find.text(l10n.layerPanelSelectionLayerName)).dx,
      closeTo(tester.getTopLeft(find.text(longName)).dx, 0.5),
      reason: '名前の左端',
    );
    final otherRow = find.ancestor(
      of: preview,
      matching: find.byType(ListTile),
    );
    expect(
      tester.getRect(selectionRow).height,
      closeTo(tester.getRect(otherRow).height, 0.5),
      reason: '行の高さ',
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('selectionLayerInvert'))).right,
      closeTo(tester.getRect(otherRow).right - 4, 0.5),
      reason: '右端の余白は通常行の行内余白と同じ',
    );
    // PCドックの並べ替えのつまみは2行目ではなく、行全体の上下中央
    // （所有者の依頼、2026-12-18）。
    expect(
      tester.getCenter(find.byKey(ValueKey('layerRowDrag_${other.id}'))).dy,
      closeTo(tester.getRect(otherRow).center.dy, 0.5),
      reason: 'ドラッグハンドルは行全体の上下中央',
    );
    // 反転の印はしずく（色の反転）ではなく、点線の外側が塗られた形。
    expect(
      find.descendant(
        of: selectionRow,
        matching: find.byType(SelectionInvertIcon),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: selectionRow,
        matching: find.byIcon(Icons.invert_colors_outlined),
      ),
      findsNothing,
    );

    // 切れている状態の印（ロック・不透明度ロック）は薄くしない。
    // 薄いと押せない表示に見える（所有者の指摘、2026-12-18）。
    final lockIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('pcInspectorLayerLock')),
        matching: find.byType(Icon),
      ),
    );
    expect(lockIcon.color!.a, 1);
    final opacityLockIcon = tester.widget<OpacityLockIcon>(
      find.byType(OpacityLockIcon),
    );
    expect(opacityLockIcon.color!.a, 1);

    // 上部のボタンは現在のレイヤーに効く。
    await tester.tap(find.byKey(const ValueKey('pcInspectorLayerLock')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pcInspectorOpacityLock')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pcInspectorClipping')));
    await tester.pumpAndSettle();
    final changed = service
        .layersOf(project.id, sceneId, 0)
        .firstWhere((l) => l.id == currentId);
    expect(changed.isLocked, isTrue);
    expect(changed.opacityLocked, isTrue);
    expect(changed.hasClipping, isTrue);
    // クリッピング中は行の左端に括弧線が出て、元の行で終わる。
    expect(
      find.byKey(ValueKey('layerRowClippingBar_$currentId')),
      findsOneWidget,
    );
    // 行の情報行にクリッピングの印は出さない（括弧線で表す）。
    // 残るのは上部のボタン1つだけ。
    expect(find.byType(ClippingIcon), findsOneWidget);
    final currentIndex = layers.indexWhere((l) => l.id == currentId);
    final base = layers[currentIndex + 1];
    expect(
      find.byKey(ValueKey('layerRowClippingBase_${base.id}')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text(changed.name)).dx,
      greaterThan(tester.getTopLeft(find.text(longName)).dx),
    );

    final headerTop = tester.getTopLeft(inspector).dy;
    final selectionTop = tester.getTopLeft(selectionRow).dy;

    // 一覧だけをスクロールする。
    await tester.drag(find.byType(ReorderableListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(inspector).dy, closeTo(headerTop, 0.1));
    expect(tester.getTopLeft(selectionRow).dy, closeTo(selectionTop, 0.1));

    // 虫眼鏡を押すと検索欄がボタンの行の1つ下に出る。
    await tester.tap(find.byTooltip(l10n.creativePanelSearchTooltip));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    expect(tester.getTopLeft(field).dy, greaterThan(rowCenters.first));
    expect(
      tester.getTopLeft(field).dy,
      lessThan(tester.getTopLeft(inspector).dy),
    );

    // 一番下のレイヤーを選ぶとクリッピングボタンはdisabledで、
    // 押してもクリッピングにならない（元が無いクリッピングは無い）。
    final bottomId = service.layersOf(project.id, sceneId, 0).last.id;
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
                currentLayerId: bottomId,
                onSelectSelectionLayer: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final clipButton = find.byKey(const ValueKey('pcInspectorClipping'));
    expect(
      tester.getSemantics(clipButton).flagsCollection.isEnabled,
      Tristate.isFalse,
    );
    await tester.tap(clipButton);
    await tester.pumpAndSettle();
    expect(
      service
          .layersOf(project.id, sceneId, 0)
          .firstWhere((l) => l.id == bottomId)
          .hasClipping,
      isFalse,
    );
    expect(tester.takeException(), isNull);

    // スマホの浮かぶパネル（幅280）も、閉じる×を入れた8等分で
    // アイコンの中心間隔が均等（以前は追加系だけ約20px間隔だった）。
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
              currentLayerId: currentId,
              onSelectSelectionLayer: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final phoneCenters = <Offset>[
      for (final tooltip in [
        l10n.layerPanelMergeAllVisibleTooltip,
        l10n.layerPanelHelpTooltip,
        l10n.creativePanelSearchTooltip,
        l10n.layerPanelNewLayerButton,
        l10n.layerPanelNewFolderButton,
        l10n.layerPanelAddTooltip,
        l10n.layerPanelImportImageButton,
        l10n.commonClose,
      ])
        tester.getCenter(find.byTooltip(tooltip)),
    ];
    for (var i = 1; i < phoneCenters.length; i++) {
      expect(
        phoneCenters[i].dx - phoneCenters[i - 1].dx,
        closeTo((280 - 8) / 8, 0.5),
        reason: 'スマホ列$iの間隔',
      );
      expect(phoneCenters[i].dy, closeTo(phoneCenters.first.dy, 1));
    }
    expect(tester.takeException(), isNull);
  });
}
