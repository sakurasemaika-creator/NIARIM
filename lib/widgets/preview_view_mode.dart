import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/camera_keyframe.dart';
import 'playback_controls.dart';

/// Whether the playback previews (the timeline's, the project detail's) show
/// what the camera sees, the exported frame, instead of the whole canvas.
///
/// プレビュー・サムネイル・フレーム一覧・メイキングは、キャンバス全体が
/// 収まる見え方が既定（所有者の依頼、2026-12-06「プレビューやサムネイル、
/// フレーム一覧、メイキングなどプレビュー系は全てデフォルトでキャンバス全体が
/// 収まるようにしてください」）。カメラの見え方（書き出す範囲・カメラの動き）は
/// プレビューの右下のボタンで切り替え、アプリを閉じるまでどのプレビューでも
/// 同じ見え方を続ける（保存はしない）。
final ValueNotifier<bool> previewShowsCameraView = ValueNotifier<bool>(false);

/// Whether the camera view differs from the whole canvas: the drawing reaches
/// past the exported frame, or a camera keyframe moves, zooms or turns it.
bool cameraViewDiffers({
  required int drawingWidth,
  required int drawingHeight,
  required int outputWidth,
  required int outputHeight,
  required List<CameraKeyframe> cameraKeyframes,
}) {
  if (outputWidth < drawingWidth || outputHeight < drawingHeight) return true;
  return cameraKeyframes.any(
    (kf) =>
        kf.x != 0 ||
        kf.y != 0 ||
        (kf.zoom != 0 && kf.zoom != 1) ||
        kf.rotation != 0,
  );
}

/// The corners of the frame the camera sees, in drawing pixels: the output
/// frame [outputWidth]×[outputHeight] centred on the drawing, moved, zoomed
/// and turned by [camera] (the inverse of the export's transform,
/// CameraEngine.apply after the centred crop).
List<Offset> cameraFrameCorners({
  required int drawingWidth,
  required int drawingHeight,
  required int outputWidth,
  required int outputHeight,
  CameraKeyframe? camera,
}) {
  final kf = camera ?? const CameraKeyframe(frameIndex: 0);
  final zoom = kf.zoom == 0 ? 1.0 : kf.zoom;
  final turn = -kf.rotation * math.pi / 180;
  final cos = math.cos(turn);
  final sin = math.sin(turn);
  final cx = drawingWidth / 2 + kf.x;
  final cy = drawingHeight / 2 + kf.y;
  final hw = outputWidth / 2;
  final hh = outputHeight / 2;
  return [
    for (final (dx, dy) in [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)])
      Offset(
        cx + (dx * cos - dy * sin) / zoom,
        cy + (dx * sin + dy * cos) / zoom,
      ),
  ];
}

/// Over a whole-canvas preview: the line around what the camera sees (what
/// is exported). The canvas is fitted into this widget's box keeping its
/// shape, as the picture under it is.
class PreviewCameraFrame extends StatelessWidget {
  const PreviewCameraFrame({
    super.key,
    required this.drawingWidth,
    required this.drawingHeight,
    required this.outputWidth,
    required this.outputHeight,
    this.camera,
  });

  final int drawingWidth;
  final int drawingHeight;
  final int outputWidth;
  final int outputHeight;
  final CameraKeyframe? camera;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _CameraFramePainter(
          corners: cameraFrameCorners(
            drawingWidth: drawingWidth,
            drawingHeight: drawingHeight,
            outputWidth: outputWidth,
            outputHeight: outputHeight,
            camera: camera,
          ),
          drawingWidth: drawingWidth,
          drawingHeight: drawingHeight,
          line: scheme.primary,
          halo: scheme.surface.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _CameraFramePainter extends CustomPainter {
  _CameraFramePainter({
    required this.corners,
    required this.drawingWidth,
    required this.drawingHeight,
    required this.line,
    required this.halo,
  });

  final List<Offset> corners;
  final int drawingWidth;
  final int drawingHeight;
  final Color line;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawingWidth <= 0 || drawingHeight <= 0) return;
    final scale = math.min(
      size.width / drawingWidth,
      size.height / drawingHeight,
    );
    final left = (size.width - drawingWidth * scale) / 2;
    final top = (size.height - drawingHeight * scale) / 2;
    final path = Path()
      ..addPolygon([
        for (final c in corners)
          Offset(left + c.dx * scale, top + c.dy * scale),
      ], true);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = halo,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_CameraFramePainter old) =>
      old.line != line ||
      old.halo != halo ||
      old.drawingWidth != drawingWidth ||
      old.drawingHeight != drawingHeight ||
      !_sameCorners(old.corners, corners);

  static bool _sameCorners(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The preview's bottom-right control: switches between the whole canvas (the
/// default) and the camera view. Same frame and backing as the fullscreen
/// button and the frame count.
class PreviewCameraViewButton extends StatelessWidget {
  const PreviewCameraViewButton({
    super.key,
    required this.showsCameraView,
    required this.showCameraTooltip,
    required this.showWholeTooltip,
    required this.onPressed,
  });

  final bool showsCameraView;
  final String showCameraTooltip;
  final String showWholeTooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The fullscreen button's backing and ink (PreviewFullscreenButton).
    final surface = (theme.cardTheme.color ?? theme.colorScheme.surface)
        .withValues(alpha: .85);
    final ink =
        theme.popupMenuTheme.textStyle?.color ?? theme.colorScheme.onSurface;
    return SizedBox.square(
      dimension: kPreviewCornerControlSize,
      child: Center(
        child: Material(
          color: surface,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(
              width: kPreviewCornerControlSize,
              height: kPreviewCornerControlSize,
            ),
            isSelected: showsCameraView,
            icon: Icon(Icons.videocam_outlined, color: ink, size: 22),
            selectedIcon: Icon(Icons.crop_original, color: ink, size: 22),
            tooltip: showsCameraView ? showWholeTooltip : showCameraTooltip,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}
