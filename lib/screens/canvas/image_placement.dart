import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../engine/tile_manager.dart' show frameLayerKey;
import '../../l10n/app_localizations.dart';
import '../../models/layer.dart';
import '../../services/project_service.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/bounded_image_decode.dart';
import '../../widgets/keep_together_text.dart';
import 'widgets/selection_transform_sliders.dart';

/// The buttons of the focus window while an image waits to be placed.
const imagePlacementCancelKey = ValueKey('imagePlacementCancel');
const imagePlacementApplyKey = ValueKey('imagePlacementApply');

/// An image read from a file, shown on the canvas but not yet written to a
/// layer. Until it is applied it can be moved, resized and turned by the
/// same handles a selection has (and the same sliders); "Apply" writes it as
/// one undo step, and nothing on the layers changes before that.
///
/// [matrix] maps the image's pixels onto the canvas's pixels.
class ImagePlacement extends ChangeNotifier {
  ImagePlacement({
    required this.image,
    required this.name,
    required this.sceneId,
    required this.frameIndex,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.fill,
    this.replaceLayerId,
    this.selection,
  }) : _matrix = startMatrix(
         Size(image.width.toDouble(), image.height.toDouble()),
         Size(canvasWidth.toDouble(), canvasHeight.toDouble()),
         fill: fill,
       );

  /// How the image is resampled on the canvas and when it is written: as the
  /// selection's transforms do (and as images were read in before).
  static const FilterQuality filterQuality = FilterQuality.none;

  final ui.Image image;

  /// The file's name without its extension (the new layer's name).
  final String name;
  final String sceneId;
  final int frameIndex;
  final int canvasWidth;
  final int canvasHeight;

  /// Starts covering the canvas (the parts outside are cut off when it is
  /// written); otherwise the whole image starts inside the canvas.
  final bool fill;

  /// The layer whose picture the image replaces; null puts it on a new layer.
  final String? replaceLayerId;

  /// The selection when the image was read: it is written only inside it.
  final Uint8List? selection;

  Matrix4 _matrix;
  Matrix4? _preview;
  bool _applying = false;
  bool _disposed = false;
  ui.Image? _clip;

  /// [selection] as an image whose opaque pixels are the selected ones (null
  /// without a selection, or until [prepareClip] has drawn it): the preview
  /// is cut to it as the written image is.
  ui.Image? get clip => _clip;

  /// Draws [clip] (call once, before the image is shown).
  Future<void> prepareClip() async {
    final mask = selection;
    if (mask == null || mask.length != canvasWidth * canvasHeight) return;
    final pixels = Uint8List(mask.length * 4);
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] != 0) pixels[i * 4 + 3] = 255;
    }
    final drawn = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      canvasWidth,
      canvasHeight,
      ui.PixelFormat.rgba8888,
      drawn.complete,
    );
    final clip = await drawn.future;
    if (_disposed) {
      clip.dispose();
      return;
    }
    _clip?.dispose();
    _clip = clip;
  }

  /// The image centred on the canvas, scaled to fit inside it ([fill] false)
  /// or to cover it.
  static Matrix4 startMatrix(Size image, Size canvas, {required bool fill}) {
    final scale = fill
        ? math.max(canvas.width / image.width, canvas.height / image.height)
        : math.min(canvas.width / image.width, canvas.height / image.height);
    return Matrix4.translationValues(
          (canvas.width - image.width * scale) / 2,
          (canvas.height - image.height * scale) / 2,
          0,
        ) *
        Matrix4.diagonal3Values(scale, scale, 1);
  }

  Rect get imageRect =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  /// Where the image shows now (with a slider being dragged).
  Matrix4 get matrix => _preview ?? _matrix;

  /// The canvas rectangle around the image as it shows (its handles go on
  /// this, as a selection's do on its bounds).
  Rect get bounds => MatrixUtils.transformRect(matrix, imageRect);

  /// Whether [canvasPos] is on the image itself (not only in [bounds]).
  bool contains(Offset canvasPos) {
    final inverse = Matrix4.tryInvert(matrix);
    if (inverse == null) return false;
    return imageRect.contains(MatrixUtils.transformPoint(inverse, canvasPos));
  }

  /// While it is being written: the handles and sliders do nothing.
  bool get applying => _applying;
  set applying(bool value) {
    if (_applying == value) return;
    _applying = value;
    notifyListeners();
  }

  /// Puts the image at [next] (a handle dragged on the canvas).
  void moveTo(Matrix4 next) {
    if (_applying) return;
    _matrix = next;
    _preview = null;
    notifyListeners();
  }

  /// Shows the sliders' adjustment (moved by [moveX]/[moveY] canvas pixels,
  /// scaled by [scale] and turned by [rotateDeg] about the image's centre)
  /// without keeping it yet.
  void previewAdjust({
    required double moveX,
    required double moveY,
    required double scale,
    required double rotateDeg,
  }) {
    if (_applying) return;
    final s = scale <= 0 ? 1.0 : scale;
    if (moveX == 0 && moveY == 0 && rotateDeg == 0 && s == 1) {
      if (_preview == null) return;
      _preview = null;
      notifyListeners();
      return;
    }
    final centre = MatrixUtils.transformPoint(_matrix, imageRect.center);
    final Matrix4 delta =
        Matrix4.translationValues(moveX, moveY, 0) *
        Matrix4.translationValues(centre.dx, centre.dy, 0) *
        Matrix4.rotationZ(rotateDeg * math.pi / 180) *
        Matrix4.diagonal3Values(s, s, 1) *
        Matrix4.translationValues(-centre.dx, -centre.dy, 0);
    _preview = delta * _matrix;
    notifyListeners();
  }

  /// Keeps the sliders' adjustment (the sliders go back to zero).
  void keepAdjust() {
    final preview = _preview;
    if (preview == null) return;
    _matrix = preview;
    _preview = null;
    notifyListeners();
  }

  /// The image where it shows, drawn on a canvas-sized transparent layer
  /// (premultiplied RGBA, as layer tiles are).
  Future<Uint8List?> render() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.transform(matrix.storage);
    canvas.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = filterQuality,
    );
    final picture = recorder.endRecording();
    final rendered = await picture.toImage(canvasWidth, canvasHeight);
    picture.dispose();
    try {
      final data = await rendered.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      return data?.buffer.asUint8List();
    } finally {
      rendered.dispose();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    image.dispose();
    _clip?.dispose();
    _clip = null;
    super.dispose();
  }
}

/// Asks for one image file and reads it. null when the person backed out;
/// a null `image` when the file could not be read as an image.
Future<({ui.Image? image, String name})?> pickPlacementImage() async {
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
  } catch (error, stack) {
    AppErrorReporter.record(error, stack);
    return (image: null, name: '');
  }
  if (result == null || result.files.isEmpty) return null;
  final file = result.files.first;
  final name = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
  try {
    var bytes = file.bytes;
    final path = file.path;
    if (bytes == null && path != null) {
      if (await File(path).length() > maxImageFileBytes) {
        return (image: null, name: name);
      }
      bytes = await File(path).readAsBytes();
    }
    if (bytes == null || bytes.isEmpty || bytes.length > maxImageFileBytes) {
      return (image: null, name: name);
    }
    // A dimension-bomb image is scaled down to the artwork bound
    // instead of decoding at full size and running out of memory.
    final image = await decodeBoundedImage(bytes, ImageDecodeLimits.artwork);
    return (image: image, name: name);
  } catch (error, stack) {
    AppErrorReporter.record(error, stack);
    return (image: null, name: name);
  }
}

/// What writing a placed image came to.
enum ImagePlacementWrite { placed, locked, failed }

/// Writes [pixels] (the placement rendered by [ImagePlacement.render]) as one
/// undo step: in place of the replaced layer's picture (a layer locked
/// meanwhile is left as it is, an opacity-locked one keeps its opacity), or
/// on a new normal layer at the top named after the file.
ImagePlacementWrite writePlacedImage(
  ProjectService projects,
  String projectId,
  ImagePlacement placement,
  Uint8List pixels,
) {
  final sceneId = placement.sceneId;
  final frameIndex = placement.frameIndex;
  final replaceLayerId = placement.replaceLayerId;
  if (replaceLayerId != null) {
    if (!projects.replaceLayerPixels(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      layerId: replaceLayerId,
      pixels: pixels,
      selection: placement.selection,
      honorLayerLocks: true,
    )) {
      final locked = projects
          .layersOf(projectId, sceneId, frameIndex)
          .any((l) => l.id == replaceLayerId && l.isLocked);
      return locked ? ImagePlacementWrite.locked : ImagePlacementWrite.failed;
    }
    projects.refreshDrawingHistory(projectId);
    return ImagePlacementWrite.placed;
  }
  projects.editTimeline(projectId, 'Import image layer', () {
    final layer = projects.addLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: frameIndex,
      type: LayerType.normal,
      name: placement.name,
    );
    projects
        .tileManagerOf(projectId)
        .replaceLayerPixels(
          frameLayerKey(sceneId, frameIndex, layer.id),
          pixels,
          selection: placement.selection,
        );
    projects.refreshDrawingHistory(projectId);
  });
  return ImagePlacementWrite.placed;
}

/// The focus window's contents while an image waits to be placed: what can
/// be done, the selection's sliders, and Cancel / Apply.
class ImagePlacementControls extends StatefulWidget {
  const ImagePlacementControls({
    super.key,
    required this.placement,
    required this.maxMove,
    required this.onCancel,
    required this.onApply,
  });

  final ImagePlacement placement;

  /// The move sliders' ends (canvas pixels).
  final double maxMove;
  final VoidCallback onCancel;
  final VoidCallback onApply;

  @override
  State<ImagePlacementControls> createState() => _ImagePlacementControlsState();
}

class _ImagePlacementControlsState extends State<ImagePlacementControls> {
  double _moveX = 0;
  double _moveY = 0;
  double _scale = 1;
  double _rotateDeg = 0;

  @override
  void initState() {
    super.initState();
    widget.placement.addListener(_onPlacementChanged);
  }

  @override
  void didUpdateWidget(ImagePlacementControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.placement, widget.placement)) {
      oldWidget.placement.removeListener(_onPlacementChanged);
      widget.placement.addListener(_onPlacementChanged);
      _resetSliders();
    }
  }

  @override
  void dispose() {
    widget.placement.removeListener(_onPlacementChanged);
    super.dispose();
  }

  /// The buttons turn off while the image is written.
  void _onPlacementChanged() {
    if (mounted) setState(() {});
  }

  void _resetSliders() {
    _moveX = 0;
    _moveY = 0;
    _scale = 1;
    _rotateDeg = 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final applying = widget.placement.applying;
    // 適用・キャンセルを先頭に置く（ツールバー・上部バーは畳んであり、
    // この窓のほかに画面を抜ける導線は無い）。窓に入らない高さ（低い画面・
    // 大きな文字）では窓の中でスクロールする。
    return SingleChildScrollView(
      primary: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(4),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  key: imagePlacementCancelKey,
                  onPressed: applying ? null : widget.onCancel,
                  icon: const Icon(Icons.close),
                  label: Text(l10n.commonCancel),
                ),
                FilledButton.icon(
                  key: imagePlacementApplyKey,
                  onPressed: applying ? null : widget.onApply,
                  icon: const Icon(Icons.check),
                  label: Text(l10n.commonApply),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: wordsText(
              context,
              l10n.canvasImagePlacementHint,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
          Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SelectionTransformSliders(
                moveX: _moveX,
                moveY: _moveY,
                scale: _scale,
                rotateDeg: _rotateDeg,
                maxMove: widget.maxMove,
                onChanged: ({moveX, moveY, scale, rotateDeg}) {
                  setState(() {
                    _moveX = moveX ?? _moveX;
                    _moveY = moveY ?? _moveY;
                    _scale = scale ?? _scale;
                    _rotateDeg = rotateDeg ?? _rotateDeg;
                  });
                  widget.placement.previewAdjust(
                    moveX: _moveX,
                    moveY: _moveY,
                    scale: _scale,
                    rotateDeg: _rotateDeg,
                  );
                },
                onCommit: () {
                  widget.placement.keepAdjust();
                  setState(_resetSliders);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
