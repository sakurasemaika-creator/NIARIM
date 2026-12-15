import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../engine/layer_compositor.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/layer.dart';
import '../../../services/project_service.dart';
import '../../../services/theme_service.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/floating_window_header.dart';
import '../../../widgets/frame_preview_background.dart';

/// A small view of the drawing area with the current canvas viewport.
class CanvasPreviewNavigator extends StatefulWidget {
  final String projectId;
  final String sceneId;
  final int frameIndex;
  final ValueListenable<Rect?> viewport;
  final ValueChanged<Offset> onNavigate;
  final VoidCallback onClose;
  final bool showCloseButton;

  /// Dragging the title moves the window (the phone's floating window).
  final ValueChanged<Offset>? onTitleDrag;

  /// The phone's floating window: a resize drag started, then how far the
  /// pointer has moved since (see [FloatingWindowHeader]).
  final VoidCallback? onResizeStart;
  final ValueChanged<Offset>? onResize;

  const CanvasPreviewNavigator({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    required this.viewport,
    required this.onNavigate,
    required this.onClose,
    this.showCloseButton = true,
    this.onTitleDrag,
    this.onResizeStart,
    this.onResize,
  });

  @override
  State<CanvasPreviewNavigator> createState() => _CanvasPreviewNavigatorState();
}

class _CanvasPreviewNavigatorState extends State<CanvasPreviewNavigator> {
  ui.Image? _image;
  bool _building = false;
  Timer? _timer;
  List<Layer>? _renderedLayers;
  int? _renderedRevision;
  int? _renderedPaper;
  bool _reportedError = false;

  (String, String, int) get _frame =>
      (widget.projectId, widget.sceneId, widget.frameIndex);

  @override
  void initState() {
    super.initState();
    _rebuild();
    // Refresh strokes at a bounded rate while keeping idle previews cached.
    _timer = Timer.periodic(
      const Duration(milliseconds: 900),
      (_) => _rebuild(),
    );
  }

  @override
  void didUpdateWidget(CanvasPreviewNavigator old) {
    super.didUpdateWidget(old);
    if (old.sceneId != widget.sceneId ||
        old.frameIndex != widget.frameIndex ||
        old.projectId != widget.projectId) {
      _image?.dispose();
      _image = null;
      _rebuild();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _rebuild() async {
    if (_building || !mounted) return;
    _building = true;
    final frame = _frame;
    final (projectId, sceneId, frameIndex) = frame;
    try {
      final ps = context.read<ProjectService>();
      final tm = ps.tileManagerOf(projectId);
      final layers = ps.layersOf(projectId, sceneId, frameIndex);
      final background = ps.projects
          .where((project) => project.id == projectId)
          .firstOrNull
          ?.backgroundColor;
      final paper = LayerCompositor.paperForBlendModes(layers, background);
      final revision = tm.rasterRevision;
      if (_image != null &&
          revision == _renderedRevision &&
          paper == _renderedPaper &&
          listEquals(layers, _renderedLayers)) {
        return;
      }
      final width = tm.canvasWidth, height = tm.canvasHeight;
      final keyframes = ps.frameKeyframes(projectId, sceneId, frameIndex);
      final full = await LayerCompositor.composite(
        tm,
        layers,
        (layer) => ps.tileKeyFor(projectId, sceneId, frameIndex, layer.id),
        width,
        height,
        keyframeOf: keyframes.keyframeOf,
        groupKeyframeOf: keyframes.groupKeyframeOf,
        transformOf: keyframes.transformOf,
        meshOf: keyframes.meshOf,
        paperColor: paper,
      );
      const maxSide = 200;
      final scale = maxSide / (width > height ? width : height);
      final outW = (width * scale).round().clamp(1, maxSide);
      final outH = (height * scale).round().clamp(1, maxSide);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        full,
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      full.dispose();
      final picture = recorder.endRecording();
      final ui.Image image;
      try {
        image = await picture.toImage(outW, outH);
      } finally {
        picture.dispose();
      }
      if (!mounted || frame != _frame) {
        image.dispose();
        return;
      }
      final old = _image;
      _renderedLayers = List.of(layers);
      _renderedRevision = revision;
      _renderedPaper = paper;
      _reportedError = false;
      setState(() => _image = image);
      old?.dispose();
    } catch (error, stack) {
      if (!_reportedError) {
        debugPrint('Canvas preview rendering failed: $error');
        debugPrintStack(stackTrace: stack);
        _reportedError = true;
      }
    } finally {
      _building = false;
      if (mounted && frame != _frame) unawaited(_rebuild());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = context.watch<ThemeService>().current;
    final scheme = Theme.of(context).colorScheme;
    final preview = _preview(scheme);
    // The tap/drag navigation is otherwise invisible, so a one-line hint
    // stays under the preview in both layouts.
    final hint = Text(
      l10n.canvasPreviewNavigatorHint,
      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      textAlign: TextAlign.center,
    );
    // PC/DeXモードのドックでは、見出しと閉じるボタンはペインが持つ。
    // 縮小した絵はペインの大きさに収めて中央へ置く。
    if (DockedPanelScope.of(context)) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(child: Center(child: preview)),
            const SizedBox(height: 4),
            hint,
          ],
        ),
      );
    }
    return Material(
      color: theme.panelBgColor,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            // The same header as the other floating windows.
            FloatingWindowHeader(
              title: l10n.canvasPreviewNavigatorTitle,
              width: box.maxWidth,
              background: theme.menuBgColor,
              foreground: theme.menuTextColor,
              resizeKey: const ValueKey('canvasPreviewNavigatorResize'),
              moveKey: const ValueKey('canvasPreviewNavigatorTitle'),
              closeKey: const ValueKey('canvasPreviewNavigatorClose'),
              onMove: (delta) => widget.onTitleDrag?.call(delta),
              onResizeStart: () => widget.onResizeStart?.call(),
              onResize: (moved) => widget.onResize?.call(moved),
              closeTooltip: l10n.commonClose,
              onClose: widget.showCloseButton ? widget.onClose : null,
            ),
            Expanded(child: Center(child: preview)),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: hint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(ColorScheme scheme) {
    final image = _image;
    return AspectRatio(
      aspectRatio: image == null ? 1 : image.width / image.height,
      child: ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: image == null
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  void navigate(Offset position) {
                    if (size.isEmpty) return;
                    widget.onNavigate(
                      Offset(
                        (position.dx / size.width).clamp(0.0, 1.0),
                        (position.dy / size.height).clamp(0.0, 1.0),
                      ),
                    );
                  }

                  return GestureDetector(
                    key: const ValueKey('canvasPreviewNavigatorImage'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => navigate(details.localPosition),
                    onPanStart: (details) => navigate(details.localPosition),
                    onPanUpdate: (details) => navigate(details.localPosition),
                    child: FramePreviewBackground(
                      backgroundColor:
                          context
                              .watch<ProjectService>()
                              .projects
                              .where((p) => p.id == widget.projectId)
                              .firstOrNull
                              ?.backgroundColor ??
                          0xFFFFFFFF,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RawImage(image: image, fit: BoxFit.fill),
                          ValueListenableBuilder<Rect?>(
                            valueListenable: widget.viewport,
                            builder: (context, viewport, _) => CustomPaint(
                              painter: _ViewportBorder(
                                viewport,
                                scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ViewportBorder extends CustomPainter {
  const _ViewportBorder(this.viewport, this.color);

  final Rect? viewport;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = viewport;
    if (rect == null) return;
    final bounds = Rect.fromLTRB(
      rect.left * size.width,
      rect.top * size.height,
      rect.right * size.width,
      rect.bottom * size.height,
    );
    final border = ui.Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white;
    canvas.drawRect(bounds, border);
    border
      ..strokeWidth = 1.5
      ..color = color;
    canvas.drawRect(bounds, border);
  }

  @override
  bool shouldRepaint(_ViewportBorder old) =>
      viewport != old.viewport || color != old.color;
}

/// The canvas preview as a small window over the phone's canvas, with the
/// same header as the other floating windows: drag the title to move it,
/// drag the mark at the top-left to resize it (the bottom-right corner
/// stays). It starts at the top right and stays on the screen.
class FloatingCanvasPreview extends StatefulWidget {
  const FloatingCanvasPreview({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
    required this.viewport,
    required this.onNavigate,
    required this.onClose,
  });

  final String projectId;
  final String sceneId;
  final int frameIndex;
  final ValueListenable<Rect?> viewport;
  final ValueChanged<Offset> onNavigate;
  final VoidCallback onClose;

  static const Size defaultSize = Size(200, 200);
  static const Size minSize = Size(160, 140);
  static const Size maxSize = Size(480, 480);

  @override
  State<FloatingCanvasPreview> createState() => _FloatingCanvasPreviewState();
}

class _FloatingCanvasPreviewState extends State<FloatingCanvasPreview> {
  Offset? _position;
  Size _size = FloatingCanvasPreview.defaultSize;
  Size? _resizeStartSize;
  Offset? _resizeCorner;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        Size fitted(Size wanted) => Size(
          wanted.width.clamp(
            math.min(FloatingCanvasPreview.minSize.width, constraints.maxWidth),
            math.min(FloatingCanvasPreview.maxSize.width, constraints.maxWidth),
          ),
          wanted.height.clamp(
            math.min(
              FloatingCanvasPreview.minSize.height,
              constraints.maxHeight,
            ),
            math.min(
              FloatingCanvasPreview.maxSize.height,
              constraints.maxHeight,
            ),
          ),
        );
        final size = fitted(_size);
        Offset bounded(Offset at, Size size) => Offset(
          at.dx.clamp(0.0, math.max(0.0, constraints.maxWidth - size.width)),
          at.dy.clamp(0.0, math.max(0.0, constraints.maxHeight - size.height)),
        );
        final position = bounded(
          _position ?? Offset(constraints.maxWidth - size.width - 16, 72),
          size,
        );
        return Stack(
          children: [
            Positioned(
              key: const ValueKey('canvasPreviewFloatingWindow'),
              left: position.dx,
              top: position.dy,
              width: size.width,
              height: size.height,
              child: CanvasPreviewNavigator(
                projectId: widget.projectId,
                sceneId: widget.sceneId,
                frameIndex: widget.frameIndex,
                viewport: widget.viewport,
                onNavigate: widget.onNavigate,
                onClose: widget.onClose,
                onTitleDrag: (delta) =>
                    setState(() => _position = position + delta),
                onResizeStart: () {
                  _resizeStartSize = size;
                  _resizeCorner = position + size.bottomRight(Offset.zero);
                },
                onResize: (moved) {
                  final start = _resizeStartSize;
                  final corner = _resizeCorner;
                  if (start == null || corner == null) return;
                  setState(() {
                    _size = fitted(
                      Size(start.width - moved.dx, start.height - moved.dy),
                    );
                    _position = bounded(
                      corner - _size.bottomRight(Offset.zero),
                      _size,
                    );
                  });
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
