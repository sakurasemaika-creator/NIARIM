import '../models/canvas_dock_panel.dart';
import '../widgets/pc_density.dart';

/// Transient fit for one column. Automatic folding never changes saved manual
/// collapse preferences or preferred window heights.
class DesktopDockLayout {
  const DesktopDockLayout({
    required this.automaticallyCollapsed,
    required this.bodyHeights,
  });

  final Set<CanvasDockPanel> automaticallyCollapsed;
  final Map<CanvasDockPanel, double> bodyHeights;

  bool isCollapsed(CanvasDockPanel panel, bool manuallyCollapsed) =>
      manuallyCollapsed || automaticallyCollapsed.contains(panel);
}

/// Fits open desktop dock windows into the usable canvas height.
///
/// This height comes from the same Expanded row as the canvas, so it already
/// excludes the timeline/frame strip. A column scrolls only if there isn't
/// enough room even for minimum-height tool bodies.
class DesktopDockColumnFit {
  const DesktopDockColumnFit._();

  static const double titleHeight = 34;
  static const double resizeGripHeight = 22;
  static const double collapsedHeight = 48;
  static const double gap = 0;
  static const double minimumBodyHeight = 80;

  /// Keep the drawing area proportionate to a desktop viewport instead of
  /// allowing two resizable dock columns to squeeze it down to a phone-sized
  /// strip. Compact DeX windows retain a 160px floor; large desktop windows
  /// reserve up to 640px for the canvas before any dock widths are fitted.
  static double minimumCanvasWidth(double viewportWidth) {
    if (!viewportWidth.isFinite || viewportWidth <= 0) return 160;
    return (viewportWidth * 0.34).clamp(160.0, 640.0).toDouble();
  }

  /// Left-handed mode mirrors the visual sides without mutating saved
  /// logical dock orders. Drag/drop uses this mapping in reverse.
  static bool storedRightForPhysicalSide({
    required bool physicalRight,
    required bool leftHanded,
  }) => physicalRight != leftHanded;

  /// First shrink expanded bodies to their minimum, then temporarily fold the
  /// least recently used panels until everything fits. If even the folded
  /// icons cannot fit, the caller's existing column scroll remains available.
  ///
  /// The active panel is never folded automatically. Its remaining minimum
  /// body can instead scroll if there is literally no room for it.
  static DesktopDockLayout layout({
    required double availableHeight,
    required List<CanvasDockPanel> visible,
    required bool Function(CanvasDockPanel) isManuallyCollapsed,
    required double Function(CanvasDockPanel) preferredHeight,
    required bool autoCollapseEnabled,
    Map<CanvasDockPanel, int> lastUsed = const {},
    CanvasDockPanel? activePanel,
    double extraFixedHeight = 0,
    bool Function(CanvasDockPanel)? growsWithSurplus,
  }) {
    final auto = <CanvasDockPanel>{};

    bool collapsed(CanvasDockPanel panel) =>
        isManuallyCollapsed(panel) || auto.contains(panel);

    double minimumRequiredHeight() {
      final expanded = visible.where((p) => !collapsed(p)).length;
      final folded = visible.length - expanded;
      final gaps = visible.length > 1 ? (visible.length - 1) * gap : 0.0;
      return expanded * (titleHeight + resizeGripHeight + minimumBodyHeight) +
          folded * collapsedHeight +
          gaps +
          extraFixedHeight;
    }

    if (autoCollapseEnabled &&
        availableHeight.isFinite &&
        availableHeight > 0) {
      // For equally unused windows, retain the earlier/top windows longer.
      // A deliberately opened/active window is protected regardless of age.
      final candidates = <({CanvasDockPanel panel, int index})>[
        for (var i = 0; i < visible.length; i++)
          if (!isManuallyCollapsed(visible[i]) && visible[i] != activePanel)
            (panel: visible[i], index: i),
      ];
      // 補助の窓（キャンバスプレビュー・資料）は、同じ古さなら先に畳む。
      // 左利きの狭い窓ではレイヤーの列の下に太さの行も入り、高さが足りず
      // レイヤー自体が畳まれて見えなくなった（プレビューが残っていた）。
      bool auxiliary(CanvasDockPanel panel) =>
          panel == CanvasDockPanel.canvasPreview ||
          panel == CanvasDockPanel.reference;
      candidates.sort((a, b) {
        final age = (lastUsed[a.panel] ?? 0).compareTo(lastUsed[b.panel] ?? 0);
        if (age != 0) return age;
        final aux = (auxiliary(a.panel) ? 0 : 1).compareTo(
          auxiliary(b.panel) ? 0 : 1,
        );
        return aux != 0 ? aux : b.index.compareTo(a.index);
      });
      for (final candidate in candidates) {
        if (minimumRequiredHeight() <= availableHeight) break;
        auto.add(candidate.panel);
      }
    }

    return DesktopDockLayout(
      automaticallyCollapsed: auto,
      bodyHeights: bodyHeights(
        availableHeight: availableHeight,
        visible: visible,
        isCollapsed: collapsed,
        preferredHeight: preferredHeight,
        extraFixedHeight: extraFixedHeight,
        growsWithSurplus: growsWithSurplus,
      ),
    );
  }

  /// Keeps both dock columns inside the viewport, preserving space for the
  /// vertical toolbar, resize grips and a usable canvas. A folded column
  /// keeps its folded tab instead of being squeezed smaller than its buttons.
  static ({double left, double right}) columnWidths({
    required double availableWidth,
    required double leftDesired,
    required double rightDesired,
    required bool leftVisible,
    required bool rightVisible,
    double toolbarWidth = 60,
    double? canvasWidth,
  }) {
    var left = leftVisible ? leftDesired : 0.0;
    var right = rightVisible ? rightDesired : 0.0;
    final leftGrip = leftVisible && left > PcDensity.foldedDockWidth
        ? 18.0
        : 0.0;
    final rightGrip = rightVisible && right > PcDensity.foldedDockWidth
        ? 18.0
        : 0.0;
    final canvasBudget = canvasWidth ?? minimumCanvasWidth(availableWidth);
    final available =
        (availableWidth - toolbarWidth - canvasBudget - leftGrip - rightGrip)
            .clamp(0.0, double.infinity);

    if (left + right <= available) return (left: left, right: right);

    final leftFixed = leftVisible && left <= PcDensity.foldedDockWidth
        ? left
        : 0.0;
    final rightFixed = rightVisible && right <= PcDensity.foldedDockWidth
        ? right
        : 0.0;
    final variable = left + right - leftFixed - rightFixed;
    if (variable <= 0) return (left: left, right: right);
    final fraction = ((available - leftFixed - rightFixed) / variable).clamp(
      0.0,
      1.0,
    );
    left = leftFixed > 0 ? leftFixed : left * fraction;
    right = rightFixed > 0 ? rightFixed : right * fraction;
    return (left: left, right: right);
  }

  /// The narrowest a dock column is drawn with its windows open (the same
  /// lower bound as the saved column widths).
  static const double minimumOpenColumnWidth = 200;

  /// When both columns are open but squeezing them to share the row would
  /// leave either narrower than [minimumOpenColumnWidth], one column folds
  /// into its folded strip instead (its windows stay one tap away), and the
  /// other keeps a usable width. Returns `true` to fold the right column,
  /// `false` to fold the left one, `null` when nothing needs to fold.
  ///
  /// The column used less recently folds ([leftLastUsed]/[rightLastUsed] are
  /// the latest use of any of its windows). On a tie (nothing used yet) the
  /// tool options column folds — the left one, or the right one when
  /// [tieFoldsRight] (left-handed mode mirrors the columns) — so the
  /// navigator and layer column stays in view. (The colour picker now
  /// defaults to the tool options column, with the brushes.)
  static bool? columnToFoldForWidth({
    required double availableWidth,
    required double leftDesired,
    required double rightDesired,
    double toolbarWidth = 60,
    double? canvasWidth,
    int leftLastUsed = 0,
    int rightLastUsed = 0,
    bool tieFoldsRight = false,
  }) {
    if (leftDesired <= PcDensity.foldedDockWidth ||
        rightDesired <= PcDensity.foldedDockWidth) {
      return null;
    }
    final canvasBudget = canvasWidth ?? minimumCanvasWidth(availableWidth);
    final available = (availableWidth - toolbarWidth - canvasBudget - 18 - 18)
        .clamp(0.0, double.infinity);
    final total = leftDesired + rightDesired;
    if (total <= available) return null;
    final fraction = available / total;
    if (leftDesired * fraction >= minimumOpenColumnWidth &&
        rightDesired * fraction >= minimumOpenColumnWidth) {
      return null;
    }
    if (leftLastUsed == rightLastUsed) return tieFoldsRight;
    return leftLastUsed > rightLastUsed;
  }

  static Map<CanvasDockPanel, double> bodyHeights({
    required double availableHeight,
    required List<CanvasDockPanel> visible,
    required bool Function(CanvasDockPanel) isCollapsed,
    required double Function(CanvasDockPanel) preferredHeight,
    double extraFixedHeight = 0,
    bool Function(CanvasDockPanel)? growsWithSurplus,
  }) {
    final expanded = visible.where((p) => !isCollapsed(p)).toList();
    if (expanded.isEmpty) return const {};
    final preferred = {for (final p in expanded) p: preferredHeight(p)};
    if (!availableHeight.isFinite || availableHeight <= 0) return preferred;

    final foldedCount = visible.length - expanded.length;
    final chrome =
        expanded.length * (titleHeight + resizeGripHeight) +
        foldedCount * collapsedHeight +
        (visible.length > 1 ? (visible.length - 1) * gap : 0) +
        extraFixedHeight;
    final budget = availableHeight - chrome;
    final minHeight = minimumBodyHeight
        .clamp(
          0.0,
          (availableHeight - titleHeight - resizeGripHeight).clamp(
            1.0,
            minimumBodyHeight,
          ),
        )
        .toDouble();
    if (budget < expanded.length * minHeight) {
      // If there are more windows than can physically fit, their outer column
      // stays clipped to the canvas and becomes scrollable.
      return {for (final p in expanded) p: minHeight};
    }

    final desiredTotal = preferred.values.fold<double>(0, (s, v) => s + v);
    if (desiredTotal <= budget) {
      // 余った高さは、窓ごとの好みの高さの比で配って列を埋める（比は利用者が
      // つまみで決めたまま）。好みの高さのまま並べると、1080pxの画面では
      // 列の下半分が空いたまま、ブラシの一覧は1件しか見えなかった。
      // ただし伸ばしても中身が増えない窓（カラーピッカー）は好みの
      // 高さのままにして、余りは一覧系の窓へ回す（所有者の依頼、
      // 2026-12-11「カラーピッカーはウィンドウ自体をデフォルトでもっと
      // 高さを縮めて」）。
      if (desiredTotal <= 0) return preferred;
      final growable = expanded
          .where((p) => growsWithSurplus?.call(p) ?? true)
          .toList();
      if (growable.isEmpty) return preferred;
      final fixedTotal = expanded
          .where((p) => !growable.contains(p))
          .fold<double>(0, (s, p) => s + preferred[p]!);
      final growableTotal = growable.fold<double>(
        0,
        (s, p) => s + preferred[p]!,
      );
      if (growableTotal <= 0) return preferred;
      final scale = (budget - fixedTotal) / growableTotal;
      return {
        for (final p in expanded)
          p: growable.contains(p) ? preferred[p]! * scale : preferred[p]!,
      };
    }

    final assigned = <CanvasDockPanel, double>{};
    final pending = expanded.toSet();
    var left = budget;
    while (pending.isNotEmpty) {
      final weight = pending.fold<double>(0, (s, p) => s + preferred[p]!);
      final undersized = pending
          .where((p) => preferred[p]! / weight * left < minHeight)
          .toList();
      if (undersized.isEmpty) {
        for (final p in pending) {
          assigned[p] = preferred[p]! / weight * left;
        }
        break;
      }
      for (final p in undersized) {
        assigned[p] = minHeight;
        left -= minHeight;
        pending.remove(p);
      }
    }
    return assigned;
  }
}
