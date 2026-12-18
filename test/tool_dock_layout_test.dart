import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/canvas_dock_panel.dart';
import 'package:niarim/models/workspace_preset.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 左ドック（ツールオプションドック）はツールごとに配置を保存・復元し、
/// 右ドックはユーザー共通の1設定のまま変えない（所有者の依頼、2026-12-18）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SettingsService> restart() async {
    final settings = SettingsService();
    await settings.init();
    return settings;
  }

  test('fill panel is in the default tool dock order', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await restart();
    final left = settings.toolOptionDockOrder;
    expect(left, contains(CanvasDockPanel.fill));
    expect(left, isNot(contains(CanvasDockPanel.bucket)));
    expect(settings.rightDockOrder, isNot(contains(CanvasDockPanel.fill)));
  });

  test('default layout per tool is the task-based window set', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await restart();

    final expected = <String, Set<CanvasDockPanel>>{
      'pen': {
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      },
      'eraser': {CanvasDockPanel.eraser},
      'bucket': {CanvasDockPanel.fill, CanvasDockPanel.colorPicker},
      'lasso': {CanvasDockPanel.fill, CanvasDockPanel.colorPicker},
      'eyedropper': {CanvasDockPanel.colorPicker},
      'selectRect': {CanvasDockPanel.selection},
      'selectLasso': {CanvasDockPanel.selection},
      'selectMagicWand': {CanvasDockPanel.selection},
      'move': {CanvasDockPanel.transform},
      'meshTransform': {CanvasDockPanel.transform},
      'finger': {CanvasDockPanel.blur},
      'blur': {CanvasDockPanel.blur},
      'mosaic': {CanvasDockPanel.blur},
      'shape': {CanvasDockPanel.shape, CanvasDockPanel.colorPicker},
      'text': {CanvasDockPanel.text},
      'ruler': {
        CanvasDockPanel.ruler,
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      },
      'filter': {CanvasDockPanel.filter},
      'colorAdjust': {CanvasDockPanel.colorAdjust},
    };
    for (final entry in expected.entries) {
      final layout = settings.leftDockLayoutForTool(entry.key);
      expect(layout.visible, entry.value, reason: entry.key);
      // 表示窓は並びの先頭に構成順で置かれる。
      expect(
        layout.order.take(entry.value.length).toSet(),
        entry.value,
        reason: entry.key,
      );
    }
    // カラーは色を使うツールだけ。消しゴム等には出ない。
    for (final tool in [
      'eraser',
      'selectRect',
      'move',
      'finger',
      'text',
      'filter',
      'colorAdjust',
    ]) {
      expect(
        settings.leftDockLayoutForTool(tool).visible,
        isNot(contains(CanvasDockPanel.colorPicker)),
        reason: tool,
      );
    }
    final pen = settings.leftDockLayoutForTool('pen');
    expect(pen.order.take(3), [
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.brushParams,
    ]);
    expect(pen.width, isNull);
  });

  test(
    'existing left order and visibility are the basis, not reordered',
    () async {
      SharedPreferences.setMockInitialValues({
        'tool_option_dock_order': ['colorPicker', 'penSubTool'],
        'right_dock_order': ['layer', 'canvasPreview', 'reference'],
        'default_docked_panels': ['colorPicker', 'layer'],
      });
      final settings = await restart();
      final pen = settings.leftDockLayoutForTool('pen');
      // カラーピッカーがペンの上という既存の並びを保ち、主パネルだけ表示を足す。
      expect(pen.order.take(3), [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      ]);
      expect(pen.visible, {
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      });
      final bucket = settings.leftDockLayoutForTool('bucket');
      expect(bucket.order.first, CanvasDockPanel.fill);
      expect(bucket.visible, isNot(contains(CanvasDockPanel.penSubTool)));
    },
  );

  test(
    'orders saved before the bucket panel still gain it on the left',
    () async {
      SharedPreferences.setMockInitialValues({
        'tool_option_dock_order': [
          'penSubTool',
          'colorPicker',
          'onionSkin',
          'ruler',
          'filter',
          'quickTool',
          'colorAdjust',
        ],
        'right_dock_order': ['canvasPreview', 'layer', 'reference'],
        'default_docked_panels': [
          'penSubTool',
          'colorPicker',
          'canvasPreview',
          'layer',
        ],
      });
      final settings = await restart();
      expect(settings.toolOptionDockOrder, contains(CanvasDockPanel.fill));
      expect(settings.rightDockOrder, isNot(contains(CanvasDockPanel.fill)));
      final bucket = settings.leftDockLayoutForTool('bucket');
      expect(bucket.order.first, CanvasDockPanel.fill);
      expect(bucket.visible, contains(CanvasDockPanel.fill));
      expect(bucket.visible, isNot(contains(CanvasDockPanel.penSubTool)));
    },
  );

  test(
    'layouts saved before the brush params window gain it visible, '
    'but a saved hidden state is respected',
    () async {
      SharedPreferences.setMockInitialValues({
        'tool_dock_layouts':
            '{"pen":{"order":["colorPicker","penSubTool"],'
            '"visible":["colorPicker","penSubTool"],"width":null}}',
      });
      final settings = await restart();
      final pen = settings.leftDockLayoutForTool('pen');
      expect(pen.order.take(3), [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
      ]);
      expect(pen.visible, contains(CanvasDockPanel.brushParams));

      // 窓化後に隠した保存（並びに残っている）は表示に戻さない。
      await settings.saveToolDockLayout(
        'pen',
        ToolDockLayout(
          order: pen.order,
          visible: {CanvasDockPanel.colorPicker, CanvasDockPanel.penSubTool},
        ),
      );
      expect(
        settings.leftDockLayoutForTool('pen').visible,
        isNot(contains(CanvasDockPanel.brushParams)),
      );
    },
  );

  test('saved layouts are restored per tool after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await restart();
    final penOrder = [
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.brushParams,
      CanvasDockPanel.fill,
      CanvasDockPanel.onionSkin,
      CanvasDockPanel.ruler,
      CanvasDockPanel.filter,
      CanvasDockPanel.quickTool,
      CanvasDockPanel.colorAdjust,
    ];
    await first.saveToolDockLayout(
      'pen',
      ToolDockLayout(
        order: penOrder,
        visible: {CanvasDockPanel.colorPicker},
        width: 320,
      ),
    );
    await first.saveToolDockLayout(
      'bucket',
      ToolDockLayout(
        order: first.leftDockLayoutForTool('bucket').order,
        visible: {CanvasDockPanel.fill, CanvasDockPanel.ruler},
        width: 260,
      ),
    );

    final again = await restart();
    final pen = again.leftDockLayoutForTool('pen');
    // 新しく増えた窓は末尾へ非表示で補われる。
    expect(pen.order.take(penOrder.length), penOrder);
    expect(pen.visible, {CanvasDockPanel.colorPicker});
    expect(pen.width, 320);
    final bucket = again.leftDockLayoutForTool('bucket');
    expect(bucket.visible, {CanvasDockPanel.fill, CanvasDockPanel.ruler});
    expect(bucket.width, 260);
    // 保存していないツールは既定生成のまま。
    expect(
      again.leftDockLayoutForTool('ruler').order.first,
      CanvasDockPanel.ruler,
    );
  });

  test(
    'saving normalizes legacy panels, duplicates, right panels and width',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await restart();
      await settings.saveToolDockLayout(
        'pen',
        const ToolDockLayout(
          order: [
            CanvasDockPanel.brush,
            CanvasDockPanel.brush,
            CanvasDockPanel.layer,
            CanvasDockPanel.ruler,
          ],
          visible: {CanvasDockPanel.brush, CanvasDockPanel.layer},
          width: 999,
        ),
      );
      final stored = settings.toolDockLayoutsJson['pen']!;
      expect(stored['order'], ['penSubTool', 'ruler']);
      expect(stored['visible'], ['penSubTool']);
      expect(stored['width'], 480.0);
      // 読み出しでは現在左にある残りのパネルが末尾へ補われる。
      final layout = settings.leftDockLayoutForTool('pen');
      // 太さ・不透明度の窓は窓化前の保存としてペン窓の下に表示で補われる。
      expect(layout.order.take(3), [
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.brushParams,
        CanvasDockPanel.ruler,
      ]);
      expect(layout.visible, contains(CanvasDockPanel.brushParams));
      expect(layout.order, contains(CanvasDockPanel.fill));
      expect(layout.order, isNot(contains(CanvasDockPanel.layer)));
    },
  );

  test('broken saved JSON is ignored and defaults are generated', () async {
    SharedPreferences.setMockInitialValues({
      'tool_dock_layouts': '{broken json',
    });
    final settings = await restart();
    expect(settings.toolDockLayouts, isEmpty);
    expect(
      settings.leftDockLayoutForTool('bucket').order.first,
      CanvasDockPanel.fill,
    );
  });

  test('malformed layout entries are tolerated field by field', () async {
    SharedPreferences.setMockInitialValues({
      'tool_dock_layouts': jsonEncode({
        'pen': {
          'order': 'not a list',
          'visible': [123, 'ruler', 'unknownPanel'],
          'width': 'wide',
        },
        'bucket': 42,
      }),
    });
    final settings = await restart();
    final pen = settings.leftDockLayoutForTool('pen');
    expect(pen.visible, contains(CanvasDockPanel.ruler));
    expect(pen.width, isNull);
    // 配置でない値は保存なしとして既定生成になる。
    expect(
      settings.leftDockLayoutForTool('bucket').order.first,
      CanvasDockPanel.fill,
    );
  });

  test('moving a panel right makes it common to every tool', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await restart();
    await first.moveDesktopDockPanelForTool(
      'pen',
      CanvasDockPanel.colorPicker,
      toRight: true,
      before: CanvasDockPanel.layer,
    );
    expect(first.rightDockOrder, [
      CanvasDockPanel.canvasPreview,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.layer,
      CanvasDockPanel.reference,
    ]);
    expect(first.defaultDockedPanels, contains(CanvasDockPanel.colorPicker));
    for (final tool in ['pen', 'bucket', 'ruler']) {
      expect(
        first.leftDockLayoutForTool(tool).order,
        isNot(contains(CanvasDockPanel.colorPicker)),
        reason: tool,
      );
    }

    final again = await restart();
    expect(again.rightDockOrder, contains(CanvasDockPanel.colorPicker));
    expect(
      again.toolOptionDockOrder,
      isNot(contains(CanvasDockPanel.colorPicker)),
    );
  });

  test(
    'moving a panel left inserts it into that tool layout, visible',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = await restart();
      await first.moveDesktopDockPanelForTool(
        'bucket',
        CanvasDockPanel.layer,
        toRight: false,
        before: CanvasDockPanel.fill,
      );
      expect(first.rightDockOrder, isNot(contains(CanvasDockPanel.layer)));
      final bucket = first.leftDockLayoutForTool('bucket');
      expect(bucket.order.first, CanvasDockPanel.layer);
      expect(bucket.visible, contains(CanvasDockPanel.layer));
      // 全体の左割り当てにも入るので、他ツールにも補完で現れる。
      expect(
        first.leftDockLayoutForTool('pen').order,
        contains(CanvasDockPanel.layer),
      );

      final again = await restart();
      expect(again.rightDockOrder, isNot(contains(CanvasDockPanel.layer)));
      expect(
        again.leftDockLayoutForTool('bucket').order.first,
        CanvasDockPanel.layer,
      );
    },
  );

  test('reordering inside the left dock is per tool', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await restart();
    await settings.moveDesktopDockPanelForTool(
      'pen',
      CanvasDockPanel.ruler,
      toRight: false,
      // デフォルトはカラーピッカー窓が先頭（2026-12-18）。
      before: CanvasDockPanel.colorPicker,
    );
    expect(
      settings.leftDockLayoutForTool('pen').order.first,
      CanvasDockPanel.ruler,
    );
    expect(
      settings.leftDockLayoutForTool('pen').visible,
      contains(CanvasDockPanel.ruler),
    );
    // バケツの配置と右ドックは変わらない。
    expect(
      settings.leftDockLayoutForTool('bucket').order.first,
      CanvasDockPanel.fill,
    );
    expect(settings.rightDockOrder, [
      CanvasDockPanel.canvasPreview,
      CanvasDockPanel.layer,
      CanvasDockPanel.reference,
    ]);
  });

  test(
    'reordering inside the right dock does not freeze a tool layout',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await restart();
      await settings.moveDesktopDockPanelForTool(
        'pen',
        CanvasDockPanel.layer,
        toRight: true,
        before: CanvasDockPanel.canvasPreview,
      );
      expect(settings.rightDockOrder.first, CanvasDockPanel.layer);
      expect(settings.toolDockLayouts, isEmpty);
    },
  );

  test('resetting the workspace clears tool layouts too', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await restart();
    await first.saveToolDockLayout(
      'pen',
      const ToolDockLayout(
        order: [CanvasDockPanel.ruler],
        visible: {CanvasDockPanel.ruler},
        width: 300,
      ),
    );
    await first.resetDesktopWorkspaceLayout();
    expect(first.toolDockLayouts, isEmpty);
    expect(first.leftDockLayoutForTool('pen').visible, {
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.brushParams,
    });

    final again = await restart();
    expect(again.toolDockLayouts, isEmpty);
  });

  test(
    'preset JSON round-trips tool layouts and old JSON means empty',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await restart();
      await settings.saveToolDockLayout(
        'pen',
        ToolDockLayout(
          order: settings.toolOptionDockOrder,
          visible: {CanvasDockPanel.penSubTool},
          width: 300,
        ),
      );
      final preset = WorkspacePreset(
        id: 'p1',
        name: 'preset',
        isLeftHanded: false,
        toolDockLayouts: settings.toolDockLayoutsJson,
      );
      final restored = WorkspacePreset.fromJson(
        jsonDecode(jsonEncode(preset.toJson())) as Map<String, dynamic>,
      );
      expect(restored.toolDockLayouts, preset.toolDockLayouts);

      final old = WorkspacePreset.fromJson({
        'id': 'old',
        'name': 'old',
        'isLeftHanded': false,
      });
      expect(old.toolDockLayouts, isEmpty);

      // プリセット適用は丸ごと入れ替えになる。
      SharedPreferences.setMockInitialValues({});
      final applied = await restart();
      await applied.replaceToolDockLayouts(restored.toolDockLayouts);
      final pen = applied.leftDockLayoutForTool('pen');
      expect(pen.visible, {CanvasDockPanel.penSubTool});
      expect(pen.width, 300);
      await applied.replaceToolDockLayouts(const {});
      expect(applied.toolDockLayouts, isEmpty);
      expect(applied.leftDockLayoutForTool('pen').visible, {
        CanvasDockPanel.penSubTool,
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.brushParams,
      });
    },
  );

  test('ToolDockLayout JSON and copyWith keep order, visible and width', () {
    const layout = ToolDockLayout(
      order: [CanvasDockPanel.fill, CanvasDockPanel.colorPicker],
      visible: {CanvasDockPanel.fill},
      width: 280,
    );
    final restored = ToolDockLayout.fromJson(
      jsonDecode(jsonEncode(layout.toJson())) as Map<String, dynamic>,
    );
    expect(restored, layout);
    final copied = layout.copyWith(width: 340);
    expect(copied.order, layout.order);
    expect(copied.visible, layout.visible);
    expect(copied.width, 340);
  });

  test(
    'left-handed customized layout migrates to roles keeping appearance',
    () async {
      // 旧方式：保存リストは物理左右。左利きでカスタマイズ済みだと
      // 物理左が共通（レイヤー等）、物理右がツール系だった。
      SharedPreferences.setMockInitialValues({
        'is_left_handed': true,
        'desktop_dock_layout_customized': true,
        'tool_option_dock_order': ['layer', 'canvasPreview', 'reference'],
        'right_dock_order': ['colorPicker', 'penSubTool'],
        'desktop_tool_panel_width': 300.0,
        'desktop_panel_width': 260.0,
      });
      final settings = await restart();
      // 役割：ツール連動は旧・物理右、共通は旧・物理左。列幅も追随。
      expect(settings.toolDockOnRight, isTrue);
      expect(settings.toolOptionDockOrder.take(2), [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
      ]);
      expect(settings.rightDockOrder.first, CanvasDockPanel.layer);
      expect(settings.desktopToolPanelWidth, 260);
      expect(settings.desktopPanelWidth, 300);
      // ツール連動の既定生成も左利きで効く。
      expect(settings.leftDockLayoutForTool('eraser').visible, {
        CanvasDockPanel.eraser,
      });
      // 移行は1回だけ。再起動しても入れ替わらない。
      final again = await restart();
      expect(again.toolOptionDockOrder.take(2), [
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.penSubTool,
      ]);
      expect(again.desktopToolPanelWidth, 260);
    },
  );

  test('left-handed defaults keep tool dock linked', () async {
    SharedPreferences.setMockInitialValues({'is_left_handed': true});
    final settings = await restart();
    expect(settings.toolDockOnRight, isTrue);
    expect(settings.leftDockLayoutForTool('bucket').visible, {
      CanvasDockPanel.fill,
      CanvasDockPanel.colorPicker,
    });
    expect(settings.rightDockOrder.first, CanvasDockPanel.canvasPreview);
  });
}
