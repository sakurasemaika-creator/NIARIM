import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../config/font_fallback.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/fit_or_hide_title.dart';
import '../../../widgets/resize_corner_glyph.dart';

/// The current focus-window header can host an action supplied by its child.
/// The child registers a builder so its action can live in the shared header
/// without moving its editing state out of the panel.
class FocusModeMenuController extends ChangeNotifier {
  WidgetBuilder? _headerMenuBuilder;

  WidgetBuilder? get headerMenuBuilder => _headerMenuBuilder;

  void setHeaderMenuBuilder(WidgetBuilder? builder) {
    if (identical(_headerMenuBuilder, builder)) return;
    _headerMenuBuilder = builder;
    notifyListeners();
  }
}

/// Exposes the shared header controller to the panel hosted inside the window.
class FocusModeMenuScope extends InheritedWidget {
  const FocusModeMenuScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final FocusModeMenuController controller;

  static FocusModeMenuController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FocusModeMenuScope>()
      ?.controller;

  @override
  bool updateShouldNotify(FocusModeMenuScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// A movable, collapsible and resizable control surface used while the canvas
/// is in a focused editing mode.
///
/// It starts at the bottom-right of its available canvas viewport. A single
/// header row holds resize, minimize, the title/move grip, an optional panel
/// menu and close. The body stays mounted while minimized so live edits and
/// previews are preserved.
class FocusModeMenu extends StatefulWidget {
  const FocusModeMenu({
    super.key,
    required this.child,
    required this.collapseTooltip,
    required this.expandTooltip,
    this.title = '',
    this.onClose,
    this.closeTooltip,
    this.maxWidth = 360,
    this.fillWidth = false,
    this.scrollBodyOnResize = true,
  });

  final Widget child;
  final String collapseTooltip;
  final String expandTooltip;
  final String title;
  final VoidCallback? onClose;
  final String? closeTooltip;

  /// Initial width. The resize handle can grow the menu up to the viewport.
  final double maxWidth;

  /// Kept for call-site clarity: bottom control bars start at [maxWidth].
  final bool fillWidth;

  /// Selection, filter and mesh controls can scroll when the user makes the
  /// window shorter. ColorAdjustSheet manages its own bounded inner scroll
  /// view and therefore leaves this false.
  final bool scrollBodyOnResize;

  @override
  State<FocusModeMenu> createState() => _FocusModeMenuState();
}

class _FocusModeMenuState extends State<FocusModeMenu> {
  static const double _edgeInset = 12;
  static const double _headerHeight = 48;

  /// Resize, minimize, the panel menu and close at 48px each, the gap before
  /// close (balanced on the left) and room for the drag handle: small windows
  /// keep buttons easy to press.
  static const double _minMenuWidth = 48.0 * 4 + 2 * 8 + 40;
  static const double _minMenuHeight = 124;
  static const double _maxMenuWidth = 640;

  final GlobalKey _surfaceKey = GlobalKey();
  final GlobalKey _contentKey = GlobalKey();
  double? _left;
  double _bottom = _edgeInset;
  double? _menuWidth;
  double? _menuHeight;
  bool _minimized = false;

  /// Whether [_menuWidth]/[_menuHeight] only hold the natural size frozen
  /// when minimizing (not a size the user dragged out). Such a size belongs
  /// to the content shown then: when the window shows other content (the
  /// selection tool after a mesh transform), it goes back to the natural
  /// size of that content.
  bool _sizeFrozenForMinimize = false;
  bool _naturalSizeOnRestore = false;
  Offset? _moveStartPosition;
  Offset? _moveStartOffset;
  Offset? _resizeStartPosition;
  Size? _resizeStartSize;
  double? _resizeStartLeft;
  double? _resizeStartBottom;
  final FocusModeMenuController _menuController = FocusModeMenuController();

  Size? get _measuredSurfaceSize {
    final renderObject = _surfaceKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.size;
    }
    return null;
  }

  void _toggleMinimized() {
    final measured = _measuredSurfaceSize;
    setState(() {
      if (!_minimized && measured != null) {
        // Freeze the current natural size when the user first minimizes.
        // Restoring then returns to exactly the same dimensions.
        if (_menuWidth == null && _menuHeight == null) {
          _sizeFrozenForMinimize = true;
        }
        _menuWidth ??= measured.width;
        _menuHeight ??= measured.height;
      }
      _minimized = !_minimized;
      if (!_minimized && _naturalSizeOnRestore) {
        _naturalSizeOnRestore = false;
        _dropFrozenSize();
      }
    });
  }

  void _dropFrozenSize() {
    if (!_sizeFrozenForMinimize) return;
    _sizeFrozenForMinimize = false;
    _menuWidth = null;
    _menuHeight = null;
  }

  @override
  void didUpdateWidget(covariant FocusModeMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title && _sizeFrozenForMinimize) {
      // Minimized, the frozen size still keeps the pill on screen; drop it
      // when the window opens again.
      if (_minimized) {
        _naturalSizeOnRestore = true;
      } else {
        _dropFrozenSize();
      }
    }
  }

  void _startMoving(DragStartDetails details, {required double left}) {
    _moveStartPosition = details.globalPosition;
    _moveStartOffset = Offset(left, _bottom);
  }

  void _moveBy(
    DragUpdateDetails details, {
    required Size expandedSize,
    required double viewportWidth,
    required double viewportHeight,
  }) {
    final startPosition = _moveStartPosition;
    final startOffset = _moveStartOffset;
    if (startPosition == null || startOffset == null) return;
    // Use the full pointer displacement from pan start. DragUpdateDetails.delta
    // omits Flutter's initial touch-slop distance and made the menu lag behind.
    final delta = details.globalPosition - startPosition;
    final maxLeft = math
        .max(_edgeInset, viewportWidth - expandedSize.width - _edgeInset)
        .toDouble();
    final maxBottom = math
        .max(_edgeInset, viewportHeight - expandedSize.height - _edgeInset)
        .toDouble();

    setState(() {
      _left = (startOffset.dx + delta.dx).clamp(_edgeInset, maxLeft).toDouble();
      // Screen Y grows downward; a positive bottom offset moves the menu up.
      _bottom = (startOffset.dy - delta.dy)
          .clamp(_edgeInset, maxBottom)
          .toDouble();
    });
  }

  void _startResizing(
    DragStartDetails details,
    Size expandedSize, {
    required double left,
  }) {
    _resizeStartPosition = details.globalPosition;
    // Read the live laid-out size at gesture start. The size calculated during
    // build may still be the provisional fallback on a first frame.
    final measured = _measuredSurfaceSize ?? expandedSize;
    _resizeStartSize = Size(
      _menuWidth ?? measured.width,
      _menuHeight ?? measured.height,
    );
    _resizeStartLeft = left;
    _resizeStartBottom = _bottom;
  }

  void _resizeBy(DragUpdateDetails details, {required double viewportHeight}) {
    final startPosition = _resizeStartPosition;
    final startSize = _resizeStartSize;
    final startLeft = _resizeStartLeft;
    final startBottom = _resizeStartBottom;
    if (startPosition == null ||
        startSize == null ||
        startLeft == null ||
        startBottom == null) {
      return;
    }

    final pointerDelta = details.globalPosition - startPosition;
    // The top-left grip is mirrored: drag left/up to grow. The bottom-right
    // corner stays anchored, so the window's left/top edges move with the grip.
    final maxRight = startLeft + startSize.width;
    final maxWidth = math
        .max(0.0, math.min(_maxMenuWidth, maxRight - _edgeInset))
        .toDouble();
    final minWidth = math.min(_minMenuWidth, maxWidth).toDouble();
    final bottomScreen = viewportHeight - startBottom;
    final maxHeight = math.max(0.0, bottomScreen - _edgeInset).toDouble();
    final minHeight = math.min(_minMenuHeight, maxHeight).toDouble();

    final nextWidth = (startSize.width - pointerDelta.dx)
        .clamp(minWidth, maxWidth)
        .toDouble();
    final nextHeight = (startSize.height - pointerDelta.dy)
        .clamp(minHeight, maxHeight)
        .toDouble();
    final nextLeft = maxRight - nextWidth;

    setState(() {
      _sizeFrozenForMinimize = false;
      _naturalSizeOnRestore = false;
      _menuWidth = nextWidth;
      _menuHeight = nextHeight;
      _left = nextLeft;
      _bottom = startBottom;
    });
  }

  Widget _buildMoveDragTarget({
    required Key key,
    required Widget child,
    required double left,
    required Size expandedSize,
    required double viewportWidth,
    required double viewportHeight,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) => _startMoving(details, left: left),
        onPanUpdate: (details) => _moveBy(
          details,
          expandedSize: expandedSize,
          viewportWidth: viewportWidth,
          viewportHeight: viewportHeight,
        ),
        onPanEnd: (_) {
          _moveStartPosition = null;
          _moveStartOffset = null;
        },
        onPanCancel: () {
          _moveStartPosition = null;
          _moveStartOffset = null;
        },
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return FocusModeMenuScope(
      controller: _menuController,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
            return const SizedBox.shrink();
          }

          final viewportWidth = constraints.maxWidth;
          final viewportHeight = constraints.maxHeight;
          final maxWidth = math
              .max(0.0, math.min(_maxMenuWidth, viewportWidth - _edgeInset * 2))
              .toDouble();
          final minWidth = math.min(_minMenuWidth, maxWidth).toDouble();
          final initialWidth = math.min(widget.maxWidth, maxWidth).toDouble();
          final menuWidth = (_menuWidth ?? initialWidth)
              .clamp(minWidth, maxWidth)
              .toDouble();
          // Every header control keeps 48 × 48; only a screen too narrow for
          // the minimum width squeezes them (never under 36).
          final headerControlWidth = menuWidth >= _minMenuWidth
              ? _headerHeight
              : ((menuWidth - 56) / 4).clamp(36.0, _headerHeight).toDouble();

          final maxMenuHeight = math
              .max(0.0, viewportHeight - _edgeInset * 2)
              .toDouble();
          final minMenuHeight = math
              .min(_minMenuHeight, maxMenuHeight)
              .toDouble();
          final bodyMaxHeight = math
              .max(0.0, maxMenuHeight - _headerHeight)
              .toDouble();
          final measured = _measuredSurfaceSize;
          final estimatedHeight = math.min(maxMenuHeight, 420).toDouble();
          final expandedHeight =
              (_menuHeight ?? measured?.height ?? estimatedHeight)
                  .clamp(minMenuHeight, maxMenuHeight)
                  .toDouble();
          final expandedSize = Size(menuWidth, expandedHeight);

          // While minimized, clamp against the restored size rather than the
          // small header pill so expanding can never happen off-screen.
          final maxLeft = math
              .max(_edgeInset, viewportWidth - expandedSize.width - _edgeInset)
              .toDouble();
          final maxBottom = math
              .max(
                _edgeInset,
                viewportHeight - expandedSize.height - _edgeInset,
              )
              .toDouble();
          final initialLeft = math
              .max(_edgeInset, viewportWidth - expandedSize.width - _edgeInset)
              .toDouble();
          final left = (_left ?? initialLeft)
              .clamp(_edgeInset, maxLeft)
              .toDouble();
          final bottom = _bottom.clamp(_edgeInset, maxBottom).toDouble();

          final bodyHeight = _menuHeight == null
              ? null
              : (_menuHeight! - _headerHeight)
                    .clamp(0.0, bodyMaxHeight)
                    .toDouble();

          // Keep the content subtree under a stable GlobalKey when the
          // resizable viewport adds/removes its scroll view. Stateful editors
          // (notably color adjustment and live filters) must not be recreated.
          final content = KeyedSubtree(
            key: _contentKey,
            child: SizedBox(width: menuWidth, child: widget.child),
          );
          final Widget body = SizedBox(
            width: menuWidth,
            height: bodyHeight,
            child: widget.scrollBodyOnResize
                ? (bodyHeight == null
                      ? content
                      : SingleChildScrollView(primary: false, child: content))
                : Align(
                    alignment: Alignment.topLeft,
                    heightFactor: bodyHeight == null ? 1 : null,
                    child: content,
                  ),
          );

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                bottom: bottom,
                child: KeyedSubtree(
                  key: const ValueKey('focus-mode-menu-surface'),
                  child: Material(
                    key: _surfaceKey,
                    color: scheme.surface,
                    surfaceTintColor: Colors.transparent,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: AnimatedSize(
                      // OSの「動きを減らす」設定では大きさの変化の
                      // アニメーションを出さない。
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListenableBuilder(
                            listenable: _menuController,
                            builder: (context, _) {
                              final headerMenuBuilder =
                                  _menuController.headerMenuBuilder;
                              return SizedBox(
                                key: const ValueKey('focus-mode-menu-header'),
                                width: menuWidth,
                                height: _headerHeight,
                                child: Row(
                                  children: [
                                    // Top-left resize handle: drag left/up to grow.
                                    SizedBox(
                                      width: headerControlWidth,
                                      height: _headerHeight,
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.resizeUpLeft,
                                        child: GestureDetector(
                                          key: const ValueKey(
                                            'focus-mode-menu-resize-handle',
                                          ),
                                          behavior: HitTestBehavior.opaque,
                                          onPanStart: (details) =>
                                              _startResizing(
                                                details,
                                                expandedSize,
                                                left: left,
                                              ),
                                          onPanUpdate: (details) => _resizeBy(
                                            details,
                                            viewportHeight: viewportHeight,
                                          ),
                                          onPanEnd: (_) {
                                            _resizeStartPosition = null;
                                            _resizeStartSize = null;
                                            _resizeStartLeft = null;
                                            _resizeStartBottom = null;
                                          },
                                          onPanCancel: () {
                                            _resizeStartPosition = null;
                                            _resizeStartSize = null;
                                            _resizeStartLeft = null;
                                            _resizeStartBottom = null;
                                          },
                                          child: Center(
                                            child: ResizeCornerGlyph(
                                              key: const ValueKey(
                                                'focus-mode-menu-resize-handle-icon',
                                              ),
                                              color: scheme.onSurfaceVariant
                                                  .withValues(alpha: 0.62),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Minimize/restore sits immediately beside resize.
                                    SizedBox(
                                      width: headerControlWidth,
                                      height: _headerHeight,
                                      child: IconButton(
                                        key: const ValueKey(
                                          'focus-mode-menu-toggle',
                                        ),
                                        tooltip: _minimized
                                            ? widget.expandTooltip
                                            : widget.collapseTooltip,
                                        visualDensity: VisualDensity.compact,
                                        constraints: BoxConstraints.tightFor(
                                          width: headerControlWidth,
                                          height: _headerHeight,
                                        ),
                                        padding: EdgeInsets.zero,
                                        // 窓は下の端で止まっていて、最小化
                                        // すると下へ縮み、戻すと上へ伸びる。
                                        // 矢印はその向き（キャンバスの下の
                                        // 段の開閉の矢印と同じ決まり）。
                                        icon: Icon(
                                          _minimized
                                              ? Icons.expand_less
                                              : Icons.expand_more,
                                          size: 20,
                                        ),
                                        onPressed: _toggleMinimized,
                                      ),
                                    ),
                                    // Balances the gap before close so the
                                    // title and handle stay centred.
                                    if (headerMenuBuilder != null &&
                                        widget.onClose != null)
                                      const SizedBox(width: 8),
                                    // Keep the title and move grip compactly
                                    // stacked inside the same single-row header.
                                    Expanded(
                                      child: _buildMoveDragTarget(
                                        key: const ValueKey(
                                          'focus-mode-menu-drag-handle',
                                        ),
                                        left: left,
                                        expandedSize: expandedSize,
                                        viewportWidth: viewportWidth,
                                        viewportHeight: viewportHeight,
                                        child: Center(
                                          child: SizedBox(
                                            width: double.infinity,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                // A title that does not fit is
                                                // not shown (no ellipsis): it is
                                                // still read out and on hover.
                                                DefaultTextStyle.merge(
                                                  key: const ValueKey(
                                                    'focus-mode-menu-title',
                                                  ),
                                                  textAlign: TextAlign.center,
                                                  style: localizedHeadingStyle(
                                                    context,
                                                    TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: scheme.onSurface,
                                                    ),
                                                  ),
                                                  child: FitOrHideTitle(
                                                    widget.title,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                // The app's drag handle (the same bar
                                                // as sheets and the floating preview).
                                                const Center(
                                                  child: SizedBox(
                                                    key: ValueKey(
                                                      'focus-mode-menu-move-grip-handle',
                                                    ),
                                                    width:
                                                        DragHandleBar.barWidth,
                                                    height: 6,
                                                    child: DragHandleBar(
                                                      gap: 1,
                                                      barKey: ValueKey(
                                                        'focus-mode-menu-move-grip',
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Panels without contextual actions omit this
                                    // slot entirely, keeping the close button adjacent.
                                    if (headerMenuBuilder != null)
                                      SizedBox(
                                        width: headerControlWidth,
                                        height: _headerHeight,
                                        child: headerMenuBuilder(context),
                                      ),
                                    // A gap so a tap meant for the menu does
                                    // not close the window.
                                    if (headerMenuBuilder != null &&
                                        widget.onClose != null)
                                      const SizedBox(width: 8),
                                    if (widget.onClose != null)
                                      SizedBox(
                                        width: headerControlWidth,
                                        height: _headerHeight,
                                        child: IconButton(
                                          key: const ValueKey(
                                            'focus-mode-menu-close',
                                          ),
                                          tooltip: widget.closeTooltip ?? '',
                                          visualDensity: VisualDensity.compact,
                                          constraints: BoxConstraints.tightFor(
                                            width: headerControlWidth,
                                            height: _headerHeight,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.close,
                                            size: 18,
                                          ),
                                          onPressed: widget.onClose,
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: menuWidth,
                              maxHeight: bodyMaxHeight,
                            ),
                            child: TickerMode(
                              enabled: !_minimized,
                              child: Visibility(
                                visible: !_minimized,
                                maintainState: true,
                                maintainAnimation: true,
                                child: body,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _menuController.dispose();
    super.dispose();
  }
}
