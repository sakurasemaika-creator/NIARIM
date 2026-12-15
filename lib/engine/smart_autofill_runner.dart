import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import '../models/autofill_preset.dart';
import '../models/layer.dart';
import '../models/smart_autofill.dart';
import '../services/autofill_preset_service.dart';
import '../services/project_service.dart';
import '../services/tone_service.dart';
import 'autofill_engine.dart';
import 'layer_compositor.dart';
import 'procedural_texture.dart';
import 'smart_autofill_engine.dart';
import 'tile_manager.dart';

/// Layers whose combined drawing forms the boundaries in a frame showing
/// [layers]: every autofill line-art layer, hidden ones included and with
/// no count limit, so a part's line never has to close on its own layer.
/// Only when a frame has no autofill line art at all do the visible normal
/// layers stand in (the natural one-layer line art). Fill layers, rough
/// sketches on hidden normal layers, and every other layer never take part.
List<Layer> smartAutofillReferenceLayers(List<Layer> layers) {
  final lineart = [
    for (final layer in layers)
      if (layer.type == LayerType.autoFillLineart) layer,
  ];
  if (lineart.isNotEmpty) return lineart;
  return [
    for (final layer in layers)
      if (layer.type == LayerType.normal && layer.isVisible) layer,
  ];
}

class SmartAutofillRunReport {
  const SmartAutofillRunReport({
    this.appliedFrames = 0,
    this.reviewFrames = 0,
    this.skippedFrames = 0,
    this.cancelled = false,
  });

  final int appliedFrames;

  /// Frames whose decision has regions worth checking.
  final int reviewFrames;
  final int skippedFrames;
  final bool cancelled;
}

SmartAutofillResult _decideInIsolate(SmartAutofillInput input) =>
    SmartAutofillEngine.decide(input);

Uint8List _renderPartInIsolate(
  ({
    Uint8List labels,
    int analysisWidth,
    int analysisHeight,
    int width,
    int height,
    int label,
    AutofillPart part,
    Uint8List? toneTexture,
    int toneSize,
  })
  args,
) {
  // Upscale the decided label to the canvas, reaching one analysis pixel
  // under the neighbouring labels so no gap opens under the line art. The
  // part order (front to back) settles the overlap under a line.
  final mask = Uint8List(args.width * args.height);
  for (var y = 0; y < args.height; y++) {
    final ay = (y * args.analysisHeight) ~/ args.height;
    for (var x = 0; x < args.width; x++) {
      final ax = (x * args.analysisWidth) ~/ args.width;
      var inside = false;
      for (var dy = -1; dy <= 1 && !inside; dy++) {
        final ny = ay + dy;
        if (ny < 0 || ny >= args.analysisHeight) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = ax + dx;
          if (nx < 0 || nx >= args.analysisWidth) continue;
          if (args.labels[ny * args.analysisWidth + nx] == args.label) {
            inside = true;
            break;
          }
        }
      }
      if (inside) mask[y * args.width + x] = 255;
    }
  }
  return AutofillEngine().paintMask(
    mask: mask,
    width: args.width,
    height: args.height,
    part: args.part,
    toneTexture: args.toneTexture,
    toneWidth: args.toneSize,
    toneHeight: args.toneSize,
  );
}

/// Converts saved strokes (canvas fractions) to engine seeds/dividers at the
/// analysis size. [soft] prices the seeds as a prior instead of hard
/// evidence, for frames far from their anchor.
({List<SmartAutofillSeed> seeds, List<SmartAutofillDivider> dividers})
smartAutofillStrokesToEngine(
  List<SmartAutofillStroke> strokes,
  List<String> partIds,
  int analysisWidth,
  int analysisHeight, {
  bool soft = false,
  bool includeDividers = true,
}) {
  final seeds = <SmartAutofillSeed>[];
  final dividers = <SmartAutofillDivider>[];
  final longEdge = math.max(analysisWidth, analysisHeight).toDouble();
  for (final stroke in strokes) {
    final points = Float32List(stroke.points.length);
    for (var i = 0; i + 1 < stroke.points.length; i += 2) {
      points[i] = stroke.points[i] * analysisWidth;
      points[i + 1] = stroke.points[i + 1] * analysisHeight;
    }
    final radius = math.max(1.2, stroke.radius * longEdge);
    if (stroke.isDivider) {
      if (includeDividers) {
        dividers.add(SmartAutofillDivider(points: points, radius: radius));
      }
      continue;
    }
    final label = stroke.isBackground ? 0 : partIds.indexOf(stroke.partId!) + 1;
    if (label <= 0 && !stroke.isBackground) continue;
    if (label > partIds.length) continue;
    seeds.add(
      SmartAutofillSeed(
        label: label,
        points: points,
        radius: radius,
        initialCost: soft ? 40 : 0,
      ),
    );
  }
  return (seeds: seeds, dividers: dividers);
}

/// Weak prior seeds from where each part was tapped on the preset's
/// reference line art. Position is the first clue for an unseeded part —
/// which parts it sits beside and above/below; the measured size ratio
/// is only a capped bonus in the engine, so a shadow that changes size
/// between scenes is not moved across by its size. Priced well above
/// hand-placed seed strokes and the
/// carried previous-frame decision, so real line art and explicit seeds
/// always win; parts that already have a seed stroke get none.
List<SmartAutofillSeed> smartAutofillReferenceSeeds(
  List<AutofillPart> parts,
  int analysisWidth,
  int analysisHeight, {
  Set<int> seededLabels = const {},
}) => [
  for (var i = 0; i < parts.length; i++)
    if (parts[i].referenceX != null &&
        parts[i].referenceY != null &&
        !seededLabels.contains(i + 1))
      SmartAutofillSeed(
        label: i + 1,
        points: Float32List.fromList([
          parts[i].referenceX! * analysisWidth,
          parts[i].referenceY! * analysisHeight,
        ]),
        radius: 1.5,
        initialCost: 96,
      ),
];

/// Expected part shares of the whole object from the reference setup,
/// indexed by label (0 = background, unknown). The engine uses these
/// only as a capped bonus where position is nearly even.
Float32List smartAutofillExpectedAreaRatios(List<AutofillPart> parts) {
  final ratios = Float32List(parts.length + 1);
  for (var i = 0; i < parts.length; i++) {
    ratios[i + 1] = parts[i].referenceAreaRatio ?? 0;
  }
  return ratios;
}

/// The reference setup's part relations, indexed by label (0 =
/// background): where each part sat (only the order between parts is
/// read — above/below, left/right) and which part encloses which
/// (an eye inside the face). Position evidence, ahead of the capped
/// size-ratio bonus.
({Float32List centers, Int32List parents}) smartAutofillReferenceRelations(
  List<AutofillPart> parts,
) {
  final centers = Float32List((parts.length + 1) * 2)
    ..fillRange(0, (parts.length + 1) * 2, -1);
  final parents = Int32List(parts.length + 1)
    ..fillRange(0, parts.length + 1, -1);
  final labelOf = {for (var i = 0; i < parts.length; i++) parts[i].id: i + 1};
  for (var i = 0; i < parts.length; i++) {
    final part = parts[i];
    if (part.referenceX != null && part.referenceY != null) {
      centers[(i + 1) * 2] = part.referenceX!;
      centers[(i + 1) * 2 + 1] = part.referenceY!;
    }
    final parent = part.referenceParentId;
    if (parent != null && labelOf[parent] != null && labelOf[parent] != i + 1) {
      parents[i + 1] = labelOf[parent]!;
    }
  }
  return (centers: centers, parents: parents);
}

/// The combined boundary map of [referenceLayers] at the analysis size, and
/// the preview picture of the same layers. The caller owns the image.
Future<({ui.Image image, Uint8List boundary, int width, int height})>
smartAutofillBoundary({
  required ProjectService projectService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required List<Layer> layers,
  required List<Layer> referenceLayers,
  int longEdgeCap = SmartAutofillEngine.maxLongEdge,
}) async {
  final tileManager = projectService.tileManagerOf(projectId);
  final canvasWidth = tileManager.canvasWidth;
  final canvasHeight = tileManager.canvasHeight;
  final (width, height) = SmartAutofillEngine.analysisSize(
    canvasWidth,
    canvasHeight,
    longEdgeCap: longEdgeCap,
  );
  final referenceIds = {for (final layer in referenceLayers) layer.id};
  // A boundary is the union of the line art's alpha, not its appearance:
  // a hidden, faded, blended, clipped, masked, or folder-hidden line-art
  // layer still closes its part of the boundary.
  final boundaryLayers = [
    for (final layer in layers)
      if (referenceIds.contains(layer.id))
        layer.copyWith(
          isVisible: true,
          opacity: 100,
          blendMode: LayerBlendMode.normal,
          hasClipping: false,
          parentFolderId: null,
          mask: null,
        )
      else
        layer,
  ];
  final image = await LayerCompositor.composite(
    tileManager,
    boundaryLayers,
    (layer) =>
        projectService.tileKeyFor(projectId, sceneId, frameIndex, layer.id),
    canvasWidth,
    canvasHeight,
    shouldRender: (layer, _) => referenceIds.contains(layer.id),
    rasterSize: ui.Size(width.toDouble(), height.toDouble()),
  );
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  final boundary = Uint8List(width * height);
  for (var i = 0; i < boundary.length; i++) {
    boundary[i] = bytes[i * 4 + 3];
  }
  return (image: image, boundary: boundary, width: width, height: height);
}

/// Runs 「まとめて塗り分け」 over [targets] (scene id, frame index).
///
/// Each scene starts from its nearest anchor frame and carries the decision
/// frame by frame, so parts keep their identity through splits, merges,
/// appearances and disappearances; a frame that cannot be decided
/// confidently is still filled and counted for review, never skipped.
/// Heavy work runs in isolates one frame (then one part) at a time, and
/// [isCancelled] is honoured between frames and parts, so a low-end phone
/// stays responsive behind the progress dialog.
Future<SmartAutofillRunReport> runSmartAutofill({
  required ProjectService projectService,
  required AutofillPresetService presetService,
  required ToneService toneService,
  required String projectId,
  required SmartAutofillGuide guide,
  required List<(String, int)> targets,
  String Function(AutofillPart part)? fillLayerName,
  bool Function()? isCancelled,
  void Function(double progress)? onProgress,
}) async {
  final parts = <AutofillPart>[];
  final partIds = <String>[];
  for (final partId in guide.partIds) {
    final part = presetService.findPart(partId);
    if (part == null) continue;
    parts.add(part);
    partIds.add(partId);
  }
  if (parts.isEmpty || targets.isEmpty) {
    return SmartAutofillRunReport(skippedFrames: targets.length);
  }

  // Tone textures are made once per part, not once per frame.
  final tones = <String, ({Uint8List? texture, int size})>{};
  for (final part in parts) {
    Uint8List? texture;
    var size = defaultToneTileSize;
    if (part.useTone && part.toneId != null) {
      final tone = toneService.tones
          .where((t) => t.id == part.toneId)
          .firstOrNull;
      if (tone != null) {
        size = toneTileSize(tone);
        await ensureToneTextureLoaded(tone, size: size);
        texture = generateBuiltInToneTexture(tone, size: size);
      }
    }
    tones[part.id] = (texture: texture, size: size);
  }

  // Group targets by scene, on the drawn frame of held cells.
  final byScene = <String, Set<int>>{};
  for (final (sceneId, frameIndex) in targets) {
    final drawn = projectService.drawnFrameIndex(
      projectId,
      sceneId,
      frameIndex,
    );
    byScene.putIfAbsent(sceneId, () => {}).add(drawn);
  }

  // Plan the frames to compute: from each anchor outward to its targets.
  // An anchor very far from its targets seeds them softly instead of
  // computing hundreds of frames nobody asked for.
  const maxWalkFrames = 240;
  final segments =
      <
        ({
          String sceneId,
          SmartAutofillAnchor anchor,
          List<int> frames,
          Set<int> apply,
        })
      >[];
  var skipped = 0;
  var totalCompute = 0;
  for (final entry in byScene.entries) {
    final sceneId = entry.key;
    final frames = entry.value.toList()..sort();
    final anchors = [
      for (final anchor in guide.anchors)
        if (anchor.sceneId == sceneId) anchor,
    ]..sort((a, b) => a.frameIndex.compareTo(b.frameIndex));
    if (anchors.isEmpty) {
      skipped += frames.length;
      continue;
    }
    for (final anchor in anchors) {
      final mine = [
        for (final frame in frames)
          if (guide.nearestAnchor(sceneId, frame)?.frameIndex ==
              anchor.frameIndex)
            frame,
      ];
      if (mine.isEmpty) continue;
      final low = math.min(anchor.frameIndex, mine.first);
      final high = math.max(anchor.frameIndex, mine.last);
      final walk = high - low + 1 <= maxWalkFrames;
      final computeFrames = walk ? [for (var f = low; f <= high; f++) f] : mine;
      segments.add((
        sceneId: sceneId,
        anchor: anchor,
        frames: computeFrames,
        apply: mine.toSet(),
      ));
      totalCompute += computeFrames.length;
    }
  }
  if (segments.isEmpty) {
    return SmartAutofillRunReport(skippedFrames: skipped);
  }

  var applied = 0;
  var review = 0;
  var computed = 0;
  var cancelled = false;

  for (final segment in segments) {
    if (cancelled) break;
    // Walk outward from the anchor in both directions, resetting the prior
    // to the anchor's own decision for the second direction.
    final anchorFrame = segment.anchor.frameIndex;
    final directions = <List<int>>[
      [
        for (final frame in segment.frames)
          if (frame >= anchorFrame) frame,
      ]..sort(),
      [
        for (final frame in segment.frames)
          if (frame < anchorFrame) frame,
      ]..sort((a, b) => b.compareTo(a)),
    ];
    SmartAutofillResult? anchorResult;
    Uint8List? anchorBoundary;
    for (final direction in directions) {
      if (cancelled) break;
      SmartAutofillResult? previous = anchorResult;
      Uint8List? previousBoundary = anchorBoundary;
      for (final frameIndex in direction) {
        if (isCancelled?.call() ?? false) {
          cancelled = true;
          break;
        }
        final layers = projectService.layersOf(
          projectId,
          segment.sceneId,
          frameIndex,
        );
        final referenceLayers = smartAutofillReferenceLayers(layers);
        final boundaryData = await smartAutofillBoundary(
          projectService: projectService,
          projectId: projectId,
          sceneId: segment.sceneId,
          frameIndex: frameIndex,
          layers: layers,
          referenceLayers: referenceLayers,
        );
        boundaryData.image.dispose();
        final isAnchor = frameIndex == anchorFrame;
        final correction = guide.anchorAt(segment.sceneId, frameIndex);
        final strokes = correction?.strokes ?? segment.anchor.strokes;
        final converted = smartAutofillStrokesToEngine(
          strokes,
          partIds,
          boundaryData.width,
          boundaryData.height,
          // Seeds are hard evidence on their own frame; on other frames the
          // carried decision is the evidence, and far-away anchor seeds are
          // only a soft hint.
          soft: !isAnchor && correction == null && previous == null,
          includeDividers: isAnchor || correction != null,
        );
        final useSeeds = isAnchor || correction != null || previous == null;
        var shiftX = 0;
        var shiftY = 0;
        if (previous != null && previousBoundary != null) {
          (shiftX, shiftY) = SmartAutofillEngine.estimateShift(
            previousBoundary,
            boundaryData.boundary,
            boundaryData.width,
            boundaryData.height,
          );
        }
        final relations = smartAutofillReferenceRelations(parts);
        final result = await compute(
          _decideInIsolate,
          SmartAutofillInput(
            width: boundaryData.width,
            height: boundaryData.height,
            boundary: boundaryData.boundary,
            labelCount: partIds.length + 1,
            seeds: [
              if (useSeeds) ...converted.seeds,
              ...smartAutofillReferenceSeeds(
                parts,
                boundaryData.width,
                boundaryData.height,
                seededLabels: {
                  if (useSeeds)
                    for (final seed in converted.seeds) seed.label,
                },
              ),
            ],
            dividers: converted.dividers,
            previousLabels: previous?.labels,
            previousShiftX: shiftX,
            previousShiftY: shiftY,
            expectedAreaRatios: smartAutofillExpectedAreaRatios(parts),
            referenceCenters: relations.centers,
            expectedParents: relations.parents,
          ),
        );
        if (isAnchor) {
          anchorResult = result;
          anchorBoundary = boundaryData.boundary;
        }
        previous = result;
        previousBoundary = boundaryData.boundary;
        computed++;
        onProgress?.call(totalCompute == 0 ? 1 : computed / totalCompute);

        if (!segment.apply.contains(frameIndex)) continue;
        if (result.reviewRegionCount > 0 ||
            result.reviewPixels > result.labels.length ~/ 200) {
          review++;
        }
        final tileManager = projectService.tileManagerOf(projectId);
        var frameApplied = false;
        for (var i = 0; i < parts.length; i++) {
          if (isCancelled?.call() ?? false) {
            cancelled = true;
            break;
          }
          final part = parts[i];
          final tone = tones[part.id]!;
          final pixels = await compute(_renderPartInIsolate, (
            labels: result.labels,
            analysisWidth: result.width,
            analysisHeight: result.height,
            width: tileManager.canvasWidth,
            height: tileManager.canvasHeight,
            label: i + 1,
            part: part,
            toneTexture: tone.texture,
            toneSize: tone.size,
          ));
          projectService.editTimeline(projectId, 'Apply smart autofill', () {
            // The fill belongs to the part's own pair in the special
            // layers: directly below its autofill line-art layer. Use the
            // fill already there; when there is none, move this part's
            // earlier 「まとめて塗り分け」 fill under the line art instead
            // of adding another dedicated layer, and only create a fill
            // layer when the part has neither. A part with no line-art
            // layer in this frame (the visible-normal-layer fallback)
            // keeps its fill below the combined boundary layers.
            final stored = projectService.storedLayersOf(
              projectId,
              segment.sceneId,
              frameIndex,
            );
            final lineartIndex = stored.indexWhere(
              (l) => l.type == LayerType.autoFillLineart && l.partId == part.id,
            );
            final lineartLayer = lineartIndex >= 0
                ? stored[lineartIndex]
                : null;
            final existingSmart = stored
                .where(
                  (l) =>
                      l.type == LayerType.autoFill &&
                      l.smartAutofill &&
                      l.partId == part.id,
                )
                .firstOrNull;
            late Layer fillLayer;
            if (lineartLayer != null &&
                lineartIndex + 1 < stored.length &&
                stored[lineartIndex + 1].type == LayerType.autoFill) {
              fillLayer = stored[lineartIndex + 1];
            } else if (existingSmart != null) {
              fillLayer = existingSmart;
              if (lineartLayer != null) {
                projectService.reorderLayer(
                  projectId: projectId,
                  sceneId: segment.sceneId,
                  frameIndex: frameIndex,
                  oldIndex: stored.indexWhere((l) => l.id == fillLayer.id),
                  newIndex: lineartIndex + 1,
                );
              }
            } else if (lineartLayer != null) {
              fillLayer = projectService.addLayer(
                projectId: projectId,
                sceneId: segment.sceneId,
                frameIndex: frameIndex,
                type: LayerType.autoFill,
                name: fillLayerName?.call(part) ?? part.name,
                insertIndex: lineartIndex + 1,
                partId: part.id,
                smartAutofill: true,
              );
            } else {
              var insertIndex = stored.length;
              for (final reference in referenceLayers) {
                final index = stored.indexWhere((l) => l.id == reference.id);
                if (index >= 0) {
                  insertIndex = math.max(
                    index + 1,
                    insertIndex == stored.length ? index + 1 : insertIndex,
                  );
                }
              }
              // Parts created earlier in this run sit below the line art in
              // part order; the next part goes below them.
              final existingSmartCount = stored
                  .where((l) => l.smartAutofill)
                  .length;
              fillLayer = projectService.addLayer(
                projectId: projectId,
                sceneId: segment.sceneId,
                frameIndex: frameIndex,
                type: LayerType.autoFill,
                name: fillLayerName?.call(part) ?? part.name,
                insertIndex: (insertIndex + existingSmartCount).clamp(
                  0,
                  stored.length,
                ),
                partId: part.id,
                smartAutofill: true,
              );
            }
            tileManager.replaceLayerPixels(
              frameLayerKey(segment.sceneId, frameIndex, fillLayer.id),
              pixels,
            );
            projectService.updateLayer(
              projectId: projectId,
              sceneId: segment.sceneId,
              frameIndex: frameIndex,
              layer: fillLayer.copyWith(
                partId: part.id,
                smartAutofill: true,
                needsAutofillUpdate: false,
                opacity: part.opacity,
                blendMode: part.blendMode,
                name: fillLayerName?.call(part) ?? fillLayer.name,
                parentFolderId: lineartLayer == null
                    ? fillLayer.parentFolderId
                    : lineartLayer.parentFolderId,
              ),
            );
          });
          frameApplied = true;
        }
        if (frameApplied) applied++;
      }
    }
  }

  return SmartAutofillRunReport(
    appliedFrames: applied,
    reviewFrames: review,
    skippedFrames: skipped,
    cancelled: cancelled,
  );
}
