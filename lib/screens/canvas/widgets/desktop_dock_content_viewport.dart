import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../widgets/docked_panel_scope.dart';

/// The body of a desktop dock is resized in two deliberately different ways.
///
/// [DesktopDockContentMode.fit] is for complete visual objects (colour wheel,
/// canvas navigator, reference artwork). Width AND height determine the scale,
/// so the important visual object is never cropped by a narrow/short window.
///
/// [DesktopDockContentMode.scroll] is for collections (brushes, layers, tools).
/// Only width determines the scale. A smaller height reveals a scrollbar
/// instead of shrinking each row, and a larger height shows more rows.
enum DesktopDockContentMode { fit, scroll }

class DesktopDockContentViewport extends StatefulWidget {
  const DesktopDockContentViewport({
    super.key,
    required this.child,
    required this.mode,
    this.designWidth = 288,
    this.minimumContentHeight = 280,
  });

  final Widget child;
  final DesktopDockContentMode mode;
  final double designWidth;
  final double minimumContentHeight;

  @override
  State<DesktopDockContentViewport> createState() =>
      _DesktopDockContentViewportState();
}

class _DesktopDockContentViewportState
    extends State<DesktopDockContentViewport> {
  // ScrollbarとSingleChildScrollViewで同じコントローラーを共有する。
  // 渡さないとデスクトップではPrimaryScrollControllerに付かず、
  // 「ScrollController has no ScrollPosition attached」で落ちる。
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final mode = widget.mode;
    final designWidth = widget.designWidth;
    final minimumContentHeight = widget.minimumContentHeight;
    final docked = DockedPanelScope.of(context);
    // Desktop dock content is laid out at its real column width. Scaling a
    // mobile-sized list left large blank margins and duplicated window chrome.
    if (docked && mode == DesktopDockContentMode.scroll) {
      return SizedBox.expand(
        key: const ValueKey('desktopDockContentScale'),
        child: child,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
          return child;
        }

        final contentWidth = docked ? width : designWidth;
        final widthScale = width / contentWidth;
        // fit mode keeps the first, complete object (e.g. HSV wheel and its
        // heading) in view; further advanced controls can still scroll inside.
        final desiredScale = mode == DesktopDockContentMode.fit
            ? math.min(widthScale, height / minimumContentHeight)
            : widthScale;
        final scale = desiredScale.clamp(0.05, 3.0).toDouble();
        final contentHeight = math.max(height / scale, minimumContentHeight);
        final visualWidth = contentWidth * scale;
        final visualHeight = contentHeight * scale;
        // Matching layout dimensions on both axes means BoxFit.fill applies
        // exactly the SAME scale in X and Y; the colour wheel stays circular,
        // pointer coordinates remain accurate and list rows keep their ratio.
        final scaledChild = SizedBox(
          width: visualWidth,
          height: visualHeight,
          child: FittedBox(
            key: const ValueKey('desktopDockContentScale'),
            fit: BoxFit.fill,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: contentWidth,
              height: contentHeight,
              child: child,
            ),
          ),
        );

        if (mode == DesktopDockContentMode.scroll) {
          return ClipRect(
            child: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                key: const ValueKey('desktopDockVerticalScroll'),
                controller: _scrollController,
                primary: false,
                child: Align(alignment: Alignment.topLeft, child: scaledChild),
              ),
            ),
          );
        }
        return ClipRect(
          child: Align(alignment: Alignment.topCenter, child: scaledChild),
        );
      },
    );
  }
}
