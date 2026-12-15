import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute, visibleForTesting;

import '../models/bone_rig.dart';
import '../models/camera_keyframe.dart';
import '../models/effect_filter_instance.dart';
import '../models/layer.dart';
import '../models/layer_group.dart';
import '../models/layer_keyframe.dart';
import 'camera_engine.dart';
import 'filter_engine.dart';
import 'keyframe_transforms.dart';
import 'layer_compositor.dart';
import 'layer_keyframe_engine.dart';
import 'tile_manager.dart';
import 'timeline_output_viewport.dart';
import 'timeline_stack.dart';

/// Everything that decides how one timeline frame looks. The timeline
/// preview and the export build the same request for the same frame, so the
/// frame is drawn by one pipeline in both.
class TimelineFrameRequest {
  const TimelineFrameRequest({
    required this.tileManager,
    required this.layers,
    required this.keyOf,
    required this.frameIndex,
    required this.drawingWidth,
    required this.drawingHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.backgroundColor,
    this.maskGroups = const [],
    this.groups = const [],
    this.boneRig = const BoneRig(),
    this.cameraKeyframes = const [],
    this.effectFilters = const [],
    this.pixelsOf,
  });

  final TileManager tileManager;

  /// The frame's layers in the scene's stacking order (front first).
  final List<Layer> layers;
  final String Function(Layer layer) keyOf;
  final int frameIndex;
  final int drawingWidth;
  final int drawingHeight;
  final int outputWidth;
  final int outputHeight;
  final int backgroundColor;
  final List<LayerMaskGroup> maskGroups;
  final List<LayerGroup> groups;
  final BoneRig boneRig;
  final List<CameraKeyframe> cameraKeyframes;
  final List<EffectFilterInstance> effectFilters;

  /// Pixels supplied in place of stored ones (decoded video frames).
  final LayerPixelSource? pixelsOf;
}

/// Draws timeline frames: layers (keyframes, groups, masks, blend modes,
/// supplied video frames) composited on the project's paper, the centred
/// output crop with the camera, then the scene's effect filters.
class TimelineFrameRenderer {
  final CameraEngine _cameraEngine = CameraEngine();
  final LayerKeyframeEngine _layerKeyframeEngine = LayerKeyframeEngine();
  final FilterEngine _filterEngine = FilterEngine();

  LayerKeyframe? _groupKeyframeOf(TimelineFrameRequest request, Layer layer) {
    for (final group in request.groups) {
      if (group.memberLayerIds.contains(layer.id)) {
        return group.keyframes.isEmpty
            ? null
            : _layerKeyframeEngine.valueAt(group.keyframes, request.frameIndex);
      }
    }
    return null;
  }

  /// Draws the output frame even where it would copy the drawing (for
  /// tests comparing the two).
  static bool debugAlwaysDrawViewport = false;

  /// Composed-frame cache, keyed on the rendered content (not the frame
  /// index): a still drawing held for many frames composes once and is
  /// reused for every frame that shows the same picture. The value is the
  /// RGBA bytes, not the image: callers dispose the image they receive, so
  /// sharing one image object would break them. Bounded to
  /// [_frameCacheMax] entries (an entry is ~8MB at 1920x1080, so the cache
  /// holds at most ~32MB); the oldest entry is dropped first.
  static const int _frameCacheMax = 4;
  final Map<int, _CachedFrame> _frameCache = <int, _CachedFrame>{};

  /// Everything [compose] actually draws, compared in full on a hit (the
  /// map key is only its hash, and a collision must not show another
  /// frame). The frame index itself is NOT here (except for video frames
  /// and the noise effect, whose picture differs every frame), so frames
  /// that show the same picture share one entry even when their indices
  /// differ. The tile revision covers tile edits; the layer objects cover
  /// every layer field the compositor reads (layers are immutable, so any
  /// change - opacity, mask, crop, region edits, folder - is a new object);
  /// the resolved tile key plus the interpolated keyframe values cover what
  /// each layer shows at this frame.
  List<Object?> _cacheParts(TimelineFrameRequest request) {
    final drawsAnew = request.effectFilters.any(
      (e) => e.type == EffectFilterType.noise,
    );
    final parts = <Object?>[
      request.tileManager,
      request.tileManager.rasterRevision,
      request.outputWidth,
      request.outputHeight,
      request.drawingWidth,
      request.drawingHeight,
      request.backgroundColor,
      request.pixelsOf == null ? 0 : request.frameIndex,
      drawsAnew ? request.frameIndex : 0,
      request.maskGroups,
      request.groups,
      request.boneRig,
      // 親継承・ボーン姿勢はフレームで変わる。
      if (request.boneRig.bones.isNotEmpty ||
          request.layers.any((l) => l.parentLayerId != null))
        request.frameIndex,
    ];
    for (final layer in request.layers) {
      parts
        ..add(layer)
        ..add(request.keyOf(layer));
      if (layer.keyframes.isNotEmpty) {
        final kf = _layerKeyframeEngine.valueAt(
          layer.keyframes,
          request.frameIndex,
        );
        parts.addAll([
          kf.x,
          kf.y,
          kf.scale,
          kf.rotation,
          kf.rotationX,
          kf.rotationY,
          // 不透明度・縦横スケール・アンカー・スキューだけが変わる
          // フレームでも、前の絵を使い回さない。
          kf.opacity,
          kf.effectiveScaleX,
          kf.effectiveScaleY,
          kf.anchorX,
          kf.anchorY,
          kf.skewX,
          kf.skewY,
        ]);
      }
      final groupKf = _groupKeyframeOf(request, layer);
      if (groupKf != null) {
        parts.addAll([
          groupKf.x,
          groupKf.y,
          groupKf.scale,
          groupKf.rotation,
          groupKf.rotationX,
          groupKf.rotationY,
          groupKf.opacity,
          groupKf.effectiveScaleX,
          groupKf.effectiveScaleY,
          groupKf.anchorX,
          groupKf.anchorY,
          groupKf.skewX,
          groupKf.skewY,
        ]);
      }
    }
    final camera = _cameraEngine.valueAt(
      request.cameraKeyframes,
      request.frameIndex,
    );
    parts.addAll([camera.x, camera.y, camera.zoom, camera.rotation]);
    return parts;
  }

  /// The frame before effect filters, at the output size.
  Future<ui.Image> compose(TimelineFrameRequest request) async {
    final parts = _cacheParts(request);
    final key = Object.hashAll(parts);
    final cached = _frameCache[key];
    if (cached != null && _sameParts(cached.parts, parts)) {
      // Most recently used goes last; the oldest entry is dropped first.
      _frameCache.remove(key);
      _frameCache[key] = cached;
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        cached.bytes,
        cached.width,
        cached.height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      return completer.future;
    }
    final image = await _compose(request);
    _remember(key, parts, image);
    return image;
  }

  /// Reads the frame's bytes into the cache in the background, from a
  /// clone: the caller gets the frame (and may dispose it) without waiting
  /// for the readback, so a frame that is not cached yet is shown as soon
  /// as before. Best-effort: a failed readback only means no cache entry.
  void _remember(int key, List<Object?> parts, ui.Image image) {
    final copy = image.clone();
    unawaited(() async {
      try {
        final data = await copy.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) return;
        _frameCache.remove(key);
        _frameCache[key] = _CachedFrame(
          parts,
          data.buffer.asUint8List(),
          copy.width,
          copy.height,
        );
        while (_frameCache.length > _frameCacheMax) {
          _frameCache.remove(_frameCache.keys.first);
        }
      } catch (_) {
        // Ignore: the frame itself is already composed.
      } finally {
        copy.dispose();
      }
    }());
  }

  static bool _sameParts(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      // Objects by identity (layers, groups, the tile manager); values by
      // equality.
      if (x is num || x is String || x is bool || x == null) {
        if (x != y) return false;
      } else if (!identical(x, y)) {
        return false;
      }
    }
    return true;
  }

  /// How many frames this renderer has composited (cache misses), for tests.
  @visibleForTesting
  int debugComposeCount = 0;

  Future<ui.Image> _compose(TimelineFrameRequest request) async {
    debugComposeCount++;
    final transforms = keyframeTransformsFor(
      groups: request.groups,
      rig: request.boneRig,
      frameIndex: request.frameIndex,
      layersById: {for (final l in request.layers) l.id: l},
    );
    final drawing = await LayerCompositor.composite(
      request.tileManager,
      request.layers,
      request.keyOf,
      request.drawingWidth,
      request.drawingHeight,
      keyframeOf: transforms.keyframeOf,
      groupKeyframeOf: transforms.groupKeyframeOf,
      transformOf: transforms.transformOf,
      meshOf: transforms.meshOf,
      // The paper takes part in blend modes (Linear Dodge brightens it).
      paperColor: request.backgroundColor,
      maskGroups: request.maskGroups,
      pixelsOf: request.pixelsOf,
    );
    final camera = _cameraEngine.valueAt(
      request.cameraKeyframes,
      request.frameIndex,
    );
    if (!debugAlwaysDrawViewport && _viewportCopiesDrawing(request, camera)) {
      return drawing;
    }
    try {
      return await renderOutputViewportImage(
        drawingImage: drawing,
        viewport: TimelineOutputViewport(
          drawingWidth: request.drawingWidth,
          drawingHeight: request.drawingHeight,
          outputWidth: request.outputWidth,
          outputHeight: request.outputHeight,
        ),
        backgroundColor: request.backgroundColor,
        cameraEngine: _cameraEngine,
        cameraKeyframe: camera,
      );
    } finally {
      drawing.dispose();
    }
  }

  /// Whether the output frame would be a pixel-for-pixel copy of the
  /// composited drawing, so drawing it a second time can be skipped: the
  /// output is the whole drawing (no crop), the camera does not move it, and
  /// the background under it changes nothing (opaque, so the drawing was
  /// composited onto that same paper and covers it; or fully transparent).
  static bool _viewportCopiesDrawing(
    TimelineFrameRequest request,
    CameraKeyframe camera,
  ) {
    if (request.outputWidth != request.drawingWidth ||
        request.outputHeight != request.drawingHeight) {
      return false;
    }
    if (camera.x != 0 ||
        camera.y != 0 ||
        camera.rotation != 0 ||
        (camera.zoom != 1 && camera.zoom != 0)) {
      return false;
    }
    final alpha = request.backgroundColor >>> 24;
    return alpha == 0xFF || alpha == 0;
  }

  /// The finished frame as RGBA bytes (what the export encodes).
  Future<Uint8List> renderRgba(TimelineFrameRequest request) async {
    final image = await compose(request);
    final ByteData? data;
    try {
      data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      image.dispose();
    }
    final rgba = data!.buffer.asUint8List();
    return _applyEffects(request, rgba);
  }

  /// The finished frame as an image (what the preview shows). The effect
  /// filters run off the screen's thread (some take seconds on a big frame,
  /// and the timeline stopped taking touches meanwhile); a frame no effect
  /// covers is shown as it was composed (the same picture: no effect changes
  /// it).
  Future<ui.Image> renderImage(TimelineFrameRequest request) async {
    final image = await compose(request);
    final active = [
      for (final e in request.effectFilters)
        if (e.enabled &&
            request.frameIndex >= e.startFrame &&
            request.frameIndex <= e.endFrame)
          e,
    ];
    if (active.isEmpty) return image;
    final ByteData? data;
    try {
      data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      image.dispose();
    }
    final filtered = await compute(_applyEffectsApart, (
      rgba: data!.buffer.asUint8List(),
      width: request.outputWidth,
      height: request.outputHeight,
      effects: active,
      frameIndex: request.frameIndex,
    ));
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      filtered,
      request.outputWidth,
      request.outputHeight,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Uint8List _applyEffects(TimelineFrameRequest request, Uint8List rgba) {
    if (request.effectFilters.isEmpty) return rgba;
    return _filterEngine.applyEffectFilters(
      rgba,
      request.outputWidth,
      request.outputHeight,
      request.effectFilters,
      request.frameIndex,
    );
  }
}

/// [FilterEngine.applyEffectFilters] for a frame of the preview, in a
/// background isolate.
Uint8List _applyEffectsApart(
  ({
    Uint8List rgba,
    int width,
    int height,
    List<EffectFilterInstance> effects,
    int frameIndex,
  })
  job,
) => FilterEngine().applyEffectFilters(
  job.rgba,
  job.width,
  job.height,
  job.effects,
  job.frameIndex,
);

/// One entry of the composed-frame cache: the RGBA bytes of a frame plus
/// its size, so a hit can rebuild the image without compositing again.
class _CachedFrame {
  const _CachedFrame(this.parts, this.bytes, this.width, this.height);

  final List<Object?> parts;
  final Uint8List bytes;
  final int width;
  final int height;
}
