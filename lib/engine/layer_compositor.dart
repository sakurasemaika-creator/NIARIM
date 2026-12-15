import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/layer.dart';
import '../models/layer_crop.dart';
import '../models/layer_keyframe.dart';
import '../models/layer_mask.dart';
import '../models/layer_region_edit.dart';
import 'bone_mesh_engine.dart';
import 'layer_keyframe_engine.dart';
import 'timeline_stack.dart';
import 'tile_manager.dart';

final _layerKeyframeEngine = LayerKeyframeEngine();

/// 親レイヤー継承＋ボーン剛体変形をキャンバスへ適用する（最外側）。
typedef LayerExtraTransform =
    void Function(ui.Canvas canvas, Layer layer, double width, double height);

/// ボーンメッシュ変形（nullなら通常描画）。
typedef LayerMeshWarp =
    BoneMeshWarp? Function(Layer layer, double width, double height);

/// レイヤー種別のうちTileManagerに実ピクセルデータを持つもの
/// （通常・自動塗り用線画・自動塗り・共通・タイムライン画像/動画素材・
/// ウォーターマーク・テキスト。いずれも frameLayerKey 経由でタイルへ
/// ラスタライズ済みのピクセルを持つ。テキストは編集時のみtextObjectを
/// 保持し、表示・書き出し時はラスタライズ済みピクセル（text_render.dart）
/// を使う、ラスター専用方針に沿う）。
/// フォルダ（表示構造のみ）・選択レイヤー（内部専用）は対象外。
const Set<LayerType> pixelLayerTypes = {
  LayerType.normal,
  LayerType.autoFillLineart,
  LayerType.autoFill,
  LayerType.common,
  LayerType.timelineImage,
  LayerType.timelineVideo,
  LayerType.watermark,
  LayerType.text,
  LayerType.timelineText,
};

/// dart:uiで直接表現できるLayerBlendModeをBlendModeへ変換する。
/// 減算だけはdart:uiに対応BlendModeが存在しないため、[LayerCompositor]
/// 内でRGBAを用いた本来の「backdrop - source（0未満は0）」を実装する。
/// この関数単体でsubtractを要求された場合は、誤ってdifferenceを適用しない
/// ようsrcOverを返す。
ui.BlendMode mapLayerBlendMode(LayerBlendMode mode) {
  switch (mode) {
    case LayerBlendMode.normal:
      return ui.BlendMode.srcOver;
    case LayerBlendMode.multiply:
      return ui.BlendMode.multiply;
    case LayerBlendMode.screen:
      return ui.BlendMode.screen;
    case LayerBlendMode.overlay:
      return ui.BlendMode.overlay;
    case LayerBlendMode.addition:
      return ui.BlendMode.plus;
    case LayerBlendMode.subtract:
      return ui.BlendMode.srcOver;
    case LayerBlendMode.darken:
      return ui.BlendMode.darken;
    case LayerBlendMode.lighten:
      return ui.BlendMode.lighten;
    case LayerBlendMode.colorBurn:
      return ui.BlendMode.colorBurn;
    case LayerBlendMode.colorDodge:
      return ui.BlendMode.colorDodge;
    case LayerBlendMode.hardLight:
      return ui.BlendMode.hardLight;
    case LayerBlendMode.softLight:
      return ui.BlendMode.softLight;
    case LayerBlendMode.difference:
      return ui.BlendMode.difference;
    case LayerBlendMode.hue:
      return ui.BlendMode.hue;
    case LayerBlendMode.saturation:
      return ui.BlendMode.saturation;
    case LayerBlendMode.color:
      return ui.BlendMode.color;
    case LayerBlendMode.luminosity:
      return ui.BlendMode.luminosity;
    case LayerBlendMode.linearDodge:
      return ui.BlendMode.srcOver;
    case LayerBlendMode.exclusion:
      return ui.BlendMode.exclusion;
    case LayerBlendMode.linearBurn:
    case LayerBlendMode.vividLight:
    case LayerBlendMode.linearLight:
    case LayerBlendMode.pinLight:
    case LayerBlendMode.hardMix:
    case LayerBlendMode.divide:
      return ui.BlendMode.srcOver;
  }
}

/// [layers]（先頭が最前面／末尾が最背面、レイヤーパネル表示順）の中で、
/// index番目のレイヤーがクリッピングONの場合に参照すべき「一番下の
/// クリッピング元レイヤー」のIDを探す。
String? findClipSourceLayerId(List<Layer> layers, int index) {
  final parentFolderId = layers[index].parentFolderId;
  for (int i = index + 1; i < layers.length; i++) {
    if (layers[i].parentFolderId != parentFolderId) return null;
    // フォルダ・ヌル等の絵の無いレイヤーはクリッピング元にならない
    // （飛ばして、その下の絵のあるレイヤーを元にする）。
    if (!pixelLayerTypes.contains(layers[i].type)) continue;
    if (!layers[i].hasClipping) return layers[i].id;
  }
  return null;
}

/// Effective opacity of a layer after its enclosing folders are applied.
int inheritedLayerOpacity(Layer layer, Map<String, Layer> byId) {
  if (!layer.isVisible) return 0;
  var opacity = layer.opacity.clamp(0, 100).toDouble();
  final visited = <String>{layer.id};
  var parentId = layer.parentFolderId;
  while (parentId != null && visited.add(parentId)) {
    final parent = byId[parentId];
    if (parent == null || parent.type != LayerType.folder) break;
    if (!parent.isVisible) return 0;
    opacity *= parent.opacity.clamp(0, 100) / 100;
    parentId = parent.parentFolderId;
  }
  return opacity.round();
}

/// Where one layer's pixels come from in a composite.
sealed class LayerPixels {
  const LayerPixels();
}

/// The pixels stored in the TileManager (the default for every layer).
final class LayerPixelsFromTiles extends LayerPixels {
  const LayerPixelsFromTiles();
}

/// An image supplied for this composite, covering the canvas (or the
/// composite's raster size) the way the layer's stored pixels would. The
/// compositor owns [image] and disposes it.
final class LayerPixelsImage extends LayerPixels {
  const LayerPixelsImage(this.image);

  final ui.Image image;
}

/// The layer has nothing to draw in this composite (for example a video
/// frame that could not be decoded). Its stored pixels are not used in its
/// place.
final class LayerPixelsEmpty extends LayerPixels {
  const LayerPixelsEmpty();
}

/// Resolves the pixels of [layer] for one composite. [rasterSize] is the
/// composite's raster size, or null for the canvas size.
typedef LayerPixelSource =
    Future<LayerPixels> Function(Layer layer, ui.Size? rasterSize);

/// レイヤー群をタイル方式のピクセルデータから合成し1枚のui.Imageを生成する
/// 共通処理。キャンバス表示・書き出し・オニオンスキン・バケツ参照などで共有する。
class LayerCompositor {
  /// The paper a preview needs to composite under [layers]: the opaque
  /// [backgroundColor] when a visible layer blends with a mode other than
  /// Normal (so it acts on the paper, as on the canvas and in the export);
  /// null otherwise, when drawing the background behind the transparent
  /// picture gives the same result and follows a background change at once.
  static int? paperForBlendModes(List<Layer> layers, int? backgroundColor) {
    if (backgroundColor == null || (backgroundColor >>> 24) != 0xFF) {
      return null;
    }
    final blends = layers.any(
      (l) =>
          l.isVisible &&
          pixelLayerTypes.contains(l.type) &&
          l.blendMode != LayerBlendMode.normal,
    );
    return blends ? backgroundColor : null;
  }

  /// The layers composited into one image. With an opaque [paperColor] the
  /// layers are composited onto the paper, so blend modes act on it as on
  /// any layer below (a Linear Dodge or Screen layer brightens the paper,
  /// as in other painting apps); without one, onto transparency.
  /// [rasterSize] keeps thumbnail rendering at a bounded pixel size while
  /// applying the drawing's transforms and masks in canvas coordinates.
  static Future<ui.Image> composite(
    TileManager tileManager,
    List<Layer> layers,
    String Function(Layer layer) keyOf,
    int width,
    int height, {
    bool Function(Layer layer, int index)? shouldRender,
    LayerKeyframe? Function(Layer layer)? keyframeOf,
    LayerKeyframe? Function(Layer layer)? groupKeyframeOf,
    LayerExtraTransform? transformOf,
    LayerMeshWarp? meshOf,
    int? paperColor,
    List<LayerMaskGroup> maskGroups = const [],
    ui.Size? rasterSize,
    LayerPixelSource? pixelsOf,
    void Function(ui.Canvas canvas, ui.Rect bounds)? underlay,
    int? Function(Layer layer)? tintOf,
  }) async {
    final rasterWidth = rasterSize?.width.toInt() ?? width;
    final rasterHeight = rasterSize?.height.toInt() ?? height;
    var recorder = ui.PictureRecorder();
    var canvas = ui.Canvas(recorder)
      ..scale(rasterWidth / width, rasterHeight / height);
    final masking = _MaskGroupDrawer(maskGroups, width, height);
    if (paperColor != null && (paperColor >>> 24) == 0xFF) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..color = ui.Color(paperColor),
      );
    }
    // 紙のすぐ上・レイヤーの下に描く表示だけの物（キャンバスのオニオン
    // スキン）。レイヤーはこの上へ、紙の上と同じ合成モードで重なる。
    underlay?.call(
      canvas,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    final byId = {for (final layer in layers) layer.id: layer};
    for (int i = layers.length - 1; i >= 0; i--) {
      final original = layers[i];
      if (!original.isVisible || !pixelLayerTypes.contains(original.type)) {
        continue;
      }
      if (shouldRender != null && !shouldRender(original, i)) continue;
      final opacity = inheritedLayerOpacity(original, byId);
      if (opacity == 0) continue;
      final tint = tintOf?.call(original);
      final layer = _shownLayer(original, opacity, tint);
      masking.enter(canvas, layer);

      if (_requiresCpuBlend(layer.blendMode) && !masking.isOpen) {
        // Skia/dart:uiには「減算」BlendModeが無い。difference（差の絶対値）
        // で代用すると、backdrop < source のチャンネルが本来0になるところ
        // 正の値へ反転してしまうため、ここだけ現在までの合成結果と対象レイヤー
        // をRGBAへ落としてW3Cのalpha合成式で本当の減算を行う。
        final backdropPicture = recorder.endRecording();
        final backdrop = await backdropPicture.toImage(
          rasterWidth,
          rasterHeight,
        );
        backdropPicture.dispose();

        final source = await _renderLayerIsolated(
          tileManager,
          layers,
          keyOf,
          layer,
          i,
          width,
          height,
          keyframeOf,
          groupKeyframeOf,
          rasterSize,
          pixelsOf,
          transformOf: transformOf,
          meshOf: meshOf,
        );
        final subtracted = await _blendImages(
          backdrop,
          source,
          rasterWidth,
          rasterHeight,
          layer.blendMode,
        );
        backdrop.dispose();
        source.dispose();

        recorder = ui.PictureRecorder();
        canvas = ui.Canvas(recorder);
        canvas.drawImage(subtracted, ui.Offset.zero, ui.Paint());
        canvas.scale(rasterWidth / width, rasterHeight / height);
        subtracted.dispose();
        continue;
      }

      await _drawLayer(
        canvas,
        tileManager,
        layers,
        keyOf,
        layer,
        i,
        width,
        height,
        keyframeOf,
        groupKeyframeOf,
        transformOf: transformOf,
        meshOf: meshOf,
        rasterSize: rasterSize,
        pixelsOf: pixelsOf,
        // Inside a masked group the layers are drawn on one GPU layer, so
        // a mode only the CPU can blend takes its nearest GPU mode.
        blendModeOverride: masking.isOpen && _requiresCpuBlend(layer.blendMode)
            ? displayBlendMode(layer.blendMode)
            : null,
        colorFilter: _tintFilter(tint),
      );
    }
    masking.close(canvas);

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(rasterWidth, rasterHeight);
    } finally {
      picture.dispose();
    }
  }

  /// The layers as drawing commands rather than pixels: played back onto a
  /// canvas that already holds what lies below them (the canvas screen's
  /// lower layers and current layer), each layer blends onto it with its
  /// own mode, as in [composite]. Modes the GPU cannot draw
  /// ([requiresCpuBlend]) are drawn with [displayBlendMode]'s nearest one.
  static Future<ui.Picture> compositeToPicture(
    TileManager tileManager,
    List<Layer> layers,
    String Function(Layer layer) keyOf,
    int width,
    int height, {
    bool Function(Layer layer, int index)? shouldRender,
    LayerKeyframe? Function(Layer layer)? keyframeOf,
    LayerKeyframe? Function(Layer layer)? groupKeyframeOf,
    LayerExtraTransform? transformOf,
    LayerMeshWarp? meshOf,
    List<LayerMaskGroup> maskGroups = const [],
    LayerPixelSource? pixelsOf,
    int? Function(Layer layer)? tintOf,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final masking = _MaskGroupDrawer(maskGroups, width, height);
    final byId = {for (final layer in layers) layer.id: layer};
    for (int i = layers.length - 1; i >= 0; i--) {
      final original = layers[i];
      if (!original.isVisible || !pixelLayerTypes.contains(original.type)) {
        continue;
      }
      if (shouldRender != null && !shouldRender(original, i)) continue;
      final opacity = inheritedLayerOpacity(original, byId);
      if (opacity == 0) continue;
      final tint = tintOf?.call(original);
      final layer = _shownLayer(original, opacity, tint);
      masking.enter(canvas, layer);
      await _drawLayer(
        canvas,
        tileManager,
        layers,
        keyOf,
        layer,
        i,
        width,
        height,
        keyframeOf,
        groupKeyframeOf,
        transformOf: transformOf,
        meshOf: meshOf,
        blendModeOverride: displayBlendMode(layer.blendMode),
        pixelsOf: pixelsOf,
        colorFilter: _tintFilter(tint),
      );
    }
    masking.close(canvas);
    return recorder.endRecording();
  }

  /// [layer] as it is drawn: at its inherited [opacity], and with a [tint]
  /// (a display-only recolouring such as the autofill check) in the normal
  /// blend mode.
  static Layer _shownLayer(Layer layer, int opacity, int? tint) {
    if (tint != null) {
      return layer.copyWith(opacity: opacity, blendMode: LayerBlendMode.normal);
    }
    return opacity == layer.opacity ? layer : layer.copyWith(opacity: opacity);
  }

  /// Paints every drawn pixel of a layer in [tint], keeping its coverage.
  static ui.ColorFilter? _tintFilter(int? tint) => tint == null
      ? null
      : ui.ColorFilter.mode(ui.Color(tint), ui.BlendMode.srcIn);

  /// Whether [mode] has no GPU blend mode and is composited on the CPU.
  static bool requiresCpuBlend(LayerBlendMode mode) => _requiresCpuBlend(mode);

  /// The GPU blend mode that draws [mode], or for a CPU-only mode the
  /// nearest one, for live display while the exact result is computed
  /// ([blendOnto]). Linear Dodge draws as Plus, which matches it exactly
  /// wherever the sum stays below white.
  static ui.BlendMode displayBlendMode(LayerBlendMode mode) => switch (mode) {
    LayerBlendMode.linearDodge => ui.BlendMode.plus,
    LayerBlendMode.subtract => ui.BlendMode.difference,
    LayerBlendMode.linearBurn => ui.BlendMode.multiply,
    LayerBlendMode.vividLight ||
    LayerBlendMode.linearLight ||
    LayerBlendMode.pinLight ||
    LayerBlendMode.hardMix => ui.BlendMode.hardLight,
    LayerBlendMode.divide => ui.BlendMode.colorDodge,
    _ => mapLayerBlendMode(mode),
  };

  /// [source] (a layer's own pixels, at the canvas size) blended onto
  /// [backdrop] with [mode] at [opacityPercent], exactly as [composite]
  /// does it, including the CPU-only modes.
  static Future<ui.Image> blendOnto(
    ui.Image backdrop,
    ui.Image source,
    LayerBlendMode mode, {
    int opacityPercent = 100,
  }) async {
    final width = backdrop.width, height = backdrop.height;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final rect = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final opacityByte = (opacityPercent.clamp(0, 100) * 255 / 100).round();
    if (!_requiresCpuBlend(mode)) {
      canvas.drawImage(backdrop, ui.Offset.zero, ui.Paint());
      canvas.drawImageRect(
        source,
        ui.Rect.fromLTWH(
          0,
          0,
          source.width.toDouble(),
          source.height.toDouble(),
        ),
        rect,
        ui.Paint()
          ..color = ui.Color.fromARGB(opacityByte, 255, 255, 255)
          ..blendMode = mapLayerBlendMode(mode),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      picture.dispose();
      return image;
    }
    canvas.drawImageRect(
      source,
      ui.Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      rect,
      ui.Paint()..color = ui.Color.fromARGB(opacityByte, 255, 255, 255),
    );
    final picture = recorder.endRecording();
    final faded = await picture.toImage(width, height);
    picture.dispose();
    final blended = await _blendImages(backdrop, faded, width, height, mode);
    faded.dispose();
    return blended;
  }

  /// 減算対象レイヤーを、opacity・クリッピング・位置/回転/拡縮をすべて
  /// 適用した「透明背景上の通常合成画像」として作る。これによりCPU減算側は
  /// レイヤーの見た目を再実装せず、最終RGBAだけを正しく合成すればよい。
  static Future<ui.Image> _renderLayerIsolated(
    TileManager tileManager,
    List<Layer> layers,
    String Function(Layer layer) keyOf,
    Layer layer,
    int index,
    int width,
    int height,
    LayerKeyframe? Function(Layer layer)? keyframeOf,
    LayerKeyframe? Function(Layer layer)? groupKeyframeOf,
    ui.Size? rasterSize,
    LayerPixelSource? pixelsOf, {
    LayerExtraTransform? transformOf,
    LayerMeshWarp? meshOf,
  }) async {
    final rasterWidth = rasterSize?.width.toInt() ?? width;
    final rasterHeight = rasterSize?.height.toInt() ?? height;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..scale(rasterWidth / width, rasterHeight / height);
    await _drawLayer(
      canvas,
      tileManager,
      layers,
      keyOf,
      layer,
      index,
      width,
      height,
      keyframeOf,
      groupKeyframeOf,
      transformOf: transformOf,
      meshOf: meshOf,
      blendModeOverride: ui.BlendMode.srcOver,
      rasterSize: rasterSize,
      pixelsOf: pixelsOf,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(rasterWidth, rasterHeight);
    } finally {
      picture.dispose();
    }
  }

  static Future<void> _drawLayer(
    ui.Canvas canvas,
    TileManager tileManager,
    List<Layer> layers,
    String Function(Layer layer) keyOf,
    Layer layer,
    int index,
    int width,
    int height,
    LayerKeyframe? Function(Layer layer)? keyframeOf,
    LayerKeyframe? Function(Layer layer)? groupKeyframeOf, {
    LayerExtraTransform? transformOf,
    LayerMeshWarp? meshOf,
    ui.BlendMode? blendModeOverride,
    ui.Size? rasterSize,
    LayerPixelSource? pixelsOf,
    ui.ColorFilter? colorFilter,
  }) async {
    final img = await _layerImage(
      tileManager,
      keyOf,
      layer,
      rasterSize,
      pixelsOf,
    );
    if (img == null) return;
    final groupKfEarly = groupKeyframeOf?.call(layer);
    final kfEarly = keyframeOf?.call(layer);
    final kfOpacity =
        (kfEarly?.opacity ?? 1.0).clamp(0.0, 1.0) *
        (groupKfEarly?.opacity ?? 1.0).clamp(0.0, 1.0);
    final opacityByte = (layer.opacity.clamp(0, 100) * kfOpacity * 255 / 100)
        .round();
    final layerPaint = ui.Paint()
      ..color = ui.Color.fromARGB(opacityByte, 255, 255, 255)
      ..blendMode = blendModeOverride ?? mapLayerBlendMode(layer.blendMode)
      ..colorFilter = colorFilter;

    final groupKf = groupKfEarly;
    final kf = kfEarly;
    final hasGroupTransform =
        groupKf != null && !_layerKeyframeEngine.isIdentity(groupKf);
    final hasLayerTransform =
        kf != null && !_layerKeyframeEngine.isIdentity(kf);
    final hasTransform =
        hasGroupTransform || hasLayerTransform || transformOf != null;
    if (hasTransform) {
      canvas.save();
      transformOf?.call(canvas, layer, width.toDouble(), height.toDouble());
      if (hasGroupTransform) {
        _layerKeyframeEngine.apply(
          canvas,
          groupKf,
          width.toDouble(),
          height.toDouble(),
        );
      }
      if (hasLayerTransform) {
        _layerKeyframeEngine.apply(
          canvas,
          kf,
          width.toDouble(),
          height.toDouble(),
        );
      }
    }

    final rect = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    void drawImage(ui.Image image, ui.Paint paint) {
      if (rasterSize == null &&
          image.width == width &&
          image.height == height) {
        canvas.drawImage(image, ui.Offset.zero, paint);
      } else {
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          rect,
          paint..filterQuality = ui.FilterQuality.low,
        );
      }
    }

    // ボーンメッシュ変形：粗いグリッドを画像シェーダで描く。
    // クリッピング・マスク付きでも同じ描き方を通す（以前は通常描画へ
    // フォールバックし、メッシュも剛体も効かなかった）。
    final warp = meshOf?.call(layer, width.toDouble(), height.toDouble());
    // saveLayerの範囲：変形でキャンバスの外へはみ出した分も切らない。
    var layerBounds = rect;
    if (warp != null) {
      var minX = 0.0, minY = 0.0;
      var maxX = width.toDouble(), maxY = height.toDouble();
      for (var i = 0; i + 1 < warp.positions.length; i += 2) {
        final px = warp.positions[i], py = warp.positions[i + 1];
        if (px < minX) minX = px;
        if (py < minY) minY = py;
        if (px > maxX) maxX = px;
        if (py > maxY) maxY = py;
      }
      layerBounds = ui.Rect.fromLTRB(minX, minY, maxX, maxY);
    }
    void drawContent(ui.Paint paint) {
      if (warp == null) {
        drawImage(img, paint);
        return;
      }
      // テクスチャ座標はキャンバス座標で作られている。画像が縮小
      // ラスタ（サムネイル等）のときは画像のピクセル座標へ直す。
      final tex = Float32List(warp.texCoords.length);
      final sx = width == 0 ? 1.0 : img.width / width;
      final sy = height == 0 ? 1.0 : img.height / height;
      for (var i = 0; i + 1 < warp.texCoords.length; i += 2) {
        tex[i] = warp.texCoords[i] * sx;
        tex[i + 1] = warp.texCoords[i + 1] * sy;
      }
      final shader = ui.ImageShader(
        img,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Float64List.fromList([
          1, 0, 0, 0, //
          0, 1, 0, 0, //
          0, 0, 1, 0, //
          0, 0, 0, 1,
        ]),
      );
      canvas.drawVertices(
        ui.Vertices.raw(
          ui.VertexMode.triangles,
          warp.positions,
          textureCoordinates: tex,
          indices: warp.indices,
        ),
        ui.BlendMode.srcOver,
        paint..shader = shader,
      );
    }

    if (layer.hasClipping) {
      final clipSourceId = findClipSourceLayerId(layers, index);
      if (clipSourceId != null) {
        final clipSourceLayer = layers.firstWhere((l) => l.id == clipSourceId);
        final clipImg = await _layerImage(
          tileManager,
          keyOf,
          clipSourceLayer,
          rasterSize,
          pixelsOf,
        );
        if (clipImg == null) {
          // Clipped to a layer with nothing to draw: nothing shows.
          if (hasTransform) canvas.restore();
          img.dispose();
          return;
        }
        canvas.saveLayer(layerBounds, layerPaint);
        drawImage(clipImg, ui.Paint());
        // 変形した絵を、クリッピング元の不透明な所だけに残す。
        canvas.saveLayer(
          layerBounds,
          ui.Paint()..blendMode = ui.BlendMode.srcIn,
        );
        drawContent(ui.Paint());
        canvas.restore();
        final mask = layer.mask;
        if (mask != null) drawLayerMask(canvas, mask, width, height);
        canvas.restore();
        if (hasTransform) canvas.restore();
        clipImg.dispose();
        img.dispose();
        return;
      }
    }

    final mask = layer.mask;
    if (mask != null) {
      // The mask moves with the layer: it is drawn inside the layer's own
      // transform, then the masked layer blends as one.
      canvas.saveLayer(layerBounds, layerPaint);
      drawContent(ui.Paint());
      drawLayerMask(canvas, mask, width, height);
      canvas.restore();
      if (hasTransform) canvas.restore();
      img.dispose();
      return;
    }

    drawContent(layerPaint);
    if (hasTransform) canvas.restore();
    img.dispose();
  }

  /// The image to draw for [layer], or null when it has nothing to draw.
  /// The caller disposes the returned image.
  static Future<ui.Image?> _layerImage(
    TileManager tileManager,
    String Function(Layer layer) keyOf,
    Layer layer,
    ui.Size? rasterSize,
    LayerPixelSource? pixelsOf,
  ) async {
    final pixels = pixelsOf == null
        ? const LayerPixelsFromTiles()
        : await pixelsOf(layer, rasterSize);
    final image = switch (pixels) {
      LayerPixelsFromTiles() => await tileManager.compositeLayerToImage(
        keyOf(layer),
        rasterSize: rasterSize,
      ),
      LayerPixelsImage(:final image) => image,
      LayerPixelsEmpty() => null,
    };
    if (image == null) return null;
    final crop = layer.crop;
    final cropped = crop == null || crop.isFull || !crop.isValid
        ? image
        : await cropLayerImage(image, crop);
    if (layer.regionEdits.isEmpty) return cropped;
    return applyRegionEdits(cropped, layer.regionEdits);
  }

  /// [image] (a layer's own picture, canvas-size or at the raster size, after
  /// its crop) with [edits] drawn onto it in order: each selected part is
  /// moved and changed, copied, or erased. Disposes [image]; the caller
  /// disposes the result. Like the crop this is before the layer's transform
  /// and mask, so the preview, the export and every way of drawing a layer
  /// change the same parts, and the parts are fractions of the picture so a
  /// smaller preview picture changes the same parts as the export.
  static Future<ui.Image> applyRegionEdits(
    ui.Image image,
    List<LayerRegionEdit> edits,
  ) async {
    var current = image;
    for (final edit in edits) {
      if (!edit.isValid) continue;
      if (!edit.clearsSource && edit.isIdentityTransform) {
        // A copy drawn exactly over its part would only make its
        // half-transparent pixels (its edges) more solid: it is not drawn.
        continue;
      }
      final w = current.width.toDouble();
      final h = current.height.toDouble();
      final path = edit.region.pathIn(w, h);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final whole = ui.Rect.fromLTWH(0, 0, w, h);
      if (edit.clearsSource) {
        canvas.saveLayer(whole, ui.Paint());
        canvas.drawImage(current, ui.Offset.zero, ui.Paint());
        canvas.drawPath(path, ui.Paint()..blendMode = ui.BlendMode.clear);
        canvas.restore();
      } else {
        canvas.drawImage(current, ui.Offset.zero, ui.Paint());
      }
      if (edit.drawsPiece) {
        canvas.save();
        canvas.clipRect(whole);
        canvas.transform(edit.matrixIn(w, h));
        canvas.clipPath(path);
        // Sampled like the layer's own move, scale and turn (the default
        // filter), so a part and the rest of the picture look alike.
        canvas.drawImage(current, ui.Offset.zero, ui.Paint());
        canvas.restore();
      }
      final picture = recorder.endRecording();
      try {
        final next = await picture.toImage(current.width, current.height);
        current.dispose();
        current = next;
      } finally {
        picture.dispose();
      }
    }
    return current;
  }

  /// [image] (a layer's own picture, canvas-size or at the raster size) with
  /// everything outside [crop] made transparent. Disposes [image]; the
  /// caller disposes the result. Cropping here, before the layer's
  /// transform and mask are drawn, makes every way of drawing a layer
  /// (normal, CPU blend, clipping) cut the same part.
  static Future<ui.Image> cropLayerImage(ui.Image image, LayerCrop crop) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.clipRect(
      crop.rectIn(image.width.toDouble(), image.height.toDouble()),
    );
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(image.width, image.height);
    } finally {
      picture.dispose();
      image.dispose();
    }
  }

  /// backdrop - source を各RGBチャンネルへ適用し、透明度は通常のブレンド
  /// モードと同じsource-over規則で合成する。半透明レイヤー・半透明背景でも
  /// 正しい結果になるよう、W3C Compositing and Blendingの一般式を使う。
  static Uint8List _rgba8ToFloat32(Uint8List rgba) {
    final floats = Float32List(rgba.length);
    for (var i = 0; i < rgba.length; i++) {
      floats[i] = rgba[i] / 255.0;
    }
    return floats.buffer.asUint8List();
  }

  static bool _requiresCpuBlend(LayerBlendMode mode) => switch (mode) {
    LayerBlendMode.subtract ||
    LayerBlendMode.linearDodge ||
    LayerBlendMode.linearBurn ||
    LayerBlendMode.vividLight ||
    LayerBlendMode.linearLight ||
    LayerBlendMode.pinLight ||
    LayerBlendMode.hardMix ||
    LayerBlendMode.divide => true,
    _ => false,
  };

  static double _blendChannel(LayerBlendMode mode, double b, double s) =>
      switch (mode) {
        LayerBlendMode.subtract => (b - s).clamp(0.0, 1.0),
        LayerBlendMode.linearDodge => (b + s).clamp(0.0, 1.0),
        LayerBlendMode.linearBurn => (b + s - 1.0).clamp(0.0, 1.0),
        LayerBlendMode.vividLight =>
          s <= 0.5
              ? (s <= 0 ? 0.0 : 1.0 - ((1.0 - b) / (2.0 * s)).clamp(0.0, 1.0))
              : (s >= 1 ? 1.0 : (b / (2.0 * (1.0 - s))).clamp(0.0, 1.0)),
        LayerBlendMode.linearLight => (b + 2.0 * s - 1.0).clamp(0.0, 1.0),
        LayerBlendMode.pinLight =>
          s < 0.5 ? b.clamp(0.0, 2.0 * s) : b.clamp(2.0 * s - 1.0, 1.0),
        LayerBlendMode.hardMix =>
          _blendChannel(LayerBlendMode.vividLight, b, s) < 0.5 ? 0.0 : 1.0,
        LayerBlendMode.divide => s <= 0 ? 1.0 : (b / s).clamp(0.0, 1.0),
        _ => s,
      };

  static Future<ui.Image> _blendImages(
    ui.Image backdrop,
    ui.Image source,
    int width,
    int height,
    LayerBlendMode mode,
  ) async {
    // rawRgba はpremultiplied alphaなので、半透明レイヤーではRGBにもalphaが
    // 既に掛かっている。それをstraight RGBとして扱うと、減算計算でalphaを
    // 二重適用してしまう（例：50%不透明の減算が薄すぎる）。
    // rawStraightRgbaを使い、ブレンド式へ渡すRGBとalphaを独立した値で取得する。
    final backdropData = await backdrop.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final sourceData = await source.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    if (backdropData == null || sourceData == null) {
      // ネイティブ画像の読み出しに失敗した場合だけ、安全側として元の背景を返す。
      return backdrop.clone();
    }

    final b = backdropData.buffer.asUint8List();
    final s = sourceData.buffer.asUint8List();
    final out = Uint8List(width * height * 4);

    for (int i = 0; i < out.length; i += 4) {
      final ab = b[i + 3] / 255.0;
      final as = s[i + 3] / 255.0;
      final ao = as + ab * (1.0 - as);
      if (ao <= 0) continue;

      for (int c = 0; c < 3; c++) {
        final cb = b[i + c] / 255.0;
        final cs = s[i + c] / 255.0;
        final blended = _blendChannel(mode, cb, cs);
        final premultiplied =
            as * (1.0 - ab) * cs + as * ab * blended + (1.0 - as) * ab * cb;
        out[i + c] = (premultiplied / ao * 255).round().clamp(0, 255);
      }
      out[i + 3] = (ao * 255).round().clamp(0, 255);
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(_rgba8ToFloat32(out));
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgbaFloat32,
    );
    final codec = await descriptor.instantiateCodec();
    final frame = await codec.getNextFrame();
    // The pixels' copy (4 floats a pixel) goes now, not at a garbage
    // collection.
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    return frame.image;
  }
}

/// Keeps only what lies inside [mask] (outside it, when inverted) of what
/// was drawn since the enclosing `saveLayer`, on a [width]×[height] canvas.
void drawLayerMask(ui.Canvas canvas, LayerMask mask, int width, int height) {
  final rect = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  canvas.saveLayer(
    rect,
    ui.Paint()
      ..blendMode = mask.invert ? ui.BlendMode.dstOut : ui.BlendMode.dstIn,
  );
  final shortSide = width < height ? width : height;
  final feather = mask.feather.clamp(0.0, 100.0) / 100 * shortSide;
  final paint = ui.Paint()..color = const ui.Color(0xFFFFFFFF);
  if (feather > 0) {
    // A Gaussian of σ = feather / 2 fades the edge over about the feather.
    paint.maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, feather / 2);
  }
  final shape = ui.Rect.fromCenter(
    center: ui.Offset.zero,
    width: mask.width.clamp(0.0, 400.0) / 100 * width,
    height: mask.height.clamp(0.0, 400.0) / 100 * height,
  );
  canvas.save();
  canvas.translate(mask.centerX / 100 * width, mask.centerY / 100 * height);
  canvas.rotate(mask.rotation * math.pi / 180);
  switch (mask.shape) {
    case LayerMaskShape.rectangle:
      canvas.drawRect(shape, paint);
    case LayerMaskShape.ellipse:
      canvas.drawOval(shape, paint);
  }
  canvas.restore();
  canvas.restore();
}

/// Draws runs of layers that share a mask ([LayerMaskGroup]) onto their own
/// GPU layer and masks them as one when the run ends.
class _MaskGroupDrawer {
  _MaskGroupDrawer(this.groups, this.width, this.height);

  final List<LayerMaskGroup> groups;
  final int width;
  final int height;
  LayerMaskGroup? _open;

  bool get isOpen => _open != null;

  /// Opens or closes a group as drawing reaches [layer].
  void enter(ui.Canvas canvas, Layer layer) {
    if (groups.isEmpty) return;
    LayerMaskGroup? group;
    for (final g in groups) {
      if (g.layerIds.contains(layer.id)) {
        group = g;
        break;
      }
    }
    if (identical(group, _open)) return;
    close(canvas);
    if (group != null) {
      canvas.saveLayer(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint(),
      );
      _open = group;
    }
  }

  void close(ui.Canvas canvas) {
    final open = _open;
    if (open == null) return;
    drawLayerMask(canvas, open.mask, width, height);
    canvas.restore();
    _open = null;
  }
}
