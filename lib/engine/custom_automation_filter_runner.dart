import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import '../models/filter_def.dart';
import '../models/layer.dart' as model;
import '../services/project_service.dart';
import 'filter_engine.dart';
import 'layer_compositor.dart';
import 'prism_filter_engine.dart';

/// Applies a recorded drawing-filter snapshot without driving FilterPanel UI.
///
/// The return value is the layer that subsequent automation steps should treat as
/// active. Generated-layer filters (outline/ink-pool/auto-lineart) return their new
/// normal layer; destructive filters return [sourceLayerId]. Filter input always
/// comes from the recorded source layer, matching FilterPanel's production apply
/// path. Filters that need surrounding context build that context separately.
class CustomAutomationFilterRunner {
  static Future<String> apply({
    required ProjectService projectService,
    required String projectId,
    required String sceneId,
    required int frameIndex,
    required String sourceLayerId,
    required FilterDef filter,
    GeneratedLayerNamer? layerName,
    Uint8List? selection,
  }) async {
    model.Layer editableSource() {
      final layer = projectService
          .layersOf(projectId, sceneId, frameIndex)
          .where((entry) => entry.id == sourceLayerId)
          .firstOrNull;
      if (layer == null) {
        throw StateError('Recorded filter source layer is unavailable');
      }
      if (layer.isLocked) throw LayerLockedException();
      return layer;
    }

    editableSource();
    final tm = projectService.tileManagerOf(projectId);
    final key = projectService.tileKeyFor(
      projectId,
      sceneId,
      frameIndex,
      sourceLayerId,
    );

    final image = await tm.compositeLayerToImage(key);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (byteData == null) {
      throw StateError('Could not read source pixels for recorded filter');
    }
    final data = byteData.buffer.asUint8List();

    Uint8List result;
    if (filter.kind == FilterKind.prism) {
      result = await compute(applyPrismFilterInIsolate, (
        data,
        tm.canvasWidth,
        tm.canvasHeight,
        filter.prismBlurPx,
        filter.prismDirectionDegrees,
      ));
    } else {
      Uint8List? auxiliary;
      if (filterUsesSelectionMask(filter.kind)) {
        final selectionLayer = projectService
            .layersOf(projectId, sceneId, frameIndex)
            .where((layer) => layer.type == model.LayerType.selection)
            .firstOrNull;
        if (selectionLayer != null) {
          final maskImage = await tm.compositeLayerToImage(
            projectService.tileKeyFor(
              projectId,
              sceneId,
              frameIndex,
              selectionLayer.id,
            ),
          );
          final maskBytes = await maskImage.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          maskImage.dispose();
          auxiliary = maskBytes?.buffer.asUint8List();
        }
      } else if (filter.kind == FilterKind.backgroundBlend) {
        // Match FilterPanel: the environment reference is the visible composite
        // of every layer except the source layer itself.
        final background = await _compositeVisibleReference(
          projectService: projectService,
          projectId: projectId,
          sceneId: sceneId,
          frameIndex: frameIndex,
          excludedLayerId: sourceLayerId,
        );
        final backgroundBytes = await background.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        background.dispose();
        auxiliary = backgroundBytes?.buffer.asUint8List();
      }
      result = await compute(applyDrawFilterForFrameInIsolate, (
        data,
        tm.canvasWidth,
        tm.canvasHeight,
        filter,
        auxiliary,
        frameIndex,
      ));
    }

    final sourceLayer = editableSource();
    if (_createsLayer(filter)) {
      return _writeGeneratedLayer(
        projectService: projectService,
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frameIndex,
        sourceLayerId: sourceLayerId,
        pixels: result,
        filter: filter,
        layerName: layerName,
        selection: selection,
      );
    }

    projectService.replaceLayerPixels(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layerId: sourceLayerId,
      pixels: result,
      selection: selection,
      updatedLayer: selection == null && filter.kind == FilterKind.prism
          ? sourceLayer.copyWith(blendMode: model.LayerBlendMode.linearDodge)
          : null,
      honorLayerLocks: true,
    );
    return sourceLayerId;
  }

  static Future<ui.Image> _compositeVisibleReference({
    required ProjectService projectService,
    required String projectId,
    required String sceneId,
    required int frameIndex,
    String? excludedLayerId,
  }) {
    final tm = projectService.tileManagerOf(projectId);
    final layers = projectService.layersOf(projectId, sceneId, frameIndex);
    return LayerCompositor.composite(
      tm,
      layers,
      (layer) =>
          projectService.tileKeyFor(projectId, sceneId, frameIndex, layer.id),
      tm.canvasWidth,
      tm.canvasHeight,
      keyframeOf: projectService
          .frameKeyframes(projectId, sceneId, frameIndex)
          .keyframeOf,
      groupKeyframeOf: projectService
          .frameKeyframes(projectId, sceneId, frameIndex)
          .groupKeyframeOf,
      transformOf: projectService
          .frameKeyframes(projectId, sceneId, frameIndex)
          .transformOf,
      meshOf: projectService
          .frameKeyframes(projectId, sceneId, frameIndex)
          .meshOf,
      shouldRender: (layer, _) =>
          layer.isVisible && layer.id != excludedLayerId,
    );
  }

  static bool _createsLayer(FilterDef filter) =>
      filter.kind != FilterKind.prism &&
      (filter.kind == FilterKind.outline ||
          filter.kind == FilterKind.inkPool ||
          filter.kind == FilterKind.autoLineart);

  /// The name of the made layer when the caller gives no [GeneratedLayerNamer]
  /// (the screens always give one that names it in the app's language, as
  /// the filter panel does), as RecordedFilterApplyService names its own.
  static String _generatedLayerName(String sourceName, FilterDef filter) =>
      '$sourceName - ${filter.kind.name}';

  static String _writeGeneratedLayer({
    required ProjectService projectService,
    required String projectId,
    required String sceneId,
    required int frameIndex,
    required String sourceLayerId,
    required Uint8List pixels,
    required FilterDef filter,
    GeneratedLayerNamer? layerName,
    Uint8List? selection,
  }) {
    final source = projectService
        .layersOf(projectId, sceneId, frameIndex)
        .where((layer) => layer.id == sourceLayerId)
        .firstOrNull;
    if (source == null) {
      throw StateError('Recorded filter source layer disappeared');
    }
    final before = projectService.layersOf(projectId, sceneId, frameIndex);
    final sourceIndex = before.indexWhere((layer) => layer.id == sourceLayerId);
    final insertIndex = generatedLayerInsertIndex(filter.kind, sourceIndex);
    final created = projectService.addLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      type: model.LayerType.normal,
      name:
          layerName?.call(source.name, filter) ??
          _generatedLayerName(source.name, filter),
      insertIndex: insertIndex,
    );

    final key = projectService.tileKeyFor(
      projectId,
      sceneId,
      frameIndex,
      created.id,
    );
    projectService
        .tileManagerOf(projectId)
        .replaceLayerPixels(key, pixels, selection: selection);
    projectService.updateLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layer: generatedLayerFitted(created, source, before, insertIndex),
    );
    return created.id;
  }
}
