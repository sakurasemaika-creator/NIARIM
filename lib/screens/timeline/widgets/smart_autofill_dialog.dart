import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../engine/smart_autofill_engine.dart';
import '../../../engine/smart_autofill_runner.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/autofill_names.dart';
import '../../../models/autofill_preset.dart';
import '../../../models/layer.dart';
import '../../../models/smart_autofill.dart';
import '../../../services/autofill_preset_service.dart';
import '../../../services/project_service.dart';

enum _Tool { part, background, divider, eraser }

/// The 「まとめて塗り分け」 setup: pick a part, trace a short mark inside it,
/// and see the whole frame divide up from the combined line art. Returns the
/// guide to save and run, or null when cancelled.
class SmartAutofillDialog extends StatefulWidget {
  const SmartAutofillDialog({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.frameIndex,
  });

  final String projectId;
  final String sceneId;
  final int frameIndex;

  @override
  State<SmartAutofillDialog> createState() => _SmartAutofillDialogState();
}

class _SmartAutofillDialogState extends State<SmartAutofillDialog> {
  ProjectService? _projectService;
  AutofillPresetService? _presetService;
  List<Layer> _layers = const [];
  List<AutofillPreset> _presets = const [];
  AutofillPreset? _preset;
  SmartAutofillGuide? _existingGuide;
  final List<SmartAutofillStroke> _strokes = [];
  final Set<String> _referenceIds = {};
  _Tool _tool = _Tool.part;
  String? _selectedPartId;
  List<double>? _currentPoints;

  ui.Image? _previewImage;
  Uint8List? _boundary;
  int _analysisWidth = 0;
  int _analysisHeight = 0;
  SmartAutofillResult? _result;
  bool _loading = true;
  Timer? _previewTimer;
  int _previewToken = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_projectService != null) return;
    _projectService = context.read<ProjectService>();
    _presetService = context.read<AutofillPresetService>();
    _initialise();
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _previewImage?.dispose();
    super.dispose();
  }

  void _initialise() {
    final ps = _projectService!;
    final project = ps.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    _existingGuide = project?.smartAutofillGuide;
    _layers = ps.layersOf(widget.projectId, widget.sceneId, widget.frameIndex);
    final enabled = project?.enabledAutofillPresetIds?.toSet();
    _presets = [
      for (final preset in _presetService!.presets)
        if (enabled == null || enabled.contains(preset.id)) preset,
    ];
    if (_presets.isEmpty) _presets = _presetService!.presets;
    // The preset the saved guide's parts belong to, else the first.
    final guideParts = _existingGuide?.partIds.toSet() ?? const <String>{};
    _preset = _presets
        .where(
          (preset) => preset.parts.any((part) => guideParts.contains(part.id)),
        )
        .firstOrNull;
    _preset ??= _presets.firstOrNull;
    _selectedPartId = _preset?.parts.firstOrNull?.id;

    final anchor =
        _existingGuide?.anchorAt(widget.sceneId, widget.frameIndex) ??
        _existingGuide?.nearestAnchor(widget.sceneId, widget.frameIndex);
    if (anchor != null) _strokes.addAll(anchor.strokes);

    _referenceIds.addAll(
      smartAutofillReferenceLayers(
        _layers,
        _existingGuide,
      ).map((layer) => layer.id),
    );
    unawaited(_loadBoundary());
  }

  List<Layer> get _usableLayers => [
    for (final layer in _layers)
      if (layer.type == LayerType.autoFillLineart ||
          layer.type == LayerType.normal ||
          layer.type == LayerType.common)
        layer,
  ];

  List<AutofillPart> get _parts => _preset?.parts ?? const [];

  /// Parts with at least one seed, in preset order: the guide's part list.
  List<String> get _seededPartIds => [
    for (final part in _parts)
      if (_strokes.any((stroke) => stroke.partId == part.id)) part.id,
  ];

  Future<void> _loadBoundary() async {
    final token = ++_previewToken;
    setState(() => _loading = true);
    final referenceLayers = [
      for (final layer in _usableLayers)
        if (_referenceIds.contains(layer.id)) layer,
    ].take(maxSmartAutofillReferenceLayers).toList();
    try {
      final data = await smartAutofillBoundary(
        projectService: _projectService!,
        projectId: widget.projectId,
        sceneId: widget.sceneId,
        frameIndex: widget.frameIndex,
        layers: _layers,
        referenceLayers: referenceLayers,
        longEdgeCap: SmartAutofillEngine.previewMaxLongEdge,
      );
      if (!mounted || token != _previewToken) {
        data.image.dispose();
        return;
      }
      _previewImage?.dispose();
      setState(() {
        _previewImage = data.image;
        _boundary = data.boundary;
        _analysisWidth = data.width;
        _analysisHeight = data.height;
        _loading = false;
      });
      _schedulePreview(immediate: true);
    } catch (_) {
      if (mounted && token == _previewToken) {
        setState(() => _loading = false);
      }
    }
  }

  void _schedulePreview({bool immediate = false}) {
    _previewTimer?.cancel();
    if (immediate) {
      unawaited(_runPreview());
    } else {
      _previewTimer = Timer(
        const Duration(milliseconds: 180),
        () => unawaited(_runPreview()),
      );
    }
  }

  Future<void> _runPreview() async {
    final boundary = _boundary;
    if (boundary == null || _analysisWidth == 0) return;
    final token = ++_previewToken;
    final partIds = _seededPartIds;
    final strokes = [
      ..._strokes,
      if (_currentPoints != null && _currentPoints!.length >= 2)
        SmartAutofillStroke(
          partId: switch (_tool) {
            _Tool.part => _selectedPartId,
            _Tool.background => SmartAutofillStroke.backgroundPartId,
            _Tool.divider => null,
            _Tool.eraser => SmartAutofillStroke.backgroundPartId,
          },
          points: List.of(_currentPoints!),
        ),
    ];
    final converted = smartAutofillStrokesToEngine(
      strokes,
      partIds,
      _analysisWidth,
      _analysisHeight,
    );
    final seededParts = [
      for (final partId in partIds)
        _parts.firstWhere((part) => part.id == partId),
    ];
    final relations = smartAutofillReferenceRelations(seededParts);
    final result = await compute(
      (SmartAutofillInput input) => SmartAutofillEngine.decide(input),
      SmartAutofillInput(
        width: _analysisWidth,
        height: _analysisHeight,
        boundary: boundary,
        labelCount: partIds.length + 1,
        seeds: converted.seeds,
        dividers: converted.dividers,
        expectedAreaRatios: smartAutofillExpectedAreaRatios(seededParts),
        referenceCenters: relations.centers,
        expectedParents: relations.parents,
      ),
    );
    if (!mounted || token != _previewToken) return;
    setState(() => _result = result);
  }

  void _onPanStart(Offset fraction) {
    if (_tool == _Tool.eraser) {
      _eraseAt(fraction);
      return;
    }
    setState(() => _currentPoints = [fraction.dx, fraction.dy]);
  }

  void _onPanUpdate(Offset fraction) {
    if (_tool == _Tool.eraser) {
      _eraseAt(fraction);
      return;
    }
    final points = _currentPoints;
    if (points == null) return;
    final dx = fraction.dx - points[points.length - 2];
    final dy = fraction.dy - points[points.length - 1];
    if (dx * dx + dy * dy < 0.000004) return;
    setState(() => points.addAll([fraction.dx, fraction.dy]));
    _schedulePreview();
  }

  void _onPanEnd() {
    final points = _currentPoints;
    if (points == null) return;
    setState(() {
      _currentPoints = null;
      if (points.length == 2) points.addAll([points[0] + 0.01, points[1]]);
      _strokes.add(
        SmartAutofillStroke(
          partId: switch (_tool) {
            _Tool.part => _selectedPartId,
            _Tool.background => SmartAutofillStroke.backgroundPartId,
            _Tool.divider => null,
            _Tool.eraser => SmartAutofillStroke.backgroundPartId,
          },
          points: points,
        ),
      );
    });
    _schedulePreview(immediate: true);
  }

  void _eraseAt(Offset fraction) {
    var removed = false;
    _strokes.removeWhere((stroke) {
      for (var i = 0; i + 1 < stroke.points.length; i += 2) {
        final dx = stroke.points[i] - fraction.dx;
        final dy = stroke.points[i + 1] - fraction.dy;
        if (dx * dx + dy * dy < 0.0016) {
          removed = true;
          return true;
        }
      }
      return false;
    });
    if (removed) {
      setState(() {});
      _schedulePreview();
    }
  }

  SmartAutofillGuide _guide() {
    final anchor = SmartAutofillAnchor(
      sceneId: widget.sceneId,
      frameIndex: widget.frameIndex,
      strokes: List.of(_strokes),
    );
    final base = SmartAutofillGuide(
      referenceLayerIds: [
        for (final layer in _usableLayers)
          if (_referenceIds.contains(layer.id)) layer.id,
      ].take(maxSmartAutofillReferenceLayers).toList(),
      partIds: _seededPartIds,
      anchors: _existingGuide?.anchors ?? const [],
    );
    return base.withAnchor(anchor);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tileManager = _projectService?.tileManagerOf(widget.projectId);
    final canvasWidth = tileManager?.canvasWidth ?? 16;
    final canvasHeight = tileManager?.canvasHeight ?? 9;
    final canRun = _seededPartIds.isNotEmpty && !_loading;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 860),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.smartAutofillDialogTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.smartAutofillDialogNote,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final canvas = _canvasArea(canvasWidth, canvasHeight);
                    final panel = _panel(l10n);
                    if (constraints.maxWidth >= 720) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: canvas),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 300,
                            child: SingleChildScrollView(child: panel),
                          ),
                        ],
                      );
                    }
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [canvas, const SizedBox(height: 12), panel],
                      ),
                    );
                  },
                ),
              ),
              if (_result != null && _result!.reviewPixels > 0) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.warning_amber_outlined, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.smartAutofillReviewLegend,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
              if (!canRun && !_loading) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.smartAutofillNeedSeed,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.commonCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('smartAutofillRun'),
                    onPressed: canRun
                        ? () => Navigator.of(context).pop(_guide())
                        : null,
                    child: Text(l10n.smartAutofillRunButton),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _canvasArea(int canvasWidth, int canvasHeight) {
    return AspectRatio(
      aspectRatio: canvasWidth / canvasHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              Offset fraction(Offset local) => Offset(
                (local.dx / constraints.maxWidth).clamp(0.0, 1.0),
                (local.dy / constraints.maxHeight).clamp(0.0, 1.0),
              );
              return GestureDetector(
                key: const ValueKey('smartAutofillCanvas'),
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) =>
                    _onPanStart(fraction(details.localPosition)),
                onPanUpdate: (details) =>
                    _onPanUpdate(fraction(details.localPosition)),
                onPanEnd: (_) => _onPanEnd(),
                onTapDown: (details) {
                  _onPanStart(fraction(details.localPosition));
                  if (_tool != _Tool.eraser) _onPanEnd();
                },
                child: CustomPaint(
                  painter: _SmartAutofillPainter(
                    image: _previewImage,
                    result: _result,
                    partColors: [
                      for (final partId in _seededPartIds)
                        Color(
                          _parts
                                  .where((part) => part.id == partId)
                                  .firstOrNull
                                  ?.color ??
                              0xFF888888,
                        ),
                    ],
                    strokes: _strokes,
                    currentPoints: _currentPoints,
                    currentColor: _toolColor(),
                    partColorOf: (partId) {
                      if (partId == null) return Colors.black87;
                      if (partId.isEmpty) return Colors.grey;
                      return Color(
                        _parts
                                .where((part) => part.id == partId)
                                .firstOrNull
                                ?.color ??
                            0xFF888888,
                      );
                    },
                  ),
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : const SizedBox.expand(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Color _toolColor() => switch (_tool) {
    _Tool.part => Color(
      _parts.where((part) => part.id == _selectedPartId).firstOrNull?.color ??
          0xFF888888,
    ),
    _Tool.background => Colors.grey,
    _Tool.divider => Colors.black87,
    _Tool.eraser => Colors.redAccent,
  };

  Widget _panel(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_presets.length > 1)
          DropdownButtonFormField<String>(
            initialValue: _preset?.id,
            decoration: InputDecoration(
              labelText: l10n.smartAutofillPresetLabel,
              isDense: true,
            ),
            items: [
              for (final preset in _presets)
                DropdownMenuItem(
                  value: preset.id,
                  child: Text(
                    preset.displayName(l10n),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (id) {
              setState(() {
                _preset = _presets.where((p) => p.id == id).firstOrNull;
                _selectedPartId = _preset?.parts.firstOrNull?.id;
                _tool = _Tool.part;
              });
              _schedulePreview(immediate: true);
            },
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final part in _parts)
              ChoiceChip(
                key: ValueKey('smartAutofillPart-${part.id}'),
                avatar: CircleAvatar(
                  backgroundColor: Color(part.color),
                  radius: 8,
                ),
                label: Text(part.displayName(l10n)),
                selected: _tool == _Tool.part && _selectedPartId == part.id,
                onSelected: (_) => setState(() {
                  _tool = _Tool.part;
                  _selectedPartId = part.id;
                }),
              ),
            ChoiceChip(
              avatar: const CircleAvatar(
                backgroundColor: Colors.grey,
                radius: 8,
              ),
              label: Text(l10n.smartAutofillBackground),
              selected: _tool == _Tool.background,
              onSelected: (_) => setState(() => _tool = _Tool.background),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.horizontal_rule, size: 16),
              label: Text(l10n.smartAutofillDivider),
              selected: _tool == _Tool.divider,
              onSelected: (_) => setState(() => _tool = _Tool.divider),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.cleaning_services_outlined, size: 16),
              label: Text(l10n.smartAutofillEraser),
              selected: _tool == _Tool.eraser,
              onSelected: (_) => setState(() => _tool = _Tool.eraser),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              onPressed: _strokes.isEmpty
                  ? null
                  : () {
                      setState(() => _strokes.removeLast());
                      _schedulePreview(immediate: true);
                    },
              icon: const Icon(Icons.undo, size: 18),
              label: Text(l10n.smartAutofillUndoStroke),
            ),
            TextButton.icon(
              onPressed: _strokes.isEmpty
                  ? null
                  : () {
                      setState(_strokes.clear);
                      _schedulePreview(immediate: true);
                    },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(l10n.smartAutofillClearStrokes),
            ),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            l10n.smartAutofillReferenceLayers,
            style: const TextStyle(fontSize: 14),
          ),
          subtitle: Text(
            l10n.smartAutofillReferenceNote,
            style: const TextStyle(fontSize: 11),
          ),
          children: [
            for (final layer in _usableLayers)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(layer.name, overflow: TextOverflow.ellipsis),
                value: _referenceIds.contains(layer.id),
                onChanged: (checked) {
                  setState(() {
                    if (checked ?? false) {
                      if (_referenceIds.length <
                          maxSmartAutofillReferenceLayers) {
                        _referenceIds.add(layer.id);
                      }
                    } else {
                      _referenceIds.remove(layer.id);
                    }
                  });
                  unawaited(_loadBoundary());
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _SmartAutofillPainter extends CustomPainter {
  const _SmartAutofillPainter({
    required this.image,
    required this.result,
    required this.partColors,
    required this.strokes,
    required this.currentPoints,
    required this.currentColor,
    required this.partColorOf,
  });

  final ui.Image? image;
  final SmartAutofillResult? result;
  final List<Color> partColors;
  final List<SmartAutofillStroke> strokes;
  final List<double>? currentPoints;
  final Color currentColor;
  final Color Function(String? partId) partColorOf;

  @override
  void paint(Canvas canvas, Size size) {
    final result = this.result;
    if (result != null) {
      final cellW = size.width / result.width;
      final cellH = size.height / result.height;
      // Part areas as translucent run-length strips under the line art.
      for (var y = 0; y < result.height; y++) {
        var x = 0;
        while (x < result.width) {
          final label = result.labels[y * result.width + x];
          var end = x + 1;
          while (end < result.width &&
              result.labels[y * result.width + end] == label) {
            end++;
          }
          if (label > 0 && label <= partColors.length) {
            canvas.drawRect(
              Rect.fromLTWH(x * cellW, y * cellH, (end - x) * cellW, cellH),
              Paint()..color = partColors[label - 1].withValues(alpha: 0.55),
            );
          }
          x = end;
        }
      }
      // Uncertain areas: a translucent wash with diagonal hatching.
      final reviewPath = Path();
      var hasReview = false;
      for (var y = 0; y < result.height; y++) {
        var x = 0;
        while (x < result.width) {
          if (result.review[y * result.width + x] == 0) {
            x++;
            continue;
          }
          var end = x + 1;
          while (end < result.width &&
              result.review[y * result.width + end] != 0) {
            end++;
          }
          reviewPath.addRect(
            Rect.fromLTWH(x * cellW, y * cellH, (end - x) * cellW, cellH),
          );
          hasReview = true;
          x = end;
        }
      }
      if (hasReview) {
        canvas.drawPath(
          reviewPath,
          Paint()..color = Colors.pinkAccent.withValues(alpha: 0.18),
        );
        canvas.save();
        canvas.clipPath(reviewPath);
        final hatch = Paint()
          ..color = Colors.pinkAccent.withValues(alpha: 0.55)
          ..strokeWidth = 1.2;
        for (var d = -size.height; d < size.width; d += 9) {
          canvas.drawLine(
            Offset(d, size.height),
            Offset(d + size.height, 0),
            hatch,
          );
        }
        canvas.restore();
      }
    }
    final image = this.image;
    if (image != null) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    for (final stroke in strokes) {
      _drawStroke(
        canvas,
        size,
        stroke.points,
        partColorOf(stroke.partId),
        dashed: stroke.isDivider,
      );
    }
    final current = currentPoints;
    if (current != null && current.length >= 2) {
      _drawStroke(canvas, size, current, currentColor, dashed: false);
    }
  }

  void _drawStroke(
    Canvas canvas,
    Size size,
    List<double> points,
    Color color, {
    required bool dashed,
  }) {
    if (points.length < 2) return;
    final path = Path()
      ..moveTo(points[0] * size.width, points[1] * size.height);
    for (var i = 2; i + 1 < points.length; i += 2) {
      path.lineTo(points[i] * size.width, points[i + 1] * size.height);
    }
    final width = math.max(3.0, size.shortestSide * 0.012);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (!dashed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 7, metric.length);
        canvas.drawPath(
          metric.extractPath(distance, end),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
        distance = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(_SmartAutofillPainter old) =>
      image != old.image ||
      result != old.result ||
      strokes.length != old.strokes.length ||
      currentPoints != old.currentPoints ||
      partColors.length != old.partColors.length;
}
