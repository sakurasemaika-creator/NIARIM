import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../config/font_fallback.dart';
import 'drag_handle_bar.dart';
import 'fit_or_hide_title.dart';
import 'resize_corner_glyph.dart';

/// A button between the title and close in [FloatingWindowHeader].
class FloatingWindowAction {
  const FloatingWindowAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Key? key;
}

/// The header of a window floating over a screen, laid out like the canvas's
/// focus window: resize at the left end (drag left or up to grow; the window
/// keeps its bottom-right corner), the title over the drag handle in the
/// middle (drag it to move the window), then [actions] and close at the right
/// end. One 48px row.
class FloatingWindowHeader extends StatefulWidget {
  const FloatingWindowHeader({
    super.key,
    required this.title,
    required this.width,
    required this.background,
    required this.foreground,
    required this.onMove,
    required this.onResizeStart,
    required this.onResize,
    required this.closeTooltip,
    this.onClose,
    this.actions = const [],
    this.resizeKey,
    this.moveKey,
    this.closeKey,
  });

  static const double height = 48;

  /// Every control keeps 48 × 48 so a small window is still easy to press;
  /// windows using this header are at least [minWidthFor] wide.
  static const double controlWidth = 48;

  /// The gap between the window's own actions and close, so a tap near
  /// their boundary does not hit the other one.
  static const double closeGap = 8;

  /// The least room kept for the title and drag handle in the middle.
  static const double middleMinWidth = 40;

  /// The narrowest window that fits resize, [actionCount] actions, close and
  /// the drag handle at 48px each.
  static double minWidthFor({int actionCount = 0, bool withClose = true}) =>
      controlWidth * (1 + actionCount + (withClose ? 1 : 0)) +
      (actionCount > 0 && withClose ? closeGap : 0) +
      middleMinWidth;

  /// Only a window squeezed narrower than [minWidthFor] by the screen itself
  /// narrows its controls (never under 36).
  static double controlWidthFor(
    double windowWidth, {
    int actionCount = 0,
    bool withClose = true,
  }) {
    final need = minWidthFor(actionCount: actionCount, withClose: withClose);
    if (windowWidth >= need) return controlWidth;
    final count = 1 + actionCount + (withClose ? 1 : 0);
    final room =
        windowWidth -
        middleMinWidth -
        (actionCount > 0 && withClose ? closeGap : 0);
    return (room / count).clamp(36.0, controlWidth);
  }

  final String title;

  /// The window's width (narrow windows use narrower controls).
  final double width;
  final Color background;
  final Color foreground;

  /// Called with each move of the drag handle.
  final ValueChanged<Offset> onMove;

  /// Called when a resize drag starts; [onResize] then gets how far the
  /// pointer has moved since (left and up grow the window).
  final VoidCallback onResizeStart;
  final ValueChanged<Offset> onResize;

  /// Null hides close (the window is closed elsewhere).
  final VoidCallback? onClose;
  final String closeTooltip;
  final List<FloatingWindowAction> actions;
  final Key? resizeKey;
  final Key? moveKey;
  final Key? closeKey;

  @override
  State<FloatingWindowHeader> createState() => _FloatingWindowHeaderState();
}

class _FloatingWindowHeaderState extends State<FloatingWindowHeader> {
  Offset? _resizeStart;

  @override
  Widget build(BuildContext context) {
    final controlWidth = FloatingWindowHeader.controlWidthFor(
      widget.width,
      actionCount: widget.actions.length,
      withClose: widget.onClose != null,
    );
    const height = FloatingWindowHeader.height;
    Widget button(FloatingWindowAction action) => SizedBox(
      width: controlWidth,
      height: height,
      child: IconButton(
        key: action.key,
        tooltip: action.tooltip,
        constraints: BoxConstraints.tightFor(
          width: controlWidth,
          height: height,
        ),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        icon: Icon(action.icon, size: 18, color: widget.foreground),
        onPressed: action.onPressed,
      ),
    );
    return ColoredBox(
      color: widget.background,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            SizedBox(
              width: controlWidth,
              height: height,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpLeft,
                child: GestureDetector(
                  key: widget.resizeKey,
                  behavior: HitTestBehavior.opaque,
                  // The mark follows the finger from where it was pressed.
                  dragStartBehavior: DragStartBehavior.down,
                  onPanStart: (d) {
                    _resizeStart = d.globalPosition;
                    widget.onResizeStart();
                  },
                  onPanUpdate: (d) {
                    final start = _resizeStart;
                    if (start != null) {
                      widget.onResize(d.globalPosition - start);
                    }
                  },
                  onPanEnd: (_) => _resizeStart = null,
                  onPanCancel: () => _resizeStart = null,
                  child: Center(
                    child: ResizeCornerGlyph(
                      color: widget.foreground.withValues(alpha: 0.62),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: GestureDetector(
                  key: widget.moveKey,
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => widget.onMove(d.delta),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // A title that does not fit is not shown (no ellipsis).
                      DefaultTextStyle.merge(
                        textAlign: TextAlign.center,
                        style: localizedHeadingStyle(
                          context,
                          TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: widget.foreground,
                          ),
                        ),
                        child: FitOrHideTitle(widget.title),
                      ),
                      const SizedBox(height: 2),
                      const Center(
                        child: SizedBox(
                          width: DragHandleBar.barWidth,
                          height: 6,
                          child: DragHandleBar(gap: 1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            for (final action in widget.actions) button(action),
            if (widget.actions.isNotEmpty && widget.onClose != null)
              const SizedBox(width: FloatingWindowHeader.closeGap),
            if (widget.onClose != null)
              button(
                FloatingWindowAction(
                  key: widget.closeKey,
                  icon: Icons.close,
                  tooltip: widget.closeTooltip,
                  onPressed: widget.onClose,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
