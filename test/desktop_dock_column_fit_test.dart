import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/canvas_dock_panel.dart';
import 'package:niarim/utils/desktop_dock_column_fit.dart';

void main() {
  test(
    'physical sides select mirrored saved dock groups in left-handed mode',
    () {
      expect(
        DesktopDockColumnFit.storedRightForPhysicalSide(
          physicalRight: false,
          leftHanded: false,
        ),
        isFalse,
      );
      expect(
        DesktopDockColumnFit.storedRightForPhysicalSide(
          physicalRight: true,
          leftHanded: false,
        ),
        isTrue,
      );
      expect(
        DesktopDockColumnFit.storedRightForPhysicalSide(
          physicalRight: false,
          leftHanded: true,
        ),
        isTrue,
      );
      expect(
        DesktopDockColumnFit.storedRightForPhysicalSide(
          physicalRight: true,
          leftHanded: true,
        ),
        isFalse,
      );
    },
  );

  test(
    'automatic folding starts only after minimum body heights are exhausted',
    () {
      const panels = [
        CanvasDockPanel.brush,
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.layer,
      ];
      final roomy = DesktopDockColumnFit.layout(
        availableHeight: 560,
        visible: panels,
        isManuallyCollapsed: (_) => false,
        preferredHeight: (_) => 600,
        autoCollapseEnabled: true,
      );
      expect(roomy.automaticallyCollapsed, isEmpty);
      expect(roomy.bodyHeights.length, 3);
      expect(roomy.bodyHeights.values.every((h) => h >= 80), isTrue);

      final cramped = DesktopDockColumnFit.layout(
        availableHeight: 400,
        visible: panels,
        isManuallyCollapsed: (_) => false,
        preferredHeight: (_) => 600,
        autoCollapseEnabled: true,
        activePanel: CanvasDockPanel.brush,
      );
      expect(cramped.automaticallyCollapsed, {CanvasDockPanel.layer});
      expect(cramped.bodyHeights.containsKey(CanvasDockPanel.brush), isTrue);
      expect(cramped.bodyHeights.containsKey(CanvasDockPanel.layer), isFalse);
    },
  );

  test(
    'least recently used window folds first and active panel never folds',
    () {
      const panels = [
        CanvasDockPanel.brush,
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.layer,
        CanvasDockPanel.tone,
      ];
      final fitted = DesktopDockColumnFit.layout(
        availableHeight: 300,
        visible: panels,
        isManuallyCollapsed: (_) => false,
        preferredHeight: (_) => 260,
        autoCollapseEnabled: true,
        lastUsed: {
          CanvasDockPanel.tone: 10,
          CanvasDockPanel.colorPicker: 20,
          CanvasDockPanel.layer: 30,
          CanvasDockPanel.brush: 40,
        },
        activePanel: CanvasDockPanel.tone,
      );
      expect(fitted.automaticallyCollapsed, {
        CanvasDockPanel.colorPicker,
        CanvasDockPanel.layer,
        CanvasDockPanel.brush,
      });
      expect(
        fitted.automaticallyCollapsed.contains(CanvasDockPanel.tone),
        isFalse,
      );

      final expandedAgain = DesktopDockColumnFit.layout(
        availableHeight: 900,
        visible: panels,
        isManuallyCollapsed: (_) => false,
        preferredHeight: (_) => 260,
        autoCollapseEnabled: true,
      );
      expect(expandedAgain.automaticallyCollapsed, isEmpty);
    },
  );

  test('manual folds are preserved and disabling automation uses scroll', () {
    final panels = CanvasDockPanel.values.toList();
    DesktopDockLayout fit(bool auto) => DesktopDockColumnFit.layout(
      availableHeight: 400,
      visible: panels,
      isManuallyCollapsed: (p) => p == CanvasDockPanel.layer,
      preferredHeight: (_) => 260,
      autoCollapseEnabled: auto,
      activePanel: CanvasDockPanel.brush,
    );
    final on = fit(true);
    expect(on.isCollapsed(CanvasDockPanel.layer, true), isTrue);
    expect(on.automaticallyCollapsed.contains(CanvasDockPanel.layer), isFalse);
    expect(on.automaticallyCollapsed.contains(CanvasDockPanel.brush), isFalse);
    final off = fit(false);
    expect(off.automaticallyCollapsed, isEmpty);
    expect(off.bodyHeights.length, panels.length - 1);
    expect(off.bodyHeights.values.every((h) => h > 0), isTrue);
  });

  test(
    'minimum canvas width grows with a desktop viewport and has safe bounds',
    () {
      expect(DesktopDockColumnFit.minimumCanvasWidth(600), closeTo(204, 0.001));
      expect(DesktopDockColumnFit.minimumCanvasWidth(800), closeTo(272, 0.001));
      expect(
        DesktopDockColumnFit.minimumCanvasWidth(1280),
        closeTo(435.2, 0.001),
      );
      expect(DesktopDockColumnFit.minimumCanvasWidth(1920), 640);
      expect(DesktopDockColumnFit.minimumCanvasWidth(0), 160);
      expect(DesktopDockColumnFit.minimumCanvasWidth(double.infinity), 160);
    },
  );

  test(
    'each entire dock column shares a width and leaves responsive canvas space',
    () {
      final canvasAt900 = DesktopDockColumnFit.minimumCanvasWidth(900);
      final widths = DesktopDockColumnFit.columnWidths(
        availableWidth: 900,
        leftDesired: 480,
        rightDesired: 480,
        leftVisible: true,
        rightVisible: true,
      );
      expect(widths.left, closeTo(widths.right, 0.001));
      expect(
        widths.left + widths.right + 60 + canvasAt900 + 36,
        lessThanOrEqualTo(900.001),
      );
      expect(
        900 - widths.left - widths.right - 60 - 36,
        greaterThanOrEqualTo(canvasAt900 - 0.001),
      );

      final folded = DesktopDockColumnFit.columnWidths(
        availableWidth: 700,
        leftDesired: 34,
        rightDesired: 480,
        leftVisible: true,
        rightVisible: true,
      );
      expect(folded.left, 34);
      expect(
        folded.left +
            folded.right +
            60 +
            DesktopDockColumnFit.minimumCanvasWidth(700) +
            18,
        lessThanOrEqualTo(700.001),
      );

      final at1200 = DesktopDockColumnFit.columnWidths(
        availableWidth: 1200,
        leftDesired: 350,
        rightDesired: 420,
        leftVisible: true,
        rightVisible: true,
      );
      final availableAt1200 =
          1200 - 60 - DesktopDockColumnFit.minimumCanvasWidth(1200) - 36;
      expect(at1200.left, closeTo(350 * availableAt1200 / 770, 0.001));
      expect(
        1200 - at1200.left - at1200.right - 60 - 36,
        greaterThanOrEqualTo(
          DesktopDockColumnFit.minimumCanvasWidth(1200) - 0.001,
        ),
      );

      // Two fully expanded 480px docks may grow only until the PC canvas floor
      // is reached; the saved preferred widths themselves are never mutated.
      final maximumAt1280 = DesktopDockColumnFit.columnWidths(
        availableWidth: 1280,
        leftDesired: 480,
        rightDesired: 480,
        leftVisible: true,
        rightVisible: true,
      );
      expect(maximumAt1280.left, closeTo(maximumAt1280.right, 0.001));
      expect(
        1280 - maximumAt1280.left - maximumAt1280.right - 60 - 36,
        closeTo(DesktopDockColumnFit.minimumCanvasWidth(1280), 0.001),
      );

      final maximumAt1920 = DesktopDockColumnFit.columnWidths(
        availableWidth: 1920,
        leftDesired: 480,
        rightDesired: 480,
        leftVisible: true,
        rightVisible: true,
      );
      expect(maximumAt1920.left, 480);
      expect(maximumAt1920.right, 480);
      expect(
        1920 - maximumAt1920.left - maximumAt1920.right - 60 - 36,
        greaterThan(DesktopDockColumnFit.minimumCanvasWidth(1920)),
      );
    },
  );

  test('windows fit vertically above frame strip when enough room', () {
    const panels = [
      CanvasDockPanel.brush,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.layer,
    ];
    final heights = DesktopDockColumnFit.bodyHeights(
      availableHeight: 560,
      visible: panels,
      isCollapsed: (_) => false,
      preferredHeight: (_) => 260,
    );
    expect(heights.length, 3);
    final content = heights.values.fold<double>(0, (sum, h) => sum + h);
    final used =
        content +
        panels.length *
            (DesktopDockColumnFit.titleHeight +
                DesktopDockColumnFit.resizeGripHeight) +
        (panels.length - 1) * DesktopDockColumnFit.gap;
    expect(used, lessThanOrEqualTo(560.001));
    expect(heights.values.every((v) => v >= 80), isTrue);
    // 設定系の色の窓は下限（色相環＋履歴が見える高さ）を守る。
    expect(
      heights[CanvasDockPanel.colorPicker],
      greaterThanOrEqualTo(
        DesktopDockColumnFit.minimumBodyHeightFor(
          CanvasDockPanel.colorPicker,
        ),
      ),
    );
  });

  test('collapsed windows reserve just 40 px and give others height', () {
    const panels = [
      CanvasDockPanel.brush,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.layer,
    ];
    final heights = DesktopDockColumnFit.bodyHeights(
      availableHeight: 560,
      visible: panels,
      isCollapsed: (p) => p == CanvasDockPanel.colorPicker,
      preferredHeight: (_) => 260,
    );
    expect(heights.containsKey(CanvasDockPanel.colorPicker), isFalse);
    final used =
        heights.values.fold<double>(0, (s, h) => s + h) +
        2 *
            (DesktopDockColumnFit.titleHeight +
                DesktopDockColumnFit.resizeGripHeight) +
        DesktopDockColumnFit.collapsedHeight +
        2 * DesktopDockColumnFit.gap;
    expect(used, lessThanOrEqualTo(560.001));
  });

  test('ruler column shrinks the list window before the colour wheel', () {
    const panels = [
      CanvasDockPanel.ruler,
      CanvasDockPanel.colorPicker,
      CanvasDockPanel.penSubTool,
      CanvasDockPanel.brushParams,
    ];
    final heights = DesktopDockColumnFit.bodyHeights(
      availableHeight: 642,
      visible: panels,
      isCollapsed: (_) => false,
      preferredHeight: (p) => switch (p) {
        CanvasDockPanel.ruler => 176,
        CanvasDockPanel.colorPicker => 244,
        CanvasDockPanel.penSubTool => 260,
        _ => 64,
      },
      growsWithSurplus: (p) => p == CanvasDockPanel.penSubTool,
    );
    expect(
      heights[CanvasDockPanel.colorPicker],
      greaterThanOrEqualTo(208),
      reason: 'hue ring and recent colours stay visible',
    );
    expect(heights[CanvasDockPanel.ruler], greaterThanOrEqualTo(144));
    expect(heights[CanvasDockPanel.penSubTool], greaterThanOrEqualTo(96));
  });

  test('overfull dock shrinks proportionally to fit', () {
    final panels = CanvasDockPanel.values.take(9).toList();
    final heights = DesktopDockColumnFit.bodyHeights(
      availableHeight: 450,
      visible: panels,
      isCollapsed: (_) => false,
      preferredHeight: (_) => 700,
    );
    expect(heights.length, 9);
    // 下限まで縮めても入らない列は全体を比例縮小して全部を見せる。
    final used =
        heights.values.fold<double>(0, (s, h) => s + h) +
        9 *
            (DesktopDockColumnFit.titleHeight +
                DesktopDockColumnFit.resizeGripHeight);
    expect(used, closeTo(450, 0.001));
  });

  test('a window too narrow for two 200px docks folds the less recently used '
      'column instead of squeezing both', () {
    // PC 600px: 600 − 60 (toolbar) − 160 (canvas) − 36 (handles) = 344px for
    // two 240px columns; both would get ~172px.
    expect(
      DesktopDockColumnFit.columnToFoldForWidth(
        availableWidth: 600,
        leftDesired: 240,
        rightDesired: 240,
      ),
      isFalse,
      reason: 'a tie folds the tool options column',
    );
    expect(
      DesktopDockColumnFit.columnToFoldForWidth(
        availableWidth: 600,
        leftDesired: 240,
        rightDesired: 240,
        leftLastUsed: 3,
        rightLastUsed: 1,
      ),
      isTrue,
      reason: 'the column used last stays open',
    );
    expect(
      DesktopDockColumnFit.columnToFoldForWidth(
        availableWidth: 600,
        leftDesired: 240,
        rightDesired: 240,
        tieFoldsRight: true,
      ),
      isTrue,
      reason: 'left-handed mode mirrors the tool options column to the right',
    );
    // Wide windows and already folded / closed columns never fold.
    for (final (width, left, right) in [
      (1280.0, 240.0, 240.0),
      (800.0, 200.0, 200.0),
      (600.0, 34.0, 240.0),
      (600.0, 240.0, 0.0),
    ]) {
      expect(
        DesktopDockColumnFit.columnToFoldForWidth(
          availableWidth: width,
          leftDesired: left,
          rightDesired: right,
        ),
        isNull,
        reason: '$width $left $right',
      );
    }
  });

  test('surplus height goes to growable windows only', () {
    // カラーピッカーは既定の高さのまま、余りは一覧系の窓へ回る。
    final heights = DesktopDockColumnFit.bodyHeights(
      availableHeight: 900,
      visible: const [CanvasDockPanel.penSubTool, CanvasDockPanel.colorPicker],
      isCollapsed: (_) => false,
      preferredHeight: (p) => p == CanvasDockPanel.colorPicker ? 200 : 260,
      growsWithSurplus: (p) => p != CanvasDockPanel.colorPicker,
    );
    expect(heights[CanvasDockPanel.colorPicker], 200);
    // 900 - 窓の見出し・つまみ 2×(22+10) - カラー 200 = 636。
    expect(heights[CanvasDockPanel.penSubTool], closeTo(636, 0.001));

    // 伸びる窓が無ければ、好みの高さのまま（列の下は空く）。
    final fixedOnly = DesktopDockColumnFit.bodyHeights(
      availableHeight: 900,
      visible: const [CanvasDockPanel.colorPicker],
      isCollapsed: (_) => false,
      preferredHeight: (_) => 200,
      growsWithSurplus: (_) => false,
    );
    expect(fixedOnly[CanvasDockPanel.colorPicker], 200);
  });
}
