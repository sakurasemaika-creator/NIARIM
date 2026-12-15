import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../engine/smart_autofill_engine.dart';
import '../../models/autofill_preset.dart';

/// Setup-time reference line art for an autofill preset.
///
/// The person loads a background-transparent line drawing and taps where
/// each part is. A tapped part paints the area enclosed around the tap in
/// its colour (all reference lines combined form the boundaries, so no
/// single part outline has to close on its own), and a leader line runs
/// from the tap point to the part name beside the image. Which part an
/// unseeded area belongs to follows position first — adjacency to the
/// seeded areas and relative placement — never an area-size ratio, so a
/// shadow that grows or shrinks between scenes stays on the side it sits.
///
/// The decision reuses [SmartAutofillEngine] at its capped analysis size,
/// so this preview stays light on low-end phones. Canvas-mode UI is not
/// involved; this panel lives only in the preset settings.
class ReferenceImagePanel extends StatefulWidget {
  const ReferenceImagePanel({
    super.key,
    required this.imagePath,
    required this.parts,
    required this.partName,
    required this.onTapImage,
    required this.onTapPart,
  });

  final String imagePath;
  final List<AutofillPart> parts;
  final String Function(AutofillPart part) partName;

  /// Tap on the image at normalized (0..1) coordinates.
  final void Function(double x, double y) onTapImage;

  /// Tap on a part name beside the image.
  final void Function(AutofillPart part) onTapPart;

  @override
  State<ReferenceImagePanel> createState() => _ReferenceImagePanelState();
}

class _ReferenceImagePanelState extends State<ReferenceImagePanel> {
  ui.Image? _lineArt;
  ui.Image? _painted;
  int _imageWidth = 0;
  int _imageHeight = 0;
  String _signature = '';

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
      final bytes = await File(widget.imagePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final painted = await _paint(image);
      if (!mounted || signature != _signature) return;
      setState(() {
        _lineArt = image;
        _painted = painted;
        _imageWidth = image.width;
        _imageHeight = image.height;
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

  /// Paints each placed part's enclosed area in its colour. The boundary
  /// is the reference line art's alpha; seeds are the tap points. The
  /// engine's geodesic decision follows adjacency and relative position,
  /// with no area-ratio term that could move a large shadow across.
  Future<ui.Image?> _paint(ui.Image image) async {
    final placed = _placed;
    if (placed.isEmpty) return null;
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
    if (rgba == null) return null;
    final boundary = Uint8List(width * height);
    for (var i = 0; i < boundary.length; i++) {
      boundary[i] = rgba.getUint8(i * 4 + 3);
    }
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

  @override
  Widget build(BuildContext context) {
    final placed = _placed;
    return LayoutBuilder(
      builder: (context, constraints) {
        const height = 300.0;
        final labelWidth = placed.isEmpty
            ? 0.0
            : math.min(132.0, constraints.maxWidth * 0.34);
        final imageArea = Size(constraints.maxWidth - labelWidth, height);
        final rect = _containRect(imageArea);
        final labelTops = _labelTops(placed, rect, height);
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: Rect.fromLTWH(0, 0, imageArea.width, height),
                child: GestureDetector(
                  key: const ValueKey('autofill-reference-image'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    if (rect.width == 0) return;
                    final x =
                        (details.localPosition.dx - rect.left) / rect.width;
                    final y =
                        (details.localPosition.dy - rect.top) / rect.height;
                    if (x < 0 || x > 1 || y < 0 || y > 1) return;
                    widget.onTapImage(x, y);
                  },
                  child: CustomPaint(
                    painter: _CheckerPainter(
                      Theme.of(context).colorScheme.surfaceContainerHighest,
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
                                  errorBuilder: (_, _, _) =>
                                      const Icon(Icons.broken_image_outlined),
                                )
                              : RawImage(image: _lineArt, fit: BoxFit.fill),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
                    onTap: () => widget.onTapPart(placed[i]),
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
    const rowHeight = 24.0;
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
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final labelY = labelTops[i] + 9;
      final elbowX = math.max(point.dx + 14, labelLeft - 16);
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

  @override
  bool shouldRepaint(_LeaderPainter oldDelegate) => true;
}
