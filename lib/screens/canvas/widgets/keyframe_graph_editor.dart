import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../engine/keyframe_ops.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/layer_keyframe.dart';
import '../../../widgets/drag_handle_bar.dart';

/// グラフエディタ＋モーションパス編集シート。
/// グラフ：プロパティ別の値/速度カーブ。点のドラッグで値、選択区間の
/// ベジェハンドルのドラッグでつなぎ方（三次ベジェ）を変更する。
/// パス：アンカー中心の移動軌跡。点のドラッグで位置を変更する。
void showKeyframeGraphEditor(
  BuildContext context, {
  required List<LayerKeyframe> keyframes,
  required int totalFrames,
  required int canvasWidth,
  required int canvasHeight,
  required ValueChanged<List<LayerKeyframe>> onChanged,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _GraphSheet(
      keyframes: keyframes,
      totalFrames: totalFrames,
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
      onChanged: onChanged,
    ),
  );
}

class _GraphSheet extends StatefulWidget {
  final List<LayerKeyframe> keyframes;
  final int totalFrames;
  final int canvasWidth;
  final int canvasHeight;
  final ValueChanged<List<LayerKeyframe>> onChanged;
  const _GraphSheet({
    required this.keyframes,
    required this.totalFrames,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.onChanged,
  });
  @override
  State<_GraphSheet> createState() => _GraphSheetState();
}

class _GraphSheetState extends State<_GraphSheet> {
  late final List<LayerKeyframe> _keys = [...widget.keyframes]
    ..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
  KeyframeProperty _property = KeyframeProperty.x;
  bool _speed = false;
  bool _pathMode = false;
  int _segment = 0;

  void _persist() {
    _keys.sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    widget.onChanged(_keys);
    setState(() {});
  }

  String _propertyLabel(AppLocalizations l10n, KeyframeProperty p) =>
      switch (p) {
        KeyframeProperty.x => l10n.layerKeyframePositionXLabel,
        KeyframeProperty.y => l10n.layerKeyframePositionYLabel,
        KeyframeProperty.scale => l10n.layerKeyframeScaleLabel,
        KeyframeProperty.scaleX => l10n.layerKeyframeScaleXLabel,
        KeyframeProperty.scaleY => l10n.layerKeyframeScaleYLabel,
        KeyframeProperty.rotation => l10n.layerKeyframeRotationLabel,
        KeyframeProperty.rotationX => l10n.layerKeyframeRotationXLabel,
        KeyframeProperty.rotationY => l10n.layerKeyframeRotationYLabel,
        KeyframeProperty.opacity => l10n.layerKeyframeOpacityLabel,
        KeyframeProperty.anchorX => l10n.layerKeyframeAnchorXLabel,
        KeyframeProperty.anchorY => l10n.layerKeyframeAnchorYLabel,
        KeyframeProperty.skewX => l10n.layerKeyframeSkewXLabel,
        KeyframeProperty.skewY => l10n.layerKeyframeSkewYLabel,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          const DragHandleBar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(l10n.keyframeGraphEditor),
                  selected: !_pathMode,
                  onSelected: (_) => setState(() => _pathMode = false),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(l10n.keyframeMotionPath),
                  selected: _pathMode,
                  onSelected: (_) => setState(() => _pathMode = true),
                ),
                const Spacer(),
                if (!_pathMode) ...[
                  ChoiceChip(
                    label: Text(l10n.keyframeValueGraph),
                    selected: !_speed,
                    onSelected: (_) => setState(() => _speed = false),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(l10n.keyframeSpeedGraph),
                    selected: _speed,
                    onSelected: (_) => setState(() => _speed = true),
                  ),
                ],
              ],
            ),
          ),
          if (!_pathMode)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  for (final p in KeyframeProperty.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(_propertyLabel(l10n, p)),
                        selected: _property == p,
                        onSelected: (_) => setState(() => _property = p),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _pathMode ? l10n.keyframePathHint : l10n.keyframeGraphHint,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _keys.isEmpty
                  ? Center(child: Text(l10n.layerKeyframeEmpty))
                  : _pathMode
                  ? _buildPath(context)
                  : _buildGraph(context),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 値/速度グラフ ────────────────────────────────────────────────

  Widget _buildGraph(BuildContext context) {
    final samples = _speed
        ? KeyframeOps.speedSamples(_keys, _property)
        : KeyframeOps.valueSamples(_keys, _property);
    final keyPoints = [
      for (final k in _keys)
        (k.frameIndex, keyframePropertyValue(k, _property)),
    ];
    var minV = double.infinity, maxV = -double.infinity;
    for (final (_, v) in [...samples, ...keyPoints]) {
      minV = math.min(minV, v);
      maxV = math.max(maxV, v);
    }
    if (!minV.isFinite) {
      minV = 0;
      maxV = 1;
    }
    if (maxV - minV < 1e-6) {
      maxV += 0.5;
      minV -= 0.5;
    }
    final pad = (maxV - minV) * 0.15;
    minV -= pad;
    maxV += pad;
    final minF = _keys.first.frameIndex.toDouble();
    final maxF = math.max(_keys.last.frameIndex.toDouble(), minF + 1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        Offset toPx(double frame, double value) => Offset(
          (frame - minF) / (maxF - minF) * size.width,
          size.height - (value - minV) / (maxV - minV) * size.height,
        );
        double valueAtPx(double dy) =>
            minV + (size.height - dy) / size.height * (maxV - minV);
        double frameAtPx(double dx) => minF + dx / size.width * (maxF - minF);

        // 選択区間のベジェハンドル位置。
        final seg = _segment.clamp(0, math.max(0, _keys.length - 2)).toInt();
        List<Offset> handles = const [];
        if (!_speed && _keys.length >= 2) {
          final a = _keys[seg], b = _keys[seg + 1];
          final (cx1, cy1, cx2, cy2) = _curveOf(a);
          final va = keyframePropertyValue(a, _property);
          final vb = keyframePropertyValue(b, _property);
          final span = (b.frameIndex - a.frameIndex).toDouble();
          handles = [
            toPx(a.frameIndex + span * cx1, va + (vb - va) * cy1),
            toPx(a.frameIndex + span * cx2, va + (vb - va) * cy2),
          ];
        }

        int? dragKey;
        int? dragHandle;
        return GestureDetector(
          onPanStart: (d) {
            dragKey = null;
            dragHandle = null;
            for (var i = 0; i < handles.length; i++) {
              if ((handles[i] - d.localPosition).distance < 28) {
                dragHandle = i;
                return;
              }
            }
            if (_speed) return;
            var best = 32.0;
            for (var i = 0; i < _keys.length; i++) {
              final p = toPx(
                _keys[i].frameIndex.toDouble(),
                keyframePropertyValue(_keys[i], _property),
              );
              final dist = (p - d.localPosition).distance;
              if (dist < best) {
                best = dist;
                dragKey = i;
              }
            }
            // 区間選択：タップ位置が属する区間。
            final f = frameAtPx(d.localPosition.dx);
            for (var i = 0; i + 1 < _keys.length; i++) {
              if (f >= _keys[i].frameIndex && f <= _keys[i + 1].frameIndex) {
                setState(() => _segment = i);
              }
            }
          },
          onPanUpdate: (d) {
            if (dragHandle != null && _keys.length >= 2) {
              final a = _keys[seg], b = _keys[seg + 1];
              final va = keyframePropertyValue(a, _property);
              final vb = keyframePropertyValue(b, _property);
              final span = math.max(1, b.frameIndex - a.frameIndex);
              final cx = ((frameAtPx(d.localPosition.dx) - a.frameIndex) / span)
                  .clamp(0.0, 1.0)
                  .toDouble();
              final cy = (vb - va).abs() < 1e-9
                  ? 0.0
                  : ((valueAtPx(d.localPosition.dy) - va) / (vb - va))
                        .clamp(-2.0, 3.0)
                        .toDouble();
              var (cx1, cy1, cx2, cy2) = _curveOf(a);
              if (dragHandle == 0) {
                cx1 = cx;
                cy1 = cy;
              } else {
                cx2 = cx;
                cy2 = cy;
              }
              _keys[seg] = a.copyWith(
                curveX1: cx1,
                curveY1: cy1,
                curveX2: cx2,
                curveY2: cy2,
              );
              _persist();
            } else if (dragKey != null) {
              _keys[dragKey!] = keyframeWithProperty(
                _keys[dragKey!],
                _property,
                valueAtPx(d.localPosition.dy),
              );
              _persist();
            }
          },
          child: CustomPaint(
            size: size,
            painter: _GraphPainter(
              samples: [for (final (f, v) in samples) toPx(f.toDouble(), v)],
              keyPoints: [
                for (final (f, v) in keyPoints) toPx(f.toDouble(), v),
              ],
              handles: handles,
              handleAnchors: _keys.length >= 2 && !_speed
                  ? [
                      toPx(
                        _keys[seg].frameIndex.toDouble(),
                        keyframePropertyValue(_keys[seg], _property),
                      ),
                      toPx(
                        _keys[seg + 1].frameIndex.toDouble(),
                        keyframePropertyValue(_keys[seg + 1], _property),
                      ),
                    ]
                  : const [],
              color: Theme.of(context).colorScheme.primary,
              gridColor: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        );
      },
    );
  }

  (double, double, double, double) _curveOf(LayerKeyframe k) {
    if (k.hasCurve) return (k.curveX1!, k.curveY1!, k.curveX2!, k.curveY2!);
    return switch (k.easing) {
      LayerKeyframeEasing.easeIn => (0.42, 0.0, 1.0, 1.0),
      LayerKeyframeEasing.easeOut => (0.0, 0.0, 0.58, 1.0),
      LayerKeyframeEasing.easeInOut => (0.42, 0.0, 0.58, 1.0),
      LayerKeyframeEasing.hold => (0.0, 0.0, 0.0, 0.0),
      _ => (1 / 3, 1 / 3, 2 / 3, 2 / 3),
    };
  }

  // ─── モーションパス ───────────────────────────────────────────────

  Widget _buildPath(BuildContext context) {
    final result = KeyframeOps.motionPath(_keys);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final scale = math.min(
          size.width / math.max(1, widget.canvasWidth),
          size.height / math.max(1, widget.canvasHeight),
        );
        final origin = Offset(
          (size.width - widget.canvasWidth * scale) / 2,
          (size.height - widget.canvasHeight * scale) / 2,
        );
        Offset toPx(double x, double y) =>
            origin +
            Offset(
              (widget.canvasWidth / 2 + x) * scale,
              (widget.canvasHeight / 2 + y) * scale,
            );
        int? dragKey;
        return GestureDetector(
          onPanStart: (d) {
            dragKey = null;
            var best = 36.0;
            for (var i = 0; i < _keys.length; i++) {
              final dist =
                  (toPx(_keys[i].x, _keys[i].y) - d.localPosition).distance;
              if (dist < best) {
                best = dist;
                dragKey = i;
              }
            }
          },
          onPanUpdate: (d) {
            if (dragKey == null) return;
            final p = (d.localPosition - origin) / scale;
            _keys[dragKey!] = _keys[dragKey!].copyWith(
              x: p.dx - widget.canvasWidth / 2,
              y: p.dy - widget.canvasHeight / 2,
            );
            _persist();
          },
          child: CustomPaint(
            size: size,
            painter: _PathPainter(
              frameRect: Rect.fromLTWH(
                origin.dx,
                origin.dy,
                widget.canvasWidth * scale,
                widget.canvasHeight * scale,
              ),
              path: [for (final (x, y) in result.path) toPx(x, y)],
              keyPoints: [for (final k in _keys) toPx(k.x, k.y)],
              color: Theme.of(context).colorScheme.primary,
              gridColor: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        );
      },
    );
  }
}

class _GraphPainter extends CustomPainter {
  final List<Offset> samples;
  final List<Offset> keyPoints;
  final List<Offset> handles;
  final List<Offset> handleAnchors;
  final Color color;
  final Color gridColor;
  const _GraphPainter({
    required this.samples,
    required this.keyPoints,
    required this.handles,
    required this.handleAnchors,
    required this.color,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      final x = size.width * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    if (samples.length >= 2) {
      final path = Path()..moveTo(samples.first.dx, samples.first.dy);
      for (final p in samples.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    final handlePaint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 0; i < handles.length && i < handleAnchors.length; i++) {
      canvas.drawLine(handleAnchors[i], handles[i], handlePaint);
      canvas.drawCircle(handles[i], 6, Paint()..color = color);
      canvas.drawCircle(
        handles[i],
        6,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final p in keyPoints) {
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 10, height: 10),
        Paint()..color = color,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.samples != samples ||
      old.keyPoints != keyPoints ||
      old.handles != handles;
}

class _PathPainter extends CustomPainter {
  final Rect frameRect;
  final List<Offset> path;
  final List<Offset> keyPoints;
  final Color color;
  final Color gridColor;
  const _PathPainter({
    required this.frameRect,
    required this.path,
    required this.keyPoints,
    required this.color,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      frameRect,
      Paint()
        ..color = gridColor
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(frameRect.center, 3, Paint()..color = gridColor);
    if (path.length >= 2) {
      final p = Path()..moveTo(path.first.dx, path.first.dy);
      for (final point in path.skip(1)) {
        p.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        p,
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    for (final point in keyPoints) {
      canvas.drawCircle(point, 7, Paint()..color = color);
      canvas.drawCircle(
        point,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.path != path || old.keyPoints != keyPoints;
}
