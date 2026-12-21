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

  // 見出し・つまみはタイムライン側ペイン（PcDensity.paneHeaderHeight /
  // splitterExtent）とそろえる。以前は見出し34px・つまみ22pxで、窓を
  // 4段積むとクロームだけで224pxを占め、色相環が半分に切れた
  // （2026-12-21監査）。
  static const double titleHeight = PcDensity.paneHeaderHeight;
  static const double resizeGripHeight = 10;
  static const double collapsedHeight = 40;
  static const double gap = 0;
  static const double minimumBodyHeight = 80;

  /// 窓ごとの本文の下限。これ未満では中身の主役（色相環・定規の目盛り等）
  /// が切れて使い物にならない。列に収まらないときは、まず一覧系の窓を
  /// この下限まで縮め、設定系の窓は最後まで守る。
  static double minimumBodyHeightFor(CanvasDockPanel panel) => switch (panel) {
    CanvasDockPanel.colorPicker => 208,
    CanvasDockPanel.ruler => 144,
    CanvasDockPanel.penSubTool => 96,
    CanvasDockPanel.brushParams || CanvasDockPanel.eraser => 56,
    CanvasDockPanel.blur || CanvasDockPanel.shape => 96,
    CanvasDockPanel.selection => 240,
    CanvasDockPanel.transform => 160,
    CanvasDockPanel.fill => 240,
    CanvasDockPanel.text => 280,
    CanvasDockPanel.layer || CanvasDockPanel.filter => 160,
    _ => minimumBodyHeight,
  };

  /// 自動でたたむ境目の下限（硬い下限）。好みの下限
  /// （[minimumBodyHeightFor]）まで縮めても数px足りないだけで窓を
  /// たたむと、720pxの画面で4窓並べただけで太さの窓が消えた。
  /// 一覧系の窓は中身がスクロールするので80pxまで縮めて並べ続け、
  /// 色相環のように切れると使い物にならない窓だけ好みの下限を守る。
  /// 入りきらないときだけたたむ（所有者の判断、2026-11-27）。
  static double hardFloorBodyHeightFor(CanvasDockPanel panel) =>
      switch (panel) {
        CanvasDockPanel.colorPicker => 208,
        CanvasDockPanel.ruler => 96,
        CanvasDockPanel.brushParams || CanvasDockPanel.eraser => 56,
        _ => minimumBodyHeight,
      };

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
      final expandedPanels = visible.where((p) => !collapsed(p)).toList();
      final folded = visible.length - expandedPanels.length;
      final gaps = visible.length > 1 ? (visible.length - 1) * gap : 0.0;
      return expandedPanels.length * (titleHeight + resizeGripHeight) +
          expandedPanels.fold<double>(
            0,
            (sum, p) => sum + hardFloorBodyHeightFor(p),
          ) +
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
    if (budget <= 0) {
      // 窓のクロームだけで列が埋まる極端な場合（全窓表示等）は、下限の
      // まま列スクロールに任せる（0や負の高さにしない）。
      return {for (final p in expanded) p: minimumBodyHeightFor(p)};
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

    // 収まらないときの縮め順：まず余りで伸びる一覧系の窓を好みの下限
    // まで縮め、次に設定系の窓を好みの下限まで縮める。それでも足り
    // なければ一覧系、設定系の順に硬い下限まで縮める（たたむのは
    // 硬い下限でも入らないときだけ）。以前は全窓を比例縮小していた
    // ため、定規構成（定規＋色＋ペン＋太さ）では色相環まで半分に
    // 切れた。
    final assigned = Map<CanvasDockPanel, double>.of(preferred);
    var excess = desiredTotal - budget;
    bool growable(CanvasDockPanel p) => growsWithSurplus?.call(p) ?? true;
    final growableGroup = expanded.where(growable).toList();
    final settingGroup = expanded.where((p) => !growable(p)).toList();
    for (final (group, floorOf) in [
      (growableGroup, minimumBodyHeightFor),
      (settingGroup, minimumBodyHeightFor),
      (growableGroup, hardFloorBodyHeightFor),
      (settingGroup, hardFloorBodyHeightFor),
    ]) {
      if (excess <= 0) break;
      final capacity = group.fold<double>(
        0,
        (sum, p) =>
            sum + (assigned[p]! - floorOf(p)).clamp(0.0, double.infinity),
      );
      if (capacity <= 0) continue;
      final shrink = excess < capacity ? excess : capacity;
      for (final p in group) {
        final room = (assigned[p]! - floorOf(p)).clamp(0.0, double.infinity);
        assigned[p] = assigned[p]! - shrink * room / capacity;
      }
      excess -= shrink;
    }
    if (excess > 0) {
      // 下限まで縮めても入らない列は、最後に全体を比例縮小する
      // （列自体のスクロールに頼る前に、まず全部を見せる）。
      final total = assigned.values.fold<double>(0, (s, v) => s + v);
      if (total > 0) {
        final scale = budget / total;
        for (final p in expanded) {
          assigned[p] = assigned[p]! * scale;
        }
      }
    }
    return assigned;
  }
}
