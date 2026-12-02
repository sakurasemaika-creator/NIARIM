import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/scene.dart';
import '../services/theme_service.dart';
import '../utils/color_contrast.dart';

/// The drawings of a scene shown for more than one cell (保持セル): for each,
/// the drawn frame and how many cells it lasts (the frame and the held cells
/// right after it, at least 2), in order. The same counting as
/// [holdLengthIn].
@immutable
class HoldRuns {
  const HoldRuns._(this._starts, this._lengths);

  static final HoldRuns none = HoldRuns._(Int32List(0), Int32List(0));

  /// The runs in [frames] (one pass over the frames).
  factory HoldRuns.of(List<Frame> frames) {
    final starts = <int>[];
    final lengths = <int>[];
    var i = 0;
    while (i < frames.length) {
      final start = i++;
      while (i < frames.length && frames[i].held) {
        i++;
      }
      if (i - start > 1) {
        starts.add(start);
        lengths.add(i - start);
      }
    }
    if (starts.isEmpty) return none;
    return HoldRuns._(Int32List.fromList(starts), Int32List.fromList(lengths));
  }

  final Int32List _starts;
  final Int32List _lengths;

  int get length => _starts.length;
  bool get isEmpty => _starts.isEmpty;

  /// The drawn frame of run [run].
  int startOf(int run) => _starts[run];

  /// How many cells run [run] lasts.
  int lengthOf(int run) => _lengths[run];

  /// The first run that ends after [cell] (its last cell is [cell] or later),
  /// or [length] when there is none.
  int firstEndingAfter(int cell) {
    var lo = 0;
    var hi = _starts.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_starts[mid] + _lengths[mid] <= cell) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// The run [cell] belongs to (its drawn frame or one of its held cells),
  /// or -1.
  int runAt(int cell) {
    final run = firstEndingAfter(cell);
    if (run < length && _starts[run] <= cell) return run;
    return -1;
  }

  /// How many cells the drawing of the drawn frame [cell] lasts when it is
  /// held for more than one cell, or 1.
  int holdOf(int cell) {
    final run = runAt(cell);
    return run >= 0 && _starts[run] == cell ? _lengths[run] : 1;
  }

  bool sameAs(HoldRuns other) =>
      identical(this, other) ||
      (listEquals(_starts, other._starts) &&
          listEquals(_lengths, other._lengths));
}

/// Where a horizontal frame list puts its cells: cell `i` takes the extent
/// starting at `lead + i * extent - scrollOffset`, and its box is that
/// extent less [boxInset] on each side, from [boxTop] for [boxHeight].
@immutable
class HoldCellGeometry {
  const HoldCellGeometry({
    required this.lead,
    required this.extent,
    this.boxInset = 0,
    required this.boxTop,
    required this.boxHeight,
  });

  final double lead;
  final double extent;
  final double boxInset;
  final double boxTop;
  final double boxHeight;

  @override
  bool operator ==(Object other) =>
      other is HoldCellGeometry &&
      other.lead == lead &&
      other.extent == extent &&
      other.boxInset == boxInset &&
      other.boxTop == boxTop &&
      other.boxHeight == boxHeight;

  @override
  int get hashCode => Object.hash(lead, extent, boxInset, boxTop, boxHeight);
}

/// Draws the held ranges of a horizontal frame list over its cells, like an
/// animation timesheet's hold line: from a dot in the drawn cell, one line
/// runs on across the cells it is held for and stops with a short upright
/// tick at the end of the last held cell. The range the current frame
/// belongs to is outlined lightly.
///
/// It follows the list's scroll and [currentListenable] by repainting only.
class HoldRangePainter extends CustomPainter {
  HoldRangePainter({
    required this.runs,
    required this.geometry,
    required this.scroll,
    required this.ink,
    required this.halo,
    required this.rangeColor,
    this.current,
    this.currentListenable,
    this.showRange = true,
  }) : super(
         repaint: currentListenable == null
             ? scroll
             : Listenable.merge([scroll, currentListenable]),
       );

  final HoldRuns runs;
  final HoldCellGeometry geometry;
  final ScrollController scroll;

  /// The line, the dot and the tick.
  final Color ink;

  /// Drawn round them, so they read over any drawing.
  final Color halo;

  /// The outline of the current frame's range.
  final Color rangeColor;

  /// The current frame (or [currentListenable]'s value).
  final int? current;
  final ValueListenable<int>? currentListenable;

  /// Whether to outline the current frame's range.
  final bool showRange;

  static const double _lineWidth = 3;
  static const double _haloWidth = 1.5;
  static const double _rangeGap = 3;

  /// The cells of the range the current frame belongs to (its drawn frame
  /// and how many cells), or null when it is not held for more than one cell
  /// or [showRange] is off.
  (int, int)? get currentRange {
    if (!showRange) return null;
    final frame = currentListenable?.value ?? current;
    if (frame == null) return null;
    final run = runs.runAt(frame);
    if (run < 0) return null;
    return (runs.startOf(run), runs.lengthOf(run));
  }

  double get _offset => scroll.positions.singleOrNull?.pixels ?? 0;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    if (runs.isEmpty || g.extent <= 0) return;
    final offset = _offset;
    final firstCell = ((offset - g.lead) / g.extent).floor() - 1;
    final lastCell = ((offset - g.lead + size.width) / g.extent).ceil() + 1;
    double cellLeft(int cell) => g.lead + cell * g.extent - offset;

    final range = currentRange;
    if (range != null) {
      final (start, count) = range;
      if (start <= lastCell && start + count > firstCell) {
        final rect = Rect.fromLTRB(
          cellLeft(start) + g.boxInset - _rangeGap,
          g.boxTop - _rangeGap,
          cellLeft(start + count) - g.boxInset + _rangeGap,
          g.boxTop + g.boxHeight + _rangeGap,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(6)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = rangeColor,
        );
      }
    }

    final boxWidth = g.extent - g.boxInset * 2;
    final cy = g.boxTop + g.boxHeight / 2;
    final startInset = math.min(7.0, boxWidth * 0.2);
    final endInset = math.min(5.0, boxWidth * 0.14);
    final tick = math.min(7.0, g.boxHeight * 0.17);
    const dot = 3.5;
    final line = Path();
    final dots = <Offset>[];
    for (
      var run = runs.firstEndingAfter(math.max(0, firstCell));
      run < runs.length && runs.startOf(run) <= lastCell;
      run++
    ) {
      final start = runs.startOf(run);
      final startX = cellLeft(start + 1) - g.boxInset - startInset;
      final endX = cellLeft(start + runs.lengthOf(run)) - g.boxInset - endInset;
      line
        ..moveTo(startX, cy)
        ..lineTo(endX, cy)
        ..moveTo(endX, cy - tick)
        ..lineTo(endX, cy + tick);
      dots.add(Offset(startX, cy));
    }
    if (dots.isEmpty) return;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      line,
      stroke
        ..color = halo
        ..strokeWidth = _lineWidth + _haloWidth * 2,
    );
    final fill = Paint()..color = halo;
    for (final at in dots) {
      canvas.drawCircle(at, dot + _haloWidth, fill);
    }
    canvas.drawPath(
      line,
      stroke
        ..color = ink
        ..strokeWidth = _lineWidth,
    );
    fill.color = ink;
    for (final at in dots) {
      canvas.drawCircle(at, dot, fill);
    }
  }

  @override
  bool shouldRepaint(HoldRangePainter old) =>
      !old.runs.sameAs(runs) ||
      old.geometry != geometry ||
      old.scroll != scroll ||
      old.ink != ink ||
      old.halo != halo ||
      old.rangeColor != rangeColor ||
      old.current != current ||
      old.currentListenable != currentListenable ||
      old.showRange != showRange;
}

/// The held ranges of a horizontal frame list ([HoldRangePainter]), laid
/// over the list in its [Stack] and letting every touch through.
class HoldRangeOverlay extends StatelessWidget {
  const HoldRangeOverlay({
    super.key,
    required this.runs,
    required this.geometry,
    required this.scroll,
    this.current,
    this.currentListenable,
    this.showRange = true,
  });

  final HoldRuns runs;
  final HoldCellGeometry geometry;
  final ScrollController scroll;
  final int? current;
  final ValueListenable<int>? currentListenable;
  final bool showRange;

  @override
  Widget build(BuildContext context) {
    final (ink, halo) = context.select<ThemeService, (Color, Color)>(
      (t) => (
        t.current.menuTextColor,
        opaqueOver(t.current.menuBgColor, t.current.panelBgColor),
      ),
    );
    // 範囲の縁は選択の縁なので差し色の塗り（今のコマの枠より淡く）。
    final range = Theme.of(context).colorScheme.primary.withValues(alpha: 0.5);
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: HoldRangePainter(
              runs: runs,
              geometry: geometry,
              scroll: scroll,
              ink: ink,
              halo: halo,
              rangeColor: range,
              current: current,
              currentListenable: currentListenable,
              showRange: showRange,
            ),
          ),
        ),
      ),
    );
  }
}

/// Covers a held cell: the drawing it holds shows through faintly (the hold
/// line of [HoldRangePainter] runs over it).
class HeldCellVeil extends StatelessWidget {
  const HeldCellVeil({super.key, required this.drawnFrame});

  /// The frame whose drawing the cell holds (0-based).
  final int drawnFrame;

  @override
  Widget build(BuildContext context) {
    final veil = context.select<ThemeService, Color>(
      (t) => t.current.menuBgColor,
    );
    return Semantics(
      label: AppLocalizations.of(
        context,
      )!.frameStripHeldCellLabel(drawnFrame + 1),
      child: ColoredBox(color: veil.withValues(alpha: 0.6)),
    );
  }
}

/// How many cells a drawing lasts, "×3", for the corner of its drawn cell.
class HoldCountBadge extends StatelessWidget {
  const HoldCountBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = context.select<ThemeService, (Color, Color)>(
      (t) => (
        opaqueOver(t.current.menuBgColor, t.current.panelBgColor),
        t.current.menuTextColor,
      ),
    );
    // The cell keeps its size, so the count grows with the text size only a
    // little (it would cover the drawing and the hold line below it).
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return Semantics(
      label: AppLocalizations.of(context)!.frameStripHoldMenuItem,
      value: '$count',
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('holdCountBadge'),
          padding: const EdgeInsets.symmetric(horizontal: 2.5),
          decoration: BoxDecoration(
            // コマの長さの数はふつうの情報なので、下地（メニューの背景色）の
            // 上の文字色。下地は絵の上でも透けない色にする。
            color: background,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            '×$count',
            textScaler: scaler,
            style: TextStyle(
              fontSize: 10,
              height: 1.2,
              color: ink,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
