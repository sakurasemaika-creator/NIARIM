import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import '../models/autofill_preset.dart';
import '../models/layer.dart';
import '../services/autofill_preset_service.dart';
import '../services/project_service.dart';
import '../services/tone_service.dart';
import 'autofill_decision.dart';
import 'autofill_engine.dart';
import 'layer_compositor.dart';
import 'procedural_texture.dart';
import 'tile_manager.dart';

/// 自動塗り用線画レイヤー1枚分の自動塗り・線画色再着色を実行し、結果を
/// 対応レイヤーへ書き戻す。layer_panel.dart（描画モード：手動
/// 単体実行）とtimeline_screen.dart（一括実行）の両方が使う共通処理。
///
/// パーツ未設定・対応プリセットが見つからない場合は何もせず[AutofillBatchResult.skipped]
/// を返す（一括実行時に個別ダイアログを出さずスキップして続行するため）。
///
/// 自動塗りレイヤーを新しく作るときの名前は[fillLayerName]（画面の言語の
/// 「パーツ名（自動塗り）」。省略するとパーツ名のまま）。
enum AutofillBatchResult { applied, skipped }

/// The previous frame's auto-fill decision, carried into the next frame
/// as a soft prior: the anchor decision travels frame by frame, while
/// this frame's line art and hand designation (the part layers and the
/// reference taps) always win over it.
class AutofillDecisionCarry {
  const AutofillDecisionCarry({
    required this.labels,
    required this.boundary,
    required this.width,
    required this.height,
    required this.partIds,
  });

  final Uint8List labels;
  final Uint8List boundary;
  final int width;
  final int height;

  /// Label 1..n are these part ids, in order.
  final List<String> partIds;
}

AutofillDecisionResult _decideInIsolate(AutofillDecisionInput input) =>
    AutofillDecision.decide(input);

Uint8List _renderPartInIsolate(
  ({
    Uint8List labels,
    Uint8List boundary,
    int analysisWidth,
    int analysisHeight,
    int width,
    int height,
    int label,
    AutofillPart part,
    Uint8List? toneTexture,
    int toneSize,
    Uint8List? existingData,
    bool keepExistingOverlap,
  })
  args,
) {
  // Upscale the decided label to the canvas. The decision also labels
  // the line pixels themselves (the seed strokes reach onto them), so
  // the mask stops where the combined line art is solid enough for
  // this part ([AutofillPart.lineAlphaLimit], as the flood fill did):
  // dilating the label instead would paint one analysis pixel outside
  // the outline, over the background beside the line.
  final mask = Uint8List(args.width * args.height);
  for (var y = 0; y < args.height; y++) {
    final ay = (y * args.analysisHeight) ~/ args.height;
    for (var x = 0; x < args.width; x++) {
      final ax = (x * args.analysisWidth) ~/ args.width;
      final analysis = ay * args.analysisWidth + ax;
      if (args.labels[analysis] == args.label &&
          args.boundary[analysis] <= args.part.lineAlphaLimit) {
        mask[y * args.width + x] = 255;
      }
    }
  }
  final painted = AutofillEngine().paintMask(
    mask: mask,
    width: args.width,
    height: args.height,
    part: args.part,
    toneTexture: args.toneTexture,
    toneWidth: args.toneSize,
    toneHeight: args.toneSize,
  );
  final existing = args.existingData;
  if (args.keepExistingOverlap && existing != null) {
    final length = math.min(painted.length, existing.length);
    for (var i = 0; i + 3 < length; i += 4) {
      if (painted[i + 3] != 0 && existing[i + 3] != 0) {
        painted[i] = existing[i];
        painted[i + 1] = existing[i + 1];
        painted[i + 2] = existing[i + 2];
        painted[i + 3] = existing[i + 3];
      }
    }
  }
  return painted;
}

/// The combined boundary of every auto-fill line-art layer in the frame
/// (hidden ones included, no count limit), at the analysis size. A
/// boundary is the union of the line art's alpha, not its appearance.
Future<Uint8List> _combinedBoundary({
  required ProjectService projectService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required List<Layer> layers,
  required List<Layer> lineartLayers,
  required int width,
  required int height,
}) async {
  final tileManager = projectService.tileManagerOf(projectId);
  final ids = {for (final layer in lineartLayers) layer.id};
  final boundaryLayers = [
    for (final layer in layers)
      if (ids.contains(layer.id))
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
    tileManager.canvasWidth,
    tileManager.canvasHeight,
    shouldRender: (layer, _) => ids.contains(layer.id),
    rasterSize: ui.Size(width.toDouble(), height.toDouble()),
  );
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  image.dispose();
  final boundary = Uint8List(width * height);
  for (var i = 0; i < boundary.length; i++) {
    boundary[i] = bytes[i * 4 + 3];
  }
  return boundary;
}

/// Hand-designation seeds from a part's own line-art layer: the area
/// that layer alone encloses, sampled sparsely. This is what the person
/// drew for this part, so it outweighs the reference taps and the
/// carried previous-frame decision; the combined boundary of all the
/// layers still decides where the part ends.
Future<List<AutofillDecisionSeed>> _ownLayerSeeds({
  required ProjectService projectService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required List<Layer> layers,
  required Layer lineartLayer,
  required int label,
  required int width,
  required int height,
}) async {
  final boundary = await _combinedBoundary(
    projectService: projectService,
    projectId: projectId,
    sceneId: sceneId,
    frameIndex: frameIndex,
    layers: layers,
    lineartLayers: [lineartLayer],
    width: width,
    height: height,
  );
  final pixels = width * height;
  final outside = Uint8List(pixels);
  final stack = Int32List(pixels);
  var top = 0;
  void reach(int pixel) {
    if (outside[pixel] == 0 && boundary[pixel] < 160) {
      outside[pixel] = 1;
      stack[top++] = pixel;
    }
  }

  for (var x = 0; x < width; x++) {
    reach(x);
    reach((height - 1) * width + x);
  }
  for (var y = 0; y < height; y++) {
    reach(y * width);
    reach(y * width + width - 1);
  }
  while (top > 0) {
    final pixel = stack[--top];
    final x = pixel % width;
    final y = pixel ~/ width;
    if (x > 0) reach(pixel - 1);
    if (x < width - 1) reach(pixel + 1);
    if (y > 0) reach(pixel - width);
    if (y < height - 1) reach(pixel + width);
  }
  final enclosed = <int>[
    for (var i = 0; i < pixels; i++)
      if (outside[i] == 0 && boundary[i] < 160) i,
  ];
  if (enclosed.isEmpty || enclosed.length > pixels * 0.6) return const [];
  final stride = math.max(1, enclosed.length ~/ 128);
  final points = Float32List((enclosed.length / stride).ceil() * 2);
  var at = 0;
  for (var i = 0; i < enclosed.length; i += stride) {
    points[at++] = (enclosed[i] % width).toDouble();
    points[at++] = (enclosed[i] ~/ width).toDouble();
  }
  return [
    AutofillDecisionSeed(
      label: label,
      points: Float32List.sublistView(points, 0, at),
      radius: 1.5,
      initialCost: 16,
    ),
  ];
}

/// Runs auto-fill on one frame as a whole: every auto-fill line-art
/// layer together forms the boundary, and each part's colour
/// designation (its own layer, plus where it was tapped on the
/// reference line art) decides the attribution for every frame.
/// Unseeded enclosed areas follow adjacency length first, then the
/// parts' relative order (at most ±35%), nesting (×1.1), and the
/// measured size ratio (at most +15%). The reference is only a
/// reference: its absolute positions never override this frame's
/// drawing, so a moving or reacting character still fills correctly.
///
/// [carry] is the previous frame's decision, used as a soft prior and
/// returned updated for the next frame. [onlyLayerId] limits the
/// write-back to one part's layer (the layer panel's single run); the
/// decision still sees every layer. [joinBrokenLines] joins broken
/// lines before deciding (the run dialog's checkbox).
Future<({int applied, AutofillDecisionCarry? carry})> runAutofillForFrame({
  required ProjectService projectService,
  required AutofillPresetService presetService,
  required ToneService toneService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required AutofillMode mode,
  bool joinBrokenLines = true,
  AutofillDecisionCarry? carry,
  String? onlyLayerId,
  Uint8List? selection,
  String Function(AutofillPart part)? fillLayerName,
}) async {
  final tileManager = projectService.tileManagerOf(projectId);
  final canvasWidth = tileManager.canvasWidth;
  final canvasHeight = tileManager.canvasHeight;
  final layers = projectService.layersOf(projectId, sceneId, frameIndex);
  final lineartLayers = [
    for (final layer in layers)
      if (layer.type == LayerType.autoFillLineart &&
          layer.partId != null &&
          presetService.findPart(layer.partId!) != null)
        layer,
  ];
  if (lineartLayers.isEmpty) return (applied: 0, carry: carry);

  // Parts in layer order, each once; labels 1..n.
  final parts = <AutofillPart>[];
  final labelOf = <String, int>{};
  for (final layer in lineartLayers) {
    final part = presetService.findPart(layer.partId!)!;
    if (!labelOf.containsKey(part.id)) {
      labelOf[part.id] = parts.length + 1;
      parts.add(part);
    }
  }

  AutofillDecisionCarry? nextCarry = carry;
  Uint8List? labels;
  Uint8List? decisionBoundary;
  var analysisWidth = canvasWidth;
  var analysisHeight = canvasHeight;
  if (mode != AutofillMode.colorUpdate) {
    (analysisWidth, analysisHeight) = AutofillDecision.analysisSize(
      canvasWidth,
      canvasHeight,
    );
    final boundary = await _combinedBoundary(
      projectService: projectService,
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layers: layers,
      lineartLayers: lineartLayers,
      width: analysisWidth,
      height: analysisHeight,
    );
    final seeds = <AutofillDecisionSeed>[];
    for (final layer in lineartLayers) {
      seeds.addAll(
        await _ownLayerSeeds(
          projectService: projectService,
          projectId: projectId,
          sceneId: sceneId,
          frameIndex: frameIndex,
          layers: layers,
          lineartLayer: layer,
          label: labelOf[layer.partId!]!,
          width: analysisWidth,
          height: analysisHeight,
        ),
      );
    }
    // Reference taps are a weak clue only (cost 96): which part sits
    // where relative to the others, never an absolute position.
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (part.referenceX != null && part.referenceY != null) {
        seeds.add(
          AutofillDecisionSeed(
            label: i + 1,
            points: Float32List.fromList([
              part.referenceX! * analysisWidth,
              part.referenceY! * analysisHeight,
            ]),
            radius: 1.5,
            initialCost: 96,
          ),
        );
      }
    }
    // The carried decision, remapped to this frame's label order.
    Uint8List? previousLabels;
    var shiftX = 0;
    var shiftY = 0;
    if (carry != null &&
        carry.width == analysisWidth &&
        carry.height == analysisHeight) {
      previousLabels = Uint8List(carry.labels.length);
      for (var i = 0; i < carry.labels.length; i++) {
        final old = carry.labels[i];
        if (old > 0 && old <= carry.partIds.length) {
          previousLabels[i] = labelOf[carry.partIds[old - 1]] ?? 0;
        }
      }
      (shiftX, shiftY) = AutofillDecision.estimateShift(
        carry.boundary,
        boundary,
        analysisWidth,
        analysisHeight,
      );
    }
    final centers = Float32List((parts.length + 1) * 2)
      ..fillRange(0, (parts.length + 1) * 2, -1);
    final parents = Int32List(parts.length + 1)
      ..fillRange(0, parts.length + 1, -1);
    final ratios = Float32List(parts.length + 1);
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (part.referenceX != null && part.referenceY != null) {
        centers[(i + 1) * 2] = part.referenceX!;
        centers[(i + 1) * 2 + 1] = part.referenceY!;
      }
      final parent = part.referenceParentId;
      if (parent != null && labelOf[parent] != null) {
        parents[i + 1] = labelOf[parent]!;
      }
      ratios[i + 1] = part.referenceAreaRatio ?? 0;
    }
    final result = await compute(
      _decideInIsolate,
      AutofillDecisionInput(
        width: analysisWidth,
        height: analysisHeight,
        boundary: boundary,
        labelCount: parts.length + 1,
        seeds: seeds,
        previousLabels: previousLabels,
        previousShiftX: shiftX,
        previousShiftY: shiftY,
        joinGaps: joinBrokenLines || parts.any((part) => part.joinOpenStrokes),
        expectedAreaRatios: ratios,
        referenceCenters: centers,
        expectedParents: parents,
      ),
    );
    labels = result.labels;
    decisionBoundary = boundary;
    nextCarry = AutofillDecisionCarry(
      labels: result.labels,
      boundary: boundary,
      width: analysisWidth,
      height: analysisHeight,
      partIds: [for (final part in parts) part.id],
    );
  }

  var applied = 0;
  for (final lineartLayer in lineartLayers) {
    if (onlyLayerId != null && lineartLayer.id != onlyLayerId) continue;
    final part = presetService.findPart(lineartLayer.partId!)!;
    final result = await _applyPartFill(
      projectService: projectService,
      toneService: toneService,
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      lineartLayer: lineartLayer,
      part: part,
      mode: mode,
      labels: labels,
      boundary: decisionBoundary,
      analysisWidth: analysisWidth,
      analysisHeight: analysisHeight,
      label: labelOf[part.id]!,
      selection: selection,
      fillLayerName: fillLayerName,
    );
    if (result == AutofillBatchResult.applied) applied++;
  }
  return (applied: applied, carry: nextCarry);
}

/// Paints one part's decided area into the fill layer below its
/// line-art layer (creating it when missing), and recolours the line
/// art to the part's line-colour setting.
Future<AutofillBatchResult> _applyPartFill({
  required ProjectService projectService,
  required ToneService toneService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required Layer lineartLayer,
  required AutofillPart part,
  required AutofillMode mode,
  required Uint8List? labels,
  required Uint8List? boundary,
  required int analysisWidth,
  required int analysisHeight,
  required int label,
  Uint8List? selection,
  String Function(AutofillPart part)? fillLayerName,
}) async {
  final tileManager = projectService.tileManagerOf(projectId);
  final w = tileManager.canvasWidth;
  final h = tileManager.canvasHeight;
  final lineartKey = frameLayerKey(sceneId, frameIndex, lineartLayer.id);

  final lineartImg = await tileManager.compositeLayerToImage(lineartKey);
  final lineartBytes = (await lineartImg.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  lineartImg.dispose();

  var layers = projectService.layersOf(projectId, sceneId, frameIndex);
  final lineartIdx = layers.indexWhere((l) => l.id == lineartLayer.id);
  Layer? autofillLayer =
      (lineartIdx >= 0 &&
          lineartIdx + 1 < layers.length &&
          layers[lineartIdx + 1].type == LayerType.autoFill)
      ? layers[lineartIdx + 1]
      : null;

  final autofillKey = autofillLayer == null
      ? null
      : frameLayerKey(sceneId, frameIndex, autofillLayer.id);
  final hasExisting = autofillKey != null && tileManager.hasLayer(autofillKey);
  Uint8List? existingBytes;
  if (hasExisting) {
    final img = await tileManager.compositeLayerToImage(autofillKey);
    existingBytes = (await img.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!.buffer.asUint8List();
    img.dispose();
  }

  Uint8List? toneTexture;
  var toneSize = defaultToneTileSize;
  if (part.useTone && part.toneId != null) {
    final tone = toneService.tones
        .where((t) => t.id == part.toneId)
        .firstOrNull;
    if (tone != null) {
      toneSize = toneTileSize(tone);
      await ensureToneTextureLoaded(tone, size: toneSize);
      toneTexture = generateBuiltInToneTexture(tone, size: toneSize);
    }
  }

  // Colour update keeps the existing shape; with no fill yet there is
  // nothing to recolour, so it paints from the decision like a repaint.
  final effectiveMode = hasExisting ? mode : AutofillMode.repaint;
  final Uint8List result;
  if (effectiveMode == AutofillMode.colorUpdate) {
    result = await compute(runAutofillColorUpdateInIsolate, (
      existingData: existingBytes!,
      width: w,
      height: h,
      part: part,
      toneTexture: toneTexture,
      toneWidth: toneSize,
      toneHeight: toneSize,
    ));
  } else {
    if (labels == null || boundary == null) {
      return AutofillBatchResult.skipped;
    }
    result = await compute(_renderPartInIsolate, (
      labels: labels,
      boundary: boundary,
      analysisWidth: analysisWidth,
      analysisHeight: analysisHeight,
      width: w,
      height: h,
      label: label,
      part: part,
      toneTexture: toneTexture,
      toneSize: toneSize,
      existingData: existingBytes,
      keepExistingOverlap: effectiveMode == AutofillMode.smartUpdate,
    ));
  }
  final recoloredLineart = AutofillEngine().recolorLineartIfNeeded(
    lineartData: lineartBytes,
    width: w,
    height: h,
    part: part,
  );
  projectService.editTimeline(projectId, 'Apply auto fill', () {
    final newFillLayer = autofillLayer == null;
    if (newFillLayer) {
      final created = projectService.addLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frameIndex,
        type: LayerType.autoFill,
        name: fillLayerName?.call(part) ?? part.name,
      );
      layers = projectService.layersOf(projectId, sceneId, frameIndex);
      final createdIdx = layers.indexWhere((l) => l.id == created.id);
      final targetIdx = layers.indexWhere((l) => l.id == lineartLayer.id) + 1;
      if (createdIdx >= 0 && targetIdx >= 0 && createdIdx != targetIdx) {
        projectService.reorderLayer(
          projectId: projectId,
          sceneId: sceneId,
          frameIndex: frameIndex,
          oldIndex: createdIdx,
          newIndex: targetIdx,
        );
      }
      autofillLayer = created.copyWith(partId: part.id);
    }

    final fillLayer = autofillLayer!;
    tileManager.replaceLayerPixels(
      frameLayerKey(sceneId, frameIndex, fillLayer.id),
      result,
      selection: selection,
    );
    projectService.updateLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layer: fillLayer.copyWith(
        partId: part.id,
        needsAutofillUpdate: selection != null && fillLayer.needsAutofillUpdate,
        opacity: selection == null || newFillLayer
            ? part.opacity
            : fillLayer.opacity,
        blendMode: selection == null || newFillLayer
            ? part.blendMode
            : fillLayer.blendMode,
        opacityLocked: effectiveMode == AutofillMode.colorUpdate
            ? true
            : fillLayer.opacityLocked,
      ),
    );

    if (recoloredLineart != null) {
      tileManager.replaceLayerPixels(
        lineartKey,
        recoloredLineart,
        selection: selection,
      );
    }
    if (selection == null) {
      projectService.updateLayer(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frameIndex,
        layer: lineartLayer.copyWith(
          opacity: part.lineOpacity,
          blendMode: part.blendMode,
        ),
      );
    }
  });
  return AutofillBatchResult.applied;
}

/// Single-layer run (the layer panel): the decision still sees every
/// auto-fill line-art layer in the frame; only this part is written.
Future<AutofillBatchResult> runAutofillForLayer({
  required ProjectService projectService,
  required AutofillPresetService presetService,
  required ToneService toneService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required Layer lineartLayer,
  required AutofillMode mode,
  bool joinBrokenLines = true,
  Uint8List? selection,
  String Function(AutofillPart part)? fillLayerName,
}) async {
  if (lineartLayer.partId == null ||
      presetService.findPart(lineartLayer.partId!) == null) {
    return AutofillBatchResult.skipped;
  }
  final run = await runAutofillForFrame(
    projectService: projectService,
    presetService: presetService,
    toneService: toneService,
    projectId: projectId,
    sceneId: sceneId,
    frameIndex: frameIndex,
    mode: mode,
    joinBrokenLines: joinBrokenLines,
    onlyLayerId: lineartLayer.id,
    selection: selection,
    fillLayerName: fillLayerName,
  );
  return run.applied > 0
      ? AutofillBatchResult.applied
      : AutofillBatchResult.skipped;
}

/// 対応する自動塗り用線画レイヤーが存在しない自動塗りレイヤー（線画レイヤーを
/// 削除した後に残った状態）を処理する。参照する線画が無いため領域の
/// 再判定はできず、常に不透明度ロック＋最新色での塗りつぶし（色更新と同じ
/// 処理）のみを行う。
Future<AutofillBatchResult> runAutofillForOrphanedLayer({
  required ProjectService projectService,
  required AutofillPresetService presetService,
  required String projectId,
  required String sceneId,
  required int frameIndex,
  required Layer autofillLayer,
  Uint8List? selection,
}) async {
  final partId = autofillLayer.partId;
  if (partId == null) return AutofillBatchResult.skipped;
  final part = presetService.findPart(partId);
  if (part == null) return AutofillBatchResult.skipped;

  final tileManager = projectService.tileManagerOf(projectId);
  final key = frameLayerKey(sceneId, frameIndex, autofillLayer.id);
  if (!tileManager.hasLayer(key)) return AutofillBatchResult.skipped;

  final w = tileManager.canvasWidth;
  final h = tileManager.canvasHeight;
  final img = await tileManager.compositeLayerToImage(key);
  final existingBytes = (await img.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  img.dispose();

  final result = await compute(runAutofillColorUpdateInIsolate, (
    existingData: existingBytes,
    width: w,
    height: h,
    part: part,
    toneTexture: null,
    toneWidth: defaultToneTileSize,
    toneHeight: defaultToneTileSize,
  ));

  projectService.replaceLayerPixels(
    projectId: projectId,
    sceneId: sceneId,
    frameIndex: frameIndex,
    layerId: autofillLayer.id,
    pixels: result,
    selection: selection,
    updatedLayer: autofillLayer.copyWith(
      partId: part.id,
      needsAutofillUpdate:
          selection != null && autofillLayer.needsAutofillUpdate,
      opacityLocked: true,
    ),
  );
  return AutofillBatchResult.applied;
}

/// [layers]内で[autofillLayer]（LayerType.autoFill）が、直上に対応する
/// LayerType.autoFillLineartレイヤーを持たない「孤立した自動塗りレイヤー」
/// かどうかを判定する。自動塗りレイヤーは対応する線画レイヤーの
/// 直下に配置されるという配置ルールに基づく判定。
bool isOrphanedAutofillLayer(List<Layer> layers, Layer autofillLayer) {
  if (autofillLayer.type != LayerType.autoFill) return false;
  final idx = layers.indexWhere((l) => l.id == autofillLayer.id);
  if (idx <= 0) return true;
  return layers[idx - 1].type != LayerType.autoFillLineart;
}
