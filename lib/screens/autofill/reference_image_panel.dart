import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/smart_autofill_engine.dart';
import '../../l10n/app_localizations.dart';
import '../../models/autofill_preset.dart';
import '../../utils/bounded_image_decode.dart';

/// Setup-time reference line art for an autofill preset.
///
/// The person loads a background-transparent line drawing and taps where
/// each part is. A tapped part paints the area enclosed around the tap in
/// its colour (all reference lines combined form the boundaries, so no
/// single part outline has to close on its own), and a leader line runs
/// from the tap point to the part name beside the image. Which part an
/// unseeded area belongs to follows position first — adjacency to the
/// seeded areas, the order the parts sit in (above/below, left/right),
/// and nesting (which part encloses which, measured here); the
/// measured size ratio only
/// tips nearly-even cases, so a shadow that grows or shrinks between
/// scenes stays on the side it sits.
///
/// Tapping a non-transparent pixel (a line, or a picture with no
/// transparency at all) shows a speech bubble asking for a transparent
/// area instead of placing a part. The image can be pinched, dragged,
/// or moved and zoomed with the + / − / hand buttons so small areas
/// stay easy to tap; leader lines and labels follow the view. With a
/// mouse, pen tablet, or monitor attached: the wheel zooms at the
/// cursor, right- or middle-drag moves, a pen tap places like a finger,
/// and after tapping the image the keyboard zooms (+ / −), moves
/// (arrow keys), resets (0), and toggles the hand (H).
///
/// The decision reuses [SmartAutofillEngine] at its capped analysis size,
/// so this preview stays light on low-end phones. Canvas-mode UI is not
/// involved; this panel lives only in the preset settings.
///
/// In the settings list the panel is a compact preview without the
/// zoom/move controls; tapping colours happens on a near-full-screen
/// page ([expanded]) where the + / − / hand controls live, so small
/// areas stay easy to tap.
class ReferenceImagePanel extends StatefulWidget {
  const ReferenceImagePanel({
    super.key,
    required this.imagePath,
    required this.parts,
    required this.partName,
    required this.onTapImage,
    required this.onTapPart,
    this.onAreaRatios,
    this.maxHeight,
    this.expanded = false,
    this.showViewControls = true,
    this.previewOnly = false,
  });

  final String imagePath;
  final List<AutofillPart> parts;
  final String Function(AutofillPart part) partName;

  /// Tap on the image at normalized (0..1) coordinates.
  final void Function(double x, double y) onTapImage;

  /// Tap on a part name beside the image.
  final void Function(AutofillPart part) onTapPart;

  /// Each placed part's measured share of the painted object, by part
  /// id, and which part encloses which (an eye inside the face;
  /// null when not nested), reported after a repaint so the preset
  /// can store them as the size-ratio and nesting clues. The order
  /// the parts sit in comes from the tap positions themselves.
  final void Function(
    Map<String, double> ratios,
    Map<String, String?> parentIds,
  )?
  onAreaRatios;

  /// Tallest the panel may be (short landscape screens pass a smaller
  /// cap so the section and the part list below it both fit). The
  /// panel otherwise grows past its usual height when many placed
  /// parts need label rows beside the image.
  final double? maxHeight;

  /// Near-full-screen colour-setting page: the panel fills the space
  /// it is given instead of the compact settings-preview size.
  final bool expanded;

  /// The + / − / hand buttons. They live on the expanded
  /// colour-setting page, not on the settings preview.
  final bool showViewControls;

  /// Settings-list preview: no zoom/pan and no part placement; a tap
  /// anywhere is reported through [onTapImage] so the caller can open
  /// the expanded colour-setting page.
  final bool previewOnly;

  @override
  State<ReferenceImagePanel> createState() => _ReferenceImagePanelState();
}

class _ReferenceImagePanelState extends State<ReferenceImagePanel> {
  ui.Image? _lineArt;
  ui.Image? _painted;
  int _imageWidth = 0;
  int _imageHeight = 0;
  String _signature = '';

  /// Alpha of the reference image at preview resolution, for telling a
  /// transparent tap from a tap on a line.
  Uint8List? _alpha;
  int _alphaWidth = 0;
  int _alphaHeight = 0;

  // View transform over the fitted image rect: pinch, drag, and the
  // + / − / hand buttons all move these two values.
  double _scale = 1;
  Offset _offset = Offset.zero;
  bool _panMode = false;
  double _gestureStartScale = 1;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;

  final FocusNode _focusNode = FocusNode();
  int _dragButtons = 0;
  Offset _dragLast = Offset.zero;

  /// Where the speech bubble points, in panel coordinates, while shown.
  Offset? _bubbleAt;
  int _bubbleToken = 0;

  List<AutofillPart> get _placed => [
    for (final part in widget.parts)
      if (part.referenceX != null && part.referenceY != null) part,
  ];

  String get _currentSignature =>
      '${widget.imagePath}|${_placed.map((p) => '${p.id}:${p.color}:${p.referenceX}:${p.referenceY}').join(',')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReferenceImagePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentSignature != _signature) _load();
  }

  Future<void> _load() async {
    final signature = _currentSignature;
    _signature = signature;
    try {
      if (await File(widget.imagePath).length() > maxImageFileBytes) {
        throw const FormatException('Image file is too large');
      }
      final bytes = await File(widget.imagePath).readAsBytes();
      // The analysis runs at 256px and the panel shows a preview, so
      // the preview bound is plenty; past it the image is scaled
      // down instead of decoded at full size.
      final image = await decodeBoundedImage(bytes, ImageDecodeLimits.preview);
      final boundary = await _boundaryOf(image);
      final painted = await _paint(image, boundary);
      if (!mounted || signature != _signature) return;
      setState(() {
        _lineArt = image;
        _painted = painted;
        _imageWidth = image.width;
        _imageHeight = image.height;
        _alpha = boundary.$3;
        _alphaWidth = boundary.$1;
        _alphaHeight = boundary.$2;
      });
    } catch (_) {
      if (mounted && signature == _signature) {
        setState(() {
          _lineArt = null;
          _painted = null;
        });
      }
    }
  }

  /// The reference image's alpha at preview resolution: the boundary
  /// map for painting, and the transparency test for taps.
  Future<(int, int, Uint8List)> _boundaryOf(ui.Image image) async {
    final (width, height) = SmartAutofillEngine.analysisSize(
      image.width,
      image.height,
      longEdgeCap: SmartAutofillEngine.previewMaxLongEdge,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final small = await recorder.endRecording().toImage(width, height);
    final rgba = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    final boundary = Uint8List(width * height);
    if (rgba != null) {
      for (var i = 0; i < boundary.length; i++) {
        boundary[i] = rgba.getUint8(i * 4 + 3);
      }
    }
    return (width, height, boundary);
  }

  /// Paints each placed part's enclosed area in its colour. The boundary
  /// is the reference line art's alpha; seeds are the tap points. The
  /// engine's geodesic decision follows adjacency and relative position
  /// first, with the size ratio only as a capped bonus.
  Future<ui.Image?> _paint(
    ui.Image image,
    (int, int, Uint8List) boundaryData,
  ) async {
    final placed = _placed;
    if (placed.isEmpty) return null;
    final (width, height, boundary) = boundaryData;
    final result = SmartAutofillEngine.decide(
      SmartAutofillInput(
        width: width,
        height: height,
        boundary: boundary,
        labelCount: placed.length + 1,
        seeds: [
          for (var i = 0; i < placed.length; i++)
            SmartAutofillSeed(
              label: i + 1,
              points: Float32List.fromList([
                placed[i].referenceX! * (width - 1),
                placed[i].referenceY! * (height - 1),
              ]),
              radius: 1.5,
            ),
        ],
      ),
    );
    final objectArea = result.labelAreas
        .skip(1)
        .fold<int>(0, (sum, area) => sum + area);
    if (objectArea > 0) {
      final parents = SmartAutofillEngine.measureParents(
        result.labels,
        width,
        height,
        placed.length + 1,
      );
      widget.onAreaRatios?.call(
        {
          for (var i = 0; i < placed.length; i++)
            placed[i].id: result.labelAreas[i + 1] / objectArea,
        },
        {
          for (var i = 0; i < placed.length; i++)
            placed[i].id: parents[i + 1] > 0
                ? placed[parents[i + 1] - 1].id
                : null,
        },
      );
    }
    final pixels = Uint8List(width * height * 4);
    for (var i = 0; i < result.labels.length; i++) {
      final label = result.labels[i];
      if (label == 0 || boundary[i] >= 200) continue;
      final color = placed[label - 1].color;
      pixels[i * 4] = (color >> 16) & 0xFF;
      pixels[i * 4 + 1] = (color >> 8) & 0xFF;
      pixels[i * 4 + 2] = color & 0xFF;
      pixels[i * 4 + 3] = 255;
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  /// The fitted image rect under the current zoom/pan view.
  Rect _viewRect(Rect fitted) {
    final width = fitted.width * _scale;
    final height = fitted.height * _scale;
    return Rect.fromLTWH(
      fitted.center.dx - width / 2 + _offset.dx,
      fitted.center.dy - height / 2 + _offset.dy,
      width,
      height,
    );
  }

  Offset _clampOffset(Offset offset, Size area) => Offset(
    offset.dx.clamp(-area.width, area.width),
    offset.dy.clamp(-area.height, area.height),
  );

  void _zoomBy(double factor, Size area) {
    setState(() {
      _scale = (_scale * factor).clamp(1.0, 8.0);
      _offset = _scale <= 1 ? Offset.zero : _clampOffset(_offset, area);
    });
  }

  /// Zoom keeping the image point under [focal] (mouse wheel) in place.
  void _zoomAt(double factor, Offset focal, Rect fitted, Size area) {
    setState(() {
      final next = (_scale * factor).clamp(1.0, 8.0);
      if (next == _scale) return;
      final centre = fitted.center + _offset;
      _offset = next <= 1
          ? Offset.zero
          : _clampOffset(
              focal - fitted.center - (focal - centre) * (next / _scale),
              area,
            );
      _scale = next;
    });
  }

  KeyEventResult _onKey(KeyEvent event, Size area) {
    if (widget.previewOnly) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    const step = 24.0;
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(1.25, area);
    } else if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(1 / 1.25, area);
    } else if (key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0) {
      setState(() {
        _scale = 1;
        _offset = Offset.zero;
      });
    } else if (key == LogicalKeyboardKey.keyH) {
      setState(() => _panMode = !_panMode);
    } else if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _panMode = false;
        _bubbleAt = null;
      });
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _offset = _clampOffset(
          _offset +
              Offset(
                key == LogicalKeyboardKey.arrowLeft
                    ? step
                    : key == LogicalKeyboardKey.arrowRight
                    ? -step
                    : 0,
                key == LogicalKeyboardKey.arrowUp
                    ? step
                    : key == LogicalKeyboardKey.arrowDown
                    ? -step
                    : 0,
              ),
          area,
        );
      });
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  /// Alpha (0 transparent .. 255 opaque) at normalized image coords.
  int _alphaAt(double x, double y) {
    final alpha = _alpha;
    if (alpha == null || _alphaWidth == 0 || _alphaHeight == 0) return 0;
    final px = (x * (_alphaWidth - 1)).round().clamp(0, _alphaWidth - 1);
    final py = (y * (_alphaHeight - 1)).round().clamp(0, _alphaHeight - 1);
    return alpha[py * _alphaWidth + px];
  }

  void _showBubble(Offset at) {
    final token = ++_bubbleToken;
    setState(() => _bubbleAt = at);
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
      if (mounted && token == _bubbleToken) {
        setState(() => _bubbleAt = null);
      }
    });
  }

  void _handleTap(Offset local, Rect rect) {
    final x = rect.width == 0 ? 0.5 : (local.dx - rect.left) / rect.width;
    final y = rect.height == 0 ? 0.5 : (local.dy - rect.top) / rect.height;
    // The settings preview only opens the colour-setting page; it
    // never places a part or shows the transparent-area bubble.
    if (widget.previewOnly) {
      widget.onTapImage(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
      return;
    }
    // Until the image (and its alpha) has loaded, a tap cannot be
    // told apart from a tap on a line, so it places nothing.
    if (_panMode || rect.width == 0 || _alpha == null) return;
    if (x < 0 || x > 1 || y < 0 || y > 1) return;
    // A line (or a picture with no transparency) is not a place a part
    // can be set: ask for a transparent area with a speech bubble.
    if (_alphaAt(x, y) >= 64) {
      _showBubble(local);
      return;
    }
    setState(() => _bubbleAt = null);
    widget.onTapImage(x, y);
  }

  Widget _viewButton({
    required String keyName,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool selected = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        key: ValueKey(keyName),
        tooltip: tooltip,
        iconSize: 18,
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final placed = _placed;
    return LayoutBuilder(
      builder: (context, constraints) {
        // On a wide monitor the settings preview keeps the image and
        // its labels together instead of stretching the checkerboard
        // (and every leader line) across the whole window. The
        // expanded colour-setting page uses nearly the whole screen
        // so small areas stay easy to tap.
        final panelWidth = widget.expanded
            ? constraints.maxWidth
            : math.min(constraints.maxWidth, 640.0);
        final desiredHeight = (placed.length * 24.0).clamp(300.0, 420.0);
        final height = widget.expanded && constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : widget.maxHeight == null
            ? desiredHeight
            : math.min(desiredHeight, widget.maxHeight!);
        final labelWidth = placed.isEmpty
            ? 0.0
            : math.min(
                widget.expanded ? 180.0 : 132.0,
                panelWidth * (widget.expanded ? 0.28 : 0.34),
              );
        final imageArea = Size(panelWidth - labelWidth, height);
        final rect = _viewRect(_containRect(imageArea));
        final labelTops = _labelTops(placed, rect, height);
        final l10n = AppLocalizations.of(context);
        return SizedBox(
          width: panelWidth,
          height: height,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.fromLTWH(0, 0, imageArea.width, height),
                child: ClipRect(
                  child: Focus(
                    focusNode: _focusNode,
                    onKeyEvent: (node, event) => _onKey(event, imageArea),
                    child: Listener(
                      onPointerSignal: (event) {
                        if (!widget.previewOnly &&
                            event is PointerScrollEvent) {
                          _zoomAt(
                            event.scrollDelta.dy < 0 ? 1.15 : 1 / 1.15,
                            event.localPosition,
                            _containRect(imageArea),
                            imageArea,
                          );
                        }
                      },
                      onPointerDown: (event) {
                        _focusNode.requestFocus();
                        // Right- or middle-drag moves the view, as on a
                        // desktop canvas; a pen tip or finger tap places.
                        if (!widget.previewOnly &&
                            event.buttons &
                                    (kSecondaryMouseButton |
                                        kMiddleMouseButton) !=
                                0) {
                          _dragButtons = event.buttons;
                          _dragLast = event.localPosition;
                        }
                      },
                      onPointerMove: (event) {
                        if (_dragButtons == 0) return;
                        setState(() {
                          _offset = _clampOffset(
                            _offset + (event.localPosition - _dragLast),
                            imageArea,
                          );
                        });
                        _dragLast = event.localPosition;
                      },
                      onPointerUp: (_) => _dragButtons = 0,
                      onPointerCancel: (_) => _dragButtons = 0,
                      child: MouseRegion(
                        cursor: _panMode
                            ? SystemMouseCursors.grab
                            : SystemMouseCursors.precise,
                        child: GestureDetector(
                          key: const ValueKey('autofill-reference-image'),
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) =>
                              _handleTap(details.localPosition, rect),
                          onScaleStart: widget.previewOnly
                              ? null
                              : (details) {
                                  _gestureStartScale = _scale;
                                  _gestureStartOffset = _offset;
                                  _gestureStartFocal = details.localFocalPoint;
                                },
                          onScaleUpdate: widget.previewOnly
                              ? null
                              : (details) {
                                  setState(() {
                                    _scale =
                                        (_gestureStartScale * details.scale)
                                            .clamp(1.0, 8.0);
                                    _offset = _scale <= 1
                                        ? Offset.zero
                                        : _clampOffset(
                                            _gestureStartOffset +
                                                (details.localFocalPoint -
                                                    _gestureStartFocal),
                                            imageArea,
                                          );
                                  });
                                },
                          child: CustomPaint(
                            painter: _CheckerPainter(
                              Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                            ),
                            child: Stack(
                              children: [
                                if (_painted != null)
                                  Positioned.fromRect(
                                    rect: rect,
                                    child: RawImage(
                                      image: _painted,
                                      fit: BoxFit.fill,
                                      filterQuality: FilterQuality.none,
                                    ),
                                  ),
                                Positioned.fromRect(
                                  rect: rect,
                                  child: _lineArt == null
                                      ? Image.file(
                                          File(widget.imagePath),
                                          fit: BoxFit.fill,
                                          cacheWidth:
                                              ImageDecodeLimits.preview.maxEdge,
                                          cacheHeight:
                                              ImageDecodeLimits.preview.maxEdge,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.broken_image_outlined,
                                          ),
                                        )
                                      : RawImage(
                                          image: _lineArt,
                                          fit: BoxFit.fill,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Zoom and move controls, beside pinch and drag: + and −
              // zoom, the hand toggles move-only mode so a drag never
              // places a part by accident.
              if (widget.showViewControls)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Row(
                    children: [
                      _viewButton(
                        keyName: 'autofill-reference-zoom-in',
                        icon: Icons.add,
                        tooltip: l10n?.autofillReferenceZoomIn ?? 'Zoom in',
                        onPressed: () => _zoomBy(1.4, imageArea),
                      ),
                      const SizedBox(width: 6),
                      _viewButton(
                        keyName: 'autofill-reference-zoom-out',
                        icon: Icons.remove,
                        tooltip: l10n?.autofillReferenceZoomOut ?? 'Zoom out',
                        onPressed: () => _zoomBy(1 / 1.4, imageArea),
                      ),
                      const SizedBox(width: 6),
                      _viewButton(
                        keyName: 'autofill-reference-pan',
                        icon: Icons.pan_tool_outlined,
                        tooltip: l10n?.autofillReferencePan ?? 'Move',
                        selected: _panMode,
                        onPressed: () => setState(() => _panMode = !_panMode),
                      ),
                    ],
                  ),
                ),
              if (_bubbleAt != null) _bubble(imageArea, height, l10n),
              // Leader lines from each tap point to its name beside the
              // image, with a dot on the tap point.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _LeaderPainter(
                      points: [
                        for (final part in placed)
                          Offset(
                            rect.left + part.referenceX! * rect.width,
                            rect.top + part.referenceY! * rect.height,
                          ),
                      ],
                      labelLeft: imageArea.width + 6,
                      labelTops: labelTops,
                      colors: [for (final part in placed) Color(part.color)],
                      lineColor: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < placed.length; i++)
                Positioned(
                  left: imageArea.width + 10,
                  top: labelTops[i],
                  width: labelWidth - 10,
                  child: InkWell(
                    key: ValueKey('autofill-reference-label-${placed[i].id}'),
                    onTap: () => widget.previewOnly
                        ? widget.onTapImage(
                            placed[i].referenceX!,
                            placed[i].referenceY!,
                          )
                        : widget.onTapPart(placed[i]),
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Color(placed[i].color),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.partName(placed[i]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// The "tap a transparent area" speech bubble, kept inside the
  /// image area with its tail on the tap point. Near the top it
  /// flips below the tap instead of covering it.
  Widget _bubble(Size imageArea, double height, AppLocalizations? l10n) {
    final at = _bubbleAt!;
    final bubbleWidth = math.min(180.0, math.max(120.0, imageArea.width - 8));
    final left = (at.dx - bubbleWidth / 2)
        .clamp(4.0, math.max(4.0, imageArea.width - bubbleWidth - 4))
        .toDouble();
    final below = at.dy < 28;
    final top = (below ? at.dy + 14 : at.dy - 64)
        .clamp(4.0, math.max(4.0, height - 56))
        .toDouble();
    final tailLeft = (at.dx - left - 7).clamp(8.0, bubbleWidth - 22).toDouble();
    final color = Theme.of(context).colorScheme.inverseSurface;
    final tail = Padding(
      padding: EdgeInsets.only(left: tailLeft),
      child: CustomPaint(
        size: const Size(14, 8),
        painter: _BubbleTailPainter(color, flip: below),
      ),
    );
    final body = Material(
      key: const ValueKey('autofill-reference-transparent-bubble'),
      color: color,
      borderRadius: BorderRadius.circular(10),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Text(
          l10n?.autofillReferenceTapTransparent ??
              'Please tap a transparent area',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onInverseSurface,
          ),
        ),
      ),
    );
    return Positioned(
      left: left,
      top: top,
      width: bubbleWidth,
      child: IgnorePointer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: below ? [tail, body] : [body, tail],
        ),
      ),
    );
  }

  Rect _containRect(Size area) {
    if (_imageWidth == 0 || _imageHeight == 0) {
      return Rect.fromLTWH(8, 8, area.width - 16, area.height - 16);
    }
    final scale = math.min(
      (area.width - 16) / _imageWidth,
      (area.height - 16) / _imageHeight,
    );
    final width = _imageWidth * scale;
    final height = _imageHeight * scale;
    return Rect.fromLTWH(
      (area.width - width) / 2,
      (area.height - height) / 2,
      width,
      height,
    );
  }

  /// Label rows beside the image, near each tap's height but never
  /// overlapping: sorted by height, pushed apart, then pulled back up.
  List<double> _labelTops(List<AutofillPart> placed, Rect rect, double height) {
    // Many placed parts share the panel height instead of pushing
    // the first labels above the panel.
    final rowHeight = placed.isEmpty
        ? 24.0
        : math.min(24.0, height / placed.length);
    final order = [for (var i = 0; i < placed.length; i++) i]
      ..sort((a, b) => placed[a].referenceY!.compareTo(placed[b].referenceY!));
    final tops = List<double>.filled(placed.length, 0);
    var next = 0.0;
    for (final i in order) {
      final wanted = rect.top + placed[i].referenceY! * rect.height - 9;
      tops[i] = math.max(wanted, next);
      next = tops[i] + rowHeight;
    }
    var limit = height - rowHeight;
    for (final i in order.reversed) {
      if (tops[i] > limit) tops[i] = limit;
      limit = tops[i] - rowHeight;
    }
    return tops;
  }
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 12.0;
    final paint = Paint()..color = color;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        if (((x / cell).floor() + (y / cell).floor()).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter oldDelegate) => oldDelegate.color != color;
}

class _LeaderPainter extends CustomPainter {
  const _LeaderPainter({
    required this.points,
    required this.labelLeft,
    required this.labelTops,
    required this.colors,
    required this.lineColor,
  });

  final List<Offset> points;
  final double labelLeft;
  final List<double> labelTops;
  final List<Color> colors;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Zoomed or panned tap points can sit far outside the panel;
    // their lines stop at the panel edge instead of running over
    // the title above or the buttons below.
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final labelY = labelTops[i] + 9;
      // The vertical run sits just before the labels, however far
      // the (possibly zoomed-out-of-view) tap point is.
      final elbowX = labelLeft - 16;
      final path = Path()
        ..moveTo(point.dx, point.dy)
        ..lineTo(elbowX, point.dy)
        ..lineTo(elbowX, labelY)
        ..lineTo(labelLeft, labelY);
      canvas.drawPath(
        path,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      if ((Offset.zero & size).contains(point)) {
        canvas.drawCircle(point, 4, Paint()..color = colors[i]);
        canvas.drawCircle(
          point,
          4,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LeaderPainter oldDelegate) => true;
}

class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter(this.color, {this.flip = false});

  final Color color;

  /// Point up (bubble below the tap) instead of down.
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    final path = flip
        ? (Path()
            ..moveTo(0, size.height)
            ..lineTo(size.width, size.height)
            ..lineTo(size.width / 2, 0)
            ..close())
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(size.width, 0)
            ..lineTo(size.width / 2, size.height)
            ..close());
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.flip != flip;
}
