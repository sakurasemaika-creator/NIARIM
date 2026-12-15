import 'dart:math' as math;
import 'dart:ui';

import '../models/ruler.dart';

const double kGoldenRatio = 1.618033988749895;
const double _minimumGuideSize = 64;
const double _maximumGuideSize = 12000;

/// 黄金比系ガイドはフレーム自体も黄金比に固定する。
bool compositionGuideLocksGoldenAspect(RulerType type) => switch (type) {
  RulerType.goldenSpiral ||
  RulerType.phiGrid ||
  RulerType.goldenTriangles ||
  RulerType.dynamicSymmetry => true,
  _ => false,
};

/// キャンバスに収まる初期フレーム。黄金比系はキャンバスの向きに合わせて
/// 横長（φ:1）または縦長（1:φ）にし、自由比率系はキャンバス比率を使う。
Size compositionGuideInitialSize(
  RulerType type,
  double canvasWidth,
  double canvasHeight,
) {
  final cw = math.max(1.0, canvasWidth).toDouble();
  final ch = math.max(1.0, canvasHeight).toDouble();
  const margin = 0.88;
  if (!compositionGuideLocksGoldenAspect(type)) {
    return Size(cw * margin, ch * margin);
  }

  final aspect = cw >= ch ? kGoldenRatio : 1 / kGoldenRatio;
  final maxWidth = cw * margin;
  final maxHeight = ch * margin;
  final width = math.min(maxWidth, maxHeight * aspect).toDouble();
  final height = width / aspect;
  return Size(width, height);
}

Offset _rotateGuideOffset(Offset point, double radians) {
  final c = math.cos(radians);
  final s = math.sin(radians);
  return Offset(point.dx * c - point.dy * s, point.dx * s + point.dy * c);
}

/// ガイドフレームの操作ハンドル。すべてキャンバスピクセル座標。
Map<String, Offset> compositionGuideHandlePositions(
  Ruler ruler, {
  double rotateHandleGap = 48,
}) {
  final width = ruler.settings.guideWidth ?? 800;
  final height = ruler.settings.guideHeight ?? 500;
  Offset world(Offset local) {
    final mirrored = ruler.settings.flipHorizontal
        ? Offset(-local.dx, local.dy)
        : local;
    return ruler.position + _rotateGuideOffset(mirrored, ruler.rotation);
  }
  return {
    'move': ruler.position,
    'rotate': world(Offset(0, -height / 2 - rotateHandleGap)),
    'resizeTL': world(Offset(-width / 2, -height / 2)),
    'resizeTR': world(Offset(width / 2, -height / 2)),
    'resizeBL': world(Offset(-width / 2, height / 2)),
    'resizeBR': world(Offset(width / 2, height / 2)),
  };
}

/// ガイドフレームのハンドル操作を計算する。
///
/// 黄金比系は現在のフレーム比率を維持し、三分割法・対角線法は幅と高さを
/// 独立して変更できる。どちらも反対側の角を固定してリサイズする。
Ruler compositionGuideWithHandleAt(
  Ruler ruler,
  String handleId,
  Offset canvasPosition,
) {
  final width = ruler.settings.guideWidth ?? 800;
  final height = ruler.settings.guideHeight ?? 500;

  if (handleId == 'move') {
    return ruler.copyWith(position: canvasPosition);
  }
  if (handleId == 'rotate') {
    return ruler.copyWith(
      rotation: (canvasPosition - ruler.position).direction + math.pi / 2,
    );
  }
  if (!handleId.startsWith('resize') || handleId.length != 8) {
    return ruler;
  }

  final corner = handleId.substring(6);
  final right = corner[1] == 'R';
  final bottom = corner[0] == 'B';
  final signX = right ? 1.0 : -1.0;
  final signY = bottom ? 1.0 : -1.0;
  final opposite = Offset(-signX * width / 2, -signY * height / 2);
  var dragged = _rotateGuideOffset(
    canvasPosition - ruler.position,
    -ruler.rotation,
  );
  if (ruler.settings.flipHorizontal) {
    dragged = Offset(-dragged.dx, dragged.dy);
  }
  final delta = dragged - opposite;

  double newWidth;
  double newHeight;
  if (compositionGuideLocksGoldenAspect(ruler.type)) {
    final diagonal = Offset(signX * width, signY * height);
    final factor = ((delta.dx * diagonal.dx + delta.dy * diagonal.dy) /
            diagonal.distanceSquared)
        .clamp(_minimumGuideSize / width, _maximumGuideSize / width)
        .toDouble();
    newWidth = width * factor;
    newHeight = height * factor;
  } else {
    newWidth = (delta.dx * signX)
        .clamp(_minimumGuideSize, _maximumGuideSize)
        .toDouble();
    newHeight = (delta.dy * signY)
        .clamp(_minimumGuideSize, _maximumGuideSize)
        .toDouble();
  }

  final newDraggedCorner =
      opposite + Offset(signX * newWidth, signY * newHeight);
  final newCenterLocal = (opposite + newDraggedCorner) / 2;
  final worldCenterLocal = ruler.settings.flipHorizontal
      ? Offset(-newCenterLocal.dx, newCenterLocal.dy)
      : newCenterLocal;
  final newCenter =
      ruler.position + _rotateGuideOffset(worldCenterLocal, ruler.rotation);

  return ruler.copyWith(
    position: newCenter,
    settings: ruler.settings.copyWith(
      guideWidth: newWidth,
      guideHeight: newHeight,
    ),
  );
}
