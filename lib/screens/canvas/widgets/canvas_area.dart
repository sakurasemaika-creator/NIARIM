import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show ValueListenable, compute, debugPrint, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:provider/provider.dart';

import '../../../config/signal_colors.dart';
import '../../../engine/auto_lineart_engine.dart'
    show AutoLineartEngine, AutoLineartGraph;
import '../../../l10n/app_localizations.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../engine/autofill_engine.dart'
    show AutofillCheckMode, autofillCheckColor;
import '../../../engine/filter_lens_mask.dart';
import '../../../engine/filter_selection.dart';
import '../../../engine/bucket_fill_engine.dart';
import '../../../engine/drawing_engine.dart';
import '../../../engine/filter_engine.dart' show FilterEngine;
import '../../../engine/finger_tool_strokes.dart';
import '../../../engine/fisheye_perspective.dart';
import '../../../utils/composition_guide_geometry.dart';
import '../../../utils/ruler_canvas_edge_snap.dart';
import '../../../engine/pixel_art_engine.dart';
import '../../../engine/input_handler.dart';
import '../../../engine/lasso_fill_engine.dart';
import '../../../engine/lasso_region_snap_engine.dart';
import '../../../engine/layer_compositor.dart';
import '../../../engine/layer_keyframe_engine.dart';
import '../../../engine/live_sub_tool_stroke.dart';
import '../../../engine/mesh_warp_engine.dart';
import '../../../engine/multi_touch_tap_tracker.dart';
import '../../../engine/onion_skin.dart';
import '../../../engine/procedural_texture.dart';
import '../../../engine/ruler_engine.dart';
import '../../../engine/selection_outline.dart';
import '../../../engine/selection_transform_raster.dart';
import '../../../engine/stamp_engine.dart';
import '../../../engine/sub_tool_textures.dart';
import '../../../engine/tile_manager.dart';
import '../../../engine/tone_engine.dart';
import '../../../engine/undo_manager.dart' as app_undo;
import '../../../utils/app_error_reporter.dart';
import '../../../models/app_theme_preset.dart';
import '../../../models/filter_canvas_gizmo.dart';
import '../../../models/layer.dart';
import '../../../models/layer_keyframe.dart';
import '../../../models/onion_skin_settings.dart';
import '../../../models/pixel_color_mode.dart';
import '../../../models/project.dart';
import '../../../models/ruler.dart';
import '../../../models/scene.dart';
import '../../../services/brush_service.dart';
import '../../../services/performance_service.dart';
import '../../../services/project_service.dart';
import '../../../services/settings_service.dart';
import '../../../services/stamp_service.dart';
import '../../../services/theme_service.dart';
import '../../../services/tone_service.dart';
import '../canvas_screen.dart';
import '../image_placement.dart';
import 'auto_lineart_canvas_editor.dart';
import 'pen_sub_tool_panel.dart' show PenSubTool;
import '../../../widgets/brush_hover_cursor.dart';

/// 選択範囲の変形のモード（移動・拡大縮小・回転）。
enum _TransformMode { translate, scale, rotate }

/// ストロークの遅れを実機で測るための計測ログ。既定では無効で、
/// `--dart-define=NIARIM_STROKE_TIMING=true`でビルドしたときだけ、
/// ストロークごとに1行出す（入力イベント数・スタンプ処理・表示更新・
/// 合成・フレームのbuild/raster時間）。通常のビルドでは定数で消える。
const bool _strokeTimingEnabled = bool.fromEnvironment('NIARIM_STROKE_TIMING');

typedef SelectionTransformValues = ({
  double moveX,
  double moveY,
  double scale,
  double rotateDeg,
});

/// キャンバスウィジェット上で、実際にプロジェクトの内容
/// （書き出しサイズ＝プロジェクトのピクセル座標系）が描画される矩形を計算する。
///
/// ウィジェットの実サイズ（[size]）とプロジェクトの書き出しアスペクト比が
/// 一致しない場合は中央揃えでレターボックス表示になる（拡張表示範囲が
/// OFFの場合）。この矩形は`_CanvasPainter.paint()`での実際の描画と、
/// `CanvasAreaState`側でのポインター座標→プロジェクトピクセル座標への
/// 変換の両方から参照される、単一の計算元（ロジックの二重化・乖離を防ぐ）。
/// キャンバス描画エリアの「枠外」を塗る色（プロジェクトの描画内容の
/// 外側・レターボックス部分）。_CanvasPainterの背景塗りと、
/// canvas_screen.dart側でCanvasAreaの背後に敷く固定背景の両方で使う
/// （ピンチズームでキャンバス内容ごと縮小した際、背後にテーマの
/// 明るい背景色が透けて見えてしまう不具合の修正のため、両者を同じ色に
/// 揃える必要がある）。
Color get kCanvasOutsideColor =>
    ThemeService.activeColorScheme.surfaceContainerHighest;

/// キャンバス表示の縮小下限。等倍表示時の1/100まで縮小できる。
/// 0にはせず、逆行列・座標変換が特異にならない最小の正倍率を維持する。
const double kCanvasMinScale = 0.01;

/// キャンバス表示の拡大上限。
const double kCanvasMaxScale = 10.0;

/// A one-project-pixel grid is useful only when a pixel is large enough to be
/// visually distinguishable on screen. Below this threshold the lines would
/// alias into a moire pattern and cost thousands of draw calls without helping
/// pixel placement.
bool shouldPaintPixelGrid(double pixelScreenSize) => pixelScreenSize >= 3.0;

/// 現在倍率へ要求倍率を掛けた結果を表示可能範囲へ正確にクランプする。
/// 境界到達時に操作全体を破棄しないため、最小倍率でも回転は継続できる。
double boundedCanvasScaleFactor(double currentScale, double requestedFactor) {
  if (currentScale <= 0 ||
      !currentScale.isFinite ||
      !requestedFactor.isFinite) {
    return 1.0;
  }
  final target = (currentScale * requestedFactor).clamp(
    kCanvasMinScale,
    kCanvasMaxScale,
  );
  return target / currentScale;
}

/// 2Dキャンバス表示の実倍率を取得する。
///
/// Matrix4.getMaxScaleOnAxis() はZ軸も比較するため、XYだけを0.2倍などへ
/// 縮小してもZ=1が最大になり「1.0」と誤認する。キャンバス変換はXYの
/// 一様拡大縮小＋回転なので、第1列のXY成分の長さが実際の表示倍率になる。
double canvasViewScaleOf(Matrix4 viewTransform) {
  final x = viewTransform.entry(0, 0);
  final y = viewTransform.entry(1, 0);
  final scale = math.sqrt(x * x + y * y);
  return scale.isFinite && scale > 0 ? scale : 1.0;
}

/// PC/DeXモードのメニュー・コマンドバーから行う、キャンバスの表示の操作。
enum CanvasViewAction {
  zoomIn,
  zoomOut,
  fit,
  actualPixels,
  rotateLeft,
  rotateRight,
  resetRotation,
  centerOn,
}

/// [CanvasArea.viewRequest]で渡す表示の操作。[serial]が変わるたびに1回行う。
@immutable
class CanvasViewRequest {
  const CanvasViewRequest(this.serial, this.action, {this.normalizedCenter});

  final int serial;
  final CanvasViewAction action;
  final Offset? normalizedCenter;
}

/// キャンバスの今の表示（PC/DeXモードのステータスバー用）。[zoom]は、
/// プロジェクトの1pxが画面の1論理pxになるときに1。
@immutable
class CanvasViewInfo {
  const CanvasViewInfo({required this.zoom, required this.rotationDeg});

  final double zoom;
  final double rotationDeg;

  @override
  bool operator ==(Object other) =>
      other is CanvasViewInfo &&
      other.zoom == zoom &&
      other.rotationDeg == rotationDeg;

  @override
  int get hashCode => Object.hash(zoom, rotationDeg);
}

/// 表示を回転させる1回分の角度（コマンドバーの左・右回転）。
const double kCanvasRotateStepDeg = 15;

/// [viewTransform]の回転（度、-180〜180）。
double canvasViewRotationDegOf(Matrix4 viewTransform) =>
    math.atan2(viewTransform.entry(1, 0), viewTransform.entry(0, 0)) *
    180 /
    math.pi;

/// キャンバスの表示変換を背景（＝CanvasAreaの表示領域）内へ拘束する。
///
/// 回転後の[drawingRect]の外接矩形を使い、縮小時はキャンバス全体が背景内から
/// はみ出さないようにする。拡大時は逆に、片側へ動かしすぎて反対側から背景の
/// 外へ抜けられないようにする。これにより背景の端より先へドラッグできない。
Matrix4 constrainCanvasViewTransform(
  Size viewportSize,
  Rect drawingRect,
  Matrix4 candidate,
) {
  if (viewportSize.width <= 0 || viewportSize.height <= 0) return candidate;
  final viewport = Offset.zero & viewportSize;
  final bounds = MatrixUtils.transformRect(candidate, drawingRect);

  double correction(double min, double max, double viewMin, double viewMax) {
    final extent = max - min;
    final viewExtent = viewMax - viewMin;
    if (extent <= viewExtent) {
      if (min < viewMin) return viewMin - min;
      if (max > viewMax) return viewMax - max;
      return 0;
    }
    if (min > viewMin) return viewMin - min;
    if (max < viewMax) return viewMax - max;
    return 0;
  }

  final dx = correction(
    bounds.left,
    bounds.right,
    viewport.left,
    viewport.right,
  );
  final dy = correction(
    bounds.top,
    bounds.bottom,
    viewport.top,
    viewport.bottom,
  );
  if (dx == 0 && dy == 0) return candidate;
  return (Matrix4.identity()..translateByDouble(dx, dy, 0, 1)) * candidate;
}

/// 選択範囲のハンドルの見た目の大きさ（**画面px**での半径）。
///
/// キャンバスの解像度ではなく画面に対して固定にする。キャンバス基準にすると、
/// 高解像度のプロジェクトではハンドルが極端に小さく、低解像度では巨大に
/// 見えてしまう（指の大きさは画面基準なので、掴みやすさも画面基準が正しい）。
const double kSelectionHandleScreenRadius = 7.0;

/// 回転ハンドルだけは他より大きくする（画面pxでの半径）。
/// 四隅の拡大縮小ハンドルと役割が違うことが一目で分かるようにするのと、
/// 角から離して置くぶん指が届きやすいようにするため。
const double kSelectionRotateHandleScreenRadius = 11.0;

/// 回転ハンドルを右上の角からどれだけ離すか（拡大縮小ハンドルの半径の倍数）。
/// 近すぎると角のハンドルと取り違えるので、しっかり離す。
const double kSelectionRotateHandleGap = 4.5;

/// [kSelectionHandleScreenRadius]をキャンバスpxへ換算する。
/// [canvasToScreenScale]はキャンバス1pxが画面何pxにあたるかの比率。
///
/// **位置の計算にも当たり判定にも、必ずこの同じ値を使うこと。** 片方だけ
/// 別の値にすると、回転ハンドルと四隅の拡大縮小ハンドルが当たり判定上
/// 重なり、角を掴んだのに回転してしまう。
double selectionHandleRadiusFor(double canvasToScreenScale) =>
    canvasToScreenScale > 0
    ? kSelectionHandleScreenRadius / canvasToScreenScale
    : kSelectionHandleScreenRadius;

/// 回転ハンドルの半径（キャンバスpx）。
double selectionRotateHandleRadiusFor(double canvasToScreenScale) =>
    canvasToScreenScale > 0
    ? kSelectionRotateHandleScreenRadius / canvasToScreenScale
    : kSelectionRotateHandleScreenRadius;

/// 拡大縮小用のハンドル位置（選択範囲の四隅）。
List<Offset> selectionScaleHandlesOf(Rect bounds) => [
  bounds.topLeft,
  bounds.topRight,
  bounds.bottomLeft,
  bounds.bottomRight,
];

/// 回転用のハンドル位置（選択範囲の右上の**外側**）。
///
/// 全選択のように選択範囲がキャンバス端まで届いている場合でも、必ず選択範囲の
/// 外へ置く（キャンバスの外＝レターボックス側へはみ出してよい）。ただし横方向
/// だけは、はみ出しすぎるとウィジェットの外になって指が届かなくなるため、
/// キャンバス幅の内側へ寄せる。上方向のオフセットは常に残るので、横に寄せても
/// 「選択範囲の外側」であることは変わらない。
Offset selectionRotateHandleOf(
  Rect bounds,
  double handleRadius, {
  double? rotateRadius,
  Rect? reachable,
}) {
  final gap = handleRadius * kSelectionRotateHandleGap;
  // 位置を寄せる際に確保する余白は、四隅のハンドルではなく**回転ハンドル
  // 自身**の半径で測る。四隅ぶん（より小さい）で測ると、寄せきったときに
  // 回転ハンドルの円が差分ぶんだけウィジェットの外へはみ出して欠ける。
  final margin = rotateRadius ?? handleRadius;
  var x = bounds.right + gap;
  var y = bounds.top - gap;
  if (reachable != null) {
    // キャンバスの外へはみ出すのは構わないが、CanvasAreaウィジェットの外へ
    // 出るとポインターイベントが届かず掴めなくなる。はみ出すぶんだけ内側へ
    // 寄せる。アスペクト比フィットの都合で描画エリアの外側に余白が付くのは
    // 縦横どちらか一方だけなので、通常寄せるのも一方だけで済む。
    x = math.min(x, reachable.right - margin);
    y = math.max(y, reachable.top + margin);
    // 縦横とも選択範囲へ食い込んだ場合（キャンバスとウィジェットの縦横比が
    // ぴったり一致していて余白がまったく無いとき）は、縦方向へ出す。
    // 四隅の拡大縮小ハンドルと重なると「角を掴んだのに回転する」状態に
    // なるため、こうなったときだけは掴めなくなるより外へ出す方を選ぶ。
    if (x < bounds.right + margin && y > bounds.top - margin) {
      y = bounds.top - margin;
    }
  }
  return Offset(x, y);
}

/// いま画面に映っている範囲を、ズーム・パン適用前のウィジェット座標へ
/// 戻した矩形。ピンチで縮小していればウィジェットの外側まで広がり、
/// 拡大していれば内側の一部だけになる。
Rect visibleWidgetRectFor(Size size, Matrix4 viewTransform) {
  final inverted = Matrix4.copy(viewTransform);
  if (inverted.invert() == 0) return Offset.zero & size;
  return MatrixUtils.transformRect(inverted, Offset.zero & size);
}

/// 表示だけの反転（左右・上下）：[centre]（省けばウィジェット（[size]）の
/// 中心）を軸に鏡に映す行列。紙（[canvasDrawingRectFor]）の真ん中を軸に
/// すれば、反転しても紙は同じ矩形に重なる（拘束・全体表示はそのまま効く）。
/// スマホのキャンバスは紙を上げている（[CanvasArea.paperLift]）ので、軸は
/// ウィジェットの中心ではなく紙の真ん中の高さにすること（ウィジェットの中心で
/// 上下を反転すると、紙が下の段の下へ下がる）。
Matrix4 canvasViewFlipMatrix(
  Size size, {
  required bool horizontal,
  required bool vertical,
  Offset? centre,
}) {
  final axis = centre ?? size.center(Offset.zero);
  return Matrix4.identity()
    ..setEntry(0, 0, horizontal ? -1 : 1)
    ..setEntry(1, 1, vertical ? -1 : 1)
    ..setEntry(0, 3, horizontal ? 2 * axis.dx : 0)
    ..setEntry(1, 3, vertical ? 2 * axis.dy : 0);
}

/// 表示の変換（[view]＝ズーム・パン・回転）に表示の反転を足した、画面に
/// 実際に映す変換。反転はズーム・パン・回転の内側（ウィジェットの座標）に
/// かけるので、画面の上で行う指の操作（パン・ピンチ・ホイール）は[view]を
/// 左から掛けるまま反転と食い違わない。画面とキャンバスの座標の行き来・
/// 見えている範囲は、どれもこの変換で求める。
Matrix4 canvasViewWithFlip(
  Matrix4 view,
  Size size, {
  required bool horizontal,
  required bool vertical,
  Offset? centre,
}) {
  if (!horizontal && !vertical) return view;
  return view.multiplied(
    canvasViewFlipMatrix(
      size,
      horizontal: horizontal,
      vertical: vertical,
      centre: centre,
    ),
  );
}

/// 指が届く範囲を、キャンバスpxへ直した矩形。
///
/// アスペクト比フィットで置かれる描画エリア（[canvasDrawingRectFor]）の
/// 外側にはレターボックス／ピラーボックスの余白があり、そこもウィジェットの
/// 内側なのでタップは届く。回転ハンドルを「キャンバスの外だがウィジェットの
/// 内」へ置けるようにするための計算。
///
/// [visibleWidgetRect]には[visibleWidgetRectFor]の結果（＝ピンチズーム・
/// パンを織り込んだ、いま映っている範囲）を渡すこと。ウィジェットの矩形を
/// そのまま渡すと、ピンチで縮小して余白が生まれても寄せたままになる。
Rect reachableCanvasRectFor(
  Rect visibleWidgetRect,
  Rect drawingRect,
  Project? project,
) {
  final canvasPx = canvasPixelSizeOf(project);
  if (drawingRect.width <= 0 || drawingRect.height <= 0) {
    return Offset.zero & canvasPx;
  }
  final sx = canvasPx.width / drawingRect.width;
  final sy = canvasPx.height / drawingRect.height;
  return Rect.fromLTRB(
    (visibleWidgetRect.left - drawingRect.left) * sx,
    (visibleWidgetRect.top - drawingRect.top) * sy,
    (visibleWidgetRect.right - drawingRect.left) * sx,
    (visibleWidgetRect.bottom - drawingRect.top) * sy,
  );
}

/// フィルターのつまみが画面の縁から離れておく距離（画面px）。
const double kFilterGizmoEdgeMargin = 14;

/// [gizmo]の「効く範囲」の円のつまみを、指が届く場所（ズーム・パン後の
/// 画面内）へ置き直したもの。円の上ならどこを掴んでも同じ半径になるので、
/// 既定の右端が画面外へはみ出す大きな円では、届く位置へ回して描く。
/// 当たり判定と描画の両方がこれを通すので、見えている所で掴める。
/// [reachAngleFixed]ならドラッグ中で、指の向き（[preferredReachAngle]）の
/// まま動かさない。
FilterCanvasGizmo filterGizmoForView(
  FilterCanvasGizmo gizmo,
  Size size,
  Matrix4 viewTransform,
  Project? project, {
  double? preferredReachAngle,
  bool reachAngleFixed = false,
  double paperLift = 0,
}) {
  if (gizmo.reach == null) return gizmo;
  if (reachAngleFixed && preferredReachAngle != null) {
    return gizmo.copyWith(reachAngle: preferredReachAngle);
  }
  final drawingRect = canvasDrawingRectFor(size, project, lift: paperLift);
  final canvasW = canvasPixelSizeOf(project).width;
  final zoom = canvasViewScaleOf(viewTransform);
  final scale = drawingRect.width / canvasW * (zoom > 0 ? zoom : 1);
  if (!(scale > 0)) return gizmo;
  final bounds = reachableCanvasRectFor(
    visibleWidgetRectFor(size, viewTransform),
    drawingRect,
    project,
  ).deflate(kFilterGizmoEdgeMargin / scale);
  return gizmo.copyWith(
    reachAngle: reachHandleAngleWithin(
      gizmo,
      bounds,
      preferred: preferredReachAngle,
    ),
  );
}

/// キャンバスのピクセル寸法。**書き出しサイズではなく描画範囲サイズ**
/// （＝書き出しサイズ×drawingAreaScale）で、TileManagerの実寸・選択マスクの
/// 寸法・ポインター座標系のすべてがこれで揃っている。
///
/// 「キャンバス外にも描画範囲を広げる」モード（drawingAreaScale > 1.0）では
/// この2つが食い違う。書き出しサイズの方を使うと、タップ位置と実際に描かれる
/// 位置がdrawingAreaScale倍ずれる（実際にそうなっていた）。
Size canvasPixelSizeOf(Project? project) => Size(
  (project?.drawingWidth ?? 1920).toDouble(),
  (project?.drawingHeight ?? 1080).toDouble(),
);

/// 描画範囲（[canvasPixelSizeOf]）をウィジェットへアスペクト比フィットさせた
/// 矩形。ポインター座標の変換もハンドルの描画位置もすべてこれを基準にする。
///
/// 拡張描画範囲ONでも同じ扱いにすること。以前はONのときだけウィジェット全体を
/// 返していたが、（1）描画範囲の縦横比とウィジェットの縦横比が違うと画が
/// 引き伸ばされ、（2）座標変換が書き出しサイズ基準のままだったため
/// タップ位置がdrawingAreaScale倍ずれていた。
///
/// [lift]は紙をウィジェットの真ん中から上へ動かす量（[CanvasArea.paperLift]）。
/// 紙の上の空きより多くは動かさない（ウィジェットの上の端より上へ出さず、
/// 紙も小さくしない）。
/// How far the ellipse ruler's rotate handle sits outside the ellipse, in
/// canvas pixels, given how many canvas pixels one screen pixel is
/// ([canvasPerScreen]): 50 canvas pixels, and never closer than 34 screen
/// pixels (the rotate and resize handles must not overlap on screen).
double ellipseRulerRotateGap(double canvasPerScreen) =>
    math.max(50.0, 34 * canvasPerScreen);

Rect canvasDrawingRectFor(Size size, Project? project, {double lift = 0}) {
  final canvas = canvasPixelSizeOf(project);
  if (canvas.width <= 0 || canvas.height <= 0) {
    return Rect.fromLTWH(0, 0, size.width, size.height);
  }
  final aspectRatio = canvas.width / canvas.height;
  final double w, h;
  if (size.width / size.height > aspectRatio) {
    h = size.height;
    w = h * aspectRatio;
  } else {
    w = size.width;
    h = w / aspectRatio;
  }
  final top = (size.height - h) / 2;
  final raise = lift > 0 ? math.min(lift, top) : 0.0;
  return Rect.fromLTWH((size.width - w) / 2, top - raise, w, h);
}

/// 拡張描画範囲ONのとき、実際に書き出される範囲（描画範囲の中央
/// 1/drawingAreaScale）を[drawingRect]の中の矩形として返す。OFFなら
/// [drawingRect]そのもの。
Rect exportWarningRectFor(Rect drawingRect, Project? project) {
  final scale = project?.drawingAreaScale ?? 1.0;
  if (scale <= 1.0) return drawingRect;
  final w = drawingRect.width / scale;
  final h = drawingRect.height / scale;
  return Rect.fromCenter(center: drawingRect.center, width: w, height: h);
}

/// The see-through blue the canvas shows over the selection (not part of
/// the picture or its export).
const Color kSelectionTint = Color(0x552196F3);

class CanvasArea extends StatefulWidget {
  /// テキストツールでキャンバスを押して（動かさずに）離した位置（キャンバスの
  /// 画素）。既にある文字の上なら編集、何も無い所なら新しい文字。
  final ValueChanged<Offset>? onTapForText;

  /// テキストツールで、押した位置にある文字の範囲（キャンバスの画素）。文字が
  /// 無ければnull。押した文字をつかんでドラッグできるかを決め、ドラッグの間は
  /// この枠を指に合わせて動かして見せる。
  final Rect? Function(Offset canvasPos)? textBoundsAt;

  /// テキストツールで文字をつかんで動かし、離したとき：押した位置[from]の
  /// 文字を[delta]（キャンバスの画素）だけ動かす。
  final void Function(Offset from, Offset delta)? onMoveText;
  final ValueChanged<Color>? onEyedropper;
  final bool filterEyedropperActive;

  /// What the filter being edited shows on the canvas to drag (sphere
  /// shading's light, the fisheye's centre), with what a drag reports: each
  /// new position, and its start and end (so the filter's Undo takes a
  /// whole drag back in one step).
  final FilterCanvasGizmo? filterGizmo;
  final ValueChanged<FilterCanvasGizmo>? onFilterGizmoChanged;
  final VoidCallback? onFilterGizmoDragStart;
  final VoidCallback? onFilterGizmoDragEnd;

  /// Auto line art's control points, while that filter is adjusted: drawn
  /// over the canvas preview (following zoom, pan and rotation) and
  /// edited there by touch, instead of in a small preview in the filter
  /// panel. A touch on a point drags it (a tap asks to delete it); in
  /// add/delete mode a tap adds/deletes a point. Two fingers still zoom,
  /// pan and rotate the canvas, and nothing is drawn on the layer.
  final AutoLineartCanvasEditor? autoLineartEditor;

  /// While a filter is adjusted: what the current layer would look like
  /// with it (drawn in the layer's place, scaled to the canvas, in
  /// [currentLayerPreviewBlendMode] if given), and no drawing — a touch only
  /// moves the filter's handles (two-finger zoom and pan still work).
  final ui.Image? currentLayerPreview;
  final LayerBlendMode? currentLayerPreviewBlendMode;

  /// Increment when external controls commit new pixels to the current layer.
  final int contentRevision;
  final bool lockToolInput;

  /// An image read in but not yet written: drawn where it would go (in place
  /// of the current layer's picture when it replaces it, otherwise above the
  /// layers) with the selection's handles. While it is set a touch on the
  /// image or a handle moves, resizes or turns it, and nothing is drawn.
  final ImagePlacement? imagePlacement;

  /// Where the window that holds the placed image's controls sits, in global
  /// coordinates (null when it is not laid out). When an image is placed the
  /// view zooms out so its handles are clear of this window and the edges.
  final Rect? Function()? placementKeepClear;
  final AutofillCheckMode autofillCheckMode;
  final Project? project;
  final CanvasBackground background;
  final String? currentLayerId;
  final bool isEraser;
  final DrawingTool currentTool;
  final PenSubTool currentSubTool;
  final double? toolBrushSize;
  final int? toolBrushOpacity;

  /// 指先（歪み）・ぼかし・モザイクの度合い（1〜100、[FingerToolStrength]）。
  /// nullならツールごとの既定値。
  final int? toolStrength;
  final bool lassoFillEnclosedMode;
  final OnionSkinSettings onionSkinSettings;
  final int currentFrame;
  final String sceneId;
  final Ruler? activeRuler;
  // 定規のハンドルドラッグ（移動・回転・サイズ変更・消失点移動）による更新通知
  // ライブ更新・Undo確定の両方でこのコールバックを呼ぶ。
  final ValueChanged<Ruler?>? onRulerChanged;
  final ShapeKind shapeKind;
  // ジェスチャー／ペンボタンによるツール切替の通知先。
  // onGestureToolChange：直接切り替え（スポイト等、押し続けの必要がないもの）
  // onGestureToggleTool：現在のツールとトグル切替（消しゴム切替・ブラシ切替・手のひらツール）
  final ValueChanged<DrawingTool>? onGestureToolChange;
  final ValueChanged<DrawingTool>? onGestureToggleTool;
  final VoidCallback? onNextQuickTool;
  // オニオンスキンON/OFF切替（ジェスチャーに割り当て可能）
  final VoidCallback? onToggleOnionSkin;

  // ─── レイヤー全体の自由変形・メッシュ変形（新機能） ────────────────────
  // 実際の格子点ドラッグ操作はポインター処理を持つこのWidget内で完結させ、
  // 分割数変更・回転・拡大縮小・確定・キャンセルは編集メニューから開く
  // コントロールパネル（canvas_screen.dart側）から、値の変化・トークンの
  // 増加という一方向のプロパティ変化として伝える（RulerPanelと同じく
  // 「操作の主導権は上位Widget、実処理はCanvasArea」という構成だが、
  // 確定処理がTileManagerへの非同期書き込みを伴うためコールバックではなく
  // プロパティ監視（didUpdateWidget）で駆動する）。
  final int meshDensity;
  final bool meshSelectionOnly;
  final double meshRotateDeg;
  final double meshScaleValue;
  final int meshCommitToken;
  final int meshCancelToken;

  // ─── 画面端ダブルタップでのフレーム送り（フレーム一覧の開閉
  // 状態と無関係に常時使える操作） ────────────────────────
  final VoidCallback? onNextFrame;
  final VoidCallback? onPreviousFrame;

  // ─── 選択範囲の反転（canvas_screen.dart側の上部バーに「選択範囲を
  // 反転」ボタンを表示するため、選択中かどうかをこのコールバックで
  // 通知する。反転自体はmeshCommitToken等と同じトークン方式で駆動する
  // （主導権はcanvas_screen.dart側、実処理はCanvasArea側）。 ───────────
  final int invertSelectionToken;
  final int selectAllSelectionToken;
  final int clearSelectionToken;

  /// レイヤーの不透明なピクセルから選択範囲を作る（レイヤーパレットの︙
  /// 「選択範囲にする」からcanvas_screen.dart側が指示する。meshCommitToken等と
  /// 同じトークン方式：[selectionFromLayerToken]が増えたら
  /// [selectionFromLayerId]のレイヤーから作る）。
  final int selectionFromLayerToken;
  final String? selectionFromLayerId;

  /// 自動選択の参照元。false=作業レイヤーのみ、true=表示中レイヤーすべて。
  final bool selectionReferenceAllVisible;

  /// When true, freehand selection follows nearby line-art contours.
  final bool lassoSnapToLines;

  /// Maximum line-art gap, in canvas pixels, that snapping may bridge.
  final int lassoGapTolerancePx;
  final ValueChanged<bool>? onSelectionActiveChanged;

  /// The selection, each time it is made, changed or cleared: one byte per
  /// canvas pixel (non-zero inside), or null when there is none. Drawing
  /// filters apply only inside it.
  final ValueChanged<Uint8List?>? onSelectionMaskChanged;

  /// While the glasses filter is adjusted: the lens area it bends, shown
  /// tinted on the canvas; a touch paints, erases or fills it with its tool
  /// (instead of moving the filter's handles), and each finished stroke or
  /// fill is reported with [onFilterLensMaskEdited] as the new coverage.
  final FilterLensMask? filterLensMask;
  final ValueChanged<Uint8List>? onFilterLensMaskEdited;

  /// What the Undo and Redo gestures (two- and three-finger taps) do, when
  /// the screen decides (a filter being adjusted takes back its own edits);
  /// otherwise they use the canvas's history.
  final VoidCallback? onUndoGesture;
  final VoidCallback? onRedoGesture;

  /// 画面下部のスライダーで指定する、選択範囲の変形量。
  ///
  /// いずれも「いまの状態を0」とした**相対量**で、スライダーを離した時点で
  /// 実画素へ確定し、canvas_screen.dart側が0へ戻す。
  /// [selectionScale]だけは倍率なので1.0が等倍（＝変化なし）。
  final double selectionMoveX;
  final double selectionMoveY;
  final double selectionScale;
  final double selectionRotateDeg;

  /// スライダーから指を離したときに増える。増えたら実画素へ確定する。
  final int selectionTransformCommitToken;
  final SelectionTransformValues? selectionTransformCommitValues;
  final int selectionTransformCancelToken;

  /// レイヤーパレットの「選択レイヤー」を選んでいる間は真：キャンバスの線は
  /// 絵ではなく選択範囲を描く（ペンで足し、消しゴム・透明色のペンで削り、
  /// バケツで塗りつぶす範囲を足す）。絵を書き換えるほかのツールは描かずに
  /// [onSelectionLayerEdit]を呼ぶ。
  final bool editsSelection;

  /// [editsSelection]の間に、選択範囲を描けないツールでキャンバスを押した。
  final VoidCallback? onSelectionLayerEdit;

  /// 表示の操作（拡大・縮小・全体表示・回転）。serialが変わったら行う。
  final CanvasViewRequest? viewRequest;

  /// 表示だけの左右・上下の反転（作品の絵・書き出しは変えない）。変わったら
  /// 次のフレームで、画面の真ん中に見えている所を残したまま反転する。
  final bool viewFlipHorizontal;
  final bool viewFlipVertical;

  /// 紙（[canvasDrawingRectFor]）をウィジェットの真ん中から上へ動かす量
  /// （画面px）。スマホのキャンバスはウィジェットを画面いっぱいに置いたまま、
  /// 紙だけを上部バーと下の段の間の真ん中へ動かす（バーの何も無い所の押下も
  /// キャンバスへ届く）。描画・当たり判定・ハンドル・全体表示はどれもこの
  /// 動かした紙を使う。
  final double paperLift;

  /// 今の表示の倍率・回転をここへ書く（nullなら書かない）。
  final ValueNotifier<CanvasViewInfo?>? viewInfo;
  final ValueNotifier<Rect?>? navigatorViewport;

  /// ロックしたレイヤーへ描こうとした（描かずにここを呼ぶ）。
  final VoidCallback? onLockedLayerEdit;

  /// タイムラインの素材（文字・画像・動画）のレイヤーへ描こうとした（描かずに
  /// ここを呼ぶ。素材の絵は素材から作り直すので、描いても素材を直すと消えた）。
  final VoidCallback? onMaterialLayerEdit;

  /// テキストツールで置いた文字のレイヤーへ描こうとした（描かずにここを呼ぶ。
  /// 文字のレイヤーの絵は文字から作り直すので、描いても文字を直すと消えた）。
  final VoidCallback? onTextLayerEdit;

  /// 画面端のダブルタップ専用ゾーンを初めてタップした（描かずにここを呼ぶ。
  /// 端の1回目のタップでは描けないので、親がそのことを一度だけ知らせる）。
  final VoidCallback? onEdgeZoneFirstTap;

  const CanvasArea({
    super.key,
    this.paperLift = 0,
    this.onTapForText,
    this.textBoundsAt,
    this.onMoveText,
    this.onEyedropper,
    this.filterEyedropperActive = false,
    this.filterGizmo,
    this.onFilterGizmoChanged,
    this.onFilterGizmoDragStart,
    this.onFilterGizmoDragEnd,
    this.autoLineartEditor,
    this.currentLayerPreview,
    this.currentLayerPreviewBlendMode,
    this.contentRevision = 0,
    this.lockToolInput = false,
    this.imagePlacement,
    this.placementKeepClear,
    this.autofillCheckMode = AutofillCheckMode.normal,
    this.project,
    this.background = CanvasBackground.white,
    this.currentLayerId,
    this.isEraser = false,
    this.currentTool = DrawingTool.pen,
    this.currentSubTool = PenSubTool.brush,
    this.toolBrushSize,
    this.toolBrushOpacity,
    this.toolStrength,
    this.lassoFillEnclosedMode = false,
    this.onionSkinSettings = const OnionSkinSettings(),
    this.currentFrame = 0,
    this.sceneId = '',
    this.activeRuler,
    this.onRulerChanged,
    this.shapeKind = ShapeKind.off,
    this.onGestureToolChange,
    this.onGestureToggleTool,
    this.onNextQuickTool,
    this.onToggleOnionSkin,
    this.meshDensity = 1,
    this.meshSelectionOnly = false,
    this.meshRotateDeg = 0.0,
    this.meshScaleValue = 1.0,
    this.meshCommitToken = 0,
    this.meshCancelToken = 0,
    this.onNextFrame,
    this.onPreviousFrame,
    this.invertSelectionToken = 0,
    this.selectAllSelectionToken = 0,
    this.clearSelectionToken = 0,
    this.selectionFromLayerToken = 0,
    this.selectionFromLayerId,
    this.selectionReferenceAllVisible = false,
    this.lassoSnapToLines = false,
    this.lassoGapTolerancePx = 6,
    this.onSelectionActiveChanged,
    this.onSelectionMaskChanged,
    this.filterLensMask,
    this.onFilterLensMaskEdited,
    this.onUndoGesture,
    this.onRedoGesture,
    this.selectionMoveX = 0,
    this.selectionMoveY = 0,
    this.selectionScale = 1,
    this.selectionRotateDeg = 0,
    this.selectionTransformCommitToken = 0,
    this.selectionTransformCommitValues,
    this.selectionTransformCancelToken = 0,
    this.editsSelection = false,
    this.onSelectionLayerEdit,
    this.viewRequest,
    this.viewFlipHorizontal = false,
    this.viewFlipVertical = false,
    this.viewInfo,
    this.navigatorViewport,
    this.onLockedLayerEdit,
    this.onMaterialLayerEdit,
    this.onTextLayerEdit,
    this.onEdgeZoneFirstTap,
  });

  @override
  State<CanvasArea> createState() => CanvasAreaState();
}

class _BucketGesture {
  _BucketGesture(this.pointer, Offset initialPosition)
    : pending = [initialPosition];

  final int pointer;
  final List<Offset> pending;
  bool released = false;
}

class CanvasAreaState extends State<CanvasArea> {
  final TransformationController _transformController =
      TransformationController();

  /// いま画面に映している表示の反転。[CanvasArea.viewFlipHorizontal]等が
  /// 変わったら、次のフレームで表示の変換と一緒に写す（[_syncViewFlip]）。
  /// [_transformController]は反転を含まない（ズーム・パン・回転だけ）。
  bool _flipH = false;
  bool _flipV = false;
  final InputHandler _inputHandler = InputHandler();
  final OnionSkinEngine _onionSkinEngine = OnionSkinEngine();
  final RulerEngine _rulerEngine = RulerEngine();
  final LayerKeyframeEngine _layerKeyframeEngine = LayerKeyframeEngine();

  // 中クリックドラッグでの平行移動（Galaxy DeXモード・マウス入力）。
  // 現在のツールに関係なく、中クリックドラッグ中は常にキャンバスを平行移動する。
  bool _middleClickPanning = false;
  Offset? _middleClickLastScreenPos;

  // 右ボタンのドラッグでも平行移動する（モニター操作）。動かさずに
  // 離せば従来どおり右クリック（2本指タップの割当）として効く：
  // 一定量動くまでは移動を始めず、タップ判定も生きている。
  int? _secondaryPanPointer;
  Offset? _secondaryPanStart;
  Offset? _secondaryPanLast;
  bool _secondaryPanMoved = false;

  // マウス・ペンのホバー位置（画面座標）。ブラシ径の円を描くためだけに
  // 使うので、キャンバス全体を作り直さないよう通知で渡す。
  final ValueNotifier<Offset?> _hoverPosition = ValueNotifier(null);
  // 投げ縄塗りの本処理はisolate側で都度インスタンス化するため
  // （runLassoFillInIsolate等を参照）、ここではエンジンインスタンスを保持しない。

  // ─── キャンバスの平行移動・拡大縮小・回転 ────────────────
  // Flutter標準のInteractiveViewerは回転ジェスチャーに非対応のため、独自の
  // ポインタートラッキングでパン・ピンチズーム・2本指回転を実装する（既知の
  // バグ「二本指回転未対応・ピンチアウトでのキャンバスサイズ超縮小」の修正）。
  // タッチ中のポインターID→現在位置（2本指以上での変形操作の計算に使う）。
  final Map<int, Offset> _activeTouchPositions = {};
  // 一度2本指以上になったら、その後1本に減っても全ての指が離れるまでは
  // 描画ツールへイベントを渡さない（指を離した瞬間に残りの1本で不意に
  // 描画が始まってしまう事故を防ぐ）。
  bool _touchTransformActive = false;
  ({Offset position, Duration time})? _firstSwipeContact;
  ({Map<int, Offset> positions, Matrix4 view, GestureAction action})?
  _possibleSwipe;
  ({GestureAction action, double dx})? _completedSwipe;
  // 実際に描画ツール側（_onPointerDown等）へ処理を委譲したポインターの集合。
  // 対応するonPointerUpも同じポインターのみ委譲する（変形操作用に握り
  // つぶしたポインターのUpをツール側の「描画終了」として誤処理しない）。
  final Set<int> _toolHandledPointers = {};

  // テキストツール：押している指・押した位置・つかんだ文字の範囲と動かした量。
  int? _textPointer;
  Offset? _textDownCanvas;
  Offset? _textDownLocal;
  Rect? _textGrabbed;
  Offset? _textDragDelta;
  final MultiTouchTapTracker _multiTouchTapTracker = MultiTouchTapTracker();
  // ロック中のレイヤーで断った指。描けない知らせは、この指が1本のまま
  // 動いた（線を描こうとした）・離れた（点を打とうとした）ときに出す。
  // 押した時点では2本指の拡大・移動・タップの1本目と見分けられず、2本目の
  // 指が来たら描く操作ではないので出さない。
  int? _lockedNoticePointer;
  Offset? _lockedNoticeDownPosition;
  _LayerRefusal _lockedNoticeKind = _LayerRefusal.locked;

  // ─── 長押しスポイト（設定画面でON/OFF・保持秒数を設定可能、既定ON） ─────
  // ペン（トーン/スタンプサブツールを除く）・消しゴムで描画中、指を動かさず
  // 一定時間押し続けると、その場でスポイトのように色を拾って現在色へ反映
  // する。誤操作防止のため、指定px以上動く・複数指になる・ツールを切り替える
  // と保留は解除される。保持が成立した時点で、それまでに描かれていた分の
  // ストロークはUndo履歴に残さず直前の状態へ巻き戻す（TileManagerの
  // Undo記録機構をそのまま利用：_beginTileUndo()で取得済みの「変更前」
  // タイルへ書き戻すだけで済むため、ストロークが未確定のまま消える）。
  static const double _holdEyedropperMoveSlop = 8.0;
  Timer? _holdEyedropperTimer;
  int? _holdEyedropperPointerId;
  Offset? _holdEyedropperDownScreenPos;
  Offset? _holdEyedropperLastCanvasPos;
  // 手のひらツールでの1本指（スタイラス・マウスも含む）ドラッグ平行移動。
  Offset? _panToolLastScreenPos;

  // ─── 画面端ダブルタップでのフレーム送り（フレーム一覧の開閉
  // 状態と無関係に常時使える操作） ────────────────────────
  // 画面の左右端の狭い帯（_edgeDoubleTapZoneWidth）は「キャンバス外」の
  // ジェスチャー専用ゾーンとして扱い、通常の描画ツールへは一切渡さない
  // （渡してしまうと、素早い2回タップの1回目で微小な点が描画されてしまう
  // 事故を防げないため）。一定時間内に同じ側へ2回タップされたら前後の
  // フレームへ移動する。ゾーン自体を狭くしてあるため、キャンバスが画面
  // 全体を占める場合でも実際の作画への影響は最小限に留めている。
  static const double _edgeDoubleTapZoneWidth = 32.0;
  static const Duration _edgeDoubleTapWindow = Duration(milliseconds: 350);
  DateTime? _lastEdgeTapTime;
  bool? _lastEdgeTapWasRight;

  /// 2本指以上は明示的なキャンバスジェスチャーとして扱う。
  /// パームリジェクションはスタイラス使用中の単指タッチ描画だけを抑止し、
  /// 2本指パン・ピンチ・回転までは無効化しない。
  bool get _canTouchTransform =>
      // メッシュ変形ツール中は、2本指以上でもキャンバス自体のパン・ズーム・
      // 回転へ渡さず、各指を個別に別々の格子点操作へ渡す。
      widget.currentTool != DrawingTool.meshTransform;

  late TileManager _tileManager;
  bool _hasTileManager = false;

  /// Kept from [didChangeDependencies] so tile keys can still be worked out
  /// by a composite that finishes after this widget has gone (its result is
  /// then discarded, but reading `context` there would throw).
  late ProjectService _projects;

  /// Layers whose pixels changed as a whole outside this widget (a filter
  /// applied, an automation step, Undo) since the canvas last redrew them.
  bool _currentLayerChangedOutside = false;
  bool _otherLayerChangedOutside = false;
  Timer? _outsideChangeRefresh;
  late DrawingEngine _drawingEngine;

  ui.Image? _compositeImage;
  ui.Image? _belowImage;

  // ストローク中の表示：合成（キャンバス全体のtoImage）が終わるのを待たず、
  // 変わったタイルの画像だけを直前の合成画像の上に重ねて見せる
  // （[_scheduleStrokeDisplay]）。合成はストロークの終わりに1回だけ行い、
  // その結果が来たら重ねたタイルを外す。
  final _LiveStrokeTiles _liveTiles = _LiveStrokeTiles();
  late final _LiveBelowGate _liveBelowGate = _LiveBelowGate(_liveTiles);
  String? _liveLayerKey;

  /// The last effective stroke point the tip segment was drawn to, the
  /// one before it, and when the last move arrived: the prediction of
  /// where the pen is one frame from now.
  Offset? _tipPoint;
  Offset? _tipPreviousPoint;
  int? _lastMoveMs;
  Timer? _predictionTimer;

  /// The canvas widget's last laid-out size, for the live slice's
  /// position. Null while unbounded (the slice is then not used).
  Size? _canvasViewSize;

  /// Stroke points whose stamps are deferred to frame callbacks
  /// because stamping them in the move handler would block the next
  /// events (a large soft brush at speed). The tip segment shows the
  /// line meanwhile; the stamps catch up within a frame budget, and
  /// are flushed whole before the stroke ends, so the artwork and
  /// its undo record are exactly as if stamped in the handler.
  final List<({StrokePoint point, Offset screen, int seq, double estMs})>
  _pendingStamps = [];
  bool _drainScheduled = false;

  /// The tip sequence the stamps have reached: segments past it are
  /// not dropped when tiles decode, because their stamps are not in
  /// the tiles yet.
  int _tipStampedSeq = 0;

  /// Measured stamp cost of the last synchronous segment, per canvas
  /// pixel, for deciding to defer and bounding the queue.
  double _stampMsPerPx = 0;
  double _queuedStampEstMs = 0;
  bool _liveAwaitingComposite = false;
  bool _liveUpdating = false;
  bool _liveUpdatePending = false;
  int _liveGeneration = 0;

  /// 重ね表示が取り込んだタイル書き込みの通し番号
  /// （[TileManager.displayStaleSequence]）。合成が始まった時点の番号以下
  /// なら、その合成の下地に重ね表示の内容が入っている。
  int _liveTakenSequence = 0;

  // [_strokeTimingEnabled]のときだけ使う計測の集計。
  int _timingEvents = 0;
  int _timingStampUs = 0;
  int _timingStampMaxUs = 0;
  int _timingLiveCount = 0;
  int _timingLiveUs = 0;
  int _timingLiveMaxUs = 0;
  int _timingCompositeCount = 0;
  int _timingCompositeUs = 0;
  int _timingCompositeMaxUs = 0;
  int _timingFrames = 0;
  int _timingBuildUs = 0;
  int _timingBuildMaxUs = 0;
  int _timingRasterUs = 0;
  int _timingRasterMaxUs = 0;

  /// The autofill check colours the surroundings were drawn with (empty in
  /// the normal view); the current layer takes its own from here.
  Map<String, int> _checkTints = const {};
  // The layers above the current one as drawing commands, so each blends
  // with its own mode onto what is drawn below it (a picture of their own
  // composite would blend them only with each other).
  ui.Picture? _abovePicture;
  // For a current layer in a mode the GPU cannot draw (Linear Dodge, Linear
  // Burn...): the lower layers and the current layer blended exactly, and
  // the inputs it was made from. Until it catches up with the latest
  // inputs, the canvas shows the nearest GPU mode.
  ui.Image? _exactBlend;
  Object? _exactBlendKey;
  bool _exactBlendRunning = false;
  bool _exactBlendAgain = false;
  final Map<int, ui.Image> _onionImages = {};

  /// [_onionImages]をCustomPaintへ渡すための不変ビュー。**中身が変わった
  /// ときだけ**作り直す。
  ///
  /// 以前はbuild()の中で毎回`Map.unmodifiable(_onionImages)`を呼んでいた。
  /// これは毎回新しいオブジェクトを返すため、`_CanvasPainter.shouldRepaint`
  /// の`old.onionImages != onionImages`が常に真になり、他の30項目を
  /// どれだけ丁寧に比較していても**必ず再描画される**状態になっていた
  /// （＝shouldRepaintが実質無効）。ストロークの1点ごとにキャンバス全体が
  /// 描き直されるため、影響が大きい。同一インスタンスを渡すことで、
  /// オニオンスキンが変わっていないときは正しく再描画を省ける。
  Map<int, ui.Image> _onionImagesView = const {};
  bool _isCompositing = false;
  bool _isComposingSurroundings = false;
  bool _forceSurroundingsAfterCurrent = false;
  // 今のレイヤーにクリッピングした上のレイヤーがあるか（あれば、今の
  // レイヤーが変わるたびに上の絵を描き直す）。
  bool _aboveClipsToCurrent = false;
  bool _refreshingAbove = false;
  bool _refreshAboveAgain = false;
  int _layerTargetRevision = 0;

  // 現在フレームのレイヤー一覧（レイヤーパネル順・先頭が最前面）。
  // ProjectServiceの変更を検知して合成し直すために保持する。
  List<Layer> _layers = const [];

  // ─── 選択レイヤー（LayerType.selection、眼鏡断層フィルター等のマスク
  // 専用レイヤー）のオンスクリーン表示 ────────────────────────────────
  // pixelLayerTypesから除外されているため通常の合成（_belowImage/
  // _compositeImage/_aboveImage）には現れない。塗っている最中も内容が
  // 見えるよう、このレイヤー単体だけを別途合成して保持する。ほかの
  // レイヤーを選んでいる間は、その縁の動く点線だけを描くため、輪郭も
  // 合わせて計算して持ち回る（[_selectionLayerContourOf]は計算した
  // 画像そのもの）。
  ui.Image? _selectionLayerOverlayImage;
  bool _isRefreshingSelectionLayerOverlay = false;
  Path? _selectionLayerContourPath;
  List<ui.PathMetric>? _selectionLayerContourMetrics;
  ui.Image? _selectionLayerContourOf;

  Offset? _selectionStart;
  Offset? _selectionEnd;
  List<Offset> _lassoPoints = [];

  /// The reference image the current lasso snaps to, while it loads.
  Future<_LassoSnapReference?>? _lassoSnapReference;

  /// Counts lassos, so a reference that arrives late is not used for a newer
  /// lasso than the one it was loaded for.
  int _lassoGeneration = 0;
  int _touchCount = 0;

  // ─── 選択範囲（矩形選択・投げ縄選択・自動選択で共通利用） ──
  // ドラッグ中は_selectionStart/_selectionEnd・_lassoPointsでプレビューのみ
  // 表示し、確定時に1px=1byteのマスクへ変換して保持する。投げ縄塗り・バケツ
  // 塗りはこのマスクを参照して選択範囲内のみ描画する。
  Uint8List? _selectionMask;
  ui.Image? _selectionOverlayImage;
  Path? _selectionClip;

  // 選択範囲の縁（動く点線）の輪郭。選択範囲が変わったときに1回だけ
  // 計算して持ち回り、点線の動きは位相（[_selectionAntsPhase]、画面の
  // 論理px）だけを進める。[_selectionContourOf]は計算したマスクそのもの
  // （同一性で見る。マスクは書き換えず作り直される）。
  Path? _selectionContourPath;
  List<ui.PathMetric>? _selectionContourMetrics;
  Uint8List? _selectionContourOf;
  bool _selectionContourEmpty = true;
  final ValueNotifier<double> _selectionAntsPhase = ValueNotifier(0);
  Timer? _selectionAntsTimer;
  bool _selectionAntsWanted = false;

  // ─── ペンサブツール：トーン自由描画・スタンプ ─────────────────────────
  // ペンと同じく、描いている間から選んだトーン・スタンプをそのままタイルへ
  // 描く（動いた分だけ描くので、キャンバス全体は読み書きしない）。
  _SubToolStrokeJob? _subToolStroke;

  /// 描き始めを待っているトーン・スタンプの線の数（絵の素材の読み込み・
  /// 前の描き込みの終わりを待つ間）。
  int _subToolStrokesWaiting = 0;
  final SubToolTextures _subToolTextures = SubToolTextures();

  bool _engineInitialized = false;

  // ─── 図形ツール（線・四角形・円） ─────────────────────────────────────
  Offset? _shapeStart;
  Offset? _shapeEnd;

  bool get isShapePreviewActive => _shapeStart != null;

  // ─── 移動ツール ───────────────────────────────────────────────────────
  Offset? _moveStart;
  Offset _moveDelta = Offset.zero;

  // ─── レイヤー全体の自由変形・メッシュ変形（新機能） ────────────────────
  // 格子点は行優先（(rows+1)*(cols+1)点）でキャンバスピクセル座標系。
  // rows=cols=1（4隅のみ）なら「自由変形」、増やすと「メッシュ変形」になる
  // （同じ仕組みの分割数違い）。ペン等と違い、範囲選択なしでレイヤー全体を
  // 対象にする。
  int meshRows = 1;
  int meshCols = 1;
  List<Offset>? meshControlPoints;
  // 変形対象レイヤーの、ツールを開いた時点での合成画像（ワープのソース）。
  ui.Image? meshSourceImage;
  ui.Image? _meshBaseImage;
  Rect? _meshSourceBounds;
  Uint8List? _meshSelectionMask;
  int _meshGeneration = 0;
  // ポインターID→ドラッグ中の格子点インデックス（複数指で別々の点を同時に
  // つまんで動かせる。2本の角を掴んで引っ張れば、そのまま「2本指での
  // 回転・拡大縮小」相当の操作になる）。
  final Map<int, int> _meshPointerToIndex = {};
  static const double _meshHandleHitRadius = 28.0;
  // 確定処理（TileManagerへの非同期書き込み）が進行中はキャンセル処理を
  // 無効化する（進行中にmeshSourceImageをdisposeしてしまうと、非同期処理が
  // まだ参照しているui.Imageが破棄され例外になるため）。
  bool _meshCommitInFlight = false;

  // ─── 選択ツールの移動・回転・拡大縮小 ─────────────────
  bool _selectionTransformActive = false;
  _TransformMode _selectionTransformMode = _TransformMode.translate;
  Offset? _selectionTransformStart;
  Offset? _selectionTransformCenter;
  Rect? _selectionTransformBounds;
  Matrix4? _selectionTransformLive;
  ui.Image? _floatingSelectionImage;
  ui.Image? _selectionBasePreview;
  SelectionTransformRaster? _selectionRaster;
  Matrix4 _selectionMatrix = Matrix4.identity();
  Object _selectionSession = Object();
  final _selectionActions = <app_undo.UndoAction>{};
  bool _writingSelectionPixels = false;

  bool get _isSelectionTool =>
      widget.currentTool == DrawingTool.selectRect ||
      widget.currentTool == DrawingTool.selectLasso ||
      widget.currentTool == DrawingTool.selectMagicWand;

  // ─── バケツ連続塗り ───────────────────────────────────────────────────
  Uint8List? _bucketRefBuffer;
  Uint8List? _bucketVisitedMask;

  /// The joins across open lines for one bucket gesture, by the colour
  /// tapped and the tolerance (a swipe can tap several colours).
  final Map<(int, double), Uint8List?> _bucketJoins = {};

  /// Each visible layer's painted pixels for one bucket gesture, when the
  /// fill joins open lines (they are joined layer by layer).
  List<BucketLayerPixels>? _bucketLayers;

  // ─── 指ツール（歪み） ───────────────────────────────────────
  // ストローク中はこのバッファを読み書きの起点にする（ストローク終了時に
  // 破棄）。指でなぞった方向へピクセルを押し流すLiquify系の「押す」効果。
  FingerWarpStroke? _warpStroke;
  Offset? _warpLastPos;

  /// Counts the warp strokes: a layer read that finishes after its stroke
  /// ended does not become the next stroke's.
  int _warpGeneration = 0;

  @override
  void initState() {
    super.initState();
    // かつてはここで addListener(() => setState(() {})) として、変換が
    // 変わるたびにCanvasArea全体（build()は150行超で、ジェスチャー用の
    // Listener・各種クロージャを含む）を作り直していた。パン・ピンチズーム・
    // 回転は指を動かしている間ずっと発火するため、これが最も頻度の高い
    // 無駄になっていた。実際に変換値へ依存しているのはbuild()内のTransform
    // 以下だけなので、そこをAnimatedBuilderで囲って必要な範囲だけを
    // 描き直すようにしてある（下のbuild()参照）。
    widget.filterLensMask?.addListener(_onLensMaskChanged);
    _onLensMaskChanged();
    _flipH = widget.viewFlipHorizontal;
    _flipV = widget.viewFlipVertical;
    // ステータスバーへ出す倍率・回転だけを書く（画面は作り直さない）。
    _transformController.addListener(_publishViewInfo);
    if (_strokeTimingEnabled) {
      SchedulerBinding.instance.addTimingsCallback(_recordFrameTimings);
    }
    _warmUpStrokeDisplay();
  }

  static bool _strokeDisplayWarmedUp = false;

  /// The first tile decode and the first segment paint of a session
  /// pay for codec and shader setup (measured: tens of milliseconds
  /// cold against a fraction warm). Pay it once, off the stroke path,
  /// so the first stroke does not.
  void _warmUpStrokeDisplay() {
    if (_strokeDisplayWarmedUp) return;
    _strokeDisplayWarmedUp = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final pixels = Uint8List(
          TileManager.tileSize * TileManager.tileSize * 4,
        );
        final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
        final descriptor = ui.ImageDescriptor.raw(
          buffer,
          width: TileManager.tileSize,
          height: TileManager.tileSize,
          pixelFormat: ui.PixelFormat.rgba8888,
        );
        final codec = await descriptor.instantiateCodec();
        final frame = await codec.getNextFrame();
        codec.dispose();
        descriptor.dispose();
        buffer.dispose();
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.saveLayer(const Rect.fromLTWH(0, 0, 64, 64), Paint());
        canvas.drawImage(frame.image, Offset.zero, Paint());
        canvas.drawLine(
          const Offset(4, 32),
          const Offset(60, 32),
          Paint()
            ..strokeWidth = 16
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.restore();
        final picture = recorder.endRecording();
        picture.toImageSync(64, 64).dispose();
        picture.dispose();
        frame.image.dispose();
      } catch (_) {
        // Warm-up only: a failure here costs the first stroke its
        // setup time, nothing else.
      }
    });
  }

  void _recordFrameTimings(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      _timingFrames++;
      final build = timing.buildDuration.inMicroseconds;
      final raster = timing.rasterDuration.inMicroseconds;
      _timingBuildUs += build;
      if (build > _timingBuildMaxUs) _timingBuildMaxUs = build;
      _timingRasterUs += raster;
      if (raster > _timingRasterMaxUs) _timingRasterMaxUs = raster;
    }
  }

  /// [_strokeTimingEnabled]のとき、ストローク1本ぶんの計測を1行出して
  /// 集計を戻す。離した後の合成は次のストロークの行に入る。
  void _reportStrokeTiming() {
    if (!_strokeTimingEnabled || _timingEvents == 0) return;
    String avgMax(int total, int count, int max) => count == 0
        ? '-'
        : '${(total / count / 1000).toStringAsFixed(2)}/'
              '${(max / 1000).toStringAsFixed(2)}ms';
    debugPrint(
      '[stroke-timing] events=$_timingEvents '
      'stamp=${avgMax(_timingStampUs, _timingEvents, _timingStampMaxUs)} '
      'live=${avgMax(_timingLiveUs, _timingLiveCount, _timingLiveMaxUs)}'
      'x$_timingLiveCount '
      'composite=${avgMax(_timingCompositeUs, _timingCompositeCount, _timingCompositeMaxUs)}'
      'x$_timingCompositeCount '
      'frames=$_timingFrames '
      'build=${avgMax(_timingBuildUs, _timingFrames, _timingBuildMaxUs)} '
      'raster=${avgMax(_timingRasterUs, _timingFrames, _timingRasterMaxUs)}',
    );
    _timingEvents = 0;
    _timingStampUs = 0;
    _timingStampMaxUs = 0;
    _timingLiveCount = 0;
    _timingLiveUs = 0;
    _timingLiveMaxUs = 0;
    _timingCompositeCount = 0;
    _timingCompositeUs = 0;
    _timingCompositeMaxUs = 0;
    _timingFrames = 0;
    _timingBuildUs = 0;
    _timingBuildMaxUs = 0;
    _timingRasterUs = 0;
    _timingRasterMaxUs = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _projects = context.read<ProjectService>();
    if (!_engineInitialized) {
      _initEngine();
      _engineInitialized = true;
    }
  }

  void _initEngine() {
    final project = widget.project;
    if (_hasTileManager) {
      _tileManager.removeLayerContentListener(_onLayerContentChanged);
    }
    if (project != null) {
      _tileManager = context.read<ProjectService>().tileManagerOf(project.id);
    } else {
      _tileManager = TileManager(canvasWidth: 1920, canvasHeight: 1080);
    }
    _hasTileManager = true;
    _tileManager.addLayerContentListener(_onLayerContentChanged);
    _drawingEngine = DrawingEngine(tileManager: _tileManager)
      ..pointConstraint = _rulerEngine.snapToRuler
      ..curveBetween = _rulerEngine.arcBetween;
    // 初回マウント時点ですでに定規が選択されている場合も、didUpdateWidget待ちに
    // せずRulerEngineへ同期する。プロジェクト再表示・Widget再生成直後の最初の
    // ストロークだけ定規が効かない状態を防ぐ。
    _rulerEngine.setActiveRuler(widget.activeRuler);
    _drawingEngine.pointTransforms = _rulerEngine.replicationTransforms();
    _scheduleComposite();
    _recomposeSurroundings(force: true);
  }

  @override
  void didUpdateWidget(CanvasArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    final projectId = widget.project?.id;
    final managerChanged =
        oldWidget.project?.id != projectId ||
        (projectId != null &&
            !identical(_tileManager, _projects.tileManagerOf(projectId)));
    final targetChanged =
        managerChanged ||
        oldWidget.currentFrame != widget.currentFrame ||
        oldWidget.sceneId != widget.sceneId ||
        oldWidget.currentLayerId != widget.currentLayerId;
    if (isShapePreviewActive &&
        (targetChanged || widget.currentTool != DrawingTool.shape)) {
      _shapeStart = null;
      _shapeEnd = null;
    }
    if (_bucketGesture != null &&
        (targetChanged || widget.currentTool != DrawingTool.bucket)) {
      _cancelBucket();
    }
    if (!identical(oldWidget.imagePlacement, widget.imagePlacement)) {
      _clearPlacementDrag();
      // The view changes on the next frame: changing it while building
      // would rebuild the transform's builders during this build.
      if (oldWidget.imagePlacement != null) {
        SchedulerBinding.instance.addPostFrameCallback(
          (_) => _restoreViewAfterPlacement(),
        );
      }
      if (widget.imagePlacement != null) {
        SchedulerBinding.instance.addPostFrameCallback(
          (_) => _fitPlacementInView(),
        );
      }
    }
    if (oldWidget.currentTool != widget.currentTool ||
        oldWidget.currentSubTool != widget.currentSubTool) {
      _prepareSubToolTexture();
    }
    if (targetChanged) {
      // The next frame can arrive while the previous frame is rasterizing.
      // Drop its display caches and reject any results still in flight.
      _layerTargetRevision++;
      _clearLiveTiles(notify: false);
      _compositeImage?.dispose();
      _compositeImage = null;
      _belowImage?.dispose();
      _belowImage = null;
      _abovePicture?.dispose();
      _abovePicture = null;
      _exactBlend?.dispose();
      _exactBlend = null;
      _exactBlendKey = null;
      _selectionLayerOverlayImage?.dispose();
      _selectionLayerOverlayImage = null;
      _selectionLayerContourPath = null;
      _selectionLayerContourMetrics = null;
      _selectionLayerContourOf = null;
      _layers = const [];
    }
    if (managerChanged) {
      _initEngine();
    }
    _drawingEngine.isEraser = _erasing;
    if (!targetChanged && oldWidget.contentRevision != widget.contentRevision) {
      // The temporary filter/colour preview has just been committed to
      // TileManager. Reload both the active layer and surrounding composition.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scheduleComposite();
        _recomposeSurroundings(force: true);
      });
    }
    if (oldWidget.currentLayerPreview != widget.currentLayerPreview ||
        oldWidget.currentLayerPreviewBlendMode !=
            widget.currentLayerPreviewBlendMode) {
      // A filter preview in a CPU-only mode (Prism's Linear Dodge) is
      // shown exactly too, once blended.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scheduleExactBlend();
      });
    }
    if (oldWidget.background != widget.background ||
        oldWidget.project?.backgroundColor != widget.project?.backgroundColor) {
      _recomposeSurroundings(force: true);
    }
    if (oldWidget.activeRuler != widget.activeRuler) {
      _rulerEngine.setActiveRuler(widget.activeRuler);
      _drawingEngine.pointTransforms = _rulerEngine.replicationTransforms();
    }
    if (oldWidget.onionSkinSettings != widget.onionSkinSettings ||
        oldWidget.currentFrame != widget.currentFrame ||
        oldWidget.contentRevision != widget.contentRevision ||
        (widget.onionSkinSettings.enabled && _onionFramesChanged())) {
      _buildOnionImages();
    }
    if (!identical(
      oldWidget.autoLineartEditor?.graph,
      widget.autoLineartEditor?.graph,
    )) {
      if (widget.autoLineartEditor == null && _anchorPointer != null) {
        // The editor went away mid-drag (the panel was closed): the move
        // made so far stands as one edit, recorded after this frame —
        // recording it now would notify listeners during the build.
        final oldEditor = oldWidget.autoLineartEditor;
        final pointer = _anchorPointer!;
        _anchorPointer = null;
        _anchorActive = null;
        _anchorDownScreen = null;
        _anchorDragged = false;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => oldEditor?.onEditEnd(pointer),
        );
      }
      // The panel's graph is the one to show, except mid-drag: the point
      // under the finger is already moving in the local copy, and the
      // panel's copy catches up when the preview next updates.
      if (_anchorPointer == null) {
        _anchorDisplayGraph = widget.autoLineartEditor?.graph;
      }
    }
    if (oldWidget.filterLensMask != widget.filterLensMask) {
      oldWidget.filterLensMask?.removeListener(_onLensMaskChanged);
      widget.filterLensMask?.addListener(_onLensMaskChanged);
      _abandonLensMaskEdit();
      _onLensMaskChanged();
    }
    // フレーム・シーン・現在レイヤーが変わった場合は現在レイヤー画像も
    // 合成し直す（他のレイヤー変更検知は_recomposeSurroundings内で行う）。
    if (targetChanged) {
      if (managerChanged ||
          oldWidget.currentFrame != widget.currentFrame ||
          oldWidget.sceneId != widget.sceneId) {
        // 選択範囲はフレームごとの一時状態のため、フレーム切替時にクリアする
        _clearSelectionMask(notifyAlways: true);
      } else {
        // 描くレイヤーを替えても選択範囲は残す（選択レイヤーで描いた範囲の
        // 中に、選んだレイヤーで描く）。変形の途中の絵は前のレイヤーのもの
        // なので、変形だけを確定する。
        _resetSelectionTransform();
      }
    }
    _recomposeSurroundings(
      force:
          targetChanged ||
          oldWidget.autofillCheckMode != widget.autofillCheckMode,
    );
    if (targetChanged) _scheduleComposite();

    // ─── レイヤー全体の自由変形・メッシュ変形（新機能） ──────────────────
    final enteredMeshTransform =
        oldWidget.currentTool != DrawingTool.meshTransform &&
        widget.currentTool == DrawingTool.meshTransform;
    final leftMeshTransform =
        oldWidget.currentTool == DrawingTool.meshTransform &&
        widget.currentTool != DrawingTool.meshTransform;
    if (enteredMeshTransform ||
        (targetChanged && widget.currentTool == DrawingTool.meshTransform)) {
      _cancelMeshTransform();
      _beginMeshTransform();
    }
    if (widget.currentTool == DrawingTool.meshTransform &&
        oldWidget.meshDensity != widget.meshDensity) {
      _applyMeshDensity(widget.meshDensity);
    }
    if (oldWidget.meshRotateDeg != widget.meshRotateDeg) {
      _applyMeshRotateDelta(widget.meshRotateDeg - oldWidget.meshRotateDeg);
    }
    if (oldWidget.meshScaleValue != widget.meshScaleValue &&
        oldWidget.meshScaleValue != 0) {
      _applyMeshScaleDelta(widget.meshScaleValue / oldWidget.meshScaleValue);
    }
    if (oldWidget.meshCommitToken != widget.meshCommitToken) {
      _commitMeshTransform();
    }
    if (oldWidget.meshCancelToken != widget.meshCancelToken) {
      _cancelMeshTransform();
    }
    // ツール切替ボタンなど、確定・キャンセルのトークンを経由せずツールが
    // 離脱した場合の保険（本来はcanvas_screen.dart側で必ずどちらかの
    // トークンを増やしてから離脱させる想定だが、念のため）。コミット処理が
    // 進行中の場合は_cancelMeshTransform内のガードにより何もしない。
    if (leftMeshTransform) {
      _cancelMeshTransform();
    }

    final cancelling =
        oldWidget.selectionTransformCancelToken !=
        widget.selectionTransformCancelToken;
    if (cancelling) {
      final session = _selectionSession;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(session, _selectionSession)) return;
        _cancelSelectionTransforms();
        _clearSelectionMask();
      });
    } else if (!_isSelectionTool) {
      if (widget.currentTool != DrawingTool.move ||
          oldWidget.currentTool != DrawingTool.move) {
        _resetSelectionTransform();
      }
    } else {
      final committing =
          oldWidget.selectionTransformCommitToken !=
          widget.selectionTransformCommitToken;
      final valuesChanged =
          oldWidget.selectionMoveX != widget.selectionMoveX ||
          oldWidget.selectionMoveY != widget.selectionMoveY ||
          oldWidget.selectionScale != widget.selectionScale ||
          oldWidget.selectionRotateDeg != widget.selectionRotateDeg;
      if (committing || valuesChanged) {
        _applySliderTransform(
          (committing ? widget.selectionTransformCommitValues : null) ??
              (
                moveX: widget.selectionMoveX,
                moveY: widget.selectionMoveY,
                scale: widget.selectionScale,
                rotateDeg: widget.selectionRotateDeg,
              ),
        );
      }
      if (committing && _selectionTransformActive) {
        final session = _selectionSession;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              identical(session, _selectionSession) &&
              _selectionTransformActive) {
            _commitSelectionTransform();
          }
        });
      }
    }

    if (oldWidget.invertSelectionToken != widget.invertSelectionToken) {
      _invertSelectionMask();
    }
    if (oldWidget.selectAllSelectionToken != widget.selectAllSelectionToken) {
      _selectAllSelectionMask();
    }
    if (oldWidget.selectionFromLayerToken != widget.selectionFromLayerToken &&
        widget.selectionFromLayerId != null) {
      _selectFromLayer(widget.selectionFromLayerId!);
    }
    if (!cancelling &&
        oldWidget.clearSelectionToken != widget.clearSelectionToken) {
      _clearSelectionMask(notifyAlways: true);
    }
    final view = widget.viewRequest;
    if (view != null && view.serial != oldWidget.viewRequest?.serial) {
      // ビルド中に変換を変えると、変換を描くAnimatedBuilderとステータスバーの
      // 作り直しがビルド中に起きるので、次のフレームで行う。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyViewAction(view);
      });
    }
    if (oldWidget.viewFlipHorizontal != widget.viewFlipHorizontal ||
        oldWidget.viewFlipVertical != widget.viewFlipVertical) {
      // 表示の変換と同じく、ビルド中には変えず次のフレームで写す。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncViewFlip();
      });
    }
  }

  /// [CanvasArea.viewFlipHorizontal]・[CanvasArea.viewFlipVertical]を表示へ
  /// 写す。反転は紙の真ん中（[_viewCentre]。スマホでは紙を上げているので
  /// ウィジェットの中心より上）を軸にして、そこに見えていた所（拡大して
  /// 描いていた所）をそのまま残す：変わった向きの反転F（同じ軸）で、表示の
  /// 変換を F・V・F にする（新しい見え方＝F・V・反転（前）・F＝前の見え方を
  /// 軸で鏡に映したもの）。
  void _syncViewFlip() {
    final horizontal = widget.viewFlipHorizontal;
    final vertical = widget.viewFlipVertical;
    if (horizontal == _flipH && vertical == _flipV) return;
    final size = context.size;
    final toggled = size == null || size.isEmpty
        ? null
        : canvasViewFlipMatrix(
            size,
            horizontal: horizontal != _flipH,
            vertical: vertical != _flipV,
            centre: _viewCentre(size),
          );
    setState(() {
      _flipH = horizontal;
      _flipV = vertical;
    });
    if (toggled != null) {
      _transformController.value = _constrainViewMatrix(
        toggled.multiplied(_transformController.value).multiplied(toggled),
      );
    } else {
      _publishViewInfo();
    }
  }

  /// 画面に映している変換（表示の変換＋表示の反転）。画面とキャンバスの
  /// 座標の行き来・見えている範囲はこれで求めること（[_transformController]の
  /// 値だけを使うと、反転した表示で押した所と描く所が鏡の位置にずれる）。
  Matrix4 _shownView([Size? size]) {
    final view = _transformController.value;
    final at = size ?? context.size;
    if (at == null || (!_flipH && !_flipV)) return view;
    return canvasViewWithFlip(
      view,
      at,
      horizontal: _flipH,
      vertical: _flipV,
      centre: _viewCentre(at),
    );
  }

  /// The view the canvas is shown with (zoom, pan, turn and flip), for tests
  /// that press at canvas pixels.
  @visibleForTesting
  Matrix4 get shownView => _shownView();

  /// 紙（[canvasDrawingRectFor]に[CanvasArea.paperLift]を渡した矩形）。
  /// 描画・当たり判定・ハンドル・表示の操作はどれもこれを使う。
  Rect _paperRect(Size size) =>
      canvasDrawingRectFor(size, widget.project, lift: widget.paperLift);

  /// 表示の中央：横はウィジェットの真ん中、縦は紙を置いた真ん中（全体表示の
  /// 紙の真ん中）。
  Offset _viewCentre(Size size) =>
      Offset(size.width / 2, _paperRect(size).center.dy);

  /// [CanvasViewAction]を表示の中央を基準に行う。
  void _applyViewAction(CanvasViewRequest request) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final center = _viewCentre(size);
    final current = _transformController.value;
    Matrix4 around(Matrix4 t) =>
        Matrix4.translationValues(center.dx, center.dy, 0)
          ..multiply(t)
          ..multiply(Matrix4.translationValues(-center.dx, -center.dy, 0));
    Matrix4 scaled(double requested) {
      final f = boundedCanvasScaleFactor(canvasViewScaleOf(current), requested);
      return around(Matrix4.diagonal3Values(f, f, 1))..multiply(current);
    }

    Matrix4 rotated(double deg) =>
        around(Matrix4.rotationZ(deg * math.pi / 180))..multiply(current);
    final target = request.normalizedCenter;
    final next = switch (request.action) {
      CanvasViewAction.zoomIn => scaled(1.25),
      CanvasViewAction.zoomOut => scaled(0.8),
      CanvasViewAction.fit => Matrix4.identity(),
      CanvasViewAction.actualPixels => scaled(
        _fitZoom(size) > 0
            ? 1 / (_fitZoom(size) * canvasViewScaleOf(current))
            : 1,
      ),
      CanvasViewAction.rotateLeft => rotated(-kCanvasRotateStepDeg),
      CanvasViewAction.rotateRight => rotated(kCanvasRotateStepDeg),
      CanvasViewAction.resetRotation => rotated(
        -canvasViewRotationDegOf(current),
      ),
      CanvasViewAction.centerOn =>
        target == null ? current : _viewCenteredOn(size, current, target),
    };
    _transformController.value = _constrainViewMatrix(next);
  }

  /// The view before a placed image was fitted in, and the view it was fitted
  /// to. When the image is applied or dropped and the view is still the
  /// fitted one, the earlier view comes back.
  Matrix4? _viewBeforePlacement;
  Matrix4? _placementFittedView;

  /// Zooms out (and moves the view as little as it can) so the placed image's
  /// handles are all on screen and clear of the edges and the controls window
  /// ([CanvasArea.placementKeepClear]). A view that already shows them stays.
  void _fitPlacementInView() {
    final placement = widget.imagePlacement;
    if (!mounted || placement == null) return;
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final paper = _paperRect(size);
    final canvasPx = canvasPixelSizeOf(widget.project);
    if (paper.isEmpty || canvasPx.width <= 0 || canvasPx.height <= 0) return;
    final shown = _shownView(size);
    final bounds = placement.bounds;
    final corners = [
      for (final p in selectionScaleHandlesOf(bounds))
        MatrixUtils.transformPoint(
          shown,
          Offset(
            paper.left + p.dx * paper.width / canvasPx.width,
            paper.top + p.dy * paper.height / canvasPx.height,
          ),
        ),
    ];
    var box = Rect.fromPoints(corners.first, corners.first);
    for (final c in corners.skip(1)) {
      box = box.expandToInclude(Rect.fromPoints(c, c));
    }
    if (box.width <= 0 || box.height <= 0) return;
    // The corner handles need their own radius and a little room; the turn
    // handle sits outside the top-right corner.
    const corner = kSelectionHandleScreenRadius + 12;
    const turn =
        kSelectionHandleScreenRadius * kSelectionRotateHandleGap +
        kSelectionRotateHandleScreenRadius +
        4;
    final room = Rect.fromLTRB(
      corner,
      turn,
      size.width - turn,
      size.height - corner,
    );
    Rect? window;
    final global = widget.placementKeepClear?.call();
    final box0 = context.findRenderObject();
    if (global != null && box0 is RenderBox && box0.attached) {
      window = Rect.fromPoints(
        box0.globalToLocal(global.topLeft),
        box0.globalToLocal(global.bottomRight),
      );
    }
    final spaces = <Rect>[
      if (window == null || !window.overlaps(room))
        room
      else ...[
        Rect.fromLTRB(
          room.left,
          room.top,
          room.right,
          math.min(room.bottom, window.top - corner),
        ),
        Rect.fromLTRB(
          room.left,
          room.top,
          math.min(room.right, window.left - corner),
          room.bottom,
        ),
        Rect.fromLTRB(
          math.max(room.left, window.right + turn),
          room.top,
          room.right,
          room.bottom,
        ),
      ],
    ].where((r) => r.width > 0 && r.height > 0).toList();
    if (spaces.isEmpty) return;
    for (final space in spaces) {
      if (space.left <= box.left + 0.5 &&
          space.top <= box.top + 0.5 &&
          space.right >= box.right - 0.5 &&
          space.bottom >= box.bottom - 0.5) {
        return;
      }
    }
    double fitIn(Rect space) => math.min(
      1.0,
      math.min(space.width / box.width, space.height / box.height),
    );
    var best = spaces.first;
    for (final space in spaces.skip(1)) {
      if (fitIn(space) > fitIn(best) + 1e-6) best = space;
    }
    final current = _transformController.value;
    final f = boundedCanvasScaleFactor(canvasViewScaleOf(current), fitIn(best));
    final w = box.width * f;
    final h = box.height * f;
    double centreIn(double low, double high, double length, double at) =>
        length >= high - low
        ? (low + high) / 2
        : at.clamp(low + length / 2, high - length / 2).toDouble();
    final to = Offset(
      centreIn(best.left, best.right, w, box.center.dx),
      centreIn(best.top, best.bottom, h, box.center.dy),
    );
    final next = Matrix4.translationValues(to.dx, to.dy, 0)
      ..multiply(Matrix4.diagonal3Values(f, f, 1))
      ..multiply(Matrix4.translationValues(-box.center.dx, -box.center.dy, 0))
      ..multiply(current);
    final fitted = _constrainViewMatrix(next);
    // Choosing another image keeps the view from before the first one.
    _viewBeforePlacement ??= current.clone();
    _placementFittedView = fitted.clone();
    _transformController.value = fitted;
  }

  /// Gives back the view from before the image was placed, unless the user
  /// has moved or zoomed it since it was fitted.
  void _restoreViewAfterPlacement() {
    if (!mounted || widget.imagePlacement != null) return;
    final before = _viewBeforePlacement;
    final fitted = _placementFittedView;
    _viewBeforePlacement = null;
    _placementFittedView = null;
    if (before == null || fitted == null) return;
    if (_transformController.value != fitted) return;
    _transformController.value = _constrainViewMatrix(before);
  }

  Matrix4 _viewCenteredOn(Size size, Matrix4 current, Offset normalized) {
    final drawing = _paperRect(size);
    // 反転した表示では、その点が画面のどこに映っているかを反転込みで求める。
    final target = MatrixUtils.transformPoint(
      canvasViewWithFlip(
        current,
        size,
        horizontal: _flipH,
        vertical: _flipV,
        centre: _viewCentre(size),
      ),
      Offset(
        drawing.left + normalized.dx * drawing.width,
        drawing.top + normalized.dy * drawing.height,
      ),
    );
    final shift = _viewCentre(size) - target;
    return Matrix4.translationValues(shift.dx, shift.dy, 0)..multiply(current);
  }

  /// 表示倍率1（全体表示）のときの、プロジェクトの1pxあたりの画面の論理px。
  double _fitZoom(Size size) {
    final canvas = canvasPixelSizeOf(widget.project);
    if (canvas.width <= 0) return 0;
    return _paperRect(size).width / canvas.width;
  }

  /// 画面の[screenPixels]が、いまの表示（倍率・ピンチ込み）でキャンバスの
  /// 何画素にあたるか（指で押す当たりの広さを決めるのに使う）。
  double canvasPixelsForScreen(double screenPixels) {
    final size = context.size;
    if (size == null || size.isEmpty) return screenPixels;
    final zoom = _fitZoom(size) * canvasViewScaleOf(_transformController.value);
    return zoom > 0 ? screenPixels / zoom : screenPixels;
  }

  void _publishViewInfo() {
    if (!mounted ||
        (widget.viewInfo == null && widget.navigatorViewport == null)) {
      return;
    }
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final matrix = _transformController.value;
    widget.viewInfo?.value = CanvasViewInfo(
      zoom: _fitZoom(size) * canvasViewScaleOf(matrix),
      rotationDeg: canvasViewRotationDegOf(matrix),
    );
    final viewport = widget.navigatorViewport;
    if (viewport != null) {
      final drawing = _paperRect(size);
      final visible = visibleWidgetRectFor(size, _shownView(size));
      if (drawing.isEmpty || !drawing.overlaps(visible)) {
        viewport.value = null;
      } else {
        final shown = drawing.intersect(visible);
        viewport.value = Rect.fromLTRB(
          (shown.left - drawing.left) / drawing.width,
          (shown.top - drawing.top) / drawing.height,
          (shown.right - drawing.left) / drawing.width,
          (shown.bottom - drawing.top) / drawing.height,
        );
      }
    }
  }

  @override
  void dispose() {
    widget.filterLensMask?.removeListener(_onLensMaskChanged);
    _lensMaskImage?.dispose();
    _outsideChangeRefresh?.cancel();
    _onionRefresh?.cancel();
    if (_hasTileManager) {
      _tileManager.removeLayerContentListener(_onLayerContentChanged);
    }
    if (_bucketGesture != null && _undoRecordingLayerKey != null) {
      _tileManager.cancelUndoRecordingAndRestore();
      _undoRecordingLayerKey = null;
    }
    _bucketGesture = null;
    final subToolStroke = _subToolStroke;
    _subToolStroke = null;
    subToolStroke?.cancelled = true;
    if (subToolStroke?.live != null && _undoRecordingLayerKey != null) {
      _tileManager.cancelUndoRecordingAndRestore();
      _undoRecordingLayerKey = null;
    }
    _holdEyedropperTimer?.cancel();
    if (_strokeTimingEnabled) {
      SchedulerBinding.instance.removeTimingsCallback(_recordFrameTimings);
    }
    _predictionTimer?.cancel();
    _liveGeneration++;
    _liveBelowGate.dispose();
    _liveTiles.dispose();
    _hoverPosition.dispose();
    meshSourceImage?.dispose();
    _meshBaseImage?.dispose();
    _transformController.removeListener(_publishViewInfo);
    _transformController.dispose();
    _compositeImage?.dispose();
    _belowImage?.dispose();
    _abovePicture?.dispose();
    _exactBlend?.dispose();
    _selectionOverlayImage?.dispose();
    _selectionLayerOverlayImage?.dispose();
    _selectionAntsTimer?.cancel();
    _selectionAntsPhase.dispose();
    _resetSelectionTransform();
    for (final img in _onionImages.values) {
      img.dispose();
    }
    super.dispose();
  }

  // ─── 選択範囲マスク（矩形選択・投げ縄選択・自動選択で共通） ──

  void _clearSelectionMask({bool notifyAlways = false}) {
    _resetSelectionTransform();
    if (_selectionMask == null && _selectionOverlayImage == null) {
      if (notifyAlways) _notifySelectionActive(false);
      return;
    }
    _selectionOverlayImage?.dispose();
    _selectionOverlayImage = null;
    setState(() {
      _selectionMask = null;
      _selectionClip = null;
    });
    _notifySelectionActive(false);
  }

  /// Whether the layer in use is a selection layer itself (not the
  /// palette's pinned selection-layer row, which is
  /// [CanvasArea.editsSelection]).
  bool get _currentIsSelectionLayer =>
      _layers.any((l) => l.id == _layerId && l.type == LayerType.selection);

  /// The selection's edge for the moving dashed line, worked out once per
  /// selection and cached (null when there is no selection, or it is
  /// empty — a selection dragged wholly off the canvas). Only called
  /// when the dashed edge is what is shown; on the selection layer the
  /// blue fill needs no edge.
  Path? _ensureSelectionContour() {
    final mask = _selectionMask;
    if (mask == null) {
      _selectionContourPath = null;
      _selectionContourMetrics = null;
      _selectionContourOf = null;
      _selectionContourEmpty = true;
      return null;
    }
    if (!identical(_selectionContourOf, mask)) {
      final path = selectionContourPath(
        mask,
        _tileManager.canvasWidth,
        _tileManager.canvasHeight,
      );
      _selectionContourPath = path;
      _selectionContourMetrics = path.computeMetrics().toList();
      _selectionContourOf = mask;
      _selectionContourEmpty = _selectionContourMetrics!.isEmpty;
    }
    return _selectionContourEmpty ? null : _selectionContourPath;
  }

  /// Starts or stops the dashed edge's stepping. The phase is a
  /// [ValueNotifier] the painter repaints from, so a step redraws the
  /// canvas only — no build. Stepping is a timer, not every frame (see
  /// [kSelectionAntsStepInterval]), and it does not run at all while the
  /// edge is not shown or animations are turned off.
  void _syncSelectionAntsTimer({
    required bool visible,
    required bool reduceMotion,
  }) {
    _selectionAntsWanted = visible && !reduceMotion;
    if (_selectionAntsWanted) {
      _selectionAntsTimer ??= Timer.periodic(kSelectionAntsStepInterval, (_) {
        if (!mounted || !_selectionAntsWanted) return;
        _selectionAntsPhase.value =
            (_selectionAntsPhase.value + kSelectionAntsStepScreenPx) %
            (kSelectionAntsDashScreenPx * 2);
      });
    } else {
      _selectionAntsTimer?.cancel();
      _selectionAntsTimer = null;
    }
  }

  /// The selection's edge to draw this build, or null when the blue fill
  /// (or nothing) is shown instead; also starts/stops the dashes'
  /// stepping to match what is on screen. Called from the build, where
  /// the layer in use and the selection are both known.
  Path? _selectionContourForDisplay(BuildContext context) {
    final mode = selectionDisplayMode(
      hasSelection: _selectionMask != null,
      editingSelectionLayer: widget.editsSelection,
    );
    final contour = mode == SelectionDisplayMode.marchingAnts
        ? _ensureSelectionContour()
        : null;
    // The selection layer's edge is worked out only when it is the
    // dashed line that shows (not while it is being painted).
    final selectionLayerImage = _selectionLayerOverlayImage;
    if (!widget.editsSelection &&
        !_currentIsSelectionLayer &&
        selectionLayerImage != null &&
        !identical(_selectionLayerContourOf, selectionLayerImage)) {
      _refreshSelectionLayerContour(selectionLayerImage);
    }
    final selectionLayerAnts =
        !widget.editsSelection &&
        !_currentIsSelectionLayer &&
        (_selectionLayerContourMetrics?.isNotEmpty ?? false);
    _syncSelectionAntsTimer(
      visible: contour != null || selectionLayerAnts,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
    return contour;
  }

  /// 選択範囲の有無を親（canvas_screen.dart）へ知らせる。
  ///
  /// 「全選択」「全解除」ボタンはトークンの増加＝[didUpdateWidget]経由で
  /// ここへ来るため、ビルド中に親のsetStateを直接呼ぶと
  /// 「setState() called during build」で例外になり、通知そのものが
  /// 届かない（実際に「全選択」を押しても全解除ボタンとモードボタンが
  /// 出ないバグになっていた）。ビルド中はフレーム後まで遅らせる。
  void _notifySelectionActive(bool active) {
    final callback = widget.onSelectionActiveChanged;
    final maskCallback = widget.onSelectionMaskChanged;
    if (callback == null && maskCallback == null) return;
    // The mask goes with it (the filters apply inside it), as it is when
    // the notice is delivered.
    void notify() {
      callback?.call(active);
      maskCallback?.call(active ? _selectionMask : null);
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) notify();
      });
      return;
    }
    notify();
  }

  /// キャンバスの全ピクセルを選択する。UIの「全選択」から呼ばれる。
  void _selectAllSelectionMask() {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    _setSelectionMask(Uint8List(w * h)..fillRange(0, w * h, 0xFF), w, h);
  }

  /// 選択範囲を反転する（選択されていた部分と外側を入れ替える）。
  /// canvas_screen.dart側の「選択範囲を反転」ボタンから、invertSelectionToken
  /// の増加を通じて呼ばれる。選択範囲が無い場合は何もしない。
  void _invertSelectionMask() {
    final current = _selectionMask;
    if (current == null) return;
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final inverted = Uint8List(current.length);
    for (int i = 0; i < current.length; i++) {
      inverted[i] = current[i] == 0 ? 1 : 0;
    }
    _setSelectionMask(inverted, w, h);
  }

  Uint8List _rectSelectionMask(Offset a, Offset b, int w, int h) {
    final mask = Uint8List(w * h);
    final left = a.dx < b.dx ? a.dx : b.dx;
    final right = a.dx < b.dx ? b.dx : a.dx;
    final top = a.dy < b.dy ? a.dy : b.dy;
    final bottom = a.dy < b.dy ? b.dy : a.dy;
    final x0 = left.floor().clamp(0, w);
    final x1 = right.ceil().clamp(0, w);
    final y0 = top.floor().clamp(0, h);
    final y1 = bottom.ceil().clamp(0, h);
    for (int y = y0; y < y1; y++) {
      final rowBase = y * w;
      for (int x = x0; x < x1; x++) {
        mask[rowBase + x] = 1;
      }
    }
    return mask;
  }

  Uint8List _polygonSelectionMask(List<Offset> points, int w, int h) {
    final mask = Uint8List(w * h);
    if (points.length < 3) return mask;
    // 投げ縄塗り(LassoFillEngine)と同じRay Casting法。1回限りの確定処理
    // なので走査コストは許容範囲（毎フレーム再計算はしない）。
    bool inside(double px, double py) {
      int crossings = 0;
      final n = points.length;
      for (int i = 0; i < n; i++) {
        final pa = points[i];
        final pb = points[(i + 1) % n];
        if ((pa.dy <= py && pb.dy > py) || (pb.dy <= py && pa.dy > py)) {
          final t = (py - pa.dy) / (pb.dy - pa.dy);
          if (px < pa.dx + t * (pb.dx - pa.dx)) crossings++;
        }
      }
      return crossings % 2 != 0;
    }

    for (int y = 0; y < h; y++) {
      final rowBase = y * w;
      for (int x = 0; x < w; x++) {
        if (inside(x + 0.5, y + 0.5)) mask[rowBase + x] = 1;
      }
    }
    return mask;
  }

  /// レイヤーの不透明なピクセルから選択範囲を作る。レイヤーを1枚合成して
  /// アルファが0でない所だけを選択範囲にする（透明な所は入らない）。
  /// 絵が何も無ければ[_setSelectionMask]が選択範囲を解除する（空のマスクと
  /// 同じ扱い）。共通レイヤー等、ホームが別フレームのレイヤーも
  /// [_tileKeyFor]がホームのキーを指すのでそのまま扱える。
  Future<void> _selectFromLayer(String layerId) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final image = await _tileManager.compositeLayerToImage(
      _tileKeyFor(layerId),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (!mounted) return;
    final rgba = bytes?.buffer.asUint8List();
    if (rgba == null || rgba.length < w * h * 4) return;
    final mask = Uint8List(w * h);
    for (var i = 0; i < w * h; i++) {
      if (rgba[i * 4 + 3] != 0) mask[i] = 1;
    }
    _setSelectionMask(mask, w, h);
  }

  /// 自動選択（マジックワンド）：タップ位置から表示中の全レイヤー合成色を基準に
  /// フラッドフィルし、選択範囲マスクを生成する。
  Future<void> _magicWandSelectAt(Offset canvasPos) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final x = canvasPos.dx.round();
    final y = canvasPos.dy.round();
    if (x < 0 || x >= w || y < 0 || y >= h) return;
    final Uint8List buffer;
    if (widget.selectionReferenceAllVisible) {
      buffer = await _flattenVisibleLayers();
    } else {
      final image = await _tileManager.compositeLayerToImage(
        _tileKeyFor(_layerId),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      buffer = bytes?.buffer.asUint8List() ?? Uint8List(w * h * 4);
    }
    if (!mounted) return;
    final mask = _bucketEngine.selectionMask(
      canvasData: buffer,
      width: w,
      height: h,
      startX: x,
      startY: y,
    );
    _setSelectionMask(mask, w, h);
  }

  /// The layer (or every visible layer) the lasso snaps to, as RGBA, or null
  /// when snapping does not apply. With every visible layer, each of them on
  /// its own as well (when breaks are closed), so a stroke is joined only to
  /// its own layer's lines, as the bucket's joins are.
  Future<_LassoSnapReference?> _loadLassoSnapReference() async {
    if (!widget.lassoSnapToLines ||
        widget.currentTool != DrawingTool.selectLasso) {
      return null;
    }
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final closesBreaks = widget.lassoGapTolerancePx > 0;
    final Uint8List rgba;
    List<BucketLayerPixels>? layers;
    if (widget.selectionReferenceAllVisible) {
      rgba = await _flattenVisibleLayers();
      if (closesBreaks) layers = await _visibleLayerPixels();
    } else {
      final image = await _tileManager.compositeLayerToImage(
        _tileKeyFor(_layerId),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      rgba = bytes?.buffer.asUint8List() ?? Uint8List(w * h * 4);
    }
    // The breaks in the strokes are joined in the background while the
    // lasso is still being drawn: they depend on the picture only.
    final joins = closesBreaks
        ? compute(lassoSnapJoinsInIsolate, (
            rgba: rgba,
            width: w,
            height: h,
            layers: layers,
          ))
        : null;
    return (rgba: rgba, layers: layers, joins: joins);
  }

  /// 「線に吸着」: selects the areas the line art divides the lasso into, the
  /// way a bucket fill sees them, with the edge along the middle of the
  /// lines; where the line art gives nothing to snap to, the lasso as drawn.
  Future<void> _commitSnappedLasso(
    List<Offset> lasso,
    Future<_LassoSnapReference?> pendingReference,
  ) async {
    final generation = _lassoGeneration;
    final reference = await pendingReference;
    if (!mounted || generation != _lassoGeneration) return;
    if (reference == null || lasso.length < 3) {
      _commitLassoSelection(lasso);
      return;
    }
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final joins = await reference.joins;
    if (!mounted || generation != _lassoGeneration) return;
    final mask = await compute(lassoRegionSnapInIsolate, (
      lasso: lasso,
      rgba: reference.rgba,
      width: w,
      height: h,
      gapTolerancePx: widget.lassoGapTolerancePx,
      layers: reference.layers,
      joins: joins,
    ));
    if (!mounted || generation != _lassoGeneration) return;
    if (mask == null) {
      _commitLassoSelection(lasso);
    } else {
      _setSelectionMask(mask, w, h);
    }
  }

  void _commitLassoSelection(List<Offset> points) {
    if (points.length < 3) return;
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    _setSelectionMask(_polygonSelectionMask(points, w, h), w, h);
  }

  /// Redraws a layer of this frame whose pixels were replaced from outside
  /// (a filter applied, an automation step, Undo of either). Without this the
  /// canvas kept showing the old picture until something else redrew it.
  void _onLayerContentChanged(String layerKey) {
    if (!mounted) return;
    if (_onionKeys.contains(layerKey)) {
      // 前後のコマの絵が変わった（取り消し・まとめてのフィルター等）。
      _onionRefresh ??= Timer(Duration.zero, () {
        _onionRefresh = null;
        if (mounted) _buildOnionImages();
      });
    }
    if (layerKey == _tileKeyFor(_layerId)) {
      if (!_writingSelectionPixels && _selectionRaster != null) {
        _resetSelectionTransform();
      }
      _currentLayerChangedOutside = true;
    } else if (_layers.any((layer) => _tileKeyFor(layer.id) == layerKey)) {
      _otherLayerChangedOutside = true;
    } else {
      return;
    }
    // Several layers can change in one go; redraw once, after they have.
    _outsideChangeRefresh ??= Timer(Duration.zero, _redrawLayersChangedOutside);
  }

  void _redrawLayersChangedOutside() {
    _outsideChangeRefresh = null;
    if (!mounted) return;
    // A redraw already under way may have read the old pixels: try again
    // once it is done.
    if (_isCompositing || _isComposingSurroundings) {
      _outsideChangeRefresh = Timer(
        const Duration(milliseconds: 16),
        _redrawLayersChangedOutside,
      );
      return;
    }
    if (_currentLayerChangedOutside) {
      _currentLayerChangedOutside = false;
      _scheduleComposite();
    }
    if (_otherLayerChangedOutside) {
      _otherLayerChangedOutside = false;
      _recomposeSurroundings(force: true);
    }
  }

  /// 選択範囲マスクを確定し、プレビュー用オーバーレイ画像を非同期で生成する。
  ///
  /// 面積のないマスク（投げ縄を直線に引いた場合など）は選択範囲として
  /// 扱わず、選択なしのままにする。空のマスクでパネルを開くと、変形
  /// スライダーは値だけが動き、絵は一切動かない（bounds が null で
  // 変形の開始・確定が黙って何もしない）ため、「スライダーがマウスに
  /// 反応しない」ように見える。変形で画面外へ完全に動かした選択は
  /// ここを通らない（[_showSelectionMask] を直接呼ぶ）ので、元の場所へ
  /// 戻せるままである。
  void _setSelectionMask(Uint8List mask, int w, int h) {
    if (!mask.any((v) => v != 0)) {
      _clearSelectionMask();
      return;
    }
    _resetSelectionTransform();
    _showSelectionMask(mask, w, h);
  }

  /// Shows [mask] as the selection. A moved or scaled selection calls this
  /// directly: the selection goes where its pixels went, and the transform
  /// keeps working from the pixels as they were picked up.
  void _showSelectionMask(Uint8List mask, int w, int h) {
    _selectionOverlayImage?.dispose();
    _selectionOverlayImage = null;
    _selectionMask = mask;
    final clip = Path();
    for (var y = 0; y < h; y++) {
      var start = -1;
      for (var x = 0; x <= w; x++) {
        if (x < w && mask[y * w + x] != 0) {
          if (start == -1) start = x;
        } else if (start != -1) {
          clip.addRect(
            Rect.fromLTRB(
              start.toDouble(),
              y.toDouble(),
              x.toDouble(),
              y + 1.0,
            ),
          );
          start = -1;
        }
      }
    }
    _selectionClip = clip;
    setState(() {});
    _notifySelectionActive(true);
    final rgba = Uint8List(w * h * 4);
    for (int i = 0; i < w * h; i++) {
      if (mask[i] == 0) continue;
      final idx = i * 4;
      // 選択範囲を半透明の水色でハイライト表示（キャンバス上のガイド表示、
      // 書き出しには含まれない。[kSelectionTint]）。
      rgba[idx] = 0x21;
      rgba[idx + 1] = 0x96;
      rgba[idx + 2] = 0xF3;
      rgba[idx + 3] = 0x55;
    }
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, (img) {
      if (!mounted || !identical(_selectionMask, mask)) {
        img.dispose();
        return;
      }
      setState(() => _selectionOverlayImage = img);
    });
  }

  // ─── 入力 ─────────────────────────────────────────────────────────────

  String get _layerId => widget.currentLayerId ?? 'Layer0001';

  /// レイヤーIDをTileManager用の合成キーへ変換する。通常レイヤーはフレームごとに
  /// 独立したキー（[frameLayerKey]）を使うが、共通・タイムライン素材・
  /// ウォーターマークなど表示範囲を持つレイヤーは、表示中のフレームに関わらず
  /// 常にホーム位置（実データのあるフレーム）のキーを指す（
  /// 複数フレームでの共有表示・共有編集のため）。
  String _tileKeyFor(String layerId, {int? frameIndex}) {
    final project = widget.project;
    if (project != null) {
      return _projects.tileKeyFor(
        project.id,
        widget.sceneId,
        frameIndex ?? widget.currentFrame,
        layerId,
      );
    }
    return frameLayerKey(
      widget.sceneId,
      frameIndex ?? widget.currentFrame,
      layerId,
    );
  }

  void _syncBrushAndColor() {
    final bs = context.read<BrushService>();
    final settings = context.read<SettingsService>();
    final brush = bs.currentBrush;
    _drawingEngine.currentBrush =
        widget.toolBrushSize != null || widget.toolBrushOpacity != null
        ? brush?.copyWith(
            size: widget.toolBrushSize,
            opacity: widget.toolBrushOpacity,
          )
        : brush;
    _drawingEngine.pressureEnabled = settings.penPressureEnabled;
    _drawingEngine.stabilizationStrength = settings.strokeStabilization;
    final c = bs.currentColor;
    _drawingEngine.currentColor = ui.Color.fromARGB(
      (c.a * 255).round().clamp(0, 255),
      (c.r * 255).round().clamp(0, 255),
      (c.g * 255).round().clamp(0, 255),
      (c.b * 255).round().clamp(0, 255),
    );
    _drawingEngine.isEraser = _erasing;
  }

  /// An explicitly selected eraser or a pen with fully transparent color.
  bool get _erasing {
    if (widget.isEraser) return true;
    if (widget.currentTool != DrawingTool.pen) return false;
    return (context.read<BrushService>().currentColor.a * 255).round() == 0;
  }

  /// 筆圧カーブ（アプリ全体に適用）と、品質設定の「傾き検知」ON/OFF
  /// （低品質・中品質はOFF固定）を反映したStrokePointを生成する。
  StrokePoint _rawToStrokePoint(PointerEvent event) {
    final settings = context.read<SettingsService>();
    final tiltEnabled = context.read<PerformanceService>().tiltEnabled;
    final raw = _inputHandler.toStrokePoint(
      event,
      pressureCurve: settings.applyPressureCurve,
    );
    if (tiltEnabled) return raw;
    return StrokePoint(
      x: raw.x,
      y: raw.y,
      pressure: raw.pressure,
      tiltX: 0,
      tiltY: 0,
      inputType: raw.inputType,
    );
  }

  /// [x]（Listener自身のローカル座標系でのタップ位置）が画面端の
  /// ダブルタップ専用ゾーン内かどうかを判定する。左端なら false（前の
  /// フレーム）、右端なら true（次のフレーム）、それ以外はnull。
  /// 画面幅がゾーン幅の3倍未満（極端に狭い端末・大きくズームされた
  /// ドッキングパネル幅など）の場合は誤操作防止のため無効化する。
  bool? _edgeDoubleTapSide(double x) {
    final size = context.size;
    if (size == null || size.width < _edgeDoubleTapZoneWidth * 3) return null;
    if (x <= _edgeDoubleTapZoneWidth) return false;
    if (x >= size.width - _edgeDoubleTapZoneWidth) return true;
    return null;
  }

  /// 画面端ゾーンでのタップを記録し、一定時間内に同じ側へ2回タップされて
  /// いれば前後のフレームへ移動する。
  void _handleEdgeZoneTap(bool isRight) {
    final now = DateTime.now();
    final last = _lastEdgeTapTime;
    final matched =
        last != null &&
        _lastEdgeTapWasRight == isRight &&
        now.difference(last) <= _edgeDoubleTapWindow;
    if (matched) {
      _lastEdgeTapTime = null;
      _lastEdgeTapWasRight = null;
      if (isRight) {
        widget.onNextFrame?.call();
      } else {
        widget.onPreviousFrame?.call();
      }
    } else {
      _lastEdgeTapTime = now;
      _lastEdgeTapWasRight = isRight;
      // 1回目のタップでは描けない（端はダブルタップ専用）。そのことを
      // 一度だけ知らせる（2回目以降のタップでは出さない）。
      widget.onEdgeZoneFirstTap?.call();
    }
  }

  Matrix4 _constrainViewMatrix(Matrix4 candidate) {
    final size = context.size;
    if (size == null) return candidate;
    final drawingRect = _paperRect(size);
    return constrainCanvasViewTransform(size, drawingRect, candidate);
  }

  /// マウスのホイール（Galaxy DeX・PC）：そのままなら上下、Shiftを押しながらなら左右に動かし、
  /// Ctrl（Macの⌘）を押しながらならカーソルの位置を中心に拡大・縮小する。
  /// タッチパッドの横方向の移動（scrollDeltaのdx）はそのまま左右に動かす。
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final keys = HardwareKeyboard.instance;
    if (!keys.isControlPressed && !keys.isMetaPressed) {
      var dx = event.scrollDelta.dx;
      var dy = event.scrollDelta.dy;
      // 端末がShift＋ホイールを横の移動へ変えていなければ、ここで変える。
      if (keys.isShiftPressed && dx == 0) {
        dx = dy;
        dy = 0;
      }
      if (dx == 0 && dy == 0) return;
      _transformController.value = _constrainViewMatrix(
        Matrix4.translationValues(-dx, -dy, 0) * _transformController.value,
      );
      return;
    }
    if (event.scrollDelta.dy == 0) return;
    final requestedFactor = event.scrollDelta.dy > 0 ? 0.9 : 1.1;
    final currentScale = canvasViewScaleOf(_transformController.value);
    final scaleFactor = boundedCanvasScaleFactor(currentScale, requestedFactor);
    final focal = event.localPosition;
    final zoomMatrix = Matrix4.identity()
      ..translateByDouble(focal.dx, focal.dy, 0, 1)
      ..scaleByDouble(scaleFactor, scaleFactor, scaleFactor, 1)
      ..translateByDouble(-focal.dx, -focal.dy, 0, 1);
    // setState()で包まないこと。_transformControllerの値を変えると
    // 下のAnimatedBuilderが変換部分だけを描き直す。setStateを重ねると
    // 画面全体のビルドが余分に1回走る（以前はそうなっていた）。
    _transformController.value = _constrainViewMatrix(
      zoomMatrix * _transformController.value,
    );
  }

  /// 2本指以上でのキャンバス操作（パン・ピンチズーム・回転）。[movedPointer]が
  /// [newPos]へ動いたとき、他の指のうち1本（アンカー）を画面上に固定した
  /// ままの相似変換として計算する（アンカーは動かないため、その指の下の
  /// コンテンツが画面上でずれない）。3本指以上の場合も先頭2本のみを使う。
  void _applyMultiTouchTransform(int movedPointer, Offset newPos) {
    final anchorId = _activeTouchPositions.keys.firstWhere(
      (id) => id != movedPointer,
      orElse: () => -1,
    );
    if (anchorId == -1) return;
    final anchorPos = _activeTouchPositions[anchorId];
    final oldPos = _activeTouchPositions[movedPointer];
    if (anchorPos == null || oldPos == null || oldPos == newPos) return;

    final beforeVec = oldPos - anchorPos;
    final afterVec = newPos - anchorPos;
    final beforeDist = beforeVec.distance;
    final afterDist = afterVec.distance;
    // 指同士が近すぎる間は角度・拡大率の計算が不安定になるため更新しない。
    if (beforeDist < 4 || afterDist < 4) return;

    final requestedScaleFactor = afterDist / beforeDist;
    final rotationDelta = afterVec.direction - beforeVec.direction;
    final currentScale = canvasViewScaleOf(_transformController.value);
    final scaleFactor = boundedCanvasScaleFactor(
      currentScale,
      requestedScaleFactor,
    );
    final transform =
        Matrix4.translationValues(anchorPos.dx, anchorPos.dy, 0) *
        Matrix4.rotationZ(rotationDelta) *
        Matrix4.diagonal3Values(scaleFactor, scaleFactor, 1) *
        Matrix4.translationValues(-anchorPos.dx, -anchorPos.dy, 0);
    // 倍率だけを境界へクランプし、回転・パン成分は捨てない。
    _transformController.value = _constrainViewMatrix(
      transform * _transformController.value,
    );
  }

  // A short gap between contacts and a stationary first finger distinguish
  // a coordinated swipe from a second contact during an existing stroke.
  void _trackSwipeContact(PointerDownEvent event, GestureAction action) {
    final count = _activeTouchPositions.length;
    if (count == 1) {
      _firstSwipeContact = (
        position: event.localPosition,
        time: event.timeStamp,
      );
    }
    _possibleSwipe = null;
    _completedSwipe = null;
    final first = _firstSwipeContact;
    if (count != 2 ||
        first == null ||
        action == GestureAction.none ||
        _touchTransformActive ||
        !_canTouchTransform ||
        widget.lockToolInput ||
        _inputHandler.isStylusActive ||
        event.timeStamp - first.time > const Duration(milliseconds: 180)) {
      return;
    }
    final firstPosition = _activeTouchPositions.values.first;
    if ((firstPosition - first.position).distance > kTouchSlop) return;
    _possibleSwipe = (
      positions: Map.of(_activeTouchPositions),
      view: Matrix4.copy(_transformController.value),
      action: action,
    );
  }

  void _recognizeSwipe(PointerUpEvent event) {
    final swipe = _possibleSwipe;
    _possibleSwipe = null;
    if (swipe == null || widget.lockToolInput || _inputHandler.isStylusActive) {
      return;
    }
    final movements = [
      for (final pointer in swipe.positions.keys)
        (pointer == event.pointer
                ? event.localPosition
                : _activeTouchPositions[pointer]!) -
            swipe.positions[pointer]!,
    ];
    final average = (movements.first + movements.last) / 2;
    if (average.dx.abs() < 36 ||
        movements.any(
          (delta) =>
              delta.dx * average.dx <= 0 || delta.dy.abs() > delta.dx.abs() / 2,
        ) ||
        (movements.first - movements.last).distance >
            math.max(16, average.dx.abs() / 4)) {
      return;
    }
    // Pinch and pan keep their usual live preview. A completed swipe owns
    // the gesture, so restore the view and discard any provisional ink.
    _transformController.value = _constrainViewMatrix(swipe.view);
    for (final pointer in swipe.positions.keys) {
      if (_toolHandledPointers.remove(pointer)) _cancelToolPointer(pointer);
    }
    _completedSwipe = (action: swipe.action, dx: average.dx);
  }

  void _finishSwipe() {
    final swipe = _completedSwipe;
    _firstSwipeContact = null;
    _completedSwipe = null;
    if (swipe == null) return;
    if (swipe.action == GestureAction.frameMove) {
      (swipe.dx < 0 ? widget.onNextFrame : widget.onPreviousFrame)?.call();
    } else {
      _handleGesture(context, swipe.action);
    }
  }

  void _onPointerDown(PointerEvent event) {
    if (_meshCommitInFlight) return;
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & kPrimaryMouseButton == 0 &&
        event.buttons & kSecondaryMouseButton != 0 &&
        event.buttons & kMiddleMouseButton == 0) {
      _secondaryPanPointer = event.pointer;
      _secondaryPanStart = event.localPosition;
      _secondaryPanLast = event.localPosition;
      _secondaryPanMoved = false;
      return;
    }
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & (kPrimaryMouseButton | kMiddleMouseButton) == 0) {
      return;
    }
    final type = _inputHandler.classifyInput(event);
    final canvasPos = _canvasPosition(event.localPosition);
    final settings = context.read<SettingsService>();
    if (_inputHandler.shouldRejectPalmTouch(
      type,
      palmRejectionEnabled: settings.palmRejectionEnabled,
    )) {
      return;
    }

    // 読み込んだ画像を置いている間は、画像・ハンドルの操作だけを受ける
    // （どのツールも描かない。中ボタンのドラッグはキャンバスを動かす）。
    final placement = widget.imagePlacement;
    if (placement != null) {
      if (event.kind == PointerDeviceKind.mouse &&
          event.buttons & kMiddleMouseButton != 0) {
        _middleClickPanning = true;
        _middleClickLastScreenPos = event.localPosition;
        return;
      }
      _beginPlacementDrag(placement, canvasPos, event.pointer);
      return;
    }

    // フィルターパネルから起動した一時スポイト中は、現在選択中の描画
    // ツールを変更せず、このタップを色取得だけに使う。_pickColor()は
    // 表示中の全レイヤーを合成した見た目色を返す。
    if (widget.filterEyedropperActive) {
      _pickColor(canvasPos);
      return;
    }
    // 中ボタンのドラッグは、フィルター調整中（制御点・つまみの編集中）も
    // キャンバスの平行移動。拡大したまま別の場所の点を直しに行ける。
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & kMiddleMouseButton != 0 &&
        event.buttons & kPrimaryMouseButton == 0) {
      _middleClickPanning = true;
      _middleClickLastScreenPos = event.localPosition;
      return;
    }
    if (_beginAutoLineartEdit(event, canvasPos)) return;
    if (_beginFilterGizmoDrag(canvasPos, event.pointer)) return;
    if (_beginLensMaskEdit(canvasPos, event.pointer)) return;
    // フィルターの調整中は、つまみを外したタッチでレイヤーへ描いてしまわない
    // よう何もしない（2本指の拡大・移動はこの手前で処理済みなので、
    // つまみを画面内へ持ってくることはできる）。
    if (widget.lockToolInput ||
        widget.filterGizmo != null ||
        widget.autoLineartEditor != null) {
      return;
    }

    // 制作時間カウント：キャンバスへの操作のたびに無操作タイマーをリセットする
    if (widget.project != null) {
      context.read<ProjectService>().pingWorkActivity();
    }

    // ペンボタン検出（対応端末のみ）。バレルボタン押下時は割り当てられた
    // アクションを実行し、描画は開始しない。
    if (type == InputType.stylus) {
      final settings = context.read<SettingsService>();
      if (event.buttons & kPrimaryStylusButton != 0) {
        _handleGesture(context, settings.penButton1);
        return;
      }
      if (event.buttons & kSecondaryStylusButton != 0) {
        _handleGesture(context, settings.penButton2);
        return;
      }
    }

    // 中クリックドラッグ：現在のツールに関係なくキャンバスを平行移動する
    // （Galaxy DeXモード・マウス入力）。
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & kMiddleMouseButton != 0) {
      _middleClickPanning = true;
      _middleClickLastScreenPos = event.localPosition;
      return;
    }

    if (widget.currentTool == DrawingTool.pan) {
      // 手のひらツール：描画は行わず、この指（スタイラス・マウスも含む）の
      // ドラッグでキャンバスを平行移動する。
      _panToolLastScreenPos = event.localPosition;
      return;
    }

    // 選択レイヤーを選んでいる間は、絵ではなく選択範囲を描く（選択ツール・
    // スポイト・定規のハンドルはそのまま使える）。選択範囲を描けないツールは
    // 描かずに知らせる（見えていないレイヤーの絵を書き換えない）。
    if (widget.editsSelection &&
        !_isSelectionTool &&
        widget.currentTool != DrawingTool.eyedropper) {
      if (widget.currentTool == DrawingTool.ruler &&
          _handleRulerDown(canvasPos)) {
        return;
      }
      if (!_beginSelectionPaint(event, canvasPos)) {
        _refuseWith(_LayerRefusal.selectionLayer, event);
      }
      return;
    }
    if (widget.currentTool == DrawingTool.text && widget.onTapForText != null) {
      // 押した時点では決めず、離したときに「動かさずに離した＝編集・新しい
      // 文字」か「つかんで動かした＝移動」かを決める。
      _textPointer = event.pointer;
      _textDownCanvas = canvasPos;
      _textDownLocal = event.localPosition;
      _textGrabbed = widget.textBoundsAt?.call(canvasPos);
      _textDragDelta = null;
      return;
    }
    if (widget.currentTool == DrawingTool.eyedropper) {
      _pickColor(canvasPos);
      return;
    }
    // 選択レイヤーでは、選択ツールは選択範囲を作るだけ（中の絵は動かさない）。
    if (_isSelectionTool &&
        !widget.editsSelection &&
        _selectionMask != null &&
        _selectionTransformHitAt(canvasPos) != null &&
        _refuseLockedLayer(event)) {
      return;
    }
    if (_isSelectionTool &&
        !widget.editsSelection &&
        _selectionMask != null &&
        _beginSelectionTransformIfHit(canvasPos)) {
      // 既存の選択範囲の中・またはハンドルをタップ＝新規選択ではなく
      // 移動・拡大縮小・回転操作として扱う。
      return;
    }
    if (widget.currentTool == DrawingTool.selectRect) {
      _clearSelectionMask();
      setState(() {
        _selectionStart = canvasPos;
        _selectionEnd = canvasPos;
      });
      return;
    }
    if (widget.currentTool == DrawingTool.selectLasso) {
      _clearSelectionMask();
      _lassoGeneration++;
      setState(() => _lassoPoints = [canvasPos]);
      // Loaded while the lasso is drawn, so the snap is quick on release.
      _lassoSnapReference = widget.lassoSnapToLines
          ? _loadLassoSnapReference()
          : null;
      return;
    }
    if (widget.currentTool == DrawingTool.selectMagicWand) {
      _clearSelectionMask();
      _magicWandSelectAt(canvasPos);
      return;
    }
    // ここから先のツールはどれもレイヤーの絵を書き換える（定規はハンドルの
    // 操作だけ書き換えないので、ハンドルに当たらなかったときに調べる）。
    if (widget.currentTool != DrawingTool.ruler && _refuseLockedLayer(event)) {
      return;
    }
    if (widget.currentTool == DrawingTool.shape &&
        widget.shapeKind != ShapeKind.off) {
      setState(() {
        _shapeStart = canvasPos;
        _shapeEnd = canvasPos;
      });
      return;
    }
    if (widget.currentTool == DrawingTool.move) {
      final bounds = _selectionMaskBounds();
      if (bounds != null) {
        _beginSelectionTransform(canvasPos, _TransformMode.translate, bounds);
        return;
      }
      setState(() {
        _moveStart = canvasPos;
        _moveDelta = Offset.zero;
      });
      return;
    }
    if (widget.currentTool == DrawingTool.meshTransform) {
      final idx = _hitTestMeshPoint(canvasPos);
      if (idx != null) {
        _meshPointerToIndex[event.pointer] = idx;
      }
      return;
    }
    if (widget.currentTool == DrawingTool.ruler) {
      // 定規のハンドル（移動・回転・サイズ変更・消失点等）付近をタップ
      // した場合はハンドル操作として扱う。ハンドルに当たらなかった
      // 場合は、この下のペンと同じストローク開始処理へフォールスルー
      // させ、定規ガイドに沿ったスナップ描画が行えるようにする
      // （スナップ自体はDrawingEngineのpointConstraintへ
      // _rulerEngine.snapToRulerを差してあるので、ここでは何もしない。
      // 【重大バグ修正】以前はここで無条件にreturnしていたため、定規
      // ツールでハンドル以外の場所をタップしても何も反応しなかった）。
      if (_handleRulerDown(canvasPos)) return;
      if (_refuseLockedLayer(event)) return;
    }
    if (widget.currentTool == DrawingTool.bucket) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      unawaited(_handleBucketDown(event.pointer, canvasPos));
      return;
    }
    if (widget.currentTool == DrawingTool.lasso) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      setState(() {
        _lassoPoints = [canvasPos];
      });
      return;
    }
    if (widget.currentTool == DrawingTool.pen &&
        (widget.currentSubTool == PenSubTool.tone ||
            widget.currentSubTool == PenSubTool.stamp)) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      _syncBrushAndColor();
      _beginSubToolStroke(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.finger) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      _handleFingerDown(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.blur ||
        widget.currentTool == DrawingTool.mosaic) {
      _handleBlurMosaicDown(canvasPos);
      return;
    }

    _syncBrushAndColor();
    // 透視定規：新しいストロークの開始点として、消失点スナップの基準をリセットする。
    // 魚眼パースは画面上で10px動いた向きで沿う線を決める。
    _rulerEngine.beginStroke(directionDistance: 10 / _canvasToScreenScale);
    // 定規ツール自身も、ハンドル以外をドラッグした場合はガイド沿いに描く。
    // MoveだけでなくDownの最初の点から同じsnap経路へ通し、ストローク先頭に
    // 定規外の点が残らないようにする。透視定規はRulerEngine側で最初の点を
    // anchorとして扱うため、この呼び出しで既存仕様も維持される。
    final point = _toCanvasPoint(_rawToStrokePoint(event));
    _flushPendingStamps();
    _tipStampedSeq = _liveTiles.tipSeq;
    _beginTileUndo();
    _strokePointer = event.pointer;
    _lastStrokeContact = point;
    _lastStrokeScreenPosition = event.localPosition;
    _drawingEngine.beginStroke(
      point,
      _tileKeyFor(_layerId),
      screenPosition: event.localPosition,
    );
    _scheduleStrokeDisplay();
    _armLongPressIfEligible(event, canvasPos);
  }

  void _onPointerMove(PointerEvent event) {
    if (event.pointer == _secondaryPanPointer) {
      final start = _secondaryPanStart;
      final last = _secondaryPanLast;
      _secondaryPanLast = event.localPosition;
      if (start != null &&
          (event.localPosition - start).distance > kTouchSlop) {
        _secondaryPanMoved = true;
      }
      if (_secondaryPanMoved && last != null) {
        final delta = event.localPosition - last;
        final candidate =
            (Matrix4.identity()..translateByDouble(delta.dx, delta.dy, 0, 1)) *
            _transformController.value;
        _transformController.value = _constrainViewMatrix(candidate);
      }
      return;
    }
    if (_middleClickPanning) {
      final last = _middleClickLastScreenPos;
      if (last != null) {
        final delta = event.localPosition - last;
        final candidate =
            (Matrix4.identity()..translateByDouble(delta.dx, delta.dy, 0, 1)) *
            _transformController.value;
        _transformController.value = _constrainViewMatrix(candidate);
      }
      _middleClickLastScreenPos = event.localPosition;
      return;
    }
    if (event.pointer == _textPointer) {
      _dragText(event);
      return;
    }
    if (event.pointer == _placementPointer) {
      _dragPlacement(_canvasPosition(event.localPosition));
      return;
    }
    final type = _inputHandler.classifyInput(event);
    final canvasPos = _canvasPosition(event.localPosition);
    if (event.pointer == _anchorPointer || event.pointer == _anchorAddPointer) {
      _dragAutoLineartPoint(event, canvasPos);
      return;
    }
    if (event.pointer == _gizmoPointer) {
      _dragFilterGizmo(canvasPos);
      return;
    }
    if (event.pointer == _lensPointer) {
      _dragLensMaskEdit(canvasPos);
      return;
    }
    if (event.pointer == _selectionPaintPointer) {
      _dragSelectionPaint(canvasPos);
      return;
    }
    if (_inputHandler.shouldRejectPalmTouch(
      type,
      palmRejectionEnabled: context
          .read<SettingsService>()
          .palmRejectionEnabled,
    )) {
      return;
    }

    if (widget.currentTool == DrawingTool.pan) {
      final last = _panToolLastScreenPos;
      if (last != null) {
        final delta = event.localPosition - last;
        final candidate =
            (Matrix4.identity()..translateByDouble(delta.dx, delta.dy, 0, 1)) *
            _transformController.value;
        _transformController.value = _constrainViewMatrix(candidate);
      }
      _panToolLastScreenPos = event.localPosition;
      return;
    }
    // A long continuous brush/selection drag must not become "idle" after
    // one minute. This is display activity only, never a reward mutation.
    if (widget.project != null) {
      context.read<ProjectService>().pingWorkActivity();
    }
    if (_isSelectionTool && _selectionTransformActive) {
      _updateSelectionTransform(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.selectRect &&
        _selectionStart != null) {
      setState(() => _selectionEnd = canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.selectLasso) {
      // A new list each time: the painter compares it by identity.
      setState(() => _lassoPoints = [..._lassoPoints, canvasPos]);
      return;
    }
    if (widget.currentTool == DrawingTool.shape && _shapeStart != null) {
      setState(
        () => _shapeEnd = _snapShapeEnd(
          _shapeStart!,
          canvasPos,
          widget.shapeKind,
        ),
      );
      return;
    }
    if (widget.currentTool == DrawingTool.move && _selectionTransformActive) {
      _updateSelectionTransform(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.move && _moveStart != null) {
      setState(() => _moveDelta = canvasPos - _moveStart!);
      return;
    }
    if (widget.currentTool == DrawingTool.meshTransform) {
      final idx = _meshPointerToIndex[event.pointer];
      final points = meshControlPoints;
      if (idx != null && points != null) {
        final updated = List<Offset>.of(points);
        updated[idx] = canvasPos;
        setState(() => meshControlPoints = updated);
      }
      return;
    }
    if (widget.currentTool == DrawingTool.ruler && _rulerHandleId != null) {
      // ハンドルドラッグ中のみここで処理を終える。ハンドルを掴んでいない
      // （_onPointerDownがガイド沿いのストローク描画へフォールスルーした）
      // 場合は、下の通常のストローク継続処理へ進む。
      _handleRulerMove(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.bucket) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      _handleBucketMove(event.pointer, canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.lasso) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      // A new list each time: the painter compares it by identity.
      setState(() => _lassoPoints = [..._lassoPoints, canvasPos]);
      return;
    }
    if (widget.currentTool == DrawingTool.pen &&
        (widget.currentSubTool == PenSubTool.tone ||
            widget.currentSubTool == PenSubTool.stamp)) {
      // パームリジェクション：スタイラス使用中（isStylusActive）のみタッチを無視する。
      // タッチのみの端末・スタイラス未使用時はタッチでも通常通り描画できる。
      _continueSubToolStroke(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.finger) {
      _handleFingerMove(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.blur ||
        widget.currentTool == DrawingTool.mosaic) {
      _handleBlurMosaicMove(canvasPos);
      return;
    }
    if (widget.currentTool == DrawingTool.text ||
        widget.currentTool == DrawingTool.eyedropper) {
      return;
    }
    // Only the pointer that began the stroke draws it: continueStroke would
    // otherwise start a new stroke (with nothing recorded for Undo) from a
    // pointer whose press began none (a palm while the pen was down, a
    // press while a filter is adjusted, a pen button).
    if (event.pointer != _strokePointer) return;
    _updateHoldEyedropper(event, canvasPos);
    final point = _toCanvasPoint(_rawToStrokePoint(event));
    final previousContact = _lastStrokeContact;
    _lastStrokeContact = point;
    _lastStrokeScreenPosition = event.localPosition;
    final segmentLength = previousContact == null
        ? 0.0
        : math.sqrt(
            math.pow(point.x - previousContact.x, 2) +
                math.pow(point.y - previousContact.y, 2),
          );
    if (_shouldDeferStamp(segmentLength)) {
      _pendingStamps.add((
        point: point,
        screen: event.localPosition,
        seq: _liveTiles.tipSeq + 1,
        estMs: segmentLength * _stampMsPerPx,
      ));
      _queuedStampEstMs += segmentLength * _stampMsPerPx;
      _scheduleStampDrain();
      _scheduleStrokeDisplay(
        stamped: false,
        pointOverride: Offset(point.x, point.y),
      );
      return;
    }
    _stampSegment(point, event.localPosition, segmentLength);
    _scheduleStrokeDisplay();
  }

  /// Stamps one segment now, measuring its cost per pixel.
  void _stampSegment(StrokePoint point, Offset screen, double length) {
    final watch = Stopwatch()..start();
    _drawingEngine.continueStroke(
      point,
      _tileKeyFor(_layerId),
      screenPosition: screen,
    );
    watch.stop();
    if (length > 1) {
      _stampMsPerPx = watch.elapsedMicroseconds / 1000 / length;
    }
    if (_strokeTimingEnabled) {
      _timingEvents++;
      _timingStampUs += watch.elapsedMicroseconds;
      if (watch.elapsedMicroseconds > _timingStampMaxUs) {
        _timingStampMaxUs = watch.elapsedMicroseconds;
      }
    }
  }

  /// Whether this segment's stamps go to the frame-callback queue:
  /// the last segment cost more than half a frame, the tip segment
  /// can stand in for the line meanwhile, and nothing transforms the
  /// points on their way to the stamps (stabilisation, a ruler
  /// constraint or a guide curve would make the tip lie). The queue
  /// is bounded by estimated stamp time, so lifting the pen never
  /// waits long for the flush.
  bool _shouldDeferStamp(double segmentLength) {
    if (!_liveEligible() ||
        !_drawingEngine.tipPreviewEligible ||
        _drawingEngine.stabilizationStrength > 0 ||
        _drawingEngine.pointConstraint != null ||
        _drawingEngine.curveBetween != null) {
      return false;
    }
    if (_pendingStamps.isEmpty && segmentLength * _stampMsPerPx <= 7) {
      return false;
    }
    if (_queuedStampEstMs + segmentLength * _stampMsPerPx > 100) {
      _flushPendingStamps();
      return false;
    }
    return true;
  }

  void _scheduleStampDrain() {
    if (_drainScheduled) return;
    _drainScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _drainScheduled = false;
      if (!mounted || _pendingStamps.isEmpty) return;
      final watch = Stopwatch()..start();
      while (_pendingStamps.isNotEmpty && watch.elapsedMilliseconds < 5) {
        final next = _pendingStamps.removeAt(0);
        _queuedStampEstMs = math.max(0, _queuedStampEstMs - next.estMs);
        _drawingEngine.continueStroke(
          next.point,
          _tileKeyFor(_layerId),
          screenPosition: next.screen,
        );
        _tipStampedSeq = next.seq;
      }
      if (_pendingStamps.isEmpty) _queuedStampEstMs = 0;
      _updateLiveTiles();
      if (_pendingStamps.isNotEmpty) _scheduleStampDrain();
    });
  }

  /// Stamps every queued point now (the pen is lifting, or the queue
  /// bound was reached).
  void _flushPendingStamps() {
    if (_pendingStamps.isEmpty) return;
    final queued = List.of(_pendingStamps);
    _pendingStamps.clear();
    _queuedStampEstMs = 0;
    for (final next in queued) {
      _drawingEngine.continueStroke(
        next.point,
        _tileKeyFor(_layerId),
        screenPosition: next.screen,
      );
      _tipStampedSeq = next.seq;
    }
  }

  void _onPointerUp(PointerEvent event, {required bool touchTransform}) {
    if (event.pointer == _secondaryPanPointer) {
      _secondaryPanPointer = null;
      _secondaryPanStart = null;
      _secondaryPanLast = null;
      _secondaryPanMoved = false;
      return;
    }
    if (_middleClickPanning) {
      _middleClickPanning = false;
      _middleClickLastScreenPos = null;
      return;
    }
    if (event.pointer == _anchorPointer || event.pointer == _anchorAddPointer) {
      _finishAutoLineartEdit(event);
      return;
    }
    if (event.pointer == _gizmoPointer) {
      _endFilterGizmoDrag();
      return;
    }
    if (event.pointer == _lensPointer) {
      _endLensMaskEdit();
      return;
    }
    if (event.pointer == _selectionPaintPointer) {
      _endSelectionPaint();
      return;
    }
    if (event.pointer == _textPointer) {
      _finishText();
      return;
    }
    if (event.pointer == _placementPointer) {
      _clearPlacementDrag();
      return;
    }
    final type = _inputHandler.classifyInput(event);
    if (_inputHandler.shouldRejectPalmTouch(
      type,
      palmRejectionEnabled: context
          .read<SettingsService>()
          .palmRejectionEnabled,
    )) {
      _disarmHoldEyedropper(event.pointer);
      return;
    }

    if (widget.currentTool == DrawingTool.pan) {
      _panToolLastScreenPos = null;
      return;
    }
    if (_isSelectionTool && _selectionTransformActive) {
      _commitSelectionTransform();
      return;
    }
    if (widget.currentTool == DrawingTool.selectRect) {
      final start = _selectionStart;
      final end = _selectionEnd;
      setState(() {
        _selectionStart = null;
        _selectionEnd = null;
      });
      if (start != null && end != null && start != end) {
        final w = _tileManager.canvasWidth;
        final h = _tileManager.canvasHeight;
        _setSelectionMask(_rectSelectionMask(start, end, w, h), w, h);
      }
      return;
    }
    if (widget.currentTool == DrawingTool.selectLasso) {
      final lasso = List<Offset>.of(_lassoPoints);
      final pendingReference = _lassoSnapReference;
      setState(() => _lassoPoints = []);
      _lassoSnapReference = null;
      if (widget.lassoSnapToLines && pendingReference != null) {
        unawaited(_commitSnappedLasso(lasso, pendingReference));
      } else {
        _commitLassoSelection(lasso);
      }
      return;
    }
    if (widget.currentTool == DrawingTool.shape) {
      _commitShape();
      return;
    }
    if (widget.currentTool == DrawingTool.move) {
      if (_selectionTransformActive) {
        _commitSelectionTransform();
      } else {
        _commitMove();
      }
      return;
    }
    if (widget.currentTool == DrawingTool.meshTransform) {
      _meshPointerToIndex.remove(event.pointer);
      return;
    }
    if (widget.currentTool == DrawingTool.ruler && _rulerHandleId != null) {
      // ハンドルドラッグ中のみここで処理を終える。ハンドルを掴んでいない
      // （ガイド沿いのストローク描画中だった）場合は、下の通常の
      // ストローク確定処理へ進む。
      _handleRulerUp();
      return;
    }
    if (widget.currentTool == DrawingTool.bucket) {
      _handleBucketUp(event.pointer);
      // スタイラス操作の終了はポインター種別に関わらずここで確定する
      // （スタイラス自体のUpイベントでのみisStylusActiveを確実に解除するため）。
      _inputHandler.onPointerUp(event);
      return;
    }
    if (widget.currentTool == DrawingTool.lasso) {
      _commitLassoFill();
      setState(() => _lassoPoints = []);
      // スタイラス操作の終了はポインター種別に関わらずここで確定する
      // （スタイラス自体のUpイベントでのみisStylusActiveを確実に解除するため）。
      _inputHandler.onPointerUp(event);
      return;
    }
    if (widget.currentTool == DrawingTool.pen &&
        (widget.currentSubTool == PenSubTool.tone ||
            widget.currentSubTool == PenSubTool.stamp)) {
      _endSubToolStroke();
      // スタイラス操作の終了はポインター種別に関わらずここで確定する
      // （スタイラス自体のUpイベントでのみisStylusActiveを確実に解除するため）。
      _inputHandler.onPointerUp(event);
      return;
    }
    if (widget.currentTool == DrawingTool.finger) {
      _handleFingerUp();
      // スタイラス操作の終了はポインター種別に関わらずここで確定する
      // （スタイラス自体のUpイベントでのみisStylusActiveを確実に解除するため）。
      _inputHandler.onPointerUp(event);
      return;
    }
    if (widget.currentTool == DrawingTool.blur ||
        widget.currentTool == DrawingTool.mosaic) {
      // Down/Moveで開始したタイルUndoを、ポインターを離した時点で確定する。
      // ここを通さないと記録中のUndoが残り続け、ぼかし・モザイク操作を
      // Undoできないだけでなく、次の描画操作と同じ履歴へ混ざってしまう。
      _handleBlurMosaicUp();
      _inputHandler.onPointerUp(event);
      return;
    }
    if (widget.currentTool == DrawingTool.text ||
        widget.currentTool == DrawingTool.eyedropper) {
      return;
    }

    _disarmHoldEyedropper(event.pointer);
    if (event.pointer != _strokePointer) {
      // No stroke of its own (a pen button, a refused press): only the
      // pen's lift is noted (palm rejection ends with it).
      _inputHandler.onPointerUp(event);
      return;
    }
    _strokePointer = null;
    _flushPendingStamps();
    final lastContact = _lastStrokeContact;
    final lift = touchTransform
        ? _lastStrokeScreenPosition
        : event.localPosition;
    if (lastContact != null && lift != null) {
      _drawingEngine.finishStrokePath(
        lastContact,
        _tileKeyFor(_layerId),
        canvasPosition: lift == _lastStrokeScreenPosition
            ? Offset(lastContact.x, lastContact.y)
            : _canvasPosition(lift),
        screenPosition: lift,
      );
    }
    _lastStrokeContact = null;
    _lastStrokeScreenPosition = null;
    // Only the end of the stroke changes, when it can: drawing it again
    // whole is the fallback (a short stroke, an outline pen, mixing).
    if (_drawingEngine.needsFinalFadeReplay &&
        _undoRecordingLayerKey != null &&
        !_drawingEngine.redrawStrokeEnd()) {
      final layerKey = _undoRecordingLayerKey!;
      final previewSnapshot = _tileManager.endUndoRecording();
      if (previewSnapshot.before.isNotEmpty) {
        _tileManager.applyTileSnapshot(layerKey, previewSnapshot.before);
      }
      _tileManager.beginUndoRecording(
        layerKey,
        lockOpacity: _recordingLocksOpacity,
        selection: _recordingSelection,
      );
      _drawingEngine.replayCurrentStrokeWithFinalFade();
    }
    _drawingEngine.endStroke();
    _quantizeStrokeIfNeeded();
    _inputHandler.onPointerUp(event);
    // The tip segments were the newest piece only; the end of the
    // stroke (its fade, its exact shape) is the tiles' to show.
    _predictionTimer?.cancel();
    _tipPoint = null;
    _tipPreviousPoint = null;
    _lastMoveMs = null;
    if (_liveTiles.hasTip) {
      _liveTiles.tipSegments.clear();
      _liveTiles.predicted = null;
      _liveTiles.changed();
    }
    // 重ねて見せているタイルは、終わりの合成が来るまで外さない
    // （先に外すと合成が終わるまで線が消えて見える）。
    _liveAwaitingComposite = _liveTiles.active;
    if (_liveTiles.active) _updateLiveTiles();
    _scheduleComposite();
    _finishTileUndo();
    _reportStrokeTiming();
  }

  /// 自動塗り用線画レイヤーへ描画があった場合、直下の自動塗りレイヤーへ更新マークを立てる
  /// （needsAutofillUpdate自動セット）。
  void _markLineartDirtyIfNeeded() {
    final project = widget.project;
    if (project == null) return;
    context.read<ProjectService>().markLineartDirty(
      project.id,
      widget.sceneId,
      widget.currentFrame,
      _layerId,
    );
  }

  // ─── Undo/Redo ─────────────────────────────────────────────────────────

  String? _undoRecordingLayerKey;
  app_undo.HistoryFrame? _undoRecordingFrame;

  /// 描画操作（ストローク・バケツ・投げ縄塗り・トーン・スタンプ・移動・
  /// 変形・図形）の直前に呼び、現在のレイヤーへのタイル変更差分の記録を開始する。
  /// [paints]は絵を描き加える操作か（移動・変形は偽）。描き加える操作は、
  /// レイヤーの不透明度ロックが入っていれば透明な所へ描かず、各画素の
  /// 不透明度を変えない（[TileManager.opacityLocked]）。
  void _beginTileUndo({bool paints = true, _CommitTarget? target}) {
    final into = target ?? _commitTarget(paints: paints);
    _undoRecordingLayerKey = into.key;
    _undoRecordingFrame = into.frame;
    _recordingLocksOpacity = into.locksOpacity;
    _recordingSelection = into.selection;
    _tileManager.beginUndoRecording(
      _undoRecordingLayerKey!,
      lockOpacity: _recordingLocksOpacity,
      selection: _recordingSelection,
    );
  }

  /// 今の描き込む先（レイヤー・コマ・選択範囲・不透明度ロック）。不透明度
  /// ロックは作品のレイヤーから読む（画面の`_layers`はレイヤー・コマを
  /// 切り替えた直後に空で、切り替えてすぐの線がロックを外れて描かれた）。
  _CommitTarget _commitTarget({bool paints = true}) {
    final project = widget.project;
    final layers = project == null
        ? _layers
        : _projects.layersOf(project.id, widget.sceneId, widget.currentFrame);
    return (
      tiles: _tileManager,
      key: _tileKeyFor(_layerId),
      frame: (sceneId: widget.sceneId, frameIndex: widget.currentFrame),
      selection: _selectionMask,
      locksOpacity:
          paints &&
          (layers.where((l) => l.id == _layerId).firstOrNull?.opacityLocked ??
              false),
    );
  }

  /// 指を離した後に裏で仕上げる描き込み（投げ縄塗り・トーン・スタンプ・
  /// 移動）。1つずつ順に行い、計算はその時のレイヤーの画素から始める
  /// （前の描き込みが書き終える前に次の計算がレイヤーを読み、前の描き込みを
  /// 上書きして消していた）。計算の間は取り消しの記録を開かず、書くときだけ
  /// ほかの記録（描いている線）が終わってから、[target]の記録を1度に
  /// 開いて閉じる。計算の間にほかの描き込みが変えた画素は残し、この描き込みが
  /// 変えた画素だけを書く。
  Future<void> _artworkCommits = Future<void>.value();

  void _queueArtworkCommit(
    _CommitTarget target,
    Future<({Uint8List before, Uint8List after})?> Function() compute,
  ) {
    _artworkCommits = _artworkCommits.then((_) async {
      try {
        final pixels = await compute();
        if (pixels == null || !mounted) return;
        while (mounted &&
            identical(target.tiles, _tileManager) &&
            _tileManager.isRecordingUndo) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        if (!mounted || !identical(target.tiles, _tileManager)) return;
        _beginTileUndo(target: target);
        _tileManager.replaceLayerPixels(
          target.key,
          pixels.after,
          base: pixels.before,
        );
        _scheduleComposite();
        _finishTileUndo();
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
      }
    });
  }

  bool _recordingLocksOpacity = false;
  Uint8List? _recordingSelection;

  /// 今のペン・消しゴムのストロークを描いている指（無ければnull）。
  int? _strokePointer;
  StrokePoint? _lastStrokeContact;
  Offset? _lastStrokeScreenPosition;

  /// ブラシのピクセルモードで配色方式（[Brush.pixelColorMode]）が
  /// none以外の場合、ストローク確定直後・Undo記録終了前に今回変更された
  /// 画素だけへ色の後処理を適用する。ブラシは既に1px単位（アンチ
  /// エイリアス無し）で描画済みのため、ドット絵フィルターと異なり
  /// モザイク化は行わず、色の減色・パレットスナップのみを行う
  /// （quantizeColors参照）。この後にendUndoRecording()を呼ぶことで、
  /// 後処理後の状態がそのままUndoの「変更後」として記録される。
  void _quantizeStrokeIfNeeded() {
    final brush = _drawingEngine.currentBrush;
    if (brush == null ||
        !brush.pixelMode ||
        brush.pixelColorMode == PixelColorMode.none) {
      return;
    }
    _tileManager.transformRecordingPixels(
      (pixels) => const PixelArtEngine().convert(
        pixels,
        TileManager.tileSize,
        TileManager.tileSize,
        pixelSize: 1,
        colorMode: brush.pixelColorMode,
        colorLevels: brush.pixelColorLevels,
        paletteColors: brush.pixelExplicitColors,
        squareBlocks: false,
      ),
    );
  }

  /// 記録を終了し、実際に変更があった場合のみUndoManagerへ登録する。
  void _finishTileUndo({
    app_undo.UndoAction Function(app_undo.TileUndoAction)? wrap,
  }) {
    final snapshot = _tileManager.endUndoRecording();
    final layerKey = _undoRecordingLayerKey;
    final editingFrame = _undoRecordingFrame;
    _undoRecordingLayerKey = null;
    _undoRecordingFrame = null;
    _recordingSelection = null;
    if (layerKey == null || snapshot.before.isEmpty) return;
    final projectId = widget.project?.id;
    final projects = projectId == null ? null : context.read<ProjectService>();
    final tiles = app_undo.TileUndoAction(
      tileManager: _tileManager,
      layerId: layerKey,
      before: snapshot.before,
      after: snapshot.after,
      editingFrame: editingFrame,
      onApply: () {
        if (projectId != null) projects?.refreshDrawingHistory(projectId);
        if (mounted) _scheduleComposite();
      },
    );
    context.read<app_undo.UndoManager>().push(
      wrap?.call(tiles) ?? tiles,
      projectId: projectId,
    );
    // Only real tile edits that reached Undo become mission candidates.
    // Pan, eyedropper, selection preview, taps and scrubbing are excluded.
    final project = widget.project;
    if (snapshot.before.isNotEmpty) {
      _markLineartDirtyIfNeeded();
      _tileManager.notifyStrokeCommitted(layerKey);
      if (project != null) {
        _projects.recordConfirmedEdit(project.id);
      }
    }
  }

  /// 開始済みのタイルUndo記録を履歴へ残さずキャンセルし、操作開始前の
  /// タイルへ即時復元する。非同期プレビューの準備前に操作が終了した場合など、
  /// 「途中までの変更」を絶対にレイヤーへ残してはいけない経路で使う。
  void _cancelTileUndoAndRestore() {
    _tileManager.cancelUndoRecordingAndRestore();
    _undoRecordingLayerKey = null;
    if (mounted) _scheduleComposite();
  }

  // ─── 投げ縄塗り（ペンサブツール） ─────────────────────────────

  /// 投げ縄塗りを確定する。囲って塗るモードON/OFF・ベタ/トーン・透明色=消しゴム
  /// の判定は LassoFillEngine 側で行う。
  void _commitLassoFill() {
    final points = _lassoPoints.toList(growable: false);
    if (points.length < 3) return;
    _syncBrushAndColor();
    final target = _commitTarget();
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final color = _drawingEngine.currentColor;
    final toneService = context.read<ToneService>();
    final tone = toneService.lassoUseTone
        ? toneService.lastLassoTone ?? toneService.currentTone
        : null;
    final enclosed = widget.lassoFillEnclosedMode;
    final lassoSettings = context.read<SettingsService>();
    final lineAlphaLimit = lassoSettings.lassoFillLineAlphaLimit;
    final joinOpenStrokes = lassoSettings.lassoFillJoinOpenStrokes;
    _queueArtworkCommit(target, () async {
      Uint8List? toneTexture;
      var toneSize = defaultToneTileSize;
      if (tone != null) {
        toneSize = toneTileSize(tone);
        await ensureToneTextureLoaded(tone, size: toneSize);
        toneTexture = generateBuiltInToneTexture(tone, size: toneSize);
      }
      final canvasData = await target.tiles.readLayerPixels(target.key);
      if (canvasData == null) return null;
      // 低スペック端末でのUIスレッドブロックを避けるため、フルキャンバスの
      // 塗りつぶし処理はバックグラウンドisolateで実行する。
      final result = await compute(runLassoFillInIsolate, (
        enclosed: enclosed,
        points: points,
        color: color,
        canvasData: canvasData,
        width: w,
        height: h,
        toneTexture: toneTexture,
        toneTextureWidth: toneSize,
        toneTextureHeight: toneSize,
        selectionMask: target.selection,
        lineAlphaLimit: lineAlphaLimit,
        joinOpenStrokes: joinOpenStrokes,
      ));
      return (before: canvasData, after: result);
    });
  }

  // ─── ペンサブツール：トーン自由描画・スタンプ ─────────────────────────

  /// トーン・スタンプの線を始める。ペンと同じく、押した所から選んだ
  /// トーン・スタンプをそのままタイルへ描き、離したら1手として残す。
  /// 絵の素材（トーンの模様・スタンプの画像）がまだ無いときは、読み込む
  /// 間の点をためて、読み込めたらまとめて描く。
  void _beginSubToolStroke(Offset canvasPos) {
    _cancelSubToolStroke();
    final target = _commitTarget();
    final maker = widget.currentSubTool == PenSubTool.tone
        ? _toneStrokeMaker(target)
        : _stampStrokeMaker(target);
    if (maker == null) return;
    final job = _SubToolStrokeJob(target)..pending.add(canvasPos);
    _subToolStroke = job;
    final now = maker.now;
    if (now != null &&
        _subToolStrokesWaiting == 0 &&
        !_tileManager.isRecordingUndo) {
      _startSubToolStroke(job, now);
      return;
    }
    // Strokes start in the order they were drawn, each after the commits
    // queued before it and once no other stroke is being recorded.
    _subToolStrokesWaiting++;
    _artworkCommits = _artworkCommits.then((_) async {
      try {
        final live = now ?? await maker.later();
        while (mounted &&
            !job.cancelled &&
            identical(target.tiles, _tileManager) &&
            _tileManager.isRecordingUndo) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        if (live == null ||
            job.cancelled ||
            !mounted ||
            !identical(target.tiles, _tileManager)) {
          return;
        }
        _startSubToolStroke(job, live);
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
      } finally {
        _subToolStrokesWaiting--;
      }
    });
  }

  void _startSubToolStroke(_SubToolStrokeJob job, LiveSubToolStroke live) {
    _beginTileUndo(target: job.target);
    job.live = live;
    var changed = false;
    for (final point in job.pending) {
      if (live.add(point)) changed = true;
    }
    job.pending.clear();
    if (job.lifted) {
      _finishSubToolStroke(job);
    } else if (changed) {
      _scheduleComposite();
    }
  }

  void _continueSubToolStroke(Offset canvasPos) {
    final job = _subToolStroke;
    if (job == null) return;
    final live = job.live;
    if (live == null) {
      job.pending.add(canvasPos);
    } else if (live.add(canvasPos)) {
      _scheduleComposite();
    }
  }

  void _endSubToolStroke() {
    final job = _subToolStroke;
    _subToolStroke = null;
    if (job == null) return;
    job.lifted = true;
    if (job.live != null) _finishSubToolStroke(job);
  }

  void _finishSubToolStroke(_SubToolStrokeJob job) {
    job.live!.finish();
    _scheduleComposite();
    _finishTileUndo();
  }

  /// 描いている途中のトーン・スタンプの線を、描いた分ごと取りやめる。
  void _cancelSubToolStroke() {
    final job = _subToolStroke;
    _subToolStroke = null;
    if (job == null) return;
    job.cancelled = true;
    if (job.live != null && _undoRecordingLayerKey != null) {
      _cancelTileUndoAndRestore();
    }
  }

  /// トーン自由描画（現在色で描画・サイズ一定・回転なし・密度なし・
  /// 散布なし）。消しゴムのときはトーンの形で消す。
  _SubToolStrokeMaker? _toneStrokeMaker(_CommitTarget target) {
    final tone = context.read<ToneService>().currentTone;
    if (tone == null) return null;
    final bs = context.read<BrushService>();
    final brushSize = widget.toolBrushSize ?? bs.currentBrush?.size ?? 20;
    final brushOpacity =
        widget.toolBrushOpacity ?? bs.currentBrush?.opacity ?? 100;
    final erase = widget.isEraser;
    final c = bs.currentColor;
    final color = ui.Color.fromARGB(
      (c.a * 255).round().clamp(0, 255),
      (c.r * 255).round().clamp(0, 255),
      (c.g * 255).round().clamp(0, 255),
      (c.b * 255).round().clamp(0, 255),
    );
    final toneSize = toneTileSize(tone);
    LiveSubToolStroke stroke(Uint8List texture) => LiveToneStroke(
      tiles: target.tiles,
      layerKey: target.key,
      brushSize: brushSize,
      color: color,
      opacity: brushOpacity,
      texture: texture,
      textureWidth: toneSize,
      textureHeight: toneSize,
      erase: erase,
    );
    final ready = _subToolTextures.readyTone(tone, toneSize);
    return (
      now: ready == null ? null : stroke(ready),
      later: () async =>
          stroke(await _subToolTextures.loadTone(tone, toneSize)),
    );
  }

  /// スタンプ描画（ベタ塗りは描画色を使用・ブラシサイズ連動・
  /// 回転／密度／散布対応）。
  _SubToolStrokeMaker? _stampStrokeMaker(_CommitTarget target) {
    final stamp = context.read<StampService>().currentStamp;
    if (stamp == null) return null;
    final bs = context.read<BrushService>();
    final stampSize = widget.toolBrushSize ?? bs.currentBrush?.size ?? 40;
    final color = bs.currentColor;
    // Enough texels for the drawn size: no enlarged, stair-stepped edges.
    final texSize = stampTextureSizeFor(stamp, stampSize);
    LiveSubToolStroke stroke(Uint8List texture) => LiveStampStroke(
      tiles: target.tiles,
      layerKey: target.key,
      stamp: PreparedStamp(
        texture,
        texSize,
        stampSize,
        premultiplied: true,
        smooth: !stamp.pixelMode,
      ),
      placer: StampPathPlacer(
        stampSize: stampSize,
        density: stamp.density,
        rotation: stamp.rotation,
        scatter: stamp.scatter * stampSize,
      ),
      // The stamp's own opacity is already in its texture.
    );
    final ready = _subToolTextures.readyStamp(stamp, texSize, stampSize, color);
    return (
      now: ready == null ? null : stroke(ready),
      later: () async => stroke(
        await _subToolTextures.loadStamp(stamp, texSize, stampSize, color),
      ),
    );
  }

  /// トーン・スタンプを選んだときに、今の設定の絵の素材を先に用意しておく
  /// （最初の線を押したその場から描けるように）。
  void _prepareSubToolTexture() {
    if (widget.currentTool != DrawingTool.pen) return;
    final subTool = widget.currentSubTool;
    if (subTool == PenSubTool.tone) {
      final tone = context.read<ToneService>().currentTone;
      if (tone == null) return;
      final size = toneTileSize(tone);
      if (_subToolTextures.readyTone(tone, size) != null) return;
      unawaited(
        _subToolTextures
            .loadTone(tone, size)
            .then<void>((_) {}, onError: AppErrorReporter.record),
      );
    } else if (subTool == PenSubTool.stamp) {
      final stamp = context.read<StampService>().currentStamp;
      if (stamp == null) return;
      final bs = context.read<BrushService>();
      final stampSize = widget.toolBrushSize ?? bs.currentBrush?.size ?? 40;
      final texSize = stampTextureSizeFor(stamp, stampSize);
      final color = bs.currentColor;
      if (_subToolTextures.readyStamp(stamp, texSize, stampSize, color) !=
          null) {
        return;
      }
      unawaited(
        _subToolTextures
            .loadStamp(stamp, texSize, stampSize, color)
            .then<void>((_) {}, onError: AppErrorReporter.record),
      );
    }
  }

  /// スポイトは表示中の全レイヤーを不透明度・ブレンドモード・クリッピングを
  /// 反映して合成した色をサンプリングする（表示されている見た目の色を拾う）。
  Future<void> _pickColor(Offset canvasPos) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final px = canvasPos.dx.round();
    final py = canvasPos.dy.round();
    if (px < 0 || py < 0 || px >= w || py >= h) return;
    final paperValue = widget.background == CanvasBackground.white
        ? widget.project?.backgroundColor
        : null;
    final paper = paperValue != null && (paperValue >>> 24) == 0xFF
        ? paperValue
        : null;
    final buffer = await _flattenVisibleLayers(paper: paper);
    if (!mounted) return;
    final idx = (py * w + px) * 4;
    if (idx + 3 >= buffer.length) return;
    widget.onEyedropper?.call(
      eyedropperColor(
        buffer[idx],
        buffer[idx + 1],
        buffer[idx + 2],
        buffer[idx + 3],
      ),
    );
  }

  // ─── ペン・消しゴムの長押し ──────────────────────────────────────

  /// ペン（トーン/スタンプサブツールを除く）・消しゴムでのストローク開始
  /// 時にのみ保留タイマーを仕込む。他のツール（バケツ・投げ縄・選択・図形・
  /// 変形等）は元々タイル未確定のままローカル状態のみで完結するか、
  /// バケツのように長押し自体が別の意味（連続塗り）を持つため対象外とする。
  void _armLongPressIfEligible(PointerEvent event, Offset canvasPos) {
    _holdEyedropperTimer?.cancel();
    _holdEyedropperTimer = null;
    _holdEyedropperPointerId = null;
    final settings = context.read<SettingsService>();
    final action = settings.longPress;
    if (action == GestureAction.none ||
        action == GestureAction.frameMove ||
        action == GestureAction.eyedropper && !settings.holdEyedropperEnabled) {
      return;
    }
    final eligible =
        widget.currentTool == DrawingTool.eraser ||
        (widget.currentTool == DrawingTool.pen &&
            widget.currentSubTool != PenSubTool.tone &&
            widget.currentSubTool != PenSubTool.stamp);
    if (!eligible) return;
    _holdEyedropperPointerId = event.pointer;
    _holdEyedropperDownScreenPos = event.localPosition;
    _holdEyedropperLastCanvasPos = canvasPos;
    final delay = action == GestureAction.eyedropper
        ? Duration(
            milliseconds: (settings.holdEyedropperSeconds * 1000).round().clamp(
              200,
              3000,
            ),
          )
        : kLongPressTimeout;
    _holdEyedropperTimer = Timer(
      delay,
      () => _triggerLongPress(event.pointer, action),
    );
  }

  /// 保留中のポインターが指定px以上動いたら、通常のストロークとして継続
  /// させるため保留を解除する（誤発動防止）。
  void _updateHoldEyedropper(PointerEvent event, Offset canvasPos) {
    if (_holdEyedropperPointerId != event.pointer) return;
    _holdEyedropperLastCanvasPos = canvasPos;
    final down = _holdEyedropperDownScreenPos;
    if (down != null &&
        (event.localPosition - down).distance > _holdEyedropperMoveSlop) {
      _disarmHoldEyedropper(event.pointer);
    }
  }

  /// [pointer]を指定した場合はそのポインターの保留のみを解除する
  /// （既に別ポインターの保留へ差し替わっている場合に誤って解除しないため）。
  /// 省略した場合は無条件に解除する。
  void _disarmHoldEyedropper([int? pointer]) {
    if (pointer != null && _holdEyedropperPointerId != pointer) return;
    _holdEyedropperTimer?.cancel();
    _holdEyedropperTimer = null;
    _holdEyedropperPointerId = null;
    _holdEyedropperDownScreenPos = null;
    _holdEyedropperLastCanvasPos = null;
  }

  /// 長押しが保留時間まで成立した時点で呼ばれる。それまでに描かれていた
  /// 分のストロークをUndo履歴に残さず巻き戻し（TileManagerが記録している
  /// 「変更前」タイルへ書き戻すだけ）、設定された操作を行う。
  /// このポインターは以後の描画ツール処理から除外する（残りの
  /// onPointerMove/onPointerUpは無視され、既に離れた状態のまま扱われる）。
  Future<void> _triggerLongPress(int pointer, GestureAction action) async {
    if (_holdEyedropperPointerId != pointer) return;
    final canvasPos = _holdEyedropperLastCanvasPos;
    _holdEyedropperTimer = null;
    _holdEyedropperPointerId = null;
    _holdEyedropperDownScreenPos = null;
    _holdEyedropperLastCanvasPos = null;

    final snapshot = _tileManager.endUndoRecording();
    final layerKey = _undoRecordingLayerKey;
    _undoRecordingLayerKey = null;
    if (layerKey != null && snapshot.before.isNotEmpty) {
      _tileManager.applyTileSnapshot(layerKey, snapshot.before);
    }
    _drawingEngine.endStroke(cancel: true);
    if (_strokePointer == pointer) _strokePointer = null;
    _toolHandledPointers.remove(pointer);
    _scheduleComposite();

    if (action == GestureAction.eyedropper) {
      if (canvasPos != null) await _pickColor(canvasPos);
    } else {
      _handleGesture(context, action);
    }
  }

  // ─── 図形ツール ───────────────────────────────────────────────────────

  /// 四角形・円のドラッグ終点を、縦横比1:1付近で正方形・真円へ自動スナップする。
  Offset _snapShapeEnd(Offset start, Offset end, ShapeKind kind) {
    if (kind != ShapeKind.rect && kind != ShapeKind.circle) return end;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    if (dx == 0 || dy == 0) return end;
    final ratio = dx.abs() / dy.abs();
    if (ratio > 0.9 && ratio < 1.1) {
      final side = math.max(dx.abs(), dy.abs());
      return Offset(
        start.dx + side * (dx.isNegative ? -1 : 1),
        start.dy + side * (dy.isNegative ? -1 : 1),
      );
    }
    return end;
  }

  List<Offset> _ellipsePoints(Offset start, Offset end, {int segments = 48}) {
    final cx = (start.dx + end.dx) / 2;
    final cy = (start.dy + end.dy) / 2;
    final rx = (end.dx - start.dx).abs() / 2;
    final ry = (end.dy - start.dy).abs() / 2;
    return List.generate(segments, (i) {
      final t = (i / segments) * 2 * math.pi;
      return Offset(cx + rx * math.cos(t), cy + ry * math.sin(t));
    });
  }

  /// The colour and thickness (canvas pixels) the shape being dragged will
  /// be drawn with: the pen's brush with this tool's size and opacity, as
  /// [_commitShape] draws it. Null for a tone shape (drawn with the tone's
  /// pattern) and for a colour too faint to see while dragging.
  ({Color color, double width})? _shapePreviewPen() {
    if (widget.currentSubTool == PenSubTool.tone) return null;
    final bs = context.read<BrushService>();
    final brush = bs.currentBrush;
    final size = widget.toolBrushSize ?? brush?.size ?? 5;
    final opacity = (widget.toolBrushOpacity ?? brush?.opacity ?? 100) / 100;
    final colour = bs.currentColor;
    final alpha = (colour.a * opacity).clamp(0.0, 1.0);
    if (alpha < 0.1) return null;
    return (color: colour.withValues(alpha: alpha), width: size);
  }

  void _commitShape() {
    final start = _shapeStart;
    final end = _shapeEnd;
    setState(() {
      _shapeStart = null;
      _shapeEnd = null;
    });
    if (start == null || end == null || widget.shapeKind == ShapeKind.off) {
      return;
    }
    if (start == end) return;
    _syncBrushAndColor();
    _beginTileUndo();
    List<Offset> points;
    bool closeLoop;
    switch (widget.shapeKind) {
      case ShapeKind.line:
        points = [start, end];
        closeLoop = false;
      case ShapeKind.rect:
        points = [
          start,
          Offset(end.dx, start.dy),
          end,
          Offset(start.dx, end.dy),
        ];
        closeLoop = true;
      case ShapeKind.circle:
        points = _ellipsePoints(start, end);
        closeLoop = true;
      case ShapeKind.off:
        return;
    }
    // 図形はブラシ・トーンどちらでも描画可能。ペンサブツールが
    // トーンの場合はトーンストロークエンジンで、それ以外はブラシで描画する。
    if (widget.currentSubTool == PenSubTool.tone) {
      _commitShapeWithTone(points, closeLoop);
    } else {
      _drawingEngine.commitShapePath(
        points.map((p) => StrokePoint(x: p.dx, y: p.dy)).toList(),
        _tileKeyFor(_layerId),
        closeLoop: closeLoop,
        // ピクセルモードでも四角形は角の画素まで描く。
        removePixelCorners: widget.shapeKind != ShapeKind.rect,
        // ピクセルモードの楕円は、多角形ではなく画素の楕円で描く。
        ellipse: widget.shapeKind == ShapeKind.circle
            ? Rect.fromPoints(start, end)
            : null,
      );
      _quantizeStrokeIfNeeded();
      _scheduleComposite();
      _finishTileUndo();
    }
  }

  /// 図形をトーンで塗る（ブラシ・トーンどちらでも描画可能）。
  /// トーン自由描画（_commitToneStroke）と同じ仕組みで、図形の輪郭線上に
  /// 一定間隔で補間した密な点列をトーンストロークとして描画する。
  Future<void> _commitShapeWithTone(
    List<Offset> pathPoints,
    bool closeLoop,
  ) async {
    final toneService = context.read<ToneService>();
    final tone = toneService.currentTone;
    if (tone == null) {
      _finishTileUndo();
      return;
    }
    final bs = context.read<BrushService>();
    final brushSize = widget.toolBrushSize ?? bs.currentBrush?.size ?? 20;
    final brushOpacity =
        widget.toolBrushOpacity ?? bs.currentBrush?.opacity ?? 100;
    final key = _tileKeyFor(_layerId);
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final img = await _tileManager.compositeLayerToImage(key);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    if (byteData == null || !mounted) {
      _finishTileUndo();
      return;
    }
    final canvasData = byteData.buffer.asUint8List();
    final toneSize = toneTileSize(tone);
    await ensureToneTextureLoaded(tone, size: toneSize);
    if (!mounted) {
      _finishTileUndo();
      return;
    }
    final texture = generateBuiltInToneTexture(tone, size: toneSize);
    final c = bs.currentColor;
    final color = ui.Color.fromARGB(
      (c.a * 255).round().clamp(0, 255),
      (c.r * 255).round().clamp(0, 255),
      (c.g * 255).round().clamp(0, 255),
      (c.b * 255).round().clamp(0, 255),
    );
    final densePoints = _densifyPath(
      pathPoints,
      closeLoop,
      math.max(1.0, brushSize / 3),
    );
    // 低スペック端末でのUIスレッドブロックを避けるため、フルキャンバスの
    // 描画処理はバックグラウンドisolateで実行する。
    final result = await compute(runToneStrokeInIsolate, (
      erase: false,
      points: densePoints,
      brushSize: brushSize,
      color: color,
      canvasData: canvasData,
      canvasWidth: w,
      canvasHeight: h,
      toneTexture: texture,
      toneWidth: toneSize,
      toneHeight: toneSize,
      opacity: brushOpacity,
    ));
    if (!mounted) return;
    _tileManager.replaceLayerPixels(key, result);
    _scheduleComposite();
    _finishTileUndo();
  }

  /// パス（[points]、[closeLoop]なら終点→始点も繋ぐ）を[spacing]間隔で
  /// 補間した密な点列に変換する（トーンストロークは点ごとにスタンプするため、
  /// 図形の頂点間を塗りつぶさずに済むよう補間が必要）。
  List<ui.Offset> _densifyPath(
    List<Offset> points,
    bool closeLoop,
    double spacing,
  ) {
    if (points.isEmpty) return const [];
    final segments = <Offset>[...points];
    if (closeLoop) segments.add(points.first);
    final result = <ui.Offset>[ui.Offset(points.first.dx, points.first.dy)];
    for (int i = 0; i < segments.length - 1; i++) {
      final from = segments[i];
      final to = segments[i + 1];
      final dist = (to - from).distance;
      final steps = math.max(1, (dist / spacing).ceil());
      for (int s = 1; s <= steps; s++) {
        final t = s / steps;
        result.add(
          ui.Offset(
            from.dx + (to.dx - from.dx) * t,
            from.dy + (to.dy - from.dy) * t,
          ),
        );
      }
    }
    return result;
  }

  // ─── 移動ツール ───────────────────────────────────────────────────────

  void _commitMove() {
    final start = _moveStart;
    final delta = _moveDelta;
    setState(() {
      _moveStart = null;
      _moveDelta = Offset.zero;
    });
    if (start == null) return;
    if (delta.dx.abs() < 0.5 && delta.dy.abs() < 0.5) return;
    final target = _commitTarget(paints: false);
    _queueArtworkCommit(
      target,
      () => target.tiles.transformedLayerPixels(
        target.key,
        TileManager.translationMatrix(delta.dx, delta.dy),
      ),
    );
  }

  // ─── 選択範囲の変形行列 ───────────────────────────────────────────────

  /// 移動・拡大縮小・回転の行列を計算する。
  static Matrix4 _computeTransformMatrix(
    _TransformMode mode,
    Offset start,
    Offset current,
    Offset center,
  ) {
    switch (mode) {
      case _TransformMode.translate:
        final d = current - start;
        return Matrix4.translationValues(d.dx, d.dy, 0);
      case _TransformMode.scale:
        final startDist = (start - center).distance;
        final curDist = (current - center).distance;
        final s = startDist > 1 ? (curDist / startDist).clamp(0.1, 10.0) : 1.0;
        return Matrix4.translationValues(center.dx, center.dy, 0) *
            Matrix4.diagonal3Values(s, s, 1) *
            Matrix4.translationValues(-center.dx, -center.dy, 0);
      case _TransformMode.rotate:
        final a0 = math.atan2(start.dy - center.dy, start.dx - center.dx);
        final a1 = math.atan2(current.dy - center.dy, current.dx - center.dx);
        return Matrix4.translationValues(center.dx, center.dy, 0) *
            Matrix4.rotationZ(a1 - a0) *
            Matrix4.translationValues(-center.dx, -center.dy, 0);
    }
  }

  // ─── レイヤー全体の自由変形・メッシュ変形（新機能） ────────────────────
  // 範囲選択せずに現在レイヤー全体を対象にする点は変形ツールと同じだが、
  // 4隅（自由変形）または格子状に分割した各点（メッシュ変形）を個別に
  // ドラッグでき、台形・平行四辺形・波打つような自由な歪みを付けられる。
  // 分割数・回転・拡大縮小はcanvas_screen.dart側のコントロールパネルから、
  // プロパティの変化・トークンの増加としてdidUpdateWidget経由で伝わる。

  /// メッシュ変形ツールへ切り替わった直後：現在レイヤーの合成画像を
  /// ワープ元として取得し、既定の分割数（widget.meshDensity）で規則格子を
  /// 初期状態として設定する。
  Future<ui.Image> _decodeMeshPixels(Uint8List pixels, int w, int h) {
    final image = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      w,
      h,
      ui.PixelFormat.rgba8888,
      image.complete,
    );
    return image.future;
  }

  Future<void> _beginMeshTransform() async {
    final generation = ++_meshGeneration;
    final key = _tileKeyFor(_layerId);
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final canvasBounds = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final selected = _selectionMask;
    final bounds = selected == null
        ? canvasBounds
        : _selectionMaskBounds()?.intersect(canvasBounds);
    if (bounds == null ||
        bounds.isEmpty ||
        (widget.meshSelectionOnly && selected == null)) {
      return;
    }
    final raster = selected == null
        ? null
        : SelectionTransformRaster(
            tiles: _tileManager,
            layerKey: key,
            mask: selected,
            bounds: bounds,
          );
    final images = raster == null
        ? [await _tileManager.compositeLayerToImage(key)]
        : await Future.wait([
            _decodeMeshPixels(raster.selected, w, h),
            _decodeMeshPixels(raster.base, w, h),
          ]);
    if (!mounted ||
        generation != _meshGeneration ||
        widget.currentTool != DrawingTool.meshTransform) {
      for (final image in images) {
        image.dispose();
      }
      return;
    }
    final rows = widget.meshDensity.clamp(1, 10);
    setState(() {
      meshRows = rows;
      meshCols = rows;
      meshSourceImage = images.first;
      _meshBaseImage = images.length > 1 ? images[1] : null;
      _meshSourceBounds = bounds;
      _meshSelectionMask = selected;
      meshControlPoints = MeshWarpEngine.regularGrid(rows, rows, bounds);
      _meshPointerToIndex.clear();
    });
  }

  /// Changing the density starts again from the original source rectangle.
  void _applyMeshDensity(int density) {
    final bounds = _meshSourceBounds;
    if (bounds == null) return;
    final rows = density.clamp(1, 10);
    setState(() {
      meshRows = rows;
      meshCols = rows;
      meshControlPoints = MeshWarpEngine.regularGrid(rows, rows, bounds);
      _meshPointerToIndex.clear();
    });
  }

  Offset _meshCentroid(List<Offset> points) {
    var sum = Offset.zero;
    for (final p in points) {
      sum += p;
    }
    return sum / points.length.toDouble();
  }

  /// 回転スライダーの値がdeltaDeg（度）分変化した：現在の全格子点を、
  /// それらの重心を中心にdeltaDeg分だけ追加で回転する（スライダー自体は
  /// 絶対値を持つが、格子点側は直前の適用分からの差分だけを毎回加える
  /// ため、個別ドラッグ操作と自然に共存できる）。
  void _applyMeshRotateDelta(double deltaDeg) {
    final points = meshControlPoints;
    if (points == null || deltaDeg == 0) return;
    final center = _meshCentroid(points);
    final rad = deltaDeg * math.pi / 180;
    final cosA = math.cos(rad);
    final sinA = math.sin(rad);
    final rotated = points.map((p) {
      final d = p - center;
      return Offset(d.dx * cosA - d.dy * sinA, d.dx * sinA + d.dy * cosA) +
          center;
    }).toList();
    setState(() => meshControlPoints = rotated);
  }

  /// 拡大縮小スライダーの値がratio倍変化した：現在の全格子点を、それらの
  /// 重心を中心にratio倍だけ追加で拡大縮小する（回転と同様、直前の適用分
  /// からの差分＝比率のみを加える）。
  void _applyMeshScaleDelta(double ratio) {
    final points = meshControlPoints;
    if (points == null || ratio == 0 || !ratio.isFinite) return;
    final center = _meshCentroid(points);
    final scaled = points.map((p) => center + (p - center) * ratio).toList();
    setState(() => meshControlPoints = scaled);
  }

  /// タップ・ドラッグ開始位置(canvasPos)に最も近い格子点を探す（現在の
  /// キャンバス表示倍率に関わらず一定の見た目のヒット半径になるよう、
  /// _meshHandleHitRadius（画面px相当）を表示倍率で割ってキャンバス
  /// ピクセル空間の半径へ変換する）。
  int? _hitTestMeshPoint(Offset canvasPos) {
    final points = meshControlPoints;
    if (points == null) return null;
    final scale = canvasViewScaleOf(_transformController.value);
    final radius = _meshHandleHitRadius / (scale > 0 ? scale : 1);
    int? best;
    double bestDist = radius;
    for (int i = 0; i < points.length; i++) {
      final d = (points[i] - canvasPos).distance;
      if (d <= bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }

  /// 確定（コントロールパネルの「適用」ボタン）：ワープ後の画像をラスタライズ
  /// してレイヤーのタイルへ書き戻し、Undo履歴へ登録する。選択範囲の中を
  /// 変形していたときは、選択範囲も同じ形に変形して残す（所有者の依頼、
  /// 2026-12-06「変形適用しても選択範囲は消えずに保持しておいて下さい」。
  /// 2026-12-02の「適用したら選択を解除」を改めた）。
  Future<void> _commitMeshTransform() => _putMeshTransformDown();

  Future<void> _putMeshTransformDown() async {
    final points = meshControlPoints;
    final source = meshSourceImage;
    if (points == null ||
        source == null ||
        _meshCommitInFlight ||
        _tileManager.isRecordingUndo ||
        _refuseLockedLayer(null)) {
      return;
    }
    final rows = meshRows;
    final cols = meshCols;
    final bounds = _meshSourceBounds;
    final mask = _meshSelectionMask;
    final key = _tileKeyFor(_layerId);
    final tiles = _tileManager;
    final w = tiles.canvasWidth;
    final h = tiles.canvasHeight;
    final copy = source.clone();
    final base = _meshBaseImage?.clone();
    _meshCommitInFlight = true;

    Future<Uint8List?> render(ui.Image image, {ui.Image? background}) async {
      final warped = await MeshWarpEngine.warp(
        image: image,
        rows: rows,
        cols: cols,
        controlPoints: points,
        outputWidth: w,
        outputHeight: h,
        sourceBounds: bounds,
        base: background,
      );
      try {
        final bytes = await warped.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        return bytes?.buffer.asUint8List();
      } finally {
        warped.dispose();
      }
    }

    // The selection is bent the same way as its pixels, so it stays over
    // them once the transform is applied.
    ui.Image? maskImage;
    try {
      if (mask != null) {
        final rgba = Uint8List(w * h * 4);
        for (var i = 0; i < mask.length; i++) {
          if (mask[i] != 0) rgba[i * 4 + 3] = 255;
        }
        maskImage = await _decodeMeshPixels(rgba, w, h);
      }
      final pixels = await render(copy, background: base);
      final maskPixels = maskImage == null ? null : await render(maskImage);
      if (!mounted ||
          pixels == null ||
          !identical(tiles, _tileManager) ||
          !identical(mask, _selectionMask) ||
          key != _tileKeyFor(_layerId) ||
          _tileManager.isRecordingUndo ||
          _refuseLockedLayer(null)) {
        return;
      }
      Uint8List? movedMask;
      if (mask != null && maskPixels != null) {
        final moved = Uint8List(w * h);
        var any = false;
        for (var i = 0; i < moved.length; i++) {
          if (maskPixels[i * 4 + 3] >= 128) {
            moved[i] = 255;
            any = true;
          }
        }
        if (any) movedMask = moved;
      }
      // The warped pixels go where they were warped to, past the selection
      // they were picked up in too.
      final target = _commitTarget(paints: false);
      _beginTileUndo(
        target: (
          tiles: target.tiles,
          key: target.key,
          frame: target.frame,
          selection: null,
          locksOpacity: false,
        ),
      );
      tiles.replaceLayerPixels(key, pixels);
      if (mask == null || movedMask == null) {
        _finishTileUndo();
      } else {
        final before = mask;
        final after = movedMask;
        _finishTileUndo(
          // Undo and Redo bring the selection back with the pixels, while
          // the selection is still the one they left.
          wrap: (tileAction) => app_undo.ProjectEditUndoAction(
            tileAction.description,
            () {
              tileAction.undo();
              _restoreSelectionIfShowing(after, before);
            },
            () {
              tileAction.redo();
              _restoreSelectionIfShowing(before, after);
            },
            undoFrame: tileAction.frameForHistory(redo: false),
            redoFrame: tileAction.frameForHistory(redo: true),
          ),
        );
        _resetSelectionTransform();
        _showSelectionMask(after, w, h);
      }
      _scheduleComposite();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
    } finally {
      copy.dispose();
      base?.dispose();
      maskImage?.dispose();
      _meshCommitInFlight = false;
      if (mounted) _cancelMeshTransform();
    }
  }

  /// Shows [mask] as the selection if [shown] is still the selection on the
  /// canvas (it has not been made again or cleared since).
  void _restoreSelectionIfShowing(Uint8List shown, Uint8List mask) {
    if (!mounted || !identical(_selectionMask, shown)) return;
    _resetSelectionTransform();
    _showSelectionMask(
      mask,
      _tileManager.canvasWidth,
      _tileManager.canvasHeight,
    );
  }

  void _cancelMeshTransform() {
    if (_meshCommitInFlight) return;
    _meshGeneration++;
    if (meshSourceImage == null) return;
    setState(() {
      meshControlPoints = null;
      meshSourceImage?.dispose();
      meshSourceImage = null;
      _meshBaseImage?.dispose();
      _meshBaseImage = null;
      _meshSourceBounds = null;
      _meshSelectionMask = null;
      _meshPointerToIndex.clear();
    });
  }

  // ─── 選択ツールの移動・回転・拡大縮小 ─────────────────
  // 選択範囲がある状態で選択ツールを使うと、選択範囲の中をタップ＝移動、
  // 右下ハンドル＝拡大縮小、上部ハンドル＝回転として操作できる（変形ツール
  // と同じ操作感）。ドラッグ中は選択範囲の中身を切り取った「浮動画像」を
  // プレビュー表示し、指を離すと動かした先へ貼る。選択範囲も中身と一緒に
  // 動く（元の選択範囲の外へ動かしても切れない）。

  /// 現在の選択マスクのバウンディングボックス（キャンバスピクセル座標）。
  /// A selection moved wholly past the edge of the canvas has no pixels on
  /// it; its box is then where the moved pixels went, so the handles can
  /// still bring them back.
  Rect? _selectionMaskBounds() {
    final bounds = _selectionClip?.getBounds();
    if (bounds != null && !bounds.isEmpty) return bounds;
    final raster = _selectionRaster;
    if (raster == null || _selectionMask == null) return null;
    final moved = MatrixUtils.transformRect(_selectionMatrix, raster.bounds);
    return moved.isEmpty ? null : moved;
  }

  bool _selectionMaskContains(Offset canvasPos) {
    final mask = _selectionMask;
    if (mask == null) return false;
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final x = canvasPos.dx.floor();
    final y = canvasPos.dy.floor();
    if (x < 0 || x >= w || y < 0 || y >= h) return false;
    return mask[y * w + x] != 0;
  }

  /// いま画面に出ているキャンバス1pxが画面何pxにあたるか
  /// （＝描画エリアの拡大率。ピンチズームぶんも含む）。
  double get _canvasToScreenScale {
    final size = context.size;
    final canvasW = canvasPixelSizeOf(widget.project).width;
    if (size == null || size.width <= 0 || canvasW <= 0) return 1.0;
    final rect = _paperRect(size);
    if (rect.width <= 0) return 1.0;
    final zoom = canvasViewScaleOf(_transformController.value);
    return (rect.width / canvasW) * (zoom > 0 ? zoom : 1.0);
  }

  /// 選択範囲がある間、常時描くハンドルの半径（キャンバスpx）。
  /// 位置の計算と当たり判定の両方でこの同じ値を使う。
  double get _selectionHandleHitRadius =>
      selectionHandleRadiusFor(_canvasToScreenScale);

  /// 指が届く範囲をキャンバスpxで表した矩形。_CanvasPainter側と同じ計算元
  /// （canvasDrawingRectFor＋いまのズーム・パン）を使い、当たり判定と
  /// 描画位置を一致させる。
  Rect? get _reachableCanvasRect {
    final size = context.size;
    if (size == null || size.width <= 0 || size.height <= 0) return null;
    final rect = _paperRect(size);
    if (rect.width <= 0 || rect.height <= 0) return null;
    return reachableCanvasRectFor(
      visibleWidgetRectFor(size, _shownView(size)),
      rect,
      widget.project,
    );
  }

  /// [canvasPos]が選択範囲のハンドル／内側に該当すれば、掴んだ場所に応じた
  /// モードで変形操作を開始してtrueを返す。該当しなければfalse（＝新規選択へ）。
  ///
  /// モードはボタンではなく**掴んだ場所**で決まる。四隅＝拡大縮小、中央の
  /// 十字矢印＝移動、右上のカーブ矢印＝回転。以前は「掴む前はハンドルが
  /// 描かれない」ために何ができるか分からなかったが、いまは選択範囲がある間
  /// 常にハンドルを描いているので、見たまま掴めばよい。
  bool _beginSelectionTransformIfHit(Offset canvasPos) {
    final bounds = _selectionMaskBounds();
    if (bounds == null) return false;
    final mode = _selectionTransformHitAt(canvasPos);
    if (mode == null) return false;
    _beginSelectionTransform(canvasPos, mode, bounds);
    return true;
  }

  /// 選択範囲の中・ハンドルを押したら、その変形の種類（当たらなければnull）。
  _TransformMode? _selectionTransformHitAt(Offset canvasPos) {
    final bounds = _selectionMaskBounds();
    if (bounds == null) return null;
    return _transformHitAt(canvasPos, bounds, _selectionMaskContains);
  }

  /// [bounds]（選択範囲・読み込んだ画像の外接矩形）のハンドル、または
  /// [inside]が真の所を押したら、その変形の種類（当たらなければnull）。
  _TransformMode? _transformHitAt(
    Offset canvasPos,
    Rect bounds,
    bool Function(Offset) inside,
  ) {
    final r = _selectionHandleHitRadius;
    final rotateR = selectionRotateHandleRadiusFor(_canvasToScreenScale);
    final reachable = _reachableCanvasRect;
    _TransformMode mode;
    if ((canvasPos -
                selectionRotateHandleOf(
                  bounds,
                  r,
                  rotateRadius: rotateR,
                  reachable: reachable,
                ))
            .distance <
        rotateR) {
      mode = _TransformMode.rotate;
    } else if (selectionScaleHandlesOf(
      bounds,
    ).any((c) => (canvasPos - c).distance < r)) {
      mode = _TransformMode.scale;
    } else if ((canvasPos - bounds.center).distance < r || inside(canvasPos)) {
      mode = _TransformMode.translate;
    } else {
      return null;
    }
    return mode;
  }

  // ─── 読み込んだ画像の配置 ─────────────────────────────────────────────

  /// 画像をつかんでいる指と、つかんだ時の位置・変形の種類・画像の置き方。
  int? _placementPointer;
  _TransformMode? _placementMode;
  Offset? _placementStart;
  Offset? _placementCenter;
  Matrix4? _placementStartMatrix;

  /// 置いている画像の上・ハンドルを押した：選択範囲と同じく、掴んだ場所で
  /// 移動・拡大縮小・回転を始める（ほかの所では何もしない）。
  void _beginPlacementDrag(
    ImagePlacement placement,
    Offset canvasPos,
    int pointer,
  ) {
    if (placement.applying) return;
    final bounds = placement.bounds;
    final mode = _transformHitAt(canvasPos, bounds, placement.contains);
    if (mode == null) return;
    _placementPointer = pointer;
    _placementMode = mode;
    _placementStart = canvasPos;
    _placementCenter = bounds.center;
    _placementStartMatrix = placement.matrix.clone();
  }

  void _dragPlacement(Offset canvasPos) {
    final placement = widget.imagePlacement;
    final mode = _placementMode;
    final start = _placementStart;
    final center = _placementCenter;
    final startMatrix = _placementStartMatrix;
    if (placement == null ||
        mode == null ||
        start == null ||
        center == null ||
        startMatrix == null) {
      return;
    }
    placement.moveTo(
      _computeTransformMatrix(mode, start, canvasPos, center) * startMatrix,
    );
  }

  void _clearPlacementDrag() {
    _placementPointer = null;
    _placementMode = null;
    _placementStart = null;
    _placementCenter = null;
    _placementStartMatrix = null;
  }

  /// テキストツールの指が動いた：つかんだ文字があり、少し（タッチの遊び）
  /// 以上動いたら移動として、枠を指に合わせて動かす。
  void _dragText(PointerEvent event) {
    final down = _textDownCanvas;
    final downLocal = _textDownLocal;
    if (down == null || downLocal == null || _textGrabbed == null) return;
    if (_textDragDelta == null &&
        (event.localPosition - downLocal).distance <= kTouchSlop) {
      return;
    }
    setState(
      () => _textDragDelta = _canvasPosition(event.localPosition) - down,
    );
  }

  /// テキストツールの指を離した：動かしていなければ押した位置を親へ渡し
  /// （編集・新しい文字）、つかんで動かしていればその分だけ文字を動かす。
  void _finishText() {
    final down = _textDownCanvas;
    final delta = _textDragDelta;
    _clearTextGesture();
    if (down == null) return;
    if (delta != null) {
      if (delta != Offset.zero) widget.onMoveText?.call(down, delta);
      return;
    }
    widget.onTapForText?.call(down);
  }

  void _clearTextGesture() {
    final dragging = _textDragDelta != null;
    _textPointer = null;
    _textDownCanvas = null;
    _textDownLocal = null;
    _textGrabbed = null;
    _textDragDelta = null;
    if (dragging && mounted) setState(() {});
  }

  /// OSが指を取り上げた（システムのジェスチャー・手のひらと判定された等、
  /// PointerCancel）。その指で描いていたものは丸ごと取りやめ、途中までを
  /// 残さない（残すと次の操作の記録に混ざって取り消せなくなる）。選択範囲の
  /// 変形・メッシュ変形は確定の操作が別にあるのでここでは触らない。
  void _cancelToolPointer(int pointer) {
    if (pointer == _anchorPointer || pointer == _anchorAddPointer) {
      // A second finger (zoom/pan/rotate) or the OS took the pointer:
      // the point stays where the drag had brought it, as one edit, and
      // no delete is asked for.
      _abandonAnchorEdit(widget.autoLineartEditor);
      return;
    }
    if (pointer == _selectionPaintPointer) {
      _abandonSelectionPaint();
      return;
    }
    if (pointer == _placementPointer) {
      // 2本目の指（拡大・移動）やOSの取り上げ：画像はつかむ前の所へ戻す。
      final start = _placementStartMatrix;
      if (start != null) widget.imagePlacement?.moveTo(start);
      _clearPlacementDrag();
      return;
    }
    if (pointer == _textPointer) {
      // 2本目の指（拡大・移動）やOSの取り上げ：文字は動かさず、何も開かない。
      _clearTextGesture();
      return;
    }
    if (pointer == _bucketGesture?.pointer) {
      _cancelBucket();
      return;
    }
    if (pointer == _strokePointer) {
      _strokePointer = null;
      _pendingStamps.clear();
      _queuedStampEstMs = 0;
      _drawingEngine.endStroke(cancel: true);
      _predictionTimer?.cancel();
      _tipPoint = null;
      _tipPreviousPoint = null;
      _lastMoveMs = null;
      if (_liveTiles.hasTip) {
        _liveTiles.tipSegments.clear();
        _liveTiles.predicted = null;
        _liveTiles.changed();
      }
      if (_undoRecordingLayerKey != null) _cancelTileUndoAndRestore();
      return;
    }
    if (_isSelectionTool && _selectionTransformActive) {
      // 選択範囲を動かしている途中に2本目の指（拡大・移動）が来た：動かす前に
      // 戻す（OSが指を取り上げたときと同じ）。以前は何もせず、動かした見た目
      // のまま書かれずに残り、次に押すと消えた・元へ跳ね戻った。
      setState(_endSelectionGesture);
      return;
    }
    switch (widget.currentTool) {
      case DrawingTool.finger || DrawingTool.blur || DrawingTool.mosaic:
        _warpGeneration++;
        _warpStroke = null;
        _warpLastPos = null;
        if (_undoRecordingLayerKey != null) _cancelTileUndoAndRestore();
      case DrawingTool.shape:
        setState(() {
          _shapeStart = null;
          _shapeEnd = null;
        });
      case DrawingTool.move:
        setState(() {
          _endSelectionGesture();
          _moveStart = null;
          _moveDelta = Offset.zero;
        });
      case DrawingTool.selectRect:
        if (!_selectionTransformActive) {
          setState(() {
            _selectionStart = null;
            _selectionEnd = null;
          });
        }
      case DrawingTool.selectLasso || DrawingTool.lasso:
        if (!_selectionTransformActive) {
          _lassoGeneration++;
          setState(() => _lassoPoints = []);
        }
      case DrawingTool.pen:
        _cancelSubToolStroke();
      default:
        break;
    }
  }

  /// 今のレイヤーがロック中なら、描かずに知らせて真を返す。[event]は
  /// 断った押下（その指の以後の動き・離すもツールへ渡さない。渡すとペンは
  /// 動きだけで線を描き始め、ぼかしは動いた所をぼかしてしまう）。
  bool _refuseLockedLayer(PointerEvent? event) {
    final project = widget.project;
    if (project == null) return false;
    final layers = _projects.layersOf(
      project.id,
      widget.sceneId,
      widget.currentFrame,
    );
    final layer = layers.where((l) => l.id == _layerId).firstOrNull;
    if (layer == null ||
        layer.type == LayerType.folder ||
        layer.type == LayerType.nullObject) {
      if (event != null) _toolHandledPointers.remove(event.pointer);
      return true;
    }
    final material = isTimelineMaterialLayerType(layer.type);
    final text = layer.type == LayerType.text;
    if (!layer.isLocked && !material && !text) return false;
    return _refuseWith(
      material
          ? _LayerRefusal.material
          : text
          ? _LayerRefusal.text
          : _LayerRefusal.locked,
      event,
    );
  }

  /// Refuses the press [event] (null for a slider) for [kind]: the tool does
  /// nothing and the notice for [kind] is shown (for a finger, once it is
  /// known to be a one-finger touch). Always true.
  bool _refuseWith(_LayerRefusal kind, PointerEvent? event) {
    _lockedNoticeKind = kind;
    if (event != null) {
      _toolHandledPointers.remove(event.pointer);
      // 右クリック等、描くボタン以外のマウスの押下は描く操作ではない。
      if (event.kind == PointerDeviceKind.mouse &&
          event.buttons & kPrimaryMouseButton == 0) {
        return true;
      }
      // 指は、1本のまま動く・離れるまで知らせない（2本指の操作の1本目かも
      // しれない。拡大のたびに知らせると、ほかの知らせまで閉じてしまう）。
      if (event.kind == PointerDeviceKind.touch) {
        if (_activeTouchPositions.length < 2) {
          _lockedNoticePointer = event.pointer;
          _lockedNoticeDownPosition = event.localPosition;
        }
        return true;
      }
    }
    _notifyLockedLayer();
    return true;
  }

  /// 断った指を1本の指の描く操作と決めて、描けない知らせを出す。
  void _notifyLockedLayerForTouch() {
    _lockedNoticePointer = null;
    _lockedNoticeDownPosition = null;
    _notifyLockedLayer();
  }

  void _notifyLockedLayer() {
    final notify = switch (_lockedNoticeKind) {
      _LayerRefusal.locked => widget.onLockedLayerEdit,
      _LayerRefusal.material => widget.onMaterialLayerEdit,
      _LayerRefusal.text => widget.onTextLayerEdit,
      _LayerRefusal.selectionLayer => widget.onSelectionLayerEdit,
    };
    if (notify == null) return;
    // スライダーの変形はビルド中（didUpdateWidget）に来る。そこから親の
    // SnackBarを出すと例外になるので、フレームの後へ回す。
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) notify();
      });
    } else {
      notify();
    }
  }

  /// The drag so far, from where the selection was last put down: the
  /// selection overlay is drawn moved by it while the pixels are dragged.
  Matrix4? get _selectionOverlayFollow {
    final live = _selectionTransformLive;
    if (!_showSelectionPreview || live == null) return null;
    final inverse = Matrix4.copy(_selectionMatrix);
    if (inverse.invert() == 0) return null;
    return live * inverse;
  }

  bool get _showSelectionPreview =>
      _selectionTransformActive &&
      _selectionBasePreview != null &&
      _floatingSelectionImage != null;

  void _resetSelectionTransform() {
    _selectionRaster = null;
    _selectionMatrix = Matrix4.identity();
    _selectionSession = Object();
    _selectionActions.clear();
    _endSelectionGesture();
    _selectionBasePreview?.dispose();
    _selectionBasePreview = null;
    _floatingSelectionImage?.dispose();
    _floatingSelectionImage = null;
  }

  void _endSelectionGesture() {
    _selectionTransformActive = false;
    _selectionTransformStart = null;
    _selectionTransformCenter = null;
    _selectionTransformBounds = null;
    _selectionTransformLive = null;
  }

  void _beginSelectionTransform(
    Offset canvasPos,
    _TransformMode mode,
    Rect bounds,
  ) {
    final mask = _selectionMask;
    if (mask == null || _tileManager.isRecordingUndo) return;
    if (_selectionRaster == null) {
      final raster = SelectionTransformRaster(
        tiles: _tileManager,
        layerKey: _tileKeyFor(_layerId),
        mask: mask,
        bounds: bounds,
      );
      _selectionRaster = raster;
      void decode(Uint8List pixels, {required bool isBase}) {
        ui.decodeImageFromPixels(
          pixels,
          raster.width,
          raster.height,
          ui.PixelFormat.rgba8888,
          (image) {
            if (!mounted || !identical(_selectionRaster, raster)) {
              image.dispose();
              return;
            }
            setState(() {
              if (isBase) {
                _selectionBasePreview = image;
              } else {
                _floatingSelectionImage = image;
              }
            });
          },
        );
      }

      decode(raster.base, isBase: true);
      decode(raster.selected, isBase: false);
    }
    setState(() {
      _selectionTransformActive = true;
      _selectionTransformMode = mode;
      _selectionTransformStart = canvasPos;
      _selectionTransformCenter = bounds.center;
      _selectionTransformBounds = bounds;
      _selectionTransformLive = _selectionMatrix;
    });
  }

  void _applySliderTransform(SelectionTransformValues values) {
    final bounds = _selectionMaskBounds();
    if (bounds == null) return;
    final scale = values.scale <= 0 ? 1.0 : values.scale;
    if (!_selectionTransformActive) {
      if (values.moveX == 0 &&
          values.moveY == 0 &&
          values.rotateDeg == 0 &&
          scale == 1) {
        return;
      }
      if (widget.editsSelection) {
        _refuseWith(_LayerRefusal.selectionLayer, null);
        return;
      }
      if (_refuseLockedLayer(null)) return;
      _beginSelectionTransform(bounds.center, _TransformMode.translate, bounds);
      if (!_selectionTransformActive) return;
    }
    final center = bounds.center;
    final delta =
        Matrix4.translationValues(values.moveX, values.moveY, 0) *
        Matrix4.translationValues(center.dx, center.dy, 0) *
        Matrix4.rotationZ(values.rotateDeg * math.pi / 180) *
        Matrix4.diagonal3Values(scale, scale, 1) *
        Matrix4.translationValues(-center.dx, -center.dy, 0);
    _previewSelectionDelta(delta);
  }

  void _previewSelectionDelta(Matrix4 delta) {
    final raster = _selectionRaster;
    if (raster == null) return;
    final matrix = delta * _selectionMatrix;
    setState(() {
      _selectionTransformLive = matrix;
      _selectionTransformBounds = MatrixUtils.transformRect(
        matrix,
        raster.bounds,
      );
    });
  }

  void _updateSelectionTransform(Offset canvasPos) {
    final start = _selectionTransformStart;
    final center = _selectionTransformCenter;
    if (start == null || center == null) return;
    _previewSelectionDelta(
      _computeTransformMatrix(
        _selectionTransformMode,
        start,
        canvasPos,
        center,
      ),
    );
  }

  void _writeSelectionPixels(VoidCallback write) {
    _writingSelectionPixels = true;
    try {
      write();
    } finally {
      _writingSelectionPixels = false;
    }
  }

  void _commitSelectionTransform() {
    final raster = _selectionRaster;
    final next = _selectionTransformLive;
    setState(_endSelectionGesture);
    final previousMask = _selectionMask;
    if (raster == null ||
        next == null ||
        next == _selectionMatrix ||
        previousMask == null) {
      return;
    }
    final previous = _selectionMatrix;
    final session = _selectionSession;
    final data = raster.render(next);
    final nextMask = data.mask;
    final layerKey = _tileKeyFor(_layerId);
    final w = raster.width;
    final h = raster.height;
    // The moved pixels land where they were taken, not only inside the
    // selection they were picked up in (that cut off whatever left it).
    final target = _commitTarget(paints: false);
    _beginTileUndo(
      target: (
        tiles: target.tiles,
        key: target.key,
        frame: target.frame,
        selection: null,
        locksOpacity: false,
      ),
    );
    _writeSelectionPixels(() {
      _tileManager.replaceLayerPixels(layerKey, data.pixels);
      _selectionMatrix = next;
      _showSelectionMask(nextMask, w, h);
      _finishTileUndo(
        wrap: (tiles) {
          void restore(
            Matrix4 matrix,
            Uint8List mask,
            Uint8List shownBefore,
            VoidCallback apply,
          ) {
            if (!mounted) {
              apply();
              return;
            }
            if (!identical(session, _selectionSession)) {
              // 変形を確定した後（変形適用・ツールの切り替え）：絵を戻し、
              // 選択範囲がその後変わっていなければ、選択範囲も一緒に戻す。
              apply();
              if (identical(_selectionMask, shownBefore)) {
                _resetSelectionTransform();
                _showSelectionMask(mask, w, h);
              }
              return;
            }
            _writeSelectionPixels(apply);
            _selectionMatrix = matrix;
            _showSelectionMask(mask, w, h);
          }

          final action = app_undo.ProjectEditUndoAction(
            tiles.description,
            () => restore(previous, previousMask, nextMask, tiles.undo),
            () => restore(next, nextMask, previousMask, tiles.redo),
            undoFrame: tiles.frameForHistory(redo: false),
            redoFrame: tiles.frameForHistory(redo: true),
          );
          _selectionActions.add(action);
          return action;
        },
      );
    });
    _scheduleComposite();
  }

  void _cancelSelectionTransforms() {
    final raster = _selectionRaster;
    if (raster == null) return;
    if (!_selectionMatrix.isIdentity()) {
      // The layer as it was when the pixels were picked up (they may have
      // been moved out of the selection, so the whole layer is written).
      final pixels = raster.render(Matrix4.identity()).pixels;
      _writeSelectionPixels(() {
        _tileManager.replaceLayerPixels(_tileKeyFor(_layerId), pixels);
        _selectionMatrix = Matrix4.identity();
        _showSelectionMask(raster.mask, raster.width, raster.height);
      });
      final project = widget.project;
      if (project != null) _projects.refreshDrawingHistory(project.id);
      _scheduleComposite();
    }
    context.read<app_undo.UndoManager>().discardActions(
      _selectionActions,
      projectId: widget.project?.id,
    );
  }

  // ─── バケツ連続塗り ───────────────────────────────────────────────────

  /// バケツ塗りの参照用に、表示中の全レイヤーを不透明度・ブレンドモード・
  /// クリッピングを反映して合成する（バケツは表示中の全レイヤーの線を参照）。
  /// [paper]（不透明な紙の色）を渡すと、紙を一番下に敷いて合成する
  /// （合成モードの見え方も画面と同じになる。スポイト用）。
  Future<Uint8List> _flattenVisibleLayers({int? paper}) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final project = widget.project;
    if (project == null) return Uint8List(w * h * 4);
    // What the canvas shows: in the scene's 重なり順.
    final layers = context.read<ProjectService>().displayLayersOf(
      project.id,
      widget.sceneId,
      widget.currentFrame,
    );
    // 見えている位置で（キーフレームで動かしたレイヤーの線もそこで止める）。
    final keyframes = context.read<ProjectService>().frameKeyframes(
      project.id,
      widget.sceneId,
      widget.currentFrame,
    );
    final image = await LayerCompositor.composite(
      _tileManager,
      layers,
      (l) => _tileKeyFor(l.id),
      w,
      h,
      keyframeOf: keyframes.keyframeOf,
      groupKeyframeOf: keyframes.groupKeyframeOf,
      transformOf: keyframes.transformOf,
      meshOf: keyframes.meshOf,
      paperColor: paper,
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return byteData?.buffer.asUint8List() ?? Uint8List(w * h * 4);
  }

  /// Each visible layer drawn on its own, as it shows on the canvas (its
  /// place, opacity and folder), cut down to where it has paint; layers with
  /// nothing painted are left out.
  Future<List<BucketLayerPixels>> _visibleLayerPixels() async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final project = widget.project;
    if (project == null) return const [];
    final projects = context.read<ProjectService>();
    final layers = projects.displayLayersOf(
      project.id,
      widget.sceneId,
      widget.currentFrame,
    );
    final keyframes = projects.frameKeyframes(
      project.id,
      widget.sceneId,
      widget.currentFrame,
    );
    final out = <BucketLayerPixels>[];
    for (final layer in layers) {
      if (!layer.isVisible || !pixelLayerTypes.contains(layer.type)) continue;
      final image = await LayerCompositor.composite(
        _tileManager,
        layers,
        (l) => _tileKeyFor(l.id),
        w,
        h,
        shouldRender: (l, _) => l.id == layer.id,
        keyframeOf: keyframes.keyframeOf,
        groupKeyframeOf: keyframes.groupKeyframeOf,
        transformOf: keyframes.transformOf,
        meshOf: keyframes.meshOf,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (bytes == null) continue;
      final painted = BucketLayerPixels.crop(bytes.buffer.asUint8List(), w, h);
      if (painted != null) out.add(painted);
    }
    return out;
  }

  _BucketGesture? _bucketGesture;

  Future<void> _handleBucketDown(int pointer, Offset canvasPos) async {
    if (_bucketGesture != null || _tileManager.isRecordingUndo) return;
    _syncBrushAndColor();
    final gesture = _bucketGesture = _BucketGesture(pointer, canvasPos);
    _beginTileUndo();
    try {
      final buffer = await _flattenVisibleLayers();
      if (!mounted || _bucketGesture != gesture) return;
      final toneService = context.read<ToneService>();
      final tone = toneService.bucketUseTone
          ? (toneService.lastBucketTone ?? toneService.currentTone)
          : null;
      if (tone != null) await ensureToneTextureLoaded(tone);
      if (!mounted || _bucketGesture != gesture) return;

      // 途切れた線をつなぐ所は、レイヤーごとにそのレイヤーの絵だけで求める
      // （別のレイヤーの線どうしはつながない）。最初に押した所の色について
      // 裏で求めておく（押してすぐの塗りで画面を止めない）。
      final settings = context.read<SettingsService>();
      if (settings.bucketJoinOpenStrokes) {
        final w = _tileManager.canvasWidth;
        final h = _tileManager.canvasHeight;
        final layers = await _visibleLayerPixels();
        if (!mounted || _bucketGesture != gesture) return;
        _bucketLayers = layers;
        final x = canvasPos.dx.round();
        final y = canvasPos.dy.round();
        if (x >= 0 && x < w && y >= 0 && y < h && layers.isNotEmpty) {
          final tolerance = settings.bucketTolerance;
          final joins = await compute(bucketLayerJoinsInIsolate, (
            layers: layers,
            canvasData: buffer,
            width: w,
            height: h,
            startX: x,
            startY: y,
            tolerance: tolerance,
          ));
          if (!mounted || _bucketGesture != gesture) return;
          _bucketJoins[(_bucketColorAt(buffer, w, x, y), tolerance)] = joins;
        }
      }

      _bucketRefBuffer = buffer;
      _bucketVisitedMask = Uint8List(
        _tileManager.canvasWidth * _tileManager.canvasHeight,
      );
      for (final position in gesture.pending) {
        _bucketFillAt(position);
      }
      gesture.pending.clear();
      if (gesture.released) _finishBucket();
    } catch (error, stack) {
      if (mounted && _bucketGesture == gesture) _cancelBucket();
      AppErrorReporter.record(error, stack);
    }
  }

  void _handleBucketMove(int pointer, Offset canvasPos) {
    final gesture = _bucketGesture;
    if (gesture == null || gesture.pointer != pointer) return;
    if (_bucketRefBuffer == null) {
      gesture.pending.add(canvasPos);
    } else {
      _bucketFillAt(canvasPos);
    }
  }

  void _handleBucketUp(int pointer) {
    final gesture = _bucketGesture;
    if (gesture == null || gesture.pointer != pointer) return;
    if (_bucketRefBuffer == null) {
      gesture.released = true;
    } else {
      _finishBucket();
    }
  }

  void _finishBucket() {
    _clearBucket();
    _finishTileUndo();
  }

  void _cancelBucket() {
    _clearBucket();
    _cancelTileUndoAndRestore();
  }

  void _clearBucket() {
    _bucketGesture = null;
    _bucketRefBuffer = null;
    _bucketVisitedMask = null;
    _bucketJoins.clear();
    _bucketLayers = null;
  }

  final BucketFillEngine _bucketEngine = BucketFillEngine();

  /// The RGBA of pixel ([x], [y]) of the [w]-wide picture [rgba], as one int.
  static int _bucketColorAt(Uint8List rgba, int w, int x, int y) {
    final i = (y * w + x) * 4;
    return (rgba[i] << 24) |
        (rgba[i + 1] << 16) |
        (rgba[i + 2] << 8) |
        rgba[i + 3];
  }

  /// 開始点からフラッドフィルし、変化したピクセルのみ現在レイヤーへ反映する。
  /// スワイプ中の連続塗り：既に塗った領域（訪問済みマスク）は再計算しない。
  void _bucketFillAt(Offset canvasPos) {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final x = canvasPos.dx.round();
    final y = canvasPos.dy.round();
    if (x < 0 || x >= w || y < 0 || y >= h) return;
    final mask = _bucketVisitedMask;
    final reference = _bucketRefBuffer;
    if (mask == null || reference == null) return;
    if (mask[y * w + x] != 0) return;

    final toneService = context.read<ToneService>();
    final tone = toneService.bucketUseTone
        ? (toneService.lastBucketTone ?? toneService.currentTone)
        : null;
    // バケツ塗り詳細設定（設定画面「バケツ塗り」）：許容誤差・拡張px・
    // 線の下まで潜るかを反映する。
    final bucketSettings = context.read<SettingsService>();
    Uint8List? joins;
    final layers = _bucketLayers;
    if (bucketSettings.bucketJoinOpenStrokes && layers != null) {
      final tolerance = bucketSettings.bucketTolerance;
      final key = (_bucketColorAt(reference, w, x, y), tolerance);
      joins = _bucketJoins.containsKey(key)
          ? _bucketJoins[key]
          : _bucketJoins[key] = _bucketEngine.joinsForLayers(
              layers: layers,
              canvasData: reference,
              width: w,
              height: h,
              startX: x,
              startY: y,
              tolerance: tolerance,
            );
    }
    final Uint8List result;
    if (tone != null) {
      final toneSize = toneTileSize(tone);
      final texture = generateBuiltInToneTexture(tone, size: toneSize);
      result = _bucketEngine.fillWithTone(
        canvasData: reference,
        width: w,
        height: h,
        startX: x,
        startY: y,
        toneColor: _drawingEngine.currentColor,
        toneTexture: texture,
        toneWidth: toneSize,
        toneHeight: toneSize,
        selectionMask: _recordingSelection,
        tolerance: bucketSettings.bucketTolerance,
        expandPx: bucketSettings.bucketExpandPx,
        fillUnderLine: bucketSettings.bucketFillUnderLine,
        joins: joins,
      );
    } else {
      result = _bucketEngine.fill(
        canvasData: reference,
        width: w,
        height: h,
        startX: x,
        startY: y,
        fillColor: _drawingEngine.currentColor,
        selectionMask: _recordingSelection,
        tolerance: bucketSettings.bucketTolerance,
        expandPx: bucketSettings.bucketExpandPx,
        fillUnderLine: bucketSettings.bucketFillUnderLine,
        joins: joins,
      );
    }

    bool changed = false;
    for (int py = 0; py < h; py++) {
      final rowBase = py * w;
      for (int px = 0; px < w; px++) {
        final idx = (rowBase + px) * 4;
        if (result[idx] != reference[idx] ||
            result[idx + 1] != reference[idx + 1] ||
            result[idx + 2] != reference[idx + 2] ||
            result[idx + 3] != reference[idx + 3]) {
          mask[rowBase + px] = 1;
          final tx = px ~/ TileManager.tileSize;
          final ty = py ~/ TileManager.tileSize;
          final key = _tileKeyFor(_layerId);
          final tile = _tileManager.getOrCreateTile(key, tx, ty);
          final lx = px % TileManager.tileSize;
          final ly = py % TileManager.tileSize;
          // The blurred picture is premultiplied (read from an image).
          _tileManager.blendPremultipliedPixel(
            tile,
            lx,
            ly,
            result[idx],
            result[idx + 1],
            result[idx + 2],
            result[idx + 3],
          );
          _tileManager.markDirty(key, tx, ty);
          changed = true;
        }
      }
    }
    if (changed) _scheduleComposite();
  }

  // ─── 指ツール（歪み） ───────────────────────────────────────
  // 指でなぞった方向にピクセルを押し流す「Liquify」系の歪み効果。
  // ストローク開始時に現在レイヤーの合成画像をバッファへ読み込み、以後の
  // 移動ごとにドラッグ方向・距離に応じて円形の範囲内のピクセルを再配置する
  // （中心付近ほど大きく動き、範囲の外縁でなめらかに0へ収束する）。
  // 範囲はツールの太さ、どれだけ指に付いてくるかは度合い。

  /// 指先・ぼかし・モザイクの度合い（1〜100）。
  int get _toolStrength =>
      widget.toolStrength ??
      switch (widget.currentTool) {
        DrawingTool.blur => FingerToolStrength.blurDefault,
        DrawingTool.mosaic => FingerToolStrength.mosaicDefault,
        _ => FingerToolStrength.warpDefault,
      };

  /// 指先・ぼかし・モザイクの太さ（効く範囲は半径がこの1.5倍の円）。
  double get _fingerToolSize =>
      widget.toolBrushSize ??
      context.read<BrushService>().currentBrush?.size ??
      20;

  void _handleFingerDown(Offset canvasPos) {
    _beginTileUndo();
    _warpLastPos = canvasPos;
    final generation = ++_warpGeneration;
    final tiles = _tileManager;
    final key = _tileKeyFor(_layerId);
    tiles.compositeLayerToImage(key).then((image) async {
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      image.dispose();
      if (!mounted || byteData == null || generation != _warpGeneration) {
        return;
      }
      _warpStroke = FingerWarpStroke(
        tiles: tiles,
        layerKey: key,
        buffer: byteData.buffer.asUint8List(),
      );
    });
  }

  void _handleFingerMove(Offset canvasPos) {
    final stroke = _warpStroke;
    final last = _warpLastPos;
    if (stroke == null || last == null) {
      _warpLastPos = canvasPos;
      return;
    }
    final delta = canvasPos - last;
    _warpLastPos = canvasPos;
    // バッファ読み込み完了前（非同期）にごく僅かに動いただけの場合は無視する。
    if (delta.distance < 0.5) return;
    final changed = stroke.push(
      canvasPos,
      delta,
      radius: _fingerToolSize * 1.5,
      follow: FingerToolStrength.warpFollow(_toolStrength),
      selection: _recordingSelection,
    );
    if (changed) _scheduleComposite();
  }

  void _handleFingerUp() {
    _warpGeneration++;
    _warpStroke = null;
    _warpLastPos = null;
    if (_undoRecordingLayerKey != null) {
      _finishTileUndo();
    }
  }

  // ガウスぼかし・モザイクツール：指でなぞるように円形範囲にフィルターを連続適用する。
  // 範囲はツールの太さ、ぼかしの強さ・モザイクの粗さは度合い。
  final FilterEngine _filterEngine = FilterEngine();

  void _handleBlurMosaicDown(Offset canvasPos) {
    _beginTileUndo();
    _warpLastPos = canvasPos;
    _applyBlurMosaic(canvasPos);
  }

  void _handleBlurMosaicMove(Offset canvasPos) {
    _warpLastPos = canvasPos;
    _applyBlurMosaic(canvasPos);
  }

  void _handleBlurMosaicUp() {
    _warpLastPos = null;
    if (_undoRecordingLayerKey != null) {
      _finishTileUndo();
    }
  }

  void _applyBlurMosaic(Offset center) {
    final strength = _toolStrength;
    final changed = blurOrMosaicDab(
      _tileManager,
      _tileKeyFor(_layerId),
      center,
      radius: (_fingerToolSize * 1.5).round().clamp(4, 300),
      mosaic: widget.currentTool == DrawingTool.mosaic,
      blurStrength: FingerToolStrength.blurStrength(strength),
      block: FingerToolStrength.mosaicBlock(strength),
      selection: _recordingSelection,
      engine: _filterEngine,
    );
    if (changed) _scheduleComposite();
  }

  // ─── 定規の編集（移動・回転・サイズ変更・消失点移動） ───────────
  // 定規ツール選択中はキャンバスタップがハンドル操作として扱われる。
  // ハンドル座標は_paintRulerの描画と同じ座標系（ルーラーの position/
  // vanishingPoint と同じ、export解像度基準）で計算する。

  String? _rulerHandleId;
  Offset _rulerHandleGrabOffset = Offset.zero;

  // ─── フィルターのキャンバス上のつまみ ─────────────────────────────────

  int? _gizmoPointer;
  FilterGizmoHandle? _gizmoHandle;
  // つまみの中心から押した位置までのずれ（掴んだ瞬間に跳ばないように）。
  Offset _gizmoGrabOffset = Offset.zero;
  // 効く範囲の円のつまみを最後に置いた向き。画面内にある限りそこへ置き続け、
  // 半径を変えただけで別の場所へ跳ばないようにする。
  double? _gizmoReachAngle;

  /// いまの表示（大きさ・ズーム・パン）で描く・掴むつまみ。
  FilterCanvasGizmo? get _shownFilterGizmo {
    final gizmo = widget.filterGizmo;
    final size = context.size;
    if (gizmo == null || size == null) return gizmo;
    return filterGizmoForView(
      gizmo,
      size,
      _shownView(size),
      widget.project,
      preferredReachAngle: _gizmoReachAngle,
      reachAngleFixed: _gizmoHandle == FilterGizmoHandle.reach,
      paperLift: widget.paperLift,
    );
  }

  /// フィルター編集中のつまみ（中心・幅・高さ）を押したらドラッグを始める。
  /// 当たり判定は定規のつまみと同じく画面上で指28px相当。
  bool _beginFilterGizmoDrag(Offset canvasPos, int pointer) {
    final gizmo = _shownFilterGizmo;
    if (gizmo == null || _gizmoPointer != null) return false;
    FilterGizmoHandle? best;
    var bestDistance = _rulerHitTolerance;
    for (final entry in gizmo.handles.entries) {
      final distance = (entry.value - canvasPos).distance;
      if (distance <= bestDistance) {
        best = entry.key;
        bestDistance = distance;
      }
    }
    if (best == null) return false;
    _gizmoPointer = pointer;
    _gizmoHandle = best;
    _gizmoGrabOffset = canvasPos - gizmo.handles[best]!;
    if (best == FilterGizmoHandle.reach) _gizmoReachAngle = gizmo.reachAngle;
    widget.onFilterGizmoDragStart?.call();
    return true;
  }

  void _dragFilterGizmo(Offset canvasPos) {
    final gizmo = widget.filterGizmo;
    final handle = _gizmoHandle;
    if (gizmo == null || handle == null) return;
    final target = canvasPos - _gizmoGrabOffset;
    final moved = switch (handle) {
      FilterGizmoHandle.center => gizmo.copyWith(center: target),
      FilterGizmoHandle.radiusX => gizmo.copyWith(
        radiusX: math.max(1.0, (target.dx - gizmo.center.dx).abs()),
      ),
      FilterGizmoHandle.radiusY => gizmo.copyWith(
        radiusY: math.max(1.0, (target.dy - gizmo.center.dy).abs()),
      ),
      FilterGizmoHandle.reach => gizmo.copyWith(
        reach: math.max(1.0, (target - gizmo.center).distance),
      ),
    };
    if (handle == FilterGizmoHandle.reach) {
      // つまみは指の向きについて回る。
      setState(() => _gizmoReachAngle = (target - gizmo.center).direction);
    }
    widget.onFilterGizmoChanged?.call(moved);
  }

  void _endFilterGizmoDrag() {
    if (_gizmoPointer == null) return;
    _gizmoPointer = null;
    _gizmoHandle = null;
    widget.onFilterGizmoDragEnd?.call();
  }

  // ─── 自動線画の制御点（キャンバス上のプレビューに重ねて編集） ─────────

  /// The graph as shown: the panel's, with the point under the finger
  /// already moved (the panel's copy follows through its preview update,
  /// a frame or more later, which would lag behind the finger).
  AutoLineartGraph? _anchorDisplayGraph;
  // The point being pressed in move mode, and its pointer.
  (int, int)? _anchorActive;
  int? _anchorPointer;
  Offset? _anchorDownScreen;
  // Pressed point minus where it was pressed (canvas pixels), so the
  // point does not jump to the finger when it is grabbed off-centre.
  Offset _anchorGrabOffset = Offset.zero;
  bool _anchorDragged = false;
  // A press in add mode, waiting to see whether it is a tap.
  int? _anchorAddPointer;
  Offset? _anchorAddDownScreen;
  Offset? _anchorAddDownCanvas;

  AutoLineartGraph? get _anchorGraph =>
      _anchorDisplayGraph ?? widget.autoLineartEditor?.graph;

  /// A press while auto line art is adjusted. True when the press is the
  /// control points' (or is simply not drawing: the layer must not be
  /// painted on while its preview is up). The hit targets are screen
  /// sized ([kAutoLineartPointHitScreenRadius] and friends, converted
  /// through the current zoom), so points stay grabbable at any zoom;
  /// [_canvasPosition] has already undone zoom, pan, rotation and the
  /// display flip, so the points are where they are drawn.
  bool _beginAutoLineartEdit(PointerEvent event, Offset canvasPos) {
    final editor = widget.autoLineartEditor;
    if (editor == null) return false;
    // A pen-button press does not grab a point, and only the primary
    // mouse button edits (middle-drag pans the canvas, above).
    if (event.buttons & (kPrimaryStylusButton | kSecondaryStylusButton) != 0) {
      return false;
    }
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons & kPrimaryMouseButton == 0) {
      return false;
    }
    if (_anchorPointer != null || _anchorAddPointer != null) return true;
    final graph = _anchorGraph;
    if (graph == null) return true;
    switch (editor.mode) {
      case AutoLineartControlMode.delete:
        final hit = autoLineartHitPoint(
          graph,
          canvasPos,
          _screenToCanvasPixels(kAutoLineartPointHitScreenRadius),
        );
        if (hit != null) {
          final next = autoLineartGraphWithPointDeleted(graph, hit.$1, hit.$2);
          setState(() => _anchorDisplayGraph = next);
          editor.onEditStart(event.pointer);
          editor.onGraphChanged(next);
          editor.onEditEnd(event.pointer);
        }
        return true;
      case AutoLineartControlMode.add:
        // Added when the tap ends, so a finger that lands on the line to
        // start a two-finger zoom adds nothing.
        _anchorAddPointer = event.pointer;
        _anchorAddDownScreen = event.localPosition;
        _anchorAddDownCanvas = canvasPos;
        return true;
      case AutoLineartControlMode.move:
        final hit = autoLineartHitPoint(
          graph,
          canvasPos,
          _screenToCanvasPixels(kAutoLineartPointHitScreenRadius),
        );
        if (hit == null) return true;
        final point = graph.paths[hit.$1].points[hit.$2];
        setState(() {
          _anchorDisplayGraph = graph;
          _anchorActive = hit;
        });
        _anchorPointer = event.pointer;
        _anchorDownScreen = event.localPosition;
        _anchorGrabOffset = Offset(point.x, point.y) - canvasPos;
        _anchorDragged = false;
        editor.onEditStart(event.pointer);
        return true;
    }
  }

  void _dragAutoLineartPoint(PointerEvent event, Offset canvasPos) {
    if (event.pointer == _anchorAddPointer) {
      final down = _anchorAddDownScreen;
      if (down != null &&
          (event.localPosition - down).distance > kAutoLineartTapSlop) {
        _anchorAddPointer = null;
        _anchorAddDownScreen = null;
        _anchorAddDownCanvas = null;
      }
      return;
    }
    final editor = widget.autoLineartEditor;
    final active = _anchorActive;
    final graph = _anchorGraph;
    if (editor == null || active == null || graph == null) return;
    final down = _anchorDownScreen;
    if (down != null &&
        (event.localPosition - down).distance > kAutoLineartTapSlop) {
      _anchorDragged = true;
    }
    // A press that only wobbles is a tap (it asks to delete the point):
    // the point stays put until the finger really moves.
    if (!_anchorDragged) return;
    final point = autoLineartClampPoint(graph, canvasPos + _anchorGrabOffset);
    setState(() {
      // A fresh graph each move: the panel keeps the pre-edit graph as
      // the baseline manual edits are transferred from, so the shared
      // graph must not be mutated.
      _anchorDisplayGraph = AutoLineartEngine.moveControlPoint(
        graph,
        pathIndex: active.$1,
        pointIndex: active.$2,
        point: point,
      );
    });
    editor.onPointMoved(active.$1, active.$2, point);
  }

  void _finishAutoLineartEdit(PointerEvent event) {
    final editor = widget.autoLineartEditor;
    if (event.pointer == _anchorAddPointer) {
      final downCanvas = _anchorAddDownCanvas;
      _anchorAddPointer = null;
      _anchorAddDownScreen = null;
      _anchorAddDownCanvas = null;
      final graph = _anchorGraph;
      if (editor == null || graph == null || downCanvas == null) return;
      final segment = autoLineartHitSegment(
        graph,
        downCanvas,
        _screenToCanvasPixels(kAutoLineartSegmentHitScreenRadius),
      );
      if (segment == null) return;
      final next = autoLineartGraphWithPointInserted(
        graph,
        segment.$1,
        segment.$2,
        autoLineartClampPoint(graph, downCanvas),
      );
      setState(() => _anchorDisplayGraph = next);
      editor.onEditStart(event.pointer);
      editor.onGraphChanged(next);
      editor.onEditEnd(event.pointer);
      return;
    }
    final active = _anchorActive;
    final dragged = _anchorDragged;
    _anchorPointer = null;
    _anchorDownScreen = null;
    _anchorDragged = false;
    if (active != null) setState(() => _anchorActive = null);
    editor?.onEditEnd(event.pointer);
    // A tap on a point (no drag) asks before deleting it, as the small
    // preview in the panel did.
    if (!dragged && active != null && editor != null) {
      _confirmDeleteAutoLineartPoint(active);
    }
  }

  /// Ends a point edit without its tap action: the pointer was taken by
  /// a two-finger zoom/pan/rotate or the OS, or the editor went away.
  /// A move already made stands, recorded as one edit.
  void _abandonAnchorEdit(AutoLineartCanvasEditor? editor) {
    final pointer = _anchorPointer;
    _anchorPointer = null;
    _anchorDownScreen = null;
    _anchorDragged = false;
    _anchorAddPointer = null;
    _anchorAddDownScreen = null;
    _anchorAddDownCanvas = null;
    if (_anchorActive != null && mounted) {
      setState(() => _anchorActive = null);
    } else {
      _anchorActive = null;
    }
    if (pointer != null) editor?.onEditEnd(pointer);
  }

  Future<void> _confirmDeleteAutoLineartPoint((int, int) active) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return AlertDialog(
          title: Text(l10n.filterAutoLineartDeletePointTooltip),
          content: messageText(l10n.filterAutoLineartDeletePointConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.commonDelete),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;
    // Still editing? (The panel may have been closed under the dialog.)
    final current = widget.autoLineartEditor;
    if (current == null) return;
    // The graph may have been brought up to date while the dialog was
    // up; delete from what is shown now, if the point is still there.
    final graph = _anchorGraph;
    if (graph == null ||
        active.$1 >= graph.paths.length ||
        active.$2 >= graph.paths[active.$1].points.length) {
      return;
    }
    final next = autoLineartGraphWithPointDeleted(graph, active.$1, active.$2);
    setState(() => _anchorDisplayGraph = next);
    current.onGraphChanged(next);
  }

  // ─── 選択レイヤーに描く（選択範囲を描く） ───────────────────────────────
  // レイヤーパレットの「選択レイヤー」を選んでいる間（[CanvasArea.
  // editsSelection]）、ペンの線は選択範囲を足し、消しゴム（と透明色のペン）の
  // 線は削り、バケツは塗りつぶす範囲を足す。描いている間は線を選択範囲の色で
  // 重ねて見せ、離したときに選択範囲へ入れる（1回の取り消しで戻る）。

  int? _selectionPaintPointer;
  // The stroke in canvas pixels (a new list each time, for the painter).
  List<Offset> _selectionPaintStroke = const [];
  bool _selectionPaintErases = false;
  double _selectionPaintRadius = 10;

  /// Whether the press [event] starts drawing the selection with the
  /// current tool (the pen adds, the eraser removes, the bucket adds the
  /// region it would fill). False for a tool that cannot draw a selection.
  bool _beginSelectionPaint(PointerEvent event, Offset canvasPos) {
    final tool = widget.currentTool;
    final pen =
        tool == DrawingTool.ruler ||
        (tool == DrawingTool.pen &&
            widget.currentSubTool != PenSubTool.tone &&
            widget.currentSubTool != PenSubTool.stamp);
    if (tool == DrawingTool.bucket) {
      unawaited(_fillSelectionAt(canvasPos));
      return true;
    }
    if (!pen && tool != DrawingTool.eraser) return false;
    final size =
        widget.toolBrushSize ??
        context.read<BrushService>().currentBrush?.size ??
        20;
    _selectionPaintPointer = event.pointer;
    _selectionPaintErases = _erasing;
    _selectionPaintRadius = math.max(0.5, size / 2);
    setState(() => _selectionPaintStroke = [canvasPos]);
    return true;
  }

  void _dragSelectionPaint(Offset canvasPos) {
    setState(
      () => _selectionPaintStroke = [..._selectionPaintStroke, canvasPos],
    );
  }

  /// Puts the finished stroke into the selection (one Undo step).
  void _endSelectionPaint() {
    final stroke = _selectionPaintStroke;
    _selectionPaintPointer = null;
    if (stroke.isEmpty) return;
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final r = _selectionPaintRadius;
    final erase = _selectionPaintErases;
    var x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (final p in stroke) {
      x0 = math.min(x0, (p.dx - r - 2).floor());
      y0 = math.min(y0, (p.dy - r - 2).floor());
      x1 = math.max(x1, (p.dx + r + 2).ceil());
      y1 = math.max(y1, (p.dy + r + 2).ceil());
    }
    x0 = x0.clamp(0, w);
    y0 = y0.clamp(0, h);
    x1 = x1.clamp(-1, w - 1);
    y1 = y1.clamp(-1, h - 1);
    final before = _selectionMask;
    final next = before != null && before.length == w * h
        ? Uint8List.fromList(before)
        : Uint8List(w * h);
    if (x0 <= x1 && y0 <= y1) {
      final cover = Uint8List(w * h);
      paintCoverageStroke(cover, w, h, [
        for (final p in stroke) (p.dx, p.dy),
      ], radius: r);
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final i = y * w + x;
          final c = cover[i];
          if (erase) {
            // The eraser clears as far as the pen's soft edge reaches.
            if (c != 0) next[i] = 0;
          } else if (c >= 128) {
            next[i] = 255;
          }
        }
      }
    }
    setState(() => _selectionPaintStroke = const []);
    _changeSelection(before, _hasAny(next) ? next : null);
  }

  /// Drops the stroke without changing the selection (a second finger made
  /// the touch a zoom, or it was cancelled).
  void _abandonSelectionPaint() {
    if (_selectionPaintPointer == null && _selectionPaintStroke.isEmpty) {
      return;
    }
    _selectionPaintPointer = null;
    if (mounted) setState(() => _selectionPaintStroke = const []);
  }

  /// The bucket on the selection layer: adds the region the bucket would
  /// fill (as the magic wand would select it) to the selection.
  Future<void> _fillSelectionAt(Offset canvasPos) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final x = canvasPos.dx.floor();
    final y = canvasPos.dy.floor();
    if (x < 0 || x >= w || y < 0 || y >= h) return;
    final Uint8List buffer;
    if (widget.selectionReferenceAllVisible) {
      buffer = await _flattenVisibleLayers();
    } else {
      final image = await _tileManager.compositeLayerToImage(
        _tileKeyFor(_layerId),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      buffer = bytes?.buffer.asUint8List() ?? Uint8List(w * h * 4);
    }
    if (!mounted ||
        w != _tileManager.canvasWidth ||
        h != _tileManager.canvasHeight) {
      return;
    }
    final region = _bucketEngine.selectionMask(
      canvasData: buffer,
      width: w,
      height: h,
      startX: x,
      startY: y,
    );
    final before = _selectionMask;
    final next = before != null && before.length == w * h
        ? Uint8List.fromList(before)
        : Uint8List(w * h);
    var added = false;
    for (var i = 0; i < region.length && i < next.length; i++) {
      if (region[i] != 0 && next[i] == 0) {
        next[i] = 255;
        added = true;
      }
    }
    if (added) _changeSelection(before, next);
  }

  static bool _hasAny(Uint8List mask) {
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] != 0) return true;
    }
    return false;
  }

  /// Makes [next] the selection (none when null), as one Undo step that
  /// brings [before] back.
  void _changeSelection(Uint8List? before, Uint8List? next) {
    if (before == null && next == null) return;
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    void show(Uint8List? mask) {
      if (!mounted) return;
      if (mask == null) {
        _clearSelectionMask(notifyAlways: true);
      } else {
        _resetSelectionTransform();
        _showSelectionMask(mask, w, h);
      }
    }

    show(next);
    context.read<app_undo.UndoManager>().push(
      app_undo.ProjectEditUndoAction(
        'Edit selection',
        () => show(before),
        () => show(next),
      ),
      projectId: widget.project?.id,
    );
  }

  // ─── 眼鏡断層フィルターのレンズの範囲 ─────────────────────────────────

  int? _lensPointer;
  // The stroke being painted or erased, in canvas pixels (a new list each
  // time, so the painter sees the change).
  List<Offset> _lensStroke = const [];
  Offset? _lensDownAt;
  // The lens area, tinted, for the canvas; and the coverage it shows.
  ui.Image? _lensMaskImage;
  Uint8List? _lensMaskImageOf;

  /// The pen's radius in canvas pixels: the tool's screen size at the
  /// current zoom, so it feels the same under the finger at any zoom.
  double get _lensBrushCanvasRadius =>
      (widget.filterLensMask?.brushRadius ?? 16) / _canvasToScreenScale;

  void _onLensMaskChanged() {
    final mask = widget.filterLensMask;
    final coverage = mask?.coverage;
    if (identical(coverage, _lensMaskImageOf)) {
      if (mounted) setState(() {});
      return;
    }
    _lensMaskImageOf = coverage;
    if (coverage == null || mask == null) {
      _lensMaskImage?.dispose();
      _lensMaskImage = null;
      if (mounted) setState(() {});
      return;
    }
    // Pink at 40 %, premultiplied, so it is told apart from the blue of the
    // selection.
    final rgba = Uint8List(coverage.length * 4);
    for (var p = 0; p < coverage.length; p++) {
      final a = coverage[p] * 102 ~/ 255;
      if (a == 0) continue;
      final i = p * 4;
      rgba[i] = a;
      rgba[i + 1] = a * 64 ~/ 255;
      rgba[i + 2] = a * 129 ~/ 255;
      rgba[i + 3] = a;
    }
    ui.decodeImageFromPixels(
      rgba,
      mask.width,
      mask.height,
      ui.PixelFormat.rgba8888,
      (image) {
        if (!mounted || !identical(_lensMaskImageOf, coverage)) {
          image.dispose();
          return;
        }
        setState(() {
          _lensMaskImage?.dispose();
          _lensMaskImage = image;
        });
      },
    );
  }

  /// Starts painting, erasing or filling the lens area when its tool is on.
  bool _beginLensMaskEdit(Offset canvasPos, int pointer) {
    final mask = widget.filterLensMask;
    if (mask == null || mask.tool == null || _lensPointer != null) {
      return false;
    }
    _lensPointer = pointer;
    _lensDownAt = canvasPos;
    if (mask.tool != FilterLensMaskTool.bucket) {
      setState(() => _lensStroke = [canvasPos]);
    }
    return true;
  }

  void _dragLensMaskEdit(Offset canvasPos) {
    final mask = widget.filterLensMask;
    if (mask == null || mask.tool == FilterLensMaskTool.bucket) return;
    setState(() => _lensStroke = [..._lensStroke, canvasPos]);
  }

  /// Ends the touch: the stroke goes into the area, or the bucket fills the
  /// region tapped (as the magic wand would select it).
  void _endLensMaskEdit() {
    final mask = widget.filterLensMask;
    final stroke = _lensStroke;
    final downAt = _lensDownAt;
    _lensPointer = null;
    _lensDownAt = null;
    if (mask == null || mask.tool == null) {
      setState(() => _lensStroke = const []);
      return;
    }
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    if (mask.tool == FilterLensMaskTool.bucket) {
      if (downAt != null) unawaited(_fillLensMaskAt(downAt));
      return;
    }
    final coverage = mask.coverage != null && mask.coverage!.length == w * h
        ? Uint8List.fromList(mask.coverage!)
        : Uint8List(w * h);
    paintCoverageStroke(
      coverage,
      w,
      h,
      [for (final p in stroke) (p.dx, p.dy)],
      radius: _lensBrushCanvasRadius,
      erase: mask.tool == FilterLensMaskTool.eraser,
    );
    widget.onFilterLensMaskEdited?.call(coverage);
    setState(() => _lensStroke = const []);
  }

  /// Drops a stroke without changing the area (a second finger turned the
  /// touch into a zoom, or the touch was cancelled).
  void _abandonLensMaskEdit() {
    if (_lensPointer == null && _lensStroke.isEmpty) return;
    _lensPointer = null;
    _lensDownAt = null;
    if (mounted) setState(() => _lensStroke = const []);
  }

  Future<void> _fillLensMaskAt(Offset canvasPos) async {
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final x = canvasPos.dx.round();
    final y = canvasPos.dy.round();
    if (x < 0 || x >= w || y < 0 || y >= h) return;
    final Uint8List buffer;
    if (widget.selectionReferenceAllVisible) {
      buffer = await _flattenVisibleLayers();
    } else {
      final image = await _tileManager.compositeLayerToImage(
        _tileKeyFor(_layerId),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      buffer = bytes?.buffer.asUint8List() ?? Uint8List(w * h * 4);
    }
    final mask = widget.filterLensMask;
    if (!mounted || mask == null) return;
    final region = _bucketEngine.selectionMask(
      canvasData: buffer,
      width: w,
      height: h,
      startX: x,
      startY: y,
    );
    final coverage = mask.coverage != null && mask.coverage!.length == w * h
        ? Uint8List.fromList(mask.coverage!)
        : Uint8List(w * h);
    for (var i = 0; i < region.length; i++) {
      if (region[i] != 0) coverage[i] = 255;
    }
    widget.onFilterLensMaskEdited?.call(coverage);
  }

  /// ハンドルの当たり判定許容範囲（プロジェクトピクセル単位）。
  /// ハンドル座標・_canvasPositionの戻り値ともプロジェクトピクセル
  /// （export解像度基準）で表されるため、画面上で指28px相当のタップ
  /// 許容範囲になるよう、ズーム倍率だけでなく「ウィジェット表示サイズ÷
  /// プロジェクトの書き出しサイズ」の縮小率も加味して逆算する
  /// （【重大バグ修正】タスク#141。以前はズーム倍率のみで計算していた
  /// ため、書き出し解像度がウィジェットの表示サイズより大幅に大きい
  /// 通常のケースでは、実質的な当たり判定が指では掴めないほど極端に
  /// 小さくなってしまっていた）。
  double get _rulerHitTolerance => _screenToCanvasPixels(28);

  /// 画面の[screenPixels]がキャンバスの何pxかを、ズームと紙の縮小率から求める。
  double _screenToCanvasPixels(double screenPixels) {
    final zoomScale = canvasViewScaleOf(_transformController.value);
    final size = context.size;
    final canvasW = canvasPixelSizeOf(widget.project).width;
    if (size == null || size.width <= 0 || size.height <= 0 || canvasW <= 0) {
      return zoomScale > 0 ? screenPixels / zoomScale : screenPixels;
    }
    final rect = _paperRect(size);
    if (rect.width <= 0) {
      return zoomScale > 0 ? screenPixels / zoomScale : screenPixels;
    }
    final fitScale = rect.width / canvasW;
    final effectiveScale = zoomScale * fitScale;
    return effectiveScale > 0 ? screenPixels / effectiveScale : screenPixels;
  }

  Offset _rotatePoint(Offset v, double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
  }

  /// 現在のルーラーのハンドル一覧（ハンドルID→キャンバス座標）を返す。
  /// _paintRulerが描画するハンドル位置と対応させている。
  Map<String, Offset> _rulerHandlePositions(Ruler r) {
    switch (r.type) {
      case RulerType.line:
        return {
          'move': r.position,
          'rotate': r.position + Offset.fromDirection(r.rotation, 220),
        };
      case RulerType.ellipse:
        final rx = r.settings.radiusX ?? 200;
        final ry = r.settings.radiusY ?? 120;
        return {
          'move': r.position,
          'resizeX': r.position + _rotatePoint(Offset(rx, 0), r.rotation),
          'resizeY': r.position + _rotatePoint(Offset(0, ry), r.rotation),
          'rotate':
              r.position +
              _rotatePoint(
                Offset(rx + ellipseRulerRotateGap(_screenToCanvasPixels(1)), 0),
                r.rotation,
              ),
        };
      case RulerType.radial:
        return {
          'move': r.position,
          'rotate': r.position + Offset.fromDirection(r.rotation, 160),
        };
      case RulerType.onePointPerspective:
        return {'vp1': r.settings.vanishingPoint1 ?? r.position};
      case RulerType.twoPointPerspective:
        return {
          'vp1': r.settings.vanishingPoint1 ?? const Offset(200, 540),
          'vp2': r.settings.vanishingPoint2 ?? const Offset(1720, 540),
        };
      case RulerType.threePointPerspective:
        return {
          'vp1': r.settings.vanishingPoint1 ?? const Offset(200, 540),
          'vp2': r.settings.vanishingPoint2 ?? const Offset(1720, 540),
          'vp3': r.settings.vanishingPoint3 ?? const Offset(960, 100),
        };
      case RulerType.fisheyePerspective:
        final radius = r.settings.radiusX ?? 300;
        return {
          'move': r.position,
          'radius': r.position + _rotatePoint(Offset(radius, 0), r.rotation),
          // レンズの上の消失点。回すと全体が傾く。
          'rotateUp': r.position + _rotatePoint(Offset(0, -radius), r.rotation),
        };
      case RulerType.circle:
        return {'move': r.position};
      case RulerType.mirror ||
          RulerType.radialMirror ||
          RulerType.rotationalSymmetry ||
          RulerType.parallel:
        return {
          'move': r.position,
          'rotate': r.position + Offset.fromDirection(r.rotation, 220),
        };
      case RulerType.concentricEllipse:
        final rx = r.settings.radiusX ?? 200;
        final ry = r.settings.radiusY ?? rx;
        return {
          'move': r.position,
          'resizeX': r.position + _rotatePoint(Offset(rx, 0), r.rotation),
          'resizeY': r.position + _rotatePoint(Offset(0, ry), r.rotation),
          'rotate':
              r.position +
              _rotatePoint(
                Offset(rx + ellipseRulerRotateGap(_screenToCanvasPixels(1)), 0),
                r.rotation,
              ),
        };
      case RulerType.curve:
        final pts = RulerEngine.curveControlPoints(r);
        return {for (var i = 0; i < pts.length; i++) 'cp$i': pts[i]};
      case RulerType.goldenSpiral ||
          RulerType.phiGrid ||
          RulerType.goldenTriangles ||
          RulerType.ruleOfThirds ||
          RulerType.diagonalMethod ||
          RulerType.dynamicSymmetry:
        return compositionGuideHandlePositions(
          r,
          rotateHandleGap: _screenToCanvasPixels(42),
        );
    }
  }

  /// ハンドルをドラッグした結果の新しいRulerを計算する。
  Ruler _rulerWithHandleAt(Ruler r, String handleId, Offset canvasPos) {
    final canvasSize = canvasPixelSizeOf(widget.project);
    final snapTolerance = _screenToCanvasPixels(9);
    if (r.type.isCompositionGuide) {
      return compositionGuideWithHandleAt(
        r,
        handleId,
        canvasPos,
        canvasWidth: canvasSize.width,
        canvasHeight: canvasSize.height,
        snapTolerance: snapTolerance,
      );
    }
    switch (handleId) {
      case 'move':
        final moved = r.copyWith(position: canvasPos);
        switch (r.type) {
          case RulerType.ellipse:
            return moved.copyWith(
              position: snapCenteredBoundsToCanvasEdges(
                canvasPos,
                width: (r.settings.radiusX ?? 200) * 2,
                height: (r.settings.radiusY ?? 120) * 2,
                rotation: r.rotation,
                canvasWidth: canvasSize.width,
                canvasHeight: canvasSize.height,
                tolerance: snapTolerance,
              ),
            );
          case RulerType.fisheyePerspective:
            final diameter = (r.settings.radiusX ?? 300) * 2;
            return moved.copyWith(
              position: snapCenteredBoundsToCanvasEdges(
                canvasPos,
                width: diameter,
                height: diameter,
                // A circle's bounds remain axis-aligned at any rotation.
                rotation: 0,
                canvasWidth: canvasSize.width,
                canvasHeight: canvasSize.height,
                tolerance: snapTolerance,
              ),
            );
          case RulerType.radial ||
              RulerType.circle ||
              RulerType.mirror ||
              RulerType.radialMirror ||
              RulerType.rotationalSymmetry ||
              RulerType.parallel ||
              RulerType.concentricEllipse ||
              RulerType.curve:
            return moved.copyWith(
              position: snapPointToCanvasEdges(
                canvasPos,
                canvasWidth: canvasSize.width,
                canvasHeight: canvasSize.height,
                tolerance: snapTolerance,
              ),
            );
          case RulerType.line ||
              RulerType.onePointPerspective ||
              RulerType.twoPointPerspective ||
              RulerType.threePointPerspective ||
              RulerType.goldenSpiral ||
              RulerType.phiGrid ||
              RulerType.goldenTriangles ||
              RulerType.ruleOfThirds ||
              RulerType.diagonalMethod ||
              RulerType.dynamicSymmetry:
            return moved;
        }
      case 'rotate':
        return r.copyWith(rotation: (canvasPos - r.position).direction);
      case 'resizeX':
      case 'resizeY':
        final local = _rotatePoint(canvasPos - r.position, -r.rotation);
        double newRx = r.settings.radiusX ?? 200;
        double newRy = r.settings.radiusY ?? 120;
        if (handleId == 'resizeX') {
          newRx = local.dx.abs().clamp(10.0, 4000.0);
        } else {
          newRy = local.dy.abs().clamp(10.0, 4000.0);
        }
        // 正円スナップ（横幅≒縦幅になると自動で正円に吸い付く）
        final maxR = math.max(newRx, newRy);
        if (maxR > 0 && (newRx - newRy).abs() / maxR < 0.08) {
          if (handleId == 'resizeX') {
            newRy = newRx;
          } else {
            newRx = newRy;
          }
        }
        if (r.type == RulerType.ellipse) {
          final quarterTurns = axisAlignedRulerQuarterTurns(r.rotation);
          if (quarterTurns != null) {
            // 楕円の半径をページ辺に合わせる。90°回転時はローカルの
            // 横・縦軸がキャンバスの縦・横軸へ入れ替わる。
            final rx = quarterTurns.isEven
                ? snapRadiusToCanvasAxisEdges(
                    r.position.dx,
                    newRx,
                    canvasSize.width,
                    tolerance: snapTolerance,
                  )
                : snapRadiusToCanvasAxisEdges(
                    r.position.dy,
                    newRx,
                    canvasSize.height,
                    tolerance: snapTolerance,
                  );
            final ry = quarterTurns.isEven
                ? snapRadiusToCanvasAxisEdges(
                    r.position.dy,
                    newRy,
                    canvasSize.height,
                    tolerance: snapTolerance,
                  )
                : snapRadiusToCanvasAxisEdges(
                    r.position.dx,
                    newRy,
                    canvasSize.width,
                    tolerance: snapTolerance,
                  );
            newRx = rx;
            newRy = ry;
          }
        }
        return r.copyWith(
          settings: r.settings.copyWith(radiusX: newRx, radiusY: newRy),
        );
      case 'vp1':
        return r.copyWith(
          settings: r.settings.copyWith(
            vanishingPoint1: snapPointToCanvasEdges(
              canvasPos,
              canvasWidth: canvasSize.width,
              canvasHeight: canvasSize.height,
              tolerance: snapTolerance,
            ),
          ),
        );
      case 'vp2':
        return r.copyWith(
          settings: r.settings.copyWith(
            vanishingPoint2: snapPointToCanvasEdges(
              canvasPos,
              canvasWidth: canvasSize.width,
              canvasHeight: canvasSize.height,
              tolerance: snapTolerance,
            ),
          ),
        );
      case 'vp3':
        return r.copyWith(
          settings: r.settings.copyWith(
            vanishingPoint3: snapPointToCanvasEdges(
              canvasPos,
              canvasWidth: canvasSize.width,
              canvasHeight: canvasSize.height,
              tolerance: snapTolerance,
            ),
          ),
        );
      case 'radius':
        final newRadius = (canvasPos - r.position).distance
            .clamp(10.0, 8000.0)
            .toDouble();
        final snappedRadius = r.type == RulerType.fisheyePerspective
            ? snapCircleRadiusToCanvasEdges(
                r.position,
                newRadius,
                canvasWidth: canvasSize.width,
                canvasHeight: canvasSize.height,
                tolerance: snapTolerance,
              )
            : newRadius;
        return r.copyWith(
          settings: r.settings.copyWith(radiusX: snappedRadius),
        );
      case 'rotateUp':
        return r.copyWith(
          rotation: (canvasPos - r.position).direction + math.pi / 2,
        );
      default:
        if (handleId.startsWith('cp') && r.type == RulerType.curve) {
          final index = int.tryParse(handleId.substring(2));
          final pts = List<Offset>.of(RulerEngine.curveControlPoints(r));
          if (index != null && index >= 0 && index < pts.length) {
            pts[index] = canvasPos;
            return r.copyWith(settings: r.settings.copyWith(curvePoints: pts));
          }
        }
        return r;
    }
  }

  /// 定規のハンドル付近をタップした場合はドラッグ操作を開始しtrueを返す。
  /// ハンドルに当たらなかった場合（定規が無い場合を含む）はfalseを返し、
  /// 呼び出し元がガイド沿いのストローク描画へフォールスルーできるようにする。
  bool _handleRulerDown(Offset canvasPos) {
    final ruler = widget.activeRuler;
    if (ruler == null) return false;
    final handles = _rulerHandlePositions(ruler);
    String? bestId;
    double bestDist = _rulerHitTolerance;
    for (final entry in handles.entries) {
      final d = (entry.value - canvasPos).distance;
      if (d <= bestDist) {
        bestDist = d;
        bestId = entry.key;
      }
    }
    if (bestId == null) return false;
    _rulerHandleId = bestId;
    _rulerHandleGrabOffset = ruler.type.isCompositionGuide
        ? canvasPos - handles[bestId]!
        : Offset.zero;
    return true;
  }

  void _handleRulerMove(Offset canvasPos) {
    final handleId = _rulerHandleId;
    final ruler = widget.activeRuler;
    if (handleId == null || ruler == null) return;
    widget.onRulerChanged?.call(
      _rulerWithHandleAt(ruler, handleId, canvasPos - _rulerHandleGrabOffset),
    );
  }

  void _handleRulerUp() {
    _rulerHandleId = null;
    _rulerHandleGrabOffset = Offset.zero;
  }

  // ─── 座標変換 ─────────────────────────────────────────────────────────

  /// Listenerローカル座標（ズーム・パン適用前のウィジェット内座標）を、
  /// _CanvasPainterが実際に描画へ使う矩形（canvasDrawingRectFor、
  /// レターボックス時は中央揃え）を通してプロジェクトのピクセル座標
  /// （0..drawingWidth, 0..drawingHeight＝canvasPixelSizeOf）へ変換する。
  ///
  /// 【重大バグ修正】以前はこの矩形変換が欠落しており、ズーム・パン分の
  /// 逆行列適用だけで完結させていたため、ウィジェットの表示サイズが
  /// プロジェクトの書き出しサイズ・アスペクト比と一致しない（ほぼ常に
  /// 一致しない）限り、タップ位置と実際に描画される位置がずれる不具合が
  /// あった（ペン・消しゴム・選択ツール等、_canvasPosition/_toCanvasPointを
  /// 経由する全ツールに影響）。
  Offset _widgetLocalToCanvasPixel(Offset widgetLocal, [Size? knownSize]) {
    final size = knownSize ?? context.size;
    if (size == null || size.width <= 0 || size.height <= 0) return widgetLocal;
    final rect = _paperRect(size);
    if (rect.width <= 0 || rect.height <= 0) return widgetLocal;
    final canvasPx = canvasPixelSizeOf(widget.project);
    return Offset(
      (widgetLocal.dx - rect.left) * canvasPx.width / rect.width,
      (widgetLocal.dy - rect.top) * canvasPx.height / rect.height,
    );
  }

  StrokePoint _toCanvasPoint(StrokePoint screen) {
    final inv = Matrix4.inverted(_shownView());
    final local = MatrixUtils.transformPoint(inv, Offset(screen.x, screen.y));
    final canvasPos = _widgetLocalToCanvasPixel(local);
    return StrokePoint(
      x: canvasPos.dx,
      y: canvasPos.dy,
      pressure: screen.pressure,
      // ペンの傾きの向きも画面の上の向きなので、反転した表示では鏡に映す。
      tiltX: _flipH ? -screen.tiltX : screen.tiltX,
      tiltY: _flipV ? -screen.tiltY : screen.tiltY,
      inputType: screen.inputType,
    );
  }

  Offset _canvasPosition(Offset screenPos, [Size? knownSize]) {
    final inv = Matrix4.inverted(_shownView(knownSize));
    final local = MatrixUtils.transformPoint(inv, screenPos);
    return _widgetLocalToCanvasPixel(local, knownSize);
  }

  // ─── 合成 ─────────────────────────────────────────────────────────────

  /// 現在レイヤーの画像を合成する。クリッピングONの場合はクリッピング元レイヤーの
  /// 形状でマスクした状態まで合成しておく（不透明度・ブレンドモードはpaint時に
  /// 適用するためここでは反映しない）。
  Future<ui.Image> _composeCurrentLayerImage() async {
    final manager = _tileManager;
    final layerId = _layerId;
    final key = _tileKeyFor(layerId);
    final index = _layers.indexWhere((layer) => layer.id == layerId);
    final clipId = index >= 0 && _layers[index].hasClipping
        ? findClipSourceLayerId(_layers, index)
        : null;
    final clipKey = clipId == null ? null : _tileKeyFor(clipId);
    final raw = await manager.compositeLayerToImage(key);
    if (clipKey == null) return raw;
    final clipImg = await manager.compositeLayerToImage(clipKey);
    final w = manager.canvasWidth;
    final h = manager.canvasHeight;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final rect = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    canvas.saveLayer(rect, ui.Paint());
    canvas.drawImage(clipImg, ui.Offset.zero, ui.Paint());
    canvas.drawImage(
      raw,
      ui.Offset.zero,
      ui.Paint()..blendMode = ui.BlendMode.srcIn,
    );
    canvas.restore();
    clipImg.dispose();
    raw.dispose();
    final picture = recorder.endRecording();
    return picture.toImage(w, h).whenComplete(picture.dispose);
  }

  bool _compositePending = false;

  void _scheduleComposite() {
    final project = widget.project;
    if (project == null) return;
    // ストロークの取り消し・巻き戻し等で合成し直すときは、重ねて見せている
    // タイルを先に外す（下地の合成画像が取り消し前の絵そのもの）。
    // ストロークの終わりの合成（[_liveAwaitingComposite]）では、結果が
    // 来るまで外さない。
    if (_liveTiles.active &&
        !_liveAwaitingComposite &&
        _strokePointer == null) {
      _clearLiveTiles();
    }
    if (_isCompositing) {
      _compositePending = true;
      return;
    }
    _isCompositing = true;
    _compositePending = false;
    final targetRevision = _layerTargetRevision;
    final layerKey = _tileKeyFor(_layerId);
    final displaySequence = _tileManager.displayStaleSequence;
    final watch = _strokeTimingEnabled ? (Stopwatch()..start()) : null;
    _composeCurrentLayerImage().then((img) {
      if (watch != null) {
        watch.stop();
        _timingCompositeCount++;
        _timingCompositeUs += watch.elapsedMicroseconds;
        if (watch.elapsedMicroseconds > _timingCompositeMaxUs) {
          _timingCompositeMaxUs = watch.elapsedMicroseconds;
        }
      }
      if (!mounted) {
        img.dispose();
        return;
      }
      if (targetRevision != _layerTargetRevision) {
        img.dispose();
        _isCompositing = false;
        _scheduleComposite();
        return;
      }
      // この合成が始まる前に変わったタイルは新しい下地に入っている。
      _tileManager.clearDisplayStaleTiles(
        layerKey,
        upToSequence: displaySequence,
      );
      setState(() {
        _compositeImage?.dispose();
        _compositeImage = img;
        _isCompositing = false;
      });
      if (_liveTiles.active &&
          _liveAwaitingComposite &&
          _strokePointer == null &&
          // 合成の途中で次のストロークが始まっていたら、その分は下地に
          // 入っていないので外さない（次の合成で外れる）。
          _liveTakenSequence <= displaySequence) {
        // 上のsetStateで描き直されるので、通知は要らない。
        _clearLiveTiles(notify: false);
      } else if (_liveTiles.active &&
          _liveTiles.bboxMode &&
          _strokePointer != null &&
          _liveTakenSequence <= displaySequence &&
          !_liveUpdating) {
        // A mid-stroke composite (the live region had grown over most
        // of the canvas): the new composite already shows the decoded
        // tiles, so drop them and shrink the live region back to the
        // newest piece. Segments not yet decoded stay.
        for (final img in _liveTiles.tiles.values) {
          img?.dispose();
        }
        _liveTiles.tiles.clear();
        Rect? dirty;
        final canvasPx = canvasPixelSizeOf(widget.project);
        for (final segment in _liveTiles.tipSegments) {
          dirty = expandLiveDirty(dirty, segment.bounds, canvasPx);
        }
        final predicted = _liveTiles.predicted;
        if (predicted != null) {
          dirty = expandLiveDirty(dirty, predicted.bounds, canvasPx);
        }
        _liveTiles.dirtyRect = dirty;
        _liveTiles.changed();
      }
      _scheduleExactBlend();
      // 上のレイヤーが今のレイヤーにクリッピングしていれば、新しい形で切り抜く。
      _refreshAboveClippedToCurrent();
      // 現在レイヤーが選択レイヤー自体の場合、たった今描いたストロークを
      // オーバーレイへも反映する（存在しない・別レイヤーの場合はキャッシュ
      // 済みの合成結果を返すだけなので軽量）。
      _refreshSelectionLayerOverlay();
      if (_compositePending) _scheduleComposite();
    });
  }

  /// ストロークで変わった所を画面へ出す。条件が合えば、キャンバス全体の
  /// 合成（toImage）を待たず、変わったタイルの画像だけを直前の合成画像の
  /// 上に重ねる（[_updateLiveTiles]）。合成はストロークの終わりに1回だけ
  /// 行われ、その結果が正確な絵になる。条件が合わないときは従来どおり
  /// イベントごとに合成を予約する。
  ///
  /// 以前は1イベントごとに合成を予約し、合成が終わるたびにsetStateで
  /// CanvasArea全体を作り直していた。差分合成（c8d68ff）で描き直すタイルは
  /// 減ったが、toImageはキャンバス全体サイズのラスタライズと画像の確保を
  /// 毎回行い、表示の更新はその完了待ち＋次のフレーム待ちになっていた。
  void _scheduleStrokeDisplay({bool stamped = true, Offset? pointOverride}) {
    // The newest segment is shown at once, in this event, without
    // waiting for the changed tiles to decode: that wait (decode,
    // then the next frame) was the visible lag behind a fast pen.
    _addTipSegment(pointOverride: pointOverride);
    if (stamped) _tipStampedSeq = _liveTiles.tipSeq;
    if (_liveTiles.active || _tryBeginLiveTiles()) {
      _updateLiveTiles();
      return;
    }
    // 重ね表示ができる状態で合成が実行中なら、次の合成を積まずに終わりを
    // 待つ（積むと合成が切れ目なく続き、重ね表示へ移れない。終わった後の
    // イベントで重ね表示が始まり、その間の変更もタイルで取り込む）。
    if (_liveEligible()) return;
    _scheduleComposite();
  }

  /// Adds the segment ending at the stroke's last effective point to
  /// the display, with a predicted piece one frame ahead, and notifies
  /// synchronously so it paints in the frame this event belongs to.
  void _addTipSegment({Offset? pointOverride}) {
    if (!_liveEligible() || !_drawingEngine.tipPreviewEligible) {
      _tipPoint = pointOverride ?? _drawingEngine.lastStrokePoint;
      return;
    }
    final point = pointOverride ?? _drawingEngine.lastStrokePoint;
    final contact = _lastStrokeContact;
    if (point == null || contact == null) return;
    final preview = _drawingEngine.tipPreviewAt(contact);
    if (preview == null || preview.alpha <= 0) {
      _tipPoint = point;
      return;
    }
    final from = _tipPoint ?? point;
    final color = _drawingEngine.currentColor.withValues(alpha: preview.alpha);
    final segment = _TipSegment(
      from: from,
      to: point,
      width: preview.diameter,
      color: color,
      blur: preview.blur,
      erase: _drawingEngine.isEraser,
      seq: ++_liveTiles.tipSeq,
    );
    _liveTiles.tipSegments.add(segment);
    final canvasPx = canvasPixelSizeOf(widget.project);
    _liveTiles.dirtyRect = expandLiveDirty(
      _liveTiles.dirtyRect,
      segment.bounds,
      canvasPx,
    );
    // One frame of prediction, from the last two segments and the
    // time between moves. It is replaced by the next real segment,
    // and cleared by a timer if the pen stops, so it never stays
    // drawn past a stopped pen.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final intervalMs = _lastMoveMs == null
        ? 0.0
        : (nowMs - _lastMoveMs!).toDouble();
    _lastMoveMs = nowMs;
    final previous = _tipPreviousPoint;
    final predictedEnd = previous == null
        ? null
        : predictedTipEnd(
            previous: previous,
            from: from,
            to: point,
            intervalMs: intervalMs,
            horizonMs: intervalMs.clamp(8.0, 16.7),
          );
    _liveTiles.predicted = predictedEnd == null
        ? null
        : _TipSegment(
            from: point,
            to: predictedEnd,
            width: preview.diameter,
            color: color,
            blur: preview.blur,
            erase: _drawingEngine.isEraser,
            seq: segment.seq,
          );
    if (_liveTiles.predicted != null) {
      _liveTiles.dirtyRect = expandLiveDirty(
        _liveTiles.dirtyRect,
        _liveTiles.predicted!.bounds,
        canvasPx,
      );
      _predictionTimer?.cancel();
      _predictionTimer = Timer(const Duration(milliseconds: 34), () {
        if (!mounted || _liveTiles.predicted == null) return;
        _liveTiles.predicted = null;
        _liveTiles.changed();
      });
    }
    _tipPreviousPoint = from;
    _tipPoint = point;
    _liveTiles.changed();
  }

  /// 重ね表示を始められるか。下地の合成画像が今のレイヤーの絵そのもので、
  /// 重ねたタイルだけで今の絵になる場合だけ始める：
  /// クリッピング・CPU合成モード・上のレイヤーのクリッピング・
  /// フィルターのプレビュー・選択の変形・メッシュ・移動・画像配置・
  /// 選択レイヤーでは始めない（従来の合成経路のまま）。
  bool _tryBeginLiveTiles() {
    if (_isCompositing || _compositePending || !_liveEligible()) {
      return false;
    }
    _liveLayerKey = _tileKeyFor(_layerId);
    _liveAwaitingComposite = false;
    _liveTiles.active = true;
    // The small live slice can carry the stroke only when laying the
    // composite again inside it is the identity: full opacity, the
    // normal blend, no tint. Otherwise the static scene below draws
    // the live tiles itself, with the layer's paint applied once.
    _liveTiles.bboxMode =
        _canvasViewSize != null &&
        _currentDisplayOpacity == 100 &&
        _currentDisplayBlendMode == LayerBlendMode.normal &&
        _currentCheckTint == null &&
        !_currentIsSelectionLayer;
    return true;
  }

  bool _liveEligible() {
    if (widget.project == null ||
        _compositeImage == null ||
        widget.currentLayerPreview != null ||
        widget.imagePlacement != null ||
        _aboveClipsToCurrent ||
        _showSelectionPreview ||
        meshSourceImage != null ||
        _moveStart != null ||
        _floatingSelectionImage != null) {
      return false;
    }
    final layer = _layers.where((l) => l.id == _layerId).firstOrNull;
    return layer != null &&
        !layer.hasClipping &&
        layer.type != LayerType.selection &&
        !LayerCompositor.requiresCpuBlend(_currentDisplayBlendMode);
  }

  /// 変わったタイルの画像を取り直して重ね表示へ渡す。タイルは並行して
  /// デコードし、その間に来た変更は終わってからまとめて取る。表示の
  /// 更新はsetStateではなくペインターへの通知だけなので、CanvasAreaの
  /// buildは走らない。デコードが追いついた区間の先端表示は外す。
  void _updateLiveTiles() {
    if (!_liveTiles.active) return;
    if (_liveUpdating) {
      _liveUpdatePending = true;
      return;
    }
    final layerKey = _liveLayerKey;
    if (layerKey == null) return;
    final stale = _tileManager.takeDisplayStaleTiles(layerKey);
    if (stale.isEmpty) return;
    _liveTakenSequence = _tileManager.displayStaleSequence;
    final tipSeqAtTake = math.min(_liveTiles.tipSeq, _tipStampedSeq);
    _liveUpdating = true;
    final generation = _liveGeneration;
    final watch = _strokeTimingEnabled ? (Stopwatch()..start()) : null;
    () async {
      final keys = [
        for (final tileKey in stale)
          (int.parse(tileKey.split(',')[0]), int.parse(tileKey.split(',')[1])),
      ];
      final images = await Future.wait([
        for (final key in keys)
          _tileManager.displayTileImage(layerKey, key.$1, key.$2),
      ]);
      if (watch != null) {
        watch.stop();
        _timingLiveCount++;
        _timingLiveUs += watch.elapsedMicroseconds;
        if (watch.elapsedMicroseconds > _timingLiveMaxUs) {
          _timingLiveMaxUs = watch.elapsedMicroseconds;
        }
      }
      _liveUpdating = false;
      if (!mounted || generation != _liveGeneration || !_liveTiles.active) {
        for (final img in images) {
          img?.dispose();
        }
        if (mounted && _liveUpdatePending && _liveTiles.active) {
          _liveUpdatePending = false;
          _updateLiveTiles();
        }
        return;
      }
      final canvasPx = canvasPixelSizeOf(widget.project);
      for (var i = 0; i < keys.length; i++) {
        _liveTiles.tiles[keys[i]]?.dispose();
        _liveTiles.tiles[keys[i]] = images[i];
        _liveTiles.dirtyRect = expandLiveDirty(
          _liveTiles.dirtyRect,
          Rect.fromLTWH(
            keys[i].$1 * TileManager.tileSize.toDouble(),
            keys[i].$2 * TileManager.tileSize.toDouble(),
            TileManager.tileSize.toDouble(),
            TileManager.tileSize.toDouble(),
          ),
          canvasPx,
        );
      }
      // The decoded tiles now show these segments exactly.
      _liveTiles.tipSegments.removeWhere((s) => s.seq <= tipSeqAtTake);
      _liveTiles.changed();
      _maybeFlushLiveTiles(canvasPx);
      if (_liveUpdatePending) {
        _liveUpdatePending = false;
        _updateLiveTiles();
      }
    }();
  }

  /// A long stroke's live region grows to the whole canvas, and the
  /// slice then re-rasters that much on every move. Once it covers
  /// most of the canvas, composite in the background; when that
  /// composite lands, the tiles it contains are dropped from the
  /// slice and the region shrinks back to the newest piece.
  void _maybeFlushLiveTiles(Size canvasPx) {
    final dirty = _liveTiles.dirtyRect;
    if (!_liveTiles.bboxMode || dirty == null || _strokePointer == null) {
      return;
    }
    if (dirty.width * dirty.height < canvasPx.width * canvasPx.height * 0.6) {
      return;
    }
    _scheduleComposite();
  }

  void _clearLiveTiles({bool notify = true}) {
    _liveGeneration++;
    _liveTakenSequence = 0;
    _liveLayerKey = null;
    _liveAwaitingComposite = false;
    _liveUpdatePending = false;
    _predictionTimer?.cancel();
    _tipPoint = null;
    _tipPreviousPoint = null;
    _lastMoveMs = null;
    _liveTiles.clear(notify: notify);
  }

  /// 選択レイヤー（LayerType.selection、pixelLayerTypesから除外されて
  /// いるため通常合成には現れない）が存在する場合、その内容を単体で合成
  /// してオーバーレイ表示用に保持する。TileManager.compositeLayerToImage
  /// 自体がレイヤーごとにキャッシュされているため、対象レイヤーの内容が
  /// 変わっていなければ再デコードは発生しない。
  Future<void> _refreshSelectionLayerOverlay() async {
    final selectionLayer = _layers
        .where((l) => l.type == LayerType.selection)
        .firstOrNull;
    if (selectionLayer == null) {
      if (_selectionLayerOverlayImage != null) {
        final old = _selectionLayerOverlayImage;
        setState(() {
          _selectionLayerOverlayImage = null;
          _selectionLayerContourPath = null;
          _selectionLayerContourMetrics = null;
          _selectionLayerContourOf = null;
        });
        old?.dispose();
      }
      return;
    }
    if (_isRefreshingSelectionLayerOverlay) return;
    _isRefreshingSelectionLayerOverlay = true;
    final targetRevision = _layerTargetRevision;
    final img = await _tileManager.compositeLayerToImage(
      _tileKeyFor(selectionLayer.id),
    );
    _isRefreshingSelectionLayerOverlay = false;
    if (!mounted) {
      img.dispose();
      return;
    }
    if (targetRevision != _layerTargetRevision) {
      img.dispose();
      _refreshSelectionLayerOverlay();
      return;
    }
    setState(() {
      _selectionLayerOverlayImage?.dispose();
      _selectionLayerOverlayImage = img;
    });
  }

  /// The selection layer's edge, for the moving dashed line shown while
  /// another layer is in use. Worked out once per composed image (the
  /// composition itself is cached, so an unchanged layer costs nothing).
  Future<void> _refreshSelectionLayerContour(ui.Image img) async {
    if (identical(_selectionLayerContourOf, img)) return;
    _selectionLayerContourOf = img;
    final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (!mounted || !identical(_selectionLayerOverlayImage, img)) return;
    final rgba = bytes?.buffer.asUint8List();
    if (rgba == null || rgba.length < img.width * img.height * 4) return;
    final mask = Uint8List(img.width * img.height);
    for (var i = 0; i < mask.length; i++) {
      if (rgba[i * 4 + 3] != 0) mask[i] = 255;
    }
    final path = selectionContourPath(mask, img.width, img.height);
    setState(() {
      _selectionLayerContourPath = path;
      _selectionLayerContourMetrics = path.computeMetrics().toList();
    });
  }

  /// The autofill check colour of each autofill layer in [layers] (empty in
  /// the normal view): numbered from the bottom, as the parts are, so a
  /// layer keeps its colour whichever layer is selected.
  Map<String, int> _autofillCheckTints(List<Layer> layers) {
    final checkMode = widget.autofillCheckMode;
    if (checkMode == AutofillCheckMode.normal) return const {};
    final byId = {for (final layer in layers) layer.id: layer};
    final tints = <String, int>{};
    var partIndex = 0;
    for (var i = layers.length - 1; i >= 0; i--) {
      final layer = layers[i];
      if (layer.type != LayerType.autoFill) continue;
      if (inheritedLayerOpacity(layer, byId) == 0) continue;
      tints[layer.id] = autofillCheckColor(checkMode, partIndex++);
    }
    return tints;
  }

  /// 現在レイヤーより手前（above）／奥（below）にあるレイヤー群を、
  /// 不透明度・ブレンドモード・クリッピングを反映して合成しておく
  /// ドラッグ中の移動・変形プレビューでは現在レイヤーの画像
  /// （_compositeImage）だけを動かせば済むよう、あえて現在レイヤーを含めず
  /// 前後に分けてキャッシュする。
  ///
  /// レイヤーの追加・削除・並び替え・表示切替・不透明度・ブレンドモード変更は
  /// ProjectServiceを経由するため、[force]がfalseの場合は直前に取得した
  /// レイヤー一覧と参照が変わっていない限り再合成をスキップする（低スペック
  /// 端末対策）。
  Future<void> _recomposeSurroundings({bool force = false}) async {
    final project = widget.project;
    if (project == null) return;
    if (_isComposingSurroundings) {
      _forceSurroundingsAfterCurrent |= force;
      return;
    }
    final ps = context.read<ProjectService>();
    final sceneId = widget.sceneId;
    final frame = widget.currentFrame;
    final manager = _tileManager;
    final targetRevision = _layerTargetRevision;
    // Drawn in the scene's 重なり順 (a timeline text in front of the
    // drawing, a video behind it), as in the timeline and the export.
    final layers = ps.displayLayersOf(project.id, sceneId, frame);
    if (!force && _sameLayerList(_layers, layers)) return;
    String? clipOf(List<Layer> list) {
      final index = list.indexWhere((layer) => layer.id == _layerId);
      return index >= 0 && list[index].hasClipping
          ? findClipSourceLayerId(list, index)
          : null;
    }

    final clipChanged = clipOf(_layers) != clipOf(layers);
    _layers = layers;
    if (clipChanged) _scheduleComposite();
    _isComposingSurroundings = true;

    final idx = layers.indexWhere((l) => l.id == _layerId);
    _aboveClipsToCurrent = _clipsToLayer(layers, idx);
    final w = manager.canvasWidth;
    final h = manager.canvasHeight;
    String keyOf(Layer layer) =>
        ps.tileKeyFor(project.id, sceneId, frame, layer.id);
    LayerKeyframe? groupKf(Layer layer) =>
        _groupKeyframeOf(ps, project.id, sceneId, frame, layer);

    // 自動塗り確認表示：どのレイヤーを選んでいても、自動塗りレイヤーは
    // すべて確認の色（重なり順はそのまま。表示だけ）。
    final checkTints = _autofillCheckTints(layers);
    _checkTints = checkTints;
    int? tintOf(Layer layer) => checkTints[layer.id];
    final belowImg = await LayerCompositor.composite(
      manager,
      layers,
      keyOf,
      w,
      h,
      shouldRender: (_, i) => i > idx,
      keyframeOf: (l) => _keyframeOf(l, frame),
      groupKeyframeOf: groupKf,
      transformOf: ps.frameKeyframes(project.id, sceneId, frame).transformOf,
      meshOf: ps.frameKeyframes(project.id, sceneId, frame).meshOf,
      // The paper takes part in the blending, as in the export.
      paperColor: _paperColor,
      // オニオンスキンは紙のすぐ上・今のコマのすべてのレイヤーの下
      // （表示だけ。レイヤーの絵と、紙の上での合成モードの効き方は
      // オニオンスキンを切ったときと同じ）。
      underlay: _paintOnionUnderlay,
      tintOf: tintOf,
    );
    if (!mounted) {
      belowImg.dispose();
      _isComposingSurroundings = false;
      return;
    }
    // The whole list, drawing only the layers above: a layer clipped to the
    // current layer (or to one below it) finds its clipping base there.
    final abovePicture = await LayerCompositor.compositeToPicture(
      manager,
      layers,
      keyOf,
      w,
      h,
      shouldRender: (_, i) => i < idx,
      keyframeOf: (l) => _keyframeOf(l, frame),
      groupKeyframeOf: groupKf,
      transformOf: ps.frameKeyframes(project.id, sceneId, frame).transformOf,
      meshOf: ps.frameKeyframes(project.id, sceneId, frame).meshOf,
      tintOf: tintOf,
    );
    if (!mounted) {
      belowImg.dispose();
      abovePicture.dispose();
      _isComposingSurroundings = false;
      return;
    }
    final pending = _forceSurroundingsAfterCurrent;
    _forceSurroundingsAfterCurrent = false;
    _isComposingSurroundings = false;
    if (targetRevision != _layerTargetRevision) {
      belowImg.dispose();
      abovePicture.dispose();
      _recomposeSurroundings(force: true);
      return;
    }
    setState(() {
      _belowImage?.dispose();
      _belowImage = belowImg;
      _abovePicture?.dispose();
      _abovePicture = abovePicture;
    });
    _scheduleExactBlend();
    // レイヤー一覧が変わった（追加・削除・並び替え・レイヤー切替）ため、
    // 選択レイヤーのオーバーレイも合わせて確認し直す。
    _refreshSelectionLayerOverlay();
    // 合成中にさらに変更があった場合に備えて再チェック
    _recomposeSurroundings(force: pending);
  }

  LayerKeyframe? _groupKeyframeOf(
    ProjectService ps,
    String projectId,
    String sceneId,
    int frame,
    Layer layer,
  ) {
    final group = ps.groupContainingLayer(projectId, sceneId, layer.id);
    if (group == null || group.keyframes.isEmpty) return null;
    return _layerKeyframeEngine.valueAt(group.keyframes, frame);
  }

  /// [index]のレイヤーより上に、そのレイヤーへクリッピングしたレイヤーが
  /// あるか。
  static bool _clipsToLayer(List<Layer> layers, int index) {
    if (index < 0) return false;
    final id = layers[index].id;
    for (var i = index - 1; i >= 0; i--) {
      if (!layers[i].hasClipping) continue;
      if (findClipSourceLayerId(layers, i) == id) return true;
    }
    return false;
  }

  /// 今のレイヤーにクリッピングした上のレイヤーを、今のレイヤーの新しい形で
  /// 描き直す（描く・変形する・外から書き換えたとき。上の絵だけを作り直す）。
  Future<void> _refreshAboveClippedToCurrent() async {
    final project = widget.project;
    if (project == null || !_aboveClipsToCurrent) return;
    if (_isComposingSurroundings) {
      // 作り直している最中の絵は、前の形を読んだかもしれない。
      _forceSurroundingsAfterCurrent = true;
      return;
    }
    if (_refreshingAbove) {
      _refreshAboveAgain = true;
      return;
    }
    _refreshingAbove = true;
    final ps = context.read<ProjectService>();
    final layers = _layers;
    final idx = layers.indexWhere((l) => l.id == _layerId);
    final sceneId = widget.sceneId;
    final frame = widget.currentFrame;
    final manager = _tileManager;
    final targetRevision = _layerTargetRevision;
    final picture = await LayerCompositor.compositeToPicture(
      manager,
      layers,
      (layer) => ps.tileKeyFor(project.id, sceneId, frame, layer.id),
      manager.canvasWidth,
      manager.canvasHeight,
      shouldRender: (_, i) => i < idx,
      keyframeOf: (l) => _keyframeOf(l, frame),
      groupKeyframeOf: (l) =>
          _groupKeyframeOf(ps, project.id, sceneId, frame, l),
      transformOf: ps.frameKeyframes(project.id, sceneId, frame).transformOf,
      meshOf: ps.frameKeyframes(project.id, sceneId, frame).meshOf,
      tintOf: (l) => _checkTints[l.id],
    );
    _refreshingAbove = false;
    if (!mounted ||
        targetRevision != _layerTargetRevision ||
        !identical(layers, _layers)) {
      // レイヤー・コマが替わった：上の絵は_recomposeSurroundingsが作る。
      picture.dispose();
      _refreshAboveAgain = false;
      return;
    }
    setState(() {
      _abovePicture?.dispose();
      _abovePicture = picture;
    });
    if (_refreshAboveAgain) {
      _refreshAboveAgain = false;
      _refreshAboveClippedToCurrent();
    }
  }

  /// The paper colour when the canvas shows the project's background (not
  /// the transparency checkerboard) and it is opaque; null otherwise.
  int? get _paperColor {
    final project = widget.project;
    if (project == null || widget.background != CanvasBackground.white) {
      return null;
    }
    return (project.backgroundColor >>> 24) == 0xFF
        ? project.backgroundColor
        : null;
  }

  /// The blend mode the current layer is shown with: the filter preview's
  /// own while one is shown, otherwise the layer's.
  LayerBlendMode get _currentDisplayBlendMode {
    // 自動塗り確認表示の色は、普通の合成で重ねる（ほかの自動塗りと同じ）。
    if (_currentCheckTint != null) return LayerBlendMode.normal;
    return (widget.currentLayerPreview != null
            ? widget.currentLayerPreviewBlendMode
            : null) ??
        _layers.where((l) => l.id == _layerId).firstOrNull?.blendMode ??
        LayerBlendMode.normal;
  }

  /// The autofill check colour of the current layer, or null.
  int? get _currentCheckTint =>
      widget.autofillCheckMode == AutofillCheckMode.normal
      ? null
      : _checkTints[_layerId];

  int get _currentDisplayOpacity {
    final layer = _layers.where((l) => l.id == _layerId).firstOrNull;
    if (layer == null) return 100;
    // The selected layer is drawn outside the normal layer compositor.
    // Hidden artwork must remain in its own thumbnail, not on the canvas.
    return inheritedLayerOpacity(layer, {
      for (final item in _layers) item.id: item,
    });
  }

  /// What the exact blend of the current layer is made from now, or null
  /// when the current layer's mode needs none.
  (ui.Image, ui.Image, LayerBlendMode, int)? get _exactBlendInputs {
    final mode = _currentDisplayBlendMode;
    if (!LayerCompositor.requiresCpuBlend(mode)) return null;
    final below = _belowImage;
    final source = widget.currentLayerPreview ?? _compositeImage;
    if (below == null || source == null) return null;
    return (below, source, mode, _currentDisplayOpacity);
  }

  /// Brings [_exactBlend] up to date with [_exactBlendInputs], one at a time
  /// (a run started meanwhile waits and then takes the latest inputs).
  void _scheduleExactBlend() {
    final inputs = _exactBlendInputs;
    if (inputs == null) {
      if (_exactBlend != null) {
        _exactBlend!.dispose();
        _exactBlend = null;
        _exactBlendKey = null;
      }
      return;
    }
    if (_exactBlendKey == inputs) return;
    if (_exactBlendRunning) {
      _exactBlendAgain = true;
      return;
    }
    _exactBlendRunning = true;
    final (below, source, mode, opacity) = inputs;
    final belowCopy = below.clone();
    final sourceCopy = source.clone();
    LayerCompositor.blendOnto(
          belowCopy,
          sourceCopy,
          mode,
          opacityPercent: opacity,
        )
        .then((image) {
          if (!mounted || _exactBlendInputs != inputs) {
            image.dispose();
            return;
          }
          setState(() {
            _exactBlend?.dispose();
            _exactBlend = image;
            _exactBlendKey = inputs;
          });
        })
        .whenComplete(() {
          belowCopy.dispose();
          sourceCopy.dispose();
          _exactBlendRunning = false;
          if (_exactBlendAgain && mounted) {
            _exactBlendAgain = false;
            _scheduleExactBlend();
          }
        });
  }

  /// レイヤーキーフレーム（パーツ単位アニメーション）を現在フレームで補間する。
  LayerKeyframe? _keyframeOf(Layer layer, [int? frameIndex]) =>
      layer.keyframes.isEmpty
      ? null
      : _layerKeyframeEngine.valueAt(
          layer.keyframes,
          frameIndex ?? widget.currentFrame,
        );

  bool _sameLayerList(List<Layer> a, List<Layer> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// オニオンスキン用の前後フレーム画像を合成する。対象レイヤーは通常レイヤーと
  /// 自動塗り用線画レイヤーのみ（共通・テキスト・自動塗り・タイムライン
  /// 素材レイヤーは対象外）。
  /// オニオンスキンの絵を作ったときのシーンのコマの一覧と、使ったタイルの
  /// キー。コマを消す・足す・並べ替える（今のコマの番号は同じまま）と、前後の
  /// コマが入れ替わるのに絵を作り直さず、消したコマの影が残っていた。
  List<Object>? _onionFrameList;
  Set<String> _onionKeys = const {};
  int _onionGeneration = 0;
  Timer? _onionRefresh;

  List<Object>? _sceneFramesNow() {
    final project = widget.project;
    if (project == null) return null;
    final scene = _projects
        .scenesOf(project.id)
        .where((s) => s.id == widget.sceneId)
        .firstOrNull;
    return scene?.frames;
  }

  bool _onionFramesChanged() => !identical(_sceneFramesNow(), _onionFrameList);

  Future<void> _buildOnionImages() async {
    final generation = ++_onionGeneration;
    _onionFrameList = _sceneFramesNow();
    if (!widget.onionSkinSettings.enabled) {
      _onionKeys = const {};
      if (_onionImages.isNotEmpty) {
        setState(() {
          for (final img in _onionImages.values) {
            img.dispose();
          }
          _onionImages.clear();
          _onionImagesView = const {};
        });
        _recomposeSurroundings(force: true);
      }
      return;
    }
    final project = widget.project;
    if (project == null) return;
    final offsets = _onionSkinEngine.getVisibleFrameOffsets(
      widget.onionSkinSettings,
    );
    final ps = context.read<ProjectService>();
    final w = _tileManager.canvasWidth;
    final h = _tileManager.canvasHeight;
    final newImages = <int, ui.Image>{};
    final keys = <String>{};
    // The frames before and after are the drawings before and after: the
    // held cells of a drawing show that same drawing.
    final frames = ps.sceneOf(project.id, widget.sceneId)?.frames ?? const [];
    final drawings = [
      for (var i = 0; i < frames.length; i++)
        if (i == 0 || !frames[i].held) i,
    ];
    final here = drawings.indexOf(
      drawnFrameIndexIn(frames, widget.currentFrame),
    );
    for (final offset in offsets) {
      final at = here + offset;
      if (here < 0 || at < 0 || at >= drawings.length) continue;
      final frameIdx = drawings[at];
      final layers = ps.displayLayersOf(project.id, widget.sceneId, frameIdx);
      if (layers.isEmpty) continue;
      for (final l in layers) {
        if (l.type == LayerType.normal || l.type == LayerType.autoFillLineart) {
          keys.add(_tileKeyFor(l.id, frameIndex: frameIdx));
        }
      }
      newImages[offset] = await LayerCompositor.composite(
        _tileManager,
        layers,
        (l) => _tileKeyFor(l.id, frameIndex: frameIdx),
        w,
        h,
        shouldRender: (layer, _) =>
            layer.type == LayerType.normal ||
            layer.type == LayerType.autoFillLineart,
        keyframeOf: (layer) => _keyframeOf(layer, frameIdx),
        groupKeyframeOf: (layer) {
          final group = ps.groupContainingLayer(
            project.id,
            widget.sceneId,
            layer.id,
          );
          if (group == null || group.keyframes.isEmpty) return null;
          return _layerKeyframeEngine.valueAt(group.keyframes, frameIdx);
        },
        transformOf: ps
            .frameKeyframes(project.id, widget.sceneId, frameIdx)
            .transformOf,
        meshOf: ps.frameKeyframes(project.id, widget.sceneId, frameIdx).meshOf,
      );
    }
    if (!mounted || generation != _onionGeneration) {
      for (final img in newImages.values) {
        img.dispose();
      }
      return;
    }
    _onionKeys = keys;
    setState(() {
      for (final img in _onionImages.values) {
        img.dispose();
      }
      _onionImages
        ..clear()
        ..addAll(newImages);
      _onionImagesView = Map.unmodifiable(_onionImages);
    });
    // 下のレイヤーの絵（紙・オニオンスキン・下のレイヤー）を作り直す。
    _recomposeSurroundings(force: true);
  }

  /// 下のレイヤーの絵の、紙のすぐ上に前後のコマの影を描く（遠いコマから順に、
  /// 近いコマを上に。色・濃さはオニオンスキンの設定どおり）。
  void _paintOnionUnderlay(ui.Canvas canvas, Rect bounds) {
    final settings = widget.onionSkinSettings;
    final images = _onionImagesView;
    if (!settings.enabled || images.isEmpty) return;
    final order = images.keys.toList()
      ..sort((a, b) => b.abs().compareTo(a.abs()));
    for (final offset in order) {
      if (offset == 0) continue;
      final img = images[offset]!;
      final opacity = _onionSkinEngine.getOpacityForFrame(settings, offset);
      if (opacity <= 0) continue;
      final color = _onionSkinEngine.getColorForFrame(settings, offset);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        bounds,
        Paint()
          ..colorFilter = ui.ColorFilter.mode(
            color.withValues(alpha: color.a * opacity),
            BlendMode.srcIn,
          ),
      );
    }
  }

  // ─── build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (widget.viewInfo != null || widget.navigatorViewport != null) {
      // 窓の大きさが変わると、同じ表示でも実際の倍率が変わる。
      WidgetsBinding.instance.addPostFrameCallback((_) => _publishViewInfo());
    }
    final settings = context.watch<SettingsService>();
    final theme = context.watch<ThemeService>().current;
    final currentBrush = context.watch<BrushService>().currentBrush;
    final pixelBrushActive =
        currentBrush?.pixelMode == true &&
        ((widget.currentTool == DrawingTool.pen &&
                (widget.currentSubTool == PenSubTool.brush ||
                    widget.currentSubTool == PenSubTool.tone ||
                    widget.currentSubTool == PenSubTool.stamp)) ||
            widget.currentTool == DrawingTool.eraser ||
            widget.currentTool == DrawingTool.ruler ||
            widget.currentTool == DrawingTool.shape);
    // ブラシ径の円を出すツール（太さを持つ描画系）。フィルター調整中・
    // 画像配置中は出さない。
    final showBrushHoverCursor =
        !widget.lockToolInput &&
        widget.imagePlacement == null &&
        switch (widget.currentTool) {
          DrawingTool.pen ||
          DrawingTool.eraser ||
          DrawingTool.finger ||
          DrawingTool.blur ||
          DrawingTool.mosaic ||
          DrawingTool.ruler ||
          DrawingTool.shape => true,
          _ => false,
        };
    final canvasCursor = switch (widget.currentTool) {
      DrawingTool.pan => SystemMouseCursors.grab,
      DrawingTool.text => SystemMouseCursors.text,
      DrawingTool.move || DrawingTool.meshTransform => SystemMouseCursors.move,
      _ when showBrushHoverCursor => SystemMouseCursors.precise,
      _ => SystemMouseCursors.basic,
    };
    return MouseRegion(
      cursor: canvasCursor,
      onExit: (_) => _hoverPosition.value = null,
      child: GestureDetector(
        // 2本指タップ
        onSecondaryTap: () => _handleGesture(context, settings.twoFingerTap),
        child: Listener(
          // Keep the entire CanvasArea viewport hit-testable even after the
          // painted canvas has been zoomed down to 1/100. With the default
          // deferToChild behavior, the transformed child itself becomes the
          // gesture target, so a second pinch cannot start outside the tiny
          // 1/10 canvas and the documented 1/100 minimum is unreachable.
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (e.kind == PointerDeviceKind.touch ||
                e.kind == PointerDeviceKind.stylus) {
              final edgeSide = _edgeDoubleTapSide(e.localPosition.dx);
              // メッシュ変形では操作ハンドル（格子点）自体がキャンバス端に
              // 置かれる。端ダブルタップ専用ゾーンを先に奪うと端の格子点が
              // タッチ不能になるため、このツールではツール側へポインターを
              // 優先して渡す。フレーム送りは他ツールでは従来通り有効。
              final transformNeedsEdge =
                  widget.currentTool == DrawingTool.meshTransform;
              // Not while a filter is adjusted: its preview is of this frame.
              if (edgeSide != null &&
                  !transformNeedsEdge &&
                  !widget.lockToolInput) {
                _handleEdgeZoneTap(edgeSide);
                return;
              }
            }
            if (e.kind == PointerDeviceKind.touch) {
              _touchCount++;
              _activeTouchPositions[e.pointer] = e.localPosition;
              _trackSwipeContact(e, settings.twoFingerSwipe);
              _multiTouchTapTracker.pointerDown(
                e.pointer,
                e.localPosition,
                DateTime.now(),
              );
              // 2本目の指：断った1本目は拡大・移動・タップの一部だった。
              if (_activeTouchPositions.length >= 2) {
                _lockedNoticePointer = null;
                _lockedNoticeDownPosition = null;
              }
              if (_activeTouchPositions.length >= 2 && _canTouchTransform) {
                _touchTransformActive = true;
                // 2本指目が触れた時点で、既存の1本指用の長押しスポイト保留は
                // 変形操作の意図と衝突するため解除する。
                _disarmHoldEyedropper();
                if (_bucketGesture != null) _cancelBucket();
                // A lens-area stroke started by the first finger is a zoom.
                _abandonLensMaskEdit();
                // So is a stroke drawing the selection.
                _abandonSelectionPaint();
                // 1本目の指で描き始めた線も拡大・移動の一部だった。描きかけを
                // 丸ごと戻す（残すと線と取り消しの記録が残った。スワイプ・
                // 指の取り上げと同じ）。
                for (final pointer in _activeTouchPositions.keys.toList()) {
                  if (pointer == e.pointer) continue;
                  if (_toolHandledPointers.remove(pointer)) {
                    _cancelToolPointer(pointer);
                  }
                }
              }
              // 2本指以上でのキャンバス操作モード中は、この指を描画ツールへ
              // 渡さない（複数指での誤描画・二重ストローク防止）。
              if (_touchTransformActive) return;
            }
            _toolHandledPointers.add(e.pointer);
            _onPointerDown(e);
          },
          onPointerMove: (e) {
            if (e.kind == PointerDeviceKind.mouse ||
                e.kind == PointerDeviceKind.stylus ||
                e.kind == PointerDeviceKind.invertedStylus) {
              _hoverPosition.value = e.localPosition;
            }
            if (e.pointer == _lockedNoticePointer &&
                (e.localPosition - _lockedNoticeDownPosition!).distance >
                    kTouchSlop) {
              _notifyLockedLayerForTouch();
            }
            if (e.kind == PointerDeviceKind.touch &&
                _activeTouchPositions.containsKey(e.pointer)) {
              _multiTouchTapTracker.pointerMove(e.pointer, e.localPosition);
              if (_touchTransformActive) {
                if (_activeTouchPositions.length >= 2 && _canTouchTransform) {
                  _applyMultiTouchTransform(e.pointer, e.localPosition);
                }
                _activeTouchPositions[e.pointer] = e.localPosition;
                return;
              }
              _activeTouchPositions[e.pointer] = e.localPosition;
            }
            if (!_toolHandledPointers.contains(e.pointer)) return;
            _onPointerMove(e);
          },
          onPointerUp: (e) {
            final touchTransform =
                e.kind == PointerDeviceKind.touch && _touchTransformActive;
            if (e.pointer == _lockedNoticePointer) _notifyLockedLayerForTouch();
            MultiTouchTapKind? completedTap;
            if (e.kind == PointerDeviceKind.touch) {
              _touchCount = (_touchCount - 1).clamp(0, 10);
              if (_activeTouchPositions.length == 2 &&
                  _activeTouchPositions.containsKey(e.pointer)) {
                _recognizeSwipe(e);
              }
              _activeTouchPositions.remove(e.pointer);
              completedTap = _multiTouchTapTracker.pointerUp(
                e.pointer,
                DateTime.now(),
              );
              // 全ての指が離れて初めて、次のタッチを新規の描画として扱えるように戻す。
              if (_activeTouchPositions.isEmpty) {
                _touchTransformActive = false;
                _finishSwipe();
              }
            }
            if (completedTap == MultiTouchTapKind.twoFinger) {
              _handleGesture(context, settings.twoFingerTap);
            } else if (completedTap == MultiTouchTapKind.threeFinger) {
              _handleGesture(context, settings.threeFingerTap);
            } else if (completedTap == MultiTouchTapKind.fourOrMoreFinger) {
              _handleGesture(context, settings.fourOrMoreFingerTap);
            }
            if (!_toolHandledPointers.remove(e.pointer)) {
              _inputHandler.onPointerUp(e);
              return;
            }
            _onPointerUp(e, touchTransform: touchTransform);
          },
          onPointerCancel: (e) {
            if (e.pointer == _secondaryPanPointer) {
              _secondaryPanPointer = null;
              _secondaryPanStart = null;
              _secondaryPanLast = null;
              _secondaryPanMoved = false;
            }
            if (e.pointer == _lockedNoticePointer) {
              _lockedNoticePointer = null;
              _lockedNoticeDownPosition = null;
            }
            if (e.kind == PointerDeviceKind.touch) {
              _touchCount = (_touchCount - 1).clamp(0, 10);
              _activeTouchPositions.remove(e.pointer);
              _multiTouchTapTracker.pointerCancel(e.pointer);
              _possibleSwipe = null;
              _completedSwipe = null;
              if (_activeTouchPositions.isEmpty) {
                _touchTransformActive = false;
                _firstSwipeContact = null;
              }
            }
            _inputHandler.onPointerUp(e);
            _disarmHoldEyedropper(e.pointer);
            if (_toolHandledPointers.remove(e.pointer)) {
              if (_isSelectionTool && _selectionTransformActive) {
                setState(_endSelectionGesture);
              }
              _cancelToolPointer(e.pointer);
            }
            if (e.pointer == _anchorPointer || e.pointer == _anchorAddPointer) {
              _abandonAnchorEdit(widget.autoLineartEditor);
            }
            if (e.pointer == _gizmoPointer) _endFilterGizmoDrag();
            if (e.pointer == _lensPointer) _abandonLensMaskEdit();
            if (e.pointer == _selectionPaintPointer) _abandonSelectionPaint();
          },
          onPointerHover: (e) {
            _hoverPosition.value = e.localPosition;
          },
          onPointerSignal: _handlePointerSignal,
          // Flutter標準のInteractiveViewerは回転ジェスチャーに対応していない
          // ため、上のonPointerDown/Move/Upで独自にパン・ピンチズーム・回転を
          // 計算し、_transformControllerの値を直接更新してTransformで反映する
          // （挙動はInteractiveViewer(constrained:true・既定のClip.hardEdge)
          // と同等）。
          // 表示の反転は紙の真ん中が軸なので、ウィジェットの大きさが要る
          // （ビルド中はcontext.sizeを読めない）。
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                AnimatedBuilder(
                  animation: _transformController,
                  builder: (context, _) => _buildCanvasView(
                    context,
                    theme: theme,
                    pixelBrushActive: pixelBrushActive,
                    size:
                        constraints.hasBoundedWidth &&
                            constraints.hasBoundedHeight
                        ? constraints.biggest
                        : null,
                    view:
                        constraints.hasBoundedWidth &&
                            constraints.hasBoundedHeight
                        ? _shownView(constraints.biggest)
                        : _transformController.value,
                  ),
                ),
                // マウス・ペンのホバー位置へブラシ径の円を出す。描画中も
                // 位置を追うので、太さの見当が付けられる。
                ValueListenableBuilder<Offset?>(
                  valueListenable: _hoverPosition,
                  builder: (context, hover, _) {
                    if (hover == null || !showBrushHoverCursor) {
                      return const SizedBox.shrink();
                    }
                    final knownSize =
                        constraints.hasBoundedWidth &&
                            constraints.hasBoundedHeight
                        ? constraints.biggest
                        : null;
                    final a = _canvasPosition(hover, knownSize);
                    final b = _canvasPosition(
                      hover + const Offset(10, 0),
                      knownSize,
                    );
                    final canvasPerScreen = (b - a).distance / 10;
                    if (!(canvasPerScreen > 0)) {
                      return const SizedBox.shrink();
                    }
                    final brushSize = currentBrush?.size;
                    if (brushSize == null) return const SizedBox.shrink();
                    final diameter = (brushSize / canvasPerScreen)
                        .clamp(0.0, 2000.0)
                        .toDouble();
                    return Positioned(
                      left: hover.dx - diameter / 2,
                      top: hover.dy - diameter / 2,
                      child: BrushHoverCursor(diameter: diameter),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// キャンバスの絵（[view]＝画面に映す変換。表示の反転を含む）。
  /// 背景・下レイヤー・現在レイヤー（below）、ストロークで変わった
  /// 範囲だけ（live）、上レイヤーと操作用の重ね描き（above）の
  /// 3つのRepaintBoundaryに分け、ストローク中はliveだけを
  /// 再ラスタする。liveが担えない条件ではbelowが従来どおり
  /// 変わったタイルを描く。
  Widget _buildCanvasView(
    BuildContext context, {
    required AppThemePreset theme,
    required bool pixelBrushActive,
    required Matrix4 view,
    required Size? size,
  }) {
    _canvasViewSize = size;
    _CanvasPainter painterFor(
      _CanvasPart part, {
      Rect? liveRect,
      Listenable? repaint,
    }) => _CanvasPainter(
      part: part,
      liveRect: liveRect,
      fullSize: size,
      repaint: repaint,
      project: widget.project,
      paperLift: widget.paperLift,
      background: widget.background,
      transform: view,
      compositeImage: _showSelectionPreview
          ? _selectionBasePreview
          : widget.currentLayerPreview ?? _compositeImage,
      // フィルターのプレビューや選択の変形プレビューの上には重ねない。
      liveStrokeTiles:
          widget.currentLayerPreview == null && !_showSelectionPreview
          ? _liveTiles
          : null,
      belowImage: _belowImage,
      abovePicture: _abovePicture,
      exactCurrentBlend:
          !_showSelectionPreview &&
              _exactBlendKey != null &&
              _exactBlendKey == _exactBlendInputs
          ? _exactBlend
          : null,
      currentLayerOpacity: _currentDisplayOpacity,
      currentLayerTint: _currentCheckTint,
      currentLayerBlendMode:
          (widget.currentLayerPreview != null
              ? widget.currentLayerPreviewBlendMode
              : null) ??
          _layers.where((l) => l.id == _layerId).firstOrNull?.blendMode ??
          LayerBlendMode.normal,
      onionImages: _onionImagesView,
      onionSettings: widget.onionSkinSettings,
      onionEngine: _onionSkinEngine,
      selectionStart: _selectionStart,
      selectionEnd: _selectionEnd,
      selectionOverlayImage: _selectionOverlayImage,
      selectionClip: _selectionClip,
      // Not the previous shape's edge while the new one is worked out.
      selectionLayerContourPath:
          identical(_selectionLayerContourOf, _selectionLayerOverlayImage)
          ? _selectionLayerContourPath
          : null,
      selectionLayerContourMetrics: _selectionLayerContourMetrics,
      currentIsSelectionLayer: _currentIsSelectionLayer,
      editingSelectionLayer: widget.editsSelection,
      selectionContourPath: _selectionContourForDisplay(context),
      selectionContourMetrics: _selectionContourMetrics,
      selectionAntsPhase: _selectionAntsPhase,
      lensMaskImage: widget.filterLensMask == null ? null : _lensMaskImage,
      lensStroke: _lensStroke,
      lensStrokeScreenRadius: widget.filterLensMask?.brushRadius ?? 0,
      lensStrokeErases:
          widget.filterLensMask?.tool == FilterLensMaskTool.eraser,
      selectionPaintStroke: _selectionPaintStroke,
      selectionPaintRadius: _selectionPaintRadius,
      selectionPaintErases: _selectionPaintErases,
      lassoPoints: _lassoPoints,
      activeRuler: widget.activeRuler,
      shapeKind: widget.shapeKind,
      shapeStart: _shapeStart,
      shapeEnd: _shapeEnd,
      shapePen: _shapeStart == null ? null : _shapePreviewPen(),
      moveDelta: _moveStart == null ? null : _moveDelta,
      textDragRect: _textDragDelta == null
          ? null
          : _textGrabbed?.shift(_textDragDelta!),
      floatingSelectionImage: _showSelectionPreview
          ? _floatingSelectionImage
          : null,
      selectionTransformLive: _selectionTransformLive,
      selectionTransformBounds: _selectionTransformBounds,
      selectionOverlayTransform: _selectionOverlayFollow,
      // 選択範囲がある間は、掴む前からハンドルを描いておく
      // （何ができるか画面に出ていないと使われないため）。
      // 変形中は上のselectionTransformBoundsの枠を描くので出さない。
      // While a filter is adjusted its own UI has the canvas.
      selectionAffordanceBounds:
          _isSelectionTool &&
              !_selectionTransformActive &&
              !widget.lockToolInput
          ? _selectionMaskBounds()
          : null,
      imagePlacement: widget.imagePlacement,
      placementOpacityLocked:
          widget.imagePlacement?.replaceLayerId != null &&
          _layers.any((l) => l.id == _layerId && l.opacityLocked),
      meshRows: meshRows,
      meshCols: meshCols,
      meshControlPoints: meshControlPoints,
      meshSourceImage: meshSourceImage,
      meshBaseImage: _meshBaseImage,
      meshSourceBounds: _meshSourceBounds,
      showMeshHandles: widget.currentTool == DrawingTool.meshTransform,
      handleColor: theme.selectionColor,
      handleOutlineColor: theme.menuBgColor,
      // 書き出されない所があることを知らせる枠（何も失われない
      // 注意）なので注意色。
      extendedAreaWarningColor: SignalColors.of(context).caution,
      viewTransform: view,
      viewFlipHorizontal: _flipH,
      viewFlipVertical: _flipV,
      filterGizmo: widget.filterGizmo,
      filterGizmoReachAngle: _gizmoReachAngle,
      filterGizmoReachAngleFixed: _gizmoHandle == FilterGizmoHandle.reach,
      autoLineartGraph: _anchorDisplayGraph ?? widget.autoLineartEditor?.graph,
      autoLineartActivePoint: _anchorActive,
      autoLineartColor: Theme.of(context).colorScheme.primary,
    );
    return ClipRect(
      child: Transform(
        transform: view,
        child: Stack(
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: painterFor(_CanvasPart.below, repaint: _liveBelowGate),
                size: Size.infinite,
              ),
            ),
            AnimatedBuilder(
              animation: _liveTiles,
              builder: (context, _) {
                final dirty = _liveTiles.dirtyRect;
                if (!_liveTiles.bboxMode ||
                    dirty == null ||
                    size == null ||
                    widget.currentLayerPreview != null ||
                    _showSelectionPreview) {
                  return const SizedBox.shrink();
                }
                final drawingRect = canvasDrawingRectFor(
                  size,
                  widget.project,
                  lift: widget.paperLift,
                );
                final canvasPx = canvasPixelSizeOf(widget.project);
                if (canvasPx.width <= 0 || canvasPx.height <= 0) {
                  return const SizedBox.shrink();
                }
                final sx = drawingRect.width / canvasPx.width;
                final sy = drawingRect.height / canvasPx.height;
                final rect = Rect.fromLTWH(
                  drawingRect.left + dirty.left * sx,
                  drawingRect.top + dirty.top * sy,
                  dirty.width * sx,
                  dirty.height * sy,
                );
                return Positioned.fromRect(
                  rect: rect,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: painterFor(
                        _CanvasPart.live,
                        liveRect: rect,
                        repaint: _liveTiles,
                      ),
                      size: rect.size,
                    ),
                  ),
                );
              },
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: painterFor(
                  _CanvasPart.above,
                  repaint: Listenable.merge([
                    widget.imagePlacement,
                    _selectionAntsPhase,
                  ]),
                ),
                foregroundPainter: _PixelGridPainter(
                  project: widget.project,
                  paperLift: widget.paperLift,
                  enabled: pixelBrushActive,
                  color: theme.textColor,
                  viewTransform: view,
                ),
                size: Size.infinite,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleGesture(BuildContext context, GestureAction action) {
    // 読み込んだ画像を置いている間は、適用・キャンセルするまでほかの操作
    // （取り消し・ツールの切り替え）をしない。
    if (widget.imagePlacement != null) return;
    final undoManager = context.read<app_undo.UndoManager>();
    switch (action) {
      case GestureAction.undo:
        final undo = widget.onUndoGesture;
        undo != null ? undo() : undoManager.undo();
      case GestureAction.redo:
        final redo = widget.onRedoGesture;
        redo != null ? redo() : undoManager.redo();
      case GestureAction.eyedropper:
        // スポイトは次のタップ座標が必要なため、ツールをスポイトへ直接切り替える
        widget.onGestureToolChange?.call(DrawingTool.eyedropper);
      case GestureAction.eraserToggle:
        widget.onGestureToggleTool?.call(DrawingTool.eraser);
      case GestureAction.brushToggle:
        widget.onGestureToggleTool?.call(DrawingTool.pen);
      case GestureAction.panTool:
        widget.onGestureToggleTool?.call(DrawingTool.pan);
      case GestureAction.nextTool:
        widget.onNextQuickTool?.call();
      case GestureAction.onionSkinToggle:
        widget.onToggleOnionSkin?.call();
      case GestureAction.frameMove:
        // 2本指スワイプ専用の連続操作を想定した機能のため、単発ジェスチャー／
        // ペンボタンからの割り当ては未対応
        break;
      case GestureAction.none:
        break;
    }
  }
}

// ─── Painter ──────────────────────────────────────────────────────────────

/// Screen-only one-project-pixel grid for pixel-mode brushes. It is attached
/// as CustomPaint.foregroundPainter, so it never enters tiles, previews,
/// thumbnails, or exports.
class _PixelGridPainter extends CustomPainter {
  final Project? project;
  final double paperLift;
  final bool enabled;
  final Color color;
  final Matrix4 viewTransform;

  const _PixelGridPainter({
    required this.project,
    required this.paperLift,
    required this.enabled,
    required this.color,
    required this.viewTransform,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!enabled) return;
    final drawingRect = canvasDrawingRectFor(size, project, lift: paperLift);
    final canvasPx = canvasPixelSizeOf(project);
    if (drawingRect.isEmpty || canvasPx.width <= 0 || canvasPx.height <= 0) {
      return;
    }
    final stepX = drawingRect.width / canvasPx.width;
    final stepY = drawingRect.height / canvasPx.height;
    final zoom = canvasViewScaleOf(viewTransform);
    final pixelScreenSize = math.min(stepX, stepY) * zoom;
    if (!shouldPaintPixelGrid(pixelScreenSize)) return;

    final visible = visibleWidgetRectFor(
      size,
      viewTransform,
    ).intersect(drawingRect);
    if (visible.isEmpty) return;
    final startX = math.max(
      0,
      ((visible.left - drawingRect.left) / stepX).floor(),
    );
    final endX = math.min(
      canvasPx.width.round(),
      ((visible.right - drawingRect.left) / stepX).ceil(),
    );
    final startY = math.max(
      0,
      ((visible.top - drawingRect.top) / stepY).floor(),
    );
    final endY = math.min(
      canvasPx.height.round(),
      ((visible.bottom - drawingRect.top) / stepY).ceil(),
    );

    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65 / math.max(zoom, 0.001)
      ..isAntiAlias = false;

    canvas.save();
    canvas.clipRect(drawingRect);
    for (int x = startX; x <= endX; x++) {
      final px = drawingRect.left + x * stepX;
      canvas.drawLine(
        Offset(px, drawingRect.top),
        Offset(px, drawingRect.bottom),
        gridPaint,
      );
    }
    for (int y = startY; y <= endY; y++) {
      final py = drawingRect.top + y * stepY;
      canvas.drawLine(
        Offset(drawingRect.left, py),
        Offset(drawingRect.right, py),
        gridPaint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PixelGridPainter oldDelegate) =>
      oldDelegate.enabled != enabled ||
      oldDelegate.project != project ||
      oldDelegate.paperLift != paperLift ||
      oldDelegate.color != color ||
      oldDelegate.viewTransform != viewTransform;
}

/// One newest piece of the stroke being drawn, shown at once as a plain
/// round segment (canvas pixels) while the changed tiles decode. It is
/// never written to the artwork: when the decoded tiles covering it
/// arrive, the segment is dropped and the tiles show the same place.
class _TipSegment {
  const _TipSegment({
    required this.from,
    required this.to,
    required this.width,
    required this.color,
    required this.blur,
    required this.erase,
    required this.seq,
  });

  final Offset from;
  final Offset to;
  final double width;
  final Color color;
  final double blur;
  final bool erase;
  final int seq;

  Rect get bounds => Rect.fromPoints(from, to).inflate(width / 2 + blur + 2);
}

/// Where the pen is expected one display frame from now, from the last
/// two segments, or null when predicting would guess: slow movement
/// (the lag is under a brush width), a sharp turn, or no timing yet.
/// The predicted piece is display only and is replaced by the next
/// real segment; it never enters the artwork. Measured on synthetic
/// paths (straight, arc, zigzag at 3600px/s), one frame of prediction
/// cuts the mean tip error from 30–77px to 0–18px.
@visibleForTesting
Offset? predictedTipEnd({
  required Offset previous,
  required Offset from,
  required Offset to,
  required double intervalMs,
  required double horizonMs,
}) {
  if (intervalMs <= 0 || horizonMs <= 0) return null;
  final segment = to - from;
  final length = segment.distance;
  if (length <= 0) return null;
  final speedPxPerSec = length / intervalMs * 1000;
  if (speedPxPerSec < 800) return null;
  final before = from - previous;
  if (before.distance > 0) {
    final cos =
        (before.dx * segment.dx + before.dy * segment.dy) /
        (before.distance * length);
    if (cos < 0.82) return null; // turned more than about 35 degrees
  }
  var extension = segment * (horizonMs / intervalMs);
  final cap = math.min(length * 1.5, 80.0);
  if (extension.distance > cap) {
    extension = extension * (cap / extension.distance);
  }
  return to + extension;
}

/// [current] grown to cover [add] (canvas pixels), in chunks so the
/// live layer does not resize on every move, clamped to the canvas.
/// It only ever grows during a stroke.
@visibleForTesting
Rect expandLiveDirty(Rect? current, Rect add, Size canvasPx) {
  if (current != null &&
      current.contains(add.topLeft) &&
      current.contains(add.bottomRight)) {
    return current;
  }
  final union = (current == null ? add : current.expandToInclude(add)).inflate(
    64,
  );
  const snap = 64.0;
  final grown = Rect.fromLTRB(
    (union.left / snap).floor() * snap,
    (union.top / snap).floor() * snap,
    (union.right / snap).ceil() * snap,
    (union.bottom / snap).ceil() * snap,
  );
  return grown.intersect(Offset.zero & canvasPx);
}

/// ストローク中に変わったタイルの画像（タイル座標→画像。nullはタイルが
/// 消えた・何も見えない）と、まだデコードが追いついていない先端の
/// 区間。変わるたびに通知で描き直す（buildは走らない）。
///
/// [bboxMode]のときは、変わった範囲（[dirtyRect]）だけの小さい
/// RepaintBoundaryに重ねて描き、静的な絵（背景・下レイヤー・合成画像・
/// 上レイヤー）はキャッシュ済みのまま再ラスタしない。現在レイヤーの
/// 不透明度・合成モード・色付けがそのまま重ねられる場合だけ使う。
class _LiveStrokeTiles extends ChangeNotifier {
  final Map<(int, int), ui.Image?> tiles = {};
  final List<_TipSegment> tipSegments = [];
  _TipSegment? predicted;
  Rect? dirtyRect;
  bool active = false;
  bool bboxMode = false;
  int tipSeq = 0;

  bool get hasTip => tipSegments.isNotEmpty || predicted != null;

  void changed() => notifyListeners();

  void clear({bool notify = true}) {
    for (final img in tiles.values) {
      img?.dispose();
    }
    tiles.clear();
    tipSegments.clear();
    predicted = null;
    dirtyRect = null;
    active = false;
    bboxMode = false;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    clear(notify: false);
    super.dispose();
  }
}

/// Forwards [_LiveStrokeTiles] changes to the static scene below the
/// live layer only while the live layer is not carrying the stroke on
/// its own ([_LiveStrokeTiles.bboxMode]): then the static scene must
/// not re-raster on every move.
class _LiveBelowGate extends ChangeNotifier {
  _LiveBelowGate(this._live) {
    _live.addListener(_forward);
  }

  final _LiveStrokeTiles _live;

  void _forward() {
    if (!_live.bboxMode) notifyListeners();
  }

  @override
  void dispose() {
    _live.removeListener(_forward);
    super.dispose();
  }
}

/// Which slice of the canvas scene a [_CanvasPainter] draws. The scene
/// is split into three RepaintBoundaries so a stroke re-rasters only
/// the small live slice: [below] (background, lower layers, the
/// current layer's composite) and [above] (upper layers and every
/// overlay) stay cached while [live] carries the changed tiles and
/// the newest segment. When the live slice cannot carry the stroke
/// (the current layer's opacity, blend or tint would apply twice),
/// [below] draws the live tiles itself and repaints on each change,
/// as the single boundary did before.
enum _CanvasPart { below, live, above }

class _CanvasPainter extends CustomPainter {
  final _CanvasPart part;

  /// For [_CanvasPart.live]: the widget-space rect this slice covers
  /// and the full canvas widget size the drawing rect is worked out
  /// from. The slice is positioned at [liveRect]'s top-left.
  final Rect? liveRect;
  final Size? fullSize;

  final Project? project;

  /// 紙を上へ動かす量（[CanvasArea.paperLift]）。
  final double paperLift;
  final CanvasBackground background;
  final Matrix4 transform;
  final ui.Image? compositeImage;

  /// Tiles changed by the stroke being drawn, drawn over [compositeImage]
  /// (see [_LiveStrokeTiles]); inactive outside a stroke.
  final _LiveStrokeTiles? liveStrokeTiles;
  final ui.Image? belowImage;
  final ui.Picture? abovePicture;
  // The lower layers and the current layer blended exactly (a CPU-only
  // blend mode), drawn in place of both when present.
  final ui.Image? exactCurrentBlend;
  final int currentLayerOpacity;

  /// A display-only colour every drawn pixel of the current layer takes
  /// (the autofill check), or null.
  final int? currentLayerTint;
  final LayerBlendMode currentLayerBlendMode;
  final Map<int, ui.Image> onionImages;
  final OnionSkinSettings onionSettings;
  final OnionSkinEngine onionEngine;
  final Offset? selectionStart;
  final Offset? selectionEnd;
  final ui.Image? selectionOverlayImage;
  final Path? selectionClip;

  /// The glasses filter's lens area (tinted) and the stroke being painted
  /// or erased into it, in canvas pixels.
  final ui.Image? lensMaskImage;
  final List<Offset> lensStroke;
  // The pen's radius on the screen (it keeps that size at any zoom).
  final double lensStrokeScreenRadius;
  final bool lensStrokeErases;
  // 「選択レイヤー」（LayerType.selection、眼鏡断層フィルター等のマスク
  // 専用レイヤー）の内容。通常の合成（LayerCompositor.pixelLayerTypes）
  // からは除外され最終成果物には写り込まないが、除外したままだと塗って
  // いる最中に何も見えず実用にならないため、専用のオーバーレイとして
  // 最前面付近へ重ねる。見せ方は選択範囲と同じ（所有者の指定、
  // 2026-12-17）：選択レイヤーを選んでいる間は薄い青の半透明の塗り、
  // ほかのレイヤーでは塗らずに縁の動く点線だけ。
  final Path? selectionLayerContourPath;
  final List<ui.PathMetric>? selectionLayerContourMetrics;

  /// The current layer is a selection layer itself: it is drawn in the
  /// see-through blue of the selection ([kSelectionTint]), so the picture
  /// under it shows. While another layer is in use, only its edge is
  /// drawn, as the moving dashed line.
  final bool currentIsSelectionLayer;

  /// The palette's selection layer is chosen ([CanvasArea.editsSelection]):
  /// the selection is the see-through blue fill, during the stroke and
  /// after it. On any other layer there is no fill — only
  /// [selectionContourPath] as the moving dashed edge, the selection
  /// tools included.
  final bool editingSelectionLayer;

  /// The selection's edge in canvas pixels, cached by the state, or null
  /// when the dashed edge is not shown (no selection, an empty one, or
  /// the selection layer is chosen).
  final Path? selectionContourPath;
  final List<ui.PathMetric>? selectionContourMetrics;

  /// How far the dashes have stepped along the edge, in screen logical
  /// pixels; the painter repaints when it moves.
  final ValueListenable<double>? selectionAntsPhase;

  /// The stroke drawing the selection on the selection layer (canvas
  /// pixels), its radius (canvas pixels) and whether it removes.
  final List<Offset> selectionPaintStroke;
  final double selectionPaintRadius;
  final bool selectionPaintErases;
  final List<Offset> lassoPoints;
  final Ruler? activeRuler;
  final ShapeKind shapeKind;
  final Offset? shapeStart;
  final Offset? shapeEnd;

  /// The pen the shape being dragged is drawn with (its colour, and its
  /// thickness in canvas pixels), or null to outline it in the theme ink (a
  /// tone shape, or a colour too faint to see).
  final ({Color color, double width})? shapePen;
  final Offset? moveDelta;

  /// テキストツールで文字をつかんで動かしている間の、文字の行き先の枠
  /// （キャンバスの画素）。
  final Rect? textDragRect;
  // 選択ツールの移動・回転・拡大縮小：ドラッグ中は選択範囲の
  // 中身を切り取った「浮動画像」をコミット前のプレビューとして表示する。
  final ui.Image? floatingSelectionImage;
  final Matrix4? selectionTransformLive;
  final Rect? selectionTransformBounds;

  /// Where the selection overlay is drawn while the selection is dragged
  /// (from where it was last put down), or null when it is not dragged.
  final Matrix4? selectionOverlayTransform;

  /// 選択範囲がある間、常時描く操作ハンドルの基準矩形。
  /// 四隅＝拡大縮小、中央＝移動、右上の外側＝回転。
  final Rect? selectionAffordanceBounds;

  /// An image read in but not yet written ([CanvasArea.imagePlacement]); the
  /// painter repaints whenever it moves.
  final ImagePlacement? imagePlacement;

  /// The current layer keeps its opacity where the placed image replaces it.
  final bool placementOpacityLocked;
  // レイヤー全体の自由変形・メッシュ変形（新機能）：ワープ元画像・格子点は
  // ライブプレビューの描画に、showMeshHandlesは格子線・ハンドルの表示要否に使う。
  final int meshRows;
  final int meshCols;
  final List<Offset>? meshControlPoints;
  final ui.Image? meshSourceImage;
  final ui.Image? meshBaseImage;
  final Rect? meshSourceBounds;
  final bool showMeshHandles;
  // 選択範囲・変形ハンドル・定規ハンドルの色（テーマの選択色連動、
  // 色固定を廃止している）。キャンバス内容は任意の絵柄になり得るため、
  // ハンドル自体の縁取りにはテーマのメニュー背景色を使い、内容色に
  // 埋もれないコントラストを確保する。
  final Color handleColor;
  final Color handleOutlineColor;
  // 「書き出し範囲外」の警告枠色（テーマの更新マーク色連動）。
  final Color extendedAreaWarningColor;
  // いまのピンチズーム・パンの行列。回転ハンドルを「指が届く範囲」の内側へ
  // 寄せる計算に使う（縮小すれば余白が増え、拡大すれば減るため）。
  final Matrix4 viewTransform;
  // 表示の反転（[viewTransform]に含まれている）。ハンドルの印（十字・回転の
  // 矢印）だけは鏡に映さずに描くために使う。
  final bool viewFlipHorizontal;
  final bool viewFlipVertical;
  // 編集中のフィルターのつまみ（無ければnull）。
  final FilterCanvasGizmo? filterGizmo;
  // 効く範囲の円のつまみの向き（filterGizmoForViewへ渡す）。
  final double? filterGizmoReachAngle;
  final bool filterGizmoReachAngleFixed;
  // 自動線画の制御点（編集中だけ。無ければnull）と、掴んでいる点。
  final AutoLineartGraph? autoLineartGraph;
  final (int, int)? autoLineartActivePoint;
  final Color autoLineartColor;

  static const double _checkerSize = 16.0;

  _CanvasPainter({
    this.part = _CanvasPart.below,
    this.liveRect,
    this.fullSize,
    Listenable? repaint,
    this.paperLift = 0,
    required this.background,
    required this.transform,
    required this.onionImages,
    required this.onionSettings,
    required this.onionEngine,
    required this.lassoPoints,
    this.project,
    this.compositeImage,
    this.liveStrokeTiles,
    this.belowImage,
    this.abovePicture,
    this.exactCurrentBlend,
    this.currentLayerOpacity = 100,
    this.currentLayerTint,
    this.currentLayerBlendMode = LayerBlendMode.normal,
    this.selectionStart,
    this.selectionEnd,
    this.selectionOverlayImage,
    this.selectionClip,
    this.selectionLayerContourPath,
    this.selectionLayerContourMetrics,
    this.currentIsSelectionLayer = false,
    this.editingSelectionLayer = false,
    this.selectionContourPath,
    this.selectionContourMetrics,
    this.selectionAntsPhase,
    this.selectionPaintStroke = const [],
    this.selectionPaintRadius = 0,
    this.selectionPaintErases = false,
    this.lensMaskImage,
    this.lensStroke = const [],
    this.lensStrokeScreenRadius = 0,
    this.lensStrokeErases = false,
    this.activeRuler,
    this.shapeKind = ShapeKind.off,
    this.shapeStart,
    this.shapeEnd,
    this.shapePen,
    this.moveDelta,
    this.textDragRect,
    this.floatingSelectionImage,
    this.selectionTransformLive,
    this.selectionTransformBounds,
    this.selectionOverlayTransform,
    this.selectionAffordanceBounds,
    this.imagePlacement,
    this.placementOpacityLocked = false,
    this.meshRows = 1,
    this.meshCols = 1,
    this.meshControlPoints,
    this.meshSourceImage,
    this.meshBaseImage,
    this.meshSourceBounds,
    this.showMeshHandles = false,
    required this.handleColor,
    required this.handleOutlineColor,
    required this.extendedAreaWarningColor,
    required this.viewTransform,
    this.viewFlipHorizontal = false,
    this.viewFlipVertical = false,
    this.filterGizmo,
    this.filterGizmoReachAngle,
    this.filterGizmoReachAngleFixed = false,
    this.autoLineartGraph,
    this.autoLineartActivePoint,
    this.autoLineartColor = Colors.red,
  }) : super(
         repaint:
             repaint ??
             Listenable.merge([
               imagePlacement,
               liveStrokeTiles,
               selectionAntsPhase,
             ]),
       );

  /// The placed image as it will be written, in canvas pixels: scaled to the
  /// drawing rect and cut to the selection (when there is one).
  void _paintPlacedImage(
    Canvas canvas,
    Rect drawingRect,
    ImagePlacement placement,
  ) {
    final canvasPx = canvasPixelSizeOf(project);
    canvas.save();
    canvas.translate(drawingRect.left, drawingRect.top);
    canvas.scale(
      drawingRect.width / canvasPx.width,
      drawingRect.height / canvasPx.height,
    );
    canvas.save();
    canvas.transform(placement.matrix.storage);
    canvas.drawImage(
      placement.image,
      Offset.zero,
      Paint()..filterQuality = ImagePlacement.filterQuality,
    );
    canvas.restore();
    final clip = placement.clip;
    if (clip != null) {
      canvas.drawImage(clip, Offset.zero, Paint()..blendMode = BlendMode.dstIn);
    }
    canvas.restore();
  }

  /// In place of the current layer's picture (with the layer's opacity and
  /// blend mode): outside the selection the picture stays, and an
  /// opacity-locked layer keeps its opacity (the image goes on source-atop).
  void _paintPlacementOverCurrent(
    Canvas canvas,
    Rect drawingRect,
    ImagePlacement placement,
  ) {
    final layerPaint = Paint()
      ..color = Color.fromARGB(
        (currentLayerOpacity.clamp(0, 100) * 255 / 100).round(),
        255,
        255,
        255,
      )
      ..blendMode = LayerCompositor.displayBlendMode(currentLayerBlendMode)
      ..colorFilter = _currentTintFilter;
    canvas.save();
    canvas.clipRect(drawingRect);
    canvas.saveLayer(drawingRect, layerPaint);
    final current = compositeImage;
    final keepsOld = placementOpacityLocked || placement.clip != null;
    if (current != null && keepsOld) {
      canvas.drawImageRect(
        current,
        Rect.fromLTWH(
          0,
          0,
          current.width.toDouble(),
          current.height.toDouble(),
        ),
        drawingRect,
        Paint(),
      );
      final clip = placement.clip;
      if (clip != null && !placementOpacityLocked) {
        canvas.drawImageRect(
          clip,
          Rect.fromLTWH(0, 0, clip.width.toDouble(), clip.height.toDouble()),
          drawingRect,
          Paint()..blendMode = BlendMode.dstOut,
        );
      }
    }
    canvas.saveLayer(
      drawingRect,
      Paint()
        ..blendMode = placementOpacityLocked
            ? BlendMode.srcATop
            : BlendMode.srcOver,
    );
    _paintPlacedImage(canvas, drawingRect, placement);
    canvas.restore();
    canvas.restore();
    canvas.restore();
  }

  /// The parts of the placed image outside the canvas, faint: they are cut
  /// off when it is written.
  void _paintPlacementOutside(
    Canvas canvas,
    Rect drawingRect,
    ImagePlacement placement,
  ) {
    final canvasPx = canvasPixelSizeOf(project);
    canvas.save();
    canvas.clipRect(drawingRect, clipOp: ui.ClipOp.difference);
    canvas.translate(drawingRect.left, drawingRect.top);
    canvas.scale(
      drawingRect.width / canvasPx.width,
      drawingRect.height / canvasPx.height,
    );
    canvas.transform(placement.matrix.storage);
    canvas.drawImage(
      placement.image,
      Offset.zero,
      Paint()
        ..color = const Color(0x59000000)
        ..filterQuality = ImagePlacement.filterQuality,
    );
    canvas.restore();
  }

  ColorFilter? get _currentTintFilter {
    if (currentIsSelectionLayer) {
      // The same see-through blue the selection is drawn with, so the
      // picture under it stays visible (not the theme's selection colour,
      // which covered it in pink-red).
      return const ColorFilter.mode(kSelectionTint, BlendMode.srcIn);
    }
    final tint = currentLayerTint;
    return tint == null ? null : ColorFilter.mode(Color(tint), BlendMode.srcIn);
  }

  /// The live slice: only the changed region of the current layer,
  /// over the cached static scene. Inside one saveLayer the composite
  /// is laid again, the changed tiles are cleared and redrawn (so an
  /// eraser's transparency is exact), and the newest segment is drawn
  /// on top. Only used when the layer's paint is the identity, so
  /// laying the composite again changes nothing outside the tiles.
  void _paintLiveSlice(Canvas canvas, Size size) {
    final live = liveStrokeTiles;
    final rect = liveRect;
    final full = fullSize;
    final composite = compositeImage;
    if (live == null || rect == null || full == null || composite == null) {
      return;
    }
    final drawingRect = canvasDrawingRectFor(full, project, lift: paperLift);
    canvas.translate(-rect.left, -rect.top);
    canvas.clipRect(rect);
    canvas.saveLayer(rect, Paint());
    canvas.drawImageRect(
      composite,
      Rect.fromLTWH(
        0,
        0,
        composite.width.toDouble(),
        composite.height.toDouble(),
      ),
      drawingRect,
      Paint(),
    );
    final sx = drawingRect.width / composite.width;
    final sy = drawingRect.height / composite.height;
    canvas.save();
    canvas.translate(drawingRect.left, drawingRect.top);
    canvas.scale(sx, sy);
    _paintLiveTilesAndTip(canvas, live);
    canvas.restore();
    canvas.restore();
  }

  /// The changed tiles (cleared, then redrawn) and the newest segment,
  /// in canvas pixels. The caller has the saveLayer the clear and the
  /// eraser segment erase into.
  void _paintLiveTilesAndTip(Canvas canvas, _LiveStrokeTiles live) {
    final clear = Paint()..blendMode = BlendMode.clear;
    for (final entry in live.tiles.entries) {
      final origin = Offset(
        entry.key.$1 * TileManager.tileSize.toDouble(),
        entry.key.$2 * TileManager.tileSize.toDouble(),
      );
      canvas.drawRect(
        Rect.fromLTWH(
          origin.dx,
          origin.dy,
          TileManager.tileSize.toDouble(),
          TileManager.tileSize.toDouble(),
        ),
        clear,
      );
      final tileImage = entry.value;
      if (tileImage != null) {
        canvas.drawImage(tileImage, origin, Paint());
      }
    }
    for (final segment in live.tipSegments) {
      _paintTipSegment(canvas, segment);
    }
    final predicted = live.predicted;
    if (predicted != null) _paintTipSegment(canvas, predicted);
  }

  void _paintTipSegment(Canvas canvas, _TipSegment segment) {
    final paint = Paint()
      ..strokeWidth = segment.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (segment.erase) {
      paint.blendMode = BlendMode.clear;
    } else {
      paint.color = segment.color;
    }
    if (segment.blur > 0) {
      paint.maskFilter = MaskFilter.blur(BlurStyle.normal, segment.blur / 3);
    }
    canvas.drawLine(segment.from, segment.to, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (part == _CanvasPart.live) {
      _paintLiveSlice(canvas, size);
      return;
    }
    // ポインター座標→プロジェクトピクセル座標への変換
    // （CanvasAreaState._widgetLocalToCanvasPixel）と同じ計算元を使う。
    final drawingRect = canvasDrawingRectFor(size, project, lift: paperLift);
    final placement = imagePlacement;
    final placementReplaces = placement?.replaceLayerId != null;

    if (part != _CanvasPart.above) {
      // 「枠外」の塗りつぶしは、この描画全体を包む親側（canvas_screen.dart）が
      // 固定背景（kCanvasOutsideColor）として1枚だけ敷いている。ここで
      // 重ねて塗ると背景が二重になり、ピンチズームでキャンバス内容ごと
      // 縮小されるこの塗りの方だけが一緒に縮んで見た目がちぐはぐになるため、
      // ここでは描画内容（drawingRect）だけを塗り、枠外は透明のままにして
      // 親の固定背景をそのまま透過させる。
      _paintBackground(canvas, drawingRect);

      // 現在レイヤーより奥（背面）のレイヤー群。現在レイヤーがGPUで描けない
      // 合成モードのときは、下のレイヤーと現在レイヤーを正確に合成した1枚。
      // オニオンスキン（前後のコマの影）は、下のレイヤーの絵の中に、紙のすぐ上・
      // 今のコマのすべてのレイヤーの下として描いてある（CanvasArea.
      // _paintOnionUnderlay。所有者の指定、2026-11-27）。

      final exact =
          moveDelta == null && meshSourceImage == null && !placementReplaces
          ? exactCurrentBlend
          : null;
      _drawFrameImage(canvas, drawingRect, exact ?? belowImage, Paint());

      // 現在レイヤー（不透明度・ブレンドモードを反映）
      if (placement != null && placementReplaces) {
        _paintPlacementOverCurrent(canvas, drawingRect, placement);
      } else if (meshSourceImage != null && meshControlPoints != null) {
        // レイヤー全体の自由変形・メッシュ変形：ドラッグ中はコミット前の
        // ワーププレビューとして、通常のcompositeImageの代わりにワープ元画像を
        // ui.Vertices（三角形メッシュ・テクスチャ座標付き）で描画する。
        final meshCurrentPaint = Paint()
          ..color = Color.fromARGB(
            (currentLayerOpacity.clamp(0, 100) * 255 / 100).round(),
            255,
            255,
            255,
          )
          ..blendMode = LayerCompositor.displayBlendMode(currentLayerBlendMode)
          ..colorFilter = _currentTintFilter;
        final sx = drawingRect.width / meshSourceImage!.width;
        final sy = drawingRect.height / meshSourceImage!.height;
        canvas.saveLayer(drawingRect, meshCurrentPaint);
        canvas.translate(drawingRect.left, drawingRect.top);
        canvas.scale(sx, sy);
        if (meshBaseImage != null) {
          canvas.drawImage(meshBaseImage!, Offset.zero, Paint());
        }
        // The warped selection may reach past where it was selected.
        MeshWarpEngine.draw(
          canvas,
          image: meshSourceImage!,
          rows: meshRows,
          cols: meshCols,
          controlPoints: meshControlPoints!,
          sourceBounds: meshSourceBounds,
        );
        canvas.restore();
      } else if (compositeImage != null && exact == null) {
        final currentPaint = Paint()
          ..color = Color.fromARGB(
            (currentLayerOpacity.clamp(0, 100) * 255 / 100).round(),
            255,
            255,
            255,
          )
          ..blendMode = LayerCompositor.displayBlendMode(currentLayerBlendMode)
          ..colorFilter = _currentTintFilter;
        final sx = drawingRect.width / compositeImage!.width;
        final sy = drawingRect.height / compositeImage!.height;
        final live = liveStrokeTiles;
        if (live != null &&
            !live.bboxMode &&
            (live.tiles.isNotEmpty || live.hasTip) &&
            floatingSelectionImage == null &&
            moveDelta == null) {
          // ストローク中：直前の合成画像を下地に、変わったタイルだけを
          // 消して描き直す。不透明度・合成モード・色付けはレイヤー全体へ
          // 1回だけかけるため、saveLayerの中で下地とタイルを重ねる
          // （消しゴムで透明になった所も正しく抜ける）。
          canvas.saveLayer(drawingRect, currentPaint);
          canvas.drawImageRect(
            compositeImage!,
            Rect.fromLTWH(
              0,
              0,
              compositeImage!.width.toDouble(),
              compositeImage!.height.toDouble(),
            ),
            drawingRect,
            Paint(),
          );
          canvas.save();
          canvas.translate(drawingRect.left, drawingRect.top);
          canvas.scale(sx, sy);
          _paintLiveTilesAndTip(canvas, live);
          canvas.restore();
          canvas.restore();
        } else if (floatingSelectionImage != null &&
            selectionTransformLive != null) {
          canvas.saveLayer(drawingRect, currentPaint);
          canvas.translate(drawingRect.left, drawingRect.top);
          canvas.scale(sx, sy);
          canvas.drawImage(compositeImage!, Offset.zero, Paint());
          // The picked-up pixels go wherever they are dragged (the selection
          // goes with them), so they are not cut at the old selection.
          canvas.transform(selectionTransformLive!.storage);
          canvas.drawImage(floatingSelectionImage!, Offset.zero, Paint());
          canvas.restore();
        } else if (moveDelta != null) {
          // 移動ツール：ドラッグ中はコミット前のプレビューとして表示する
          canvas.save();
          canvas.translate(drawingRect.left, drawingRect.top);
          canvas.scale(sx, sy);
          canvas.translate(moveDelta!.dx, moveDelta!.dy);
          canvas.drawImage(compositeImage!, Offset.zero, currentPaint);
          canvas.restore();
        } else {
          final src = Rect.fromLTWH(
            0,
            0,
            compositeImage!.width.toDouble(),
            compositeImage!.height.toDouble(),
          );
          canvas.drawImageRect(compositeImage!, src, drawingRect, currentPaint);
        }
      }
      if (part == _CanvasPart.below) return;
    }

    // 現在レイヤーより手前（前面）のレイヤー群。描画命令のまま再生するので、
    // 各レイヤーが自分の合成モードで下の絵へ重なる。
    final above = abovePicture;
    if (above != null) {
      final canvasPx = canvasPixelSizeOf(project);
      canvas.save();
      canvas.translate(drawingRect.left, drawingRect.top);
      canvas.scale(
        drawingRect.width / canvasPx.width,
        drawingRect.height / canvasPx.height,
      );
      canvas.clipRect(Offset.zero & canvasPx);
      canvas.drawPicture(above);
      canvas.restore();
    }

    // 読み込んだ画像（新しいレイヤーとしていちばん上に入る）と、キャンバスの
    // 外へはみ出した所（書き込むと切れる）の薄い影。
    if (placement != null) {
      if (!placementReplaces) {
        canvas.save();
        canvas.clipRect(drawingRect);
        canvas.saveLayer(drawingRect, Paint());
        _paintPlacedImage(canvas, drawingRect, placement);
        canvas.restore();
        canvas.restore();
      }
      _paintPlacementOutside(canvas, drawingRect, placement);
    }

    // 選択レイヤー（内容そのものは最終成果物に含まれないマスク専用
    // レイヤー）の表示。選択レイヤーを選んでいる間は現在レイヤーとして
    // 薄い青で描かれている（[_currentTintFilter]）か、選択範囲の青い
    // 塗りそのものなので、ここでは重ねない。ほかのレイヤーでは塗らず、
    // 縁の動く点線だけを描く。
    if (selectionLayerContourPath != null &&
        !currentIsSelectionLayer &&
        !editingSelectionLayer) {
      _paintSelectionMarchingAnts(
        canvas,
        drawingRect,
        selectionLayerContourPath!,
        selectionLayerContourMetrics,
      );
    }

    // 確定済み選択範囲（矩形選択・投げ縄選択・自動選択で共通）。
    // 選択レイヤーを選んでいる間は薄い青の塗りのまま（ストローク中も
    // 離した後も変えない。下の絵が見える透明度を保つ）。ほかのレイヤー
    // では塗らず、縁の動く点線だけ（選択ツールでも同じ）。
    if (selectionPaintStroke.isNotEmpty) {
      // 選択レイヤーに描いている線：選択範囲と同じ色で足す（消しゴムは
      // 選択範囲から抜いて見せる）。
      _paintSelectionWithStroke(canvas, drawingRect);
    } else if (editingSelectionLayer) {
      final overlay = selectionOverlayImage;
      if (overlay != null) {
        final follow = selectionOverlayTransform;
        if (follow == null) {
          _drawFrameImage(canvas, drawingRect, overlay, Paint());
        } else {
          // While the selection is dragged it moves with its pixels.
          canvas.save();
          canvas.clipRect(drawingRect);
          canvas.translate(drawingRect.left, drawingRect.top);
          canvas.scale(
            drawingRect.width / overlay.width,
            drawingRect.height / overlay.height,
          );
          canvas.transform(follow.storage);
          canvas.drawImage(overlay, Offset.zero, Paint());
          canvas.restore();
        }
      }
    } else if (selectionContourPath != null) {
      _paintSelectionMarchingAnts(
        canvas,
        drawingRect,
        selectionContourPath!,
        selectionContourMetrics,
        follow: selectionOverlayTransform,
      );
    }

    _paintLensMask(canvas, drawingRect);

    // 矩形選択プレビュー
    if (selectionStart != null && selectionEnd != null) {
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      final r = Rect.fromPoints(
        drawingRect.topLeft +
            Offset(selectionStart!.dx * sx, selectionStart!.dy * sy),
        drawingRect.topLeft +
            Offset(selectionEnd!.dx * sx, selectionEnd!.dy * sy),
      );
      canvas.drawRect(r, Paint()..color = handleColor.withValues(alpha: 0.2));
      canvas.drawRect(
        r,
        Paint()
          ..color = handleColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // テキストツールで動かしている文字の行き先
    final textRect = textDragRect;
    if (textRect != null) {
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      final r = Rect.fromLTRB(
        drawingRect.left + textRect.left * sx,
        drawingRect.top + textRect.top * sy,
        drawingRect.left + textRect.right * sx,
        drawingRect.top + textRect.bottom * sy,
      );
      canvas.drawRect(r, Paint()..color = handleColor.withValues(alpha: 0.15));
      canvas.drawRect(
        r,
        Paint()
          ..color = handleColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 投げ縄選択プレビュー
    if (lassoPoints.length > 1) {
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      final path = Path();
      path.moveTo(
        drawingRect.left + lassoPoints.first.dx * sx,
        drawingRect.top + lassoPoints.first.dy * sy,
      );
      for (final p in lassoPoints.skip(1)) {
        path.lineTo(drawingRect.left + p.dx * sx, drawingRect.top + p.dy * sy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = handleColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    final clip = selectionClip;
    final clipStrokePreview = clip != null && shapeStart != null;
    if (clipStrokePreview) {
      final canvasPx = canvasPixelSizeOf(project);
      final transform =
          Matrix4.translationValues(drawingRect.left, drawingRect.top, 0) *
          Matrix4.diagonal3Values(
            drawingRect.width / canvasPx.width,
            drawingRect.height / canvasPx.height,
            1,
          );
      canvas.save();
      canvas.clipPath(clip.transform(transform.storage), doAntiAlias: false);
    }

    // 図形ツール：ゴムバンドプレビュー（指を離すまで確定しない）
    if (shapeStart != null && shapeEnd != null && shapeKind != ShapeKind.off) {
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      Offset ts(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
      // 確定したときと同じ色・太さで見せる（以前はテーマの文字色の2pxの
      // 細い線で、離すと太さも色も違う線に替わり、描く前に仕上がりが
      // 分からなかった）。ペン先の形・筆圧の強弱までは真似ない。
      final pen = shapePen;
      final shapePaint = Paint()
        ..color =
            pen?.color ??
            ThemeService.activeColorScheme.onSurface.withValues(alpha: 0.87)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = pen == null ? 2.0 : math.max(1.0, pen.width * sx);
      switch (shapeKind) {
        case ShapeKind.line:
          canvas.drawLine(ts(shapeStart!), ts(shapeEnd!), shapePaint);
        case ShapeKind.rect:
          canvas.drawRect(
            Rect.fromPoints(ts(shapeStart!), ts(shapeEnd!)),
            shapePaint,
          );
        case ShapeKind.circle:
          canvas.drawOval(
            Rect.fromPoints(ts(shapeStart!), ts(shapeEnd!)),
            shapePaint,
          );
        case ShapeKind.off:
          break;
      }
    }

    if (clipStrokePreview) canvas.restore();

    // レイヤー全体の自由変形・メッシュ変形：格子線・各格子点のドラッグハンドル
    if (showMeshHandles &&
        meshControlPoints != null &&
        meshSourceImage != null) {
      final points = meshControlPoints!;
      final gsx = drawingRect.width / meshSourceImage!.width;
      final gsy = drawingRect.height / meshSourceImage!.height;
      Offset gts(Offset p) =>
          drawingRect.topLeft + Offset(p.dx * gsx, p.dy * gsy);
      final gridPaint = Paint()
        ..color = handleColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      int idxAt(int r, int c) => r * (meshCols + 1) + c;
      for (int r = 0; r <= meshRows; r++) {
        for (int c = 0; c <= meshCols; c++) {
          final p = gts(points[idxAt(r, c)]);
          if (c < meshCols) {
            canvas.drawLine(p, gts(points[idxAt(r, c + 1)]), gridPaint);
          }
          if (r < meshRows) {
            canvas.drawLine(p, gts(points[idxAt(r + 1, c)]), gridPaint);
          }
        }
      }
      for (final p in points) {
        final hp = gts(p);
        canvas.drawCircle(
          hp,
          8,
          Paint()..color = handleColor.withValues(alpha: 0.85),
        );
        canvas.drawCircle(
          hp,
          8,
          Paint()
            ..color = handleOutlineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }

    // 選択範囲がある間、常時出す操作ハンドル。
    // 四隅＝拡大縮小（四角）、中央＝移動（十字矢印）、右上の外側＝回転
    // （カーブした矢印）。掴む前から見えていないと「何ができるのか」が
    // 分からないため、ドラッグ中でなくても描く。
    final affordanceBounds = placement?.bounds ?? selectionAffordanceBounds;
    if (affordanceBounds != null) {
      final bounds = affordanceBounds;
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      Offset ts(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
      // ハンドルの大きさは画面px基準で固定。キャンバスpxへは
      // 描画エリアの拡大率で割って戻す（当たり判定側と同じ式）。
      final r = selectionHandleRadiusFor(sx);
      const screenR = kSelectionHandleScreenRadius;

      canvas.drawRect(
        Rect.fromPoints(ts(bounds.topLeft), ts(bounds.bottomRight)),
        Paint()
          ..color = handleColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      // 四隅：拡大縮小用の四角いハンドル。
      for (final corner in selectionScaleHandlesOf(bounds)) {
        final rect = Rect.fromCenter(
          center: ts(corner),
          width: screenR * 2,
          height: screenR * 2,
        );
        canvas.drawRect(rect, Paint()..color = handleColor);
        canvas.drawRect(
          rect,
          Paint()
            ..color = handleOutlineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      // 中央：移動用の十字矢印。右上の外側：回転用のカーブした矢印。
      void iconHandle(Offset center, IconData icon, double radius) {
        canvas.drawCircle(center, radius, Paint()..color = handleColor);
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = handleOutlineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        final painter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontSize: radius * 1.5,
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              color: handleOutlineColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        // 印は画面の上の部品なので、表示を反転していても鏡に映さない。
        final mirrored = viewFlipHorizontal || viewFlipVertical;
        if (mirrored) {
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.scale(viewFlipHorizontal ? -1 : 1, viewFlipVertical ? -1 : 1);
          canvas.translate(-center.dx, -center.dy);
        }
        painter.paint(
          canvas,
          center - Offset(painter.width / 2, painter.height / 2),
        );
        if (mirrored) canvas.restore();
      }

      iconHandle(ts(bounds.center), Icons.open_with, screenR + 2);
      iconHandle(
        ts(
          selectionRotateHandleOf(
            bounds,
            r,
            rotateRadius: selectionRotateHandleRadiusFor(sx),
            reachable: reachableCanvasRectFor(
              visibleWidgetRectFor(size, viewTransform),
              drawingRect,
              project,
            ),
          ),
        ),
        Icons.rotate_right,
        kSelectionRotateHandleScreenRadius,
      );
    }

    // 変形中：選択範囲のバウンディングボックス・拡縮ハンドル・回転ハンドル。
    if (selectionTransformBounds != null) {
      final bounds = selectionTransformBounds!;
      final canvasPx = canvasPixelSizeOf(project);
      final sx = drawingRect.width / canvasPx.width;
      final sy = drawingRect.height / canvasPx.height;
      Offset ts(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
      final boxPaint = Paint()
        ..color = handleColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRect(
        Rect.fromPoints(ts(bounds.topLeft), ts(bounds.bottomRight)),
        boxPaint,
      );
      void handle(Offset p) {
        canvas.drawCircle(
          p,
          8,
          Paint()..color = handleColor.withValues(alpha: 0.85),
        );
        canvas.drawCircle(
          p,
          8,
          Paint()
            ..color = handleOutlineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      handle(ts(bounds.bottomRight)); // 拡縮ハンドル
      handle(ts(Offset(bounds.center.dx, bounds.top - 40))); // 回転ハンドル
    }

    // 拡張表示範囲ON時のみ、実際に書き出される範囲（拡張前のアスペクト比
    // フィット矩形）を警告枠として重ねる。
    if (project?.hasExtendedDrawingArea ?? false) {
      final exportRect = exportWarningRectFor(drawingRect, project);
      canvas.drawRect(
        exportRect,
        Paint()
          ..color = extendedAreaWarningColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // 定規オーバーレイ
    _paintRuler(canvas, size, drawingRect);
    _paintFilterGizmo(canvas, size, drawingRect);
    final lineart = autoLineartGraph;
    if (lineart != null) {
      AutoLineartControlPainter(
        graph: lineart,
        drawingRect: drawingRect,
        viewTransform: viewTransform,
        color: autoLineartColor,
        outlineColor: handleOutlineColor,
        activePoint: autoLineartActivePoint,
      ).paint(canvas, size);
    }
  }

  /// 編集中のフィルターのつまみ（球体陰影の光の楕円、魚眼の中心と効く範囲）。
  /// 線の太さ・つまみの大きさはズームしても画面上で同じに見えるよう、
  /// 拡大率で割り戻す。どの絵の上でも見えるよう、縁取り色で縁を付ける。
  void _paintFilterGizmo(Canvas canvas, Size size, Rect drawingRect) {
    final given = filterGizmo;
    if (given == null) return;
    final gizmo = filterGizmoForView(
      given,
      size,
      viewTransform,
      project,
      preferredReachAngle: filterGizmoReachAngle,
      reachAngleFixed: filterGizmoReachAngleFixed,
      paperLift: paperLift,
    );
    final canvasPx = canvasPixelSizeOf(project);
    if (canvasPx.width <= 0 || canvasPx.height <= 0) return;
    final sx = drawingRect.width / canvasPx.width;
    final sy = drawingRect.height / canvasPx.height;
    Offset ts(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
    final zoom = canvasViewScaleOf(viewTransform);
    final px = 1 / (zoom > 0 ? zoom : 1);
    final outline = Paint()
      ..color = handleOutlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * px;
    final line = Paint()
      ..color = handleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * px;
    void stroke(void Function(Paint paint) draw) {
      draw(outline);
      draw(line);
    }

    final center = ts(gizmo.center);
    if (gizmo.resizable) {
      final oval = Rect.fromCenter(
        center: center,
        width: gizmo.radiusX! * 2 * sx,
        height: gizmo.radiusY! * 2 * sy,
      );
      stroke((paint) => canvas.drawOval(oval, paint));
    }
    final reach = gizmo.reach;
    if (reach != null) {
      final oval = Rect.fromCenter(
        center: center,
        width: reach * 2 * sx,
        height: reach * 2 * sy,
      );
      stroke((paint) => canvas.drawOval(oval, paint));
    }
    // 中心は「＋」。
    final arm = 12 * px;
    stroke((paint) {
      canvas.drawLine(center - Offset(arm, 0), center + Offset(arm, 0), paint);
      canvas.drawLine(center - Offset(0, arm), center + Offset(0, arm), paint);
    });
    // 幅・高さ・効く範囲のつまみ。
    for (final entry in gizmo.handles.entries) {
      if (entry.key == FilterGizmoHandle.center) continue;
      final p = ts(entry.value);
      canvas.drawCircle(p, 8 * px, Paint()..color = handleColor);
      canvas.drawCircle(
        p,
        8 * px,
        Paint()
          ..color = handleOutlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * px,
      );
    }
  }

  void _paintRuler(Canvas canvas, Size size, Rect drawingRect) {
    final r = activeRuler;
    if (r == null || !r.isVisible) return;
    if (r.type.isCompositionGuide) {
      _paintCompositionGuide(canvas, drawingRect, r);
      return;
    }
    final paint = Paint()
      ..color = handleColor.withValues(alpha: 0.5)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final canvasPx = canvasPixelSizeOf(project);
    final cw = canvasPx.width;
    final ch = canvasPx.height;
    final sx = drawingRect.width / cw;
    final sy = drawingRect.height / ch;
    Offset ts(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
    // ハンドルは画面の上でいつも同じ大きさ（拡大しても大きくならない）。
    // 移動は十字の矢印、回すハンドルはカーブした両向きの矢印、大きさを
    // 変えるハンドルは向きに沿った両向きの矢印で、何ができるかを形で示す
    // （所有者の依頼、2026-12-06「ただの丸ではなく分かりやすくカーブした
    // 矢印や両端に矢印など角度を変えられることが伝わるものに」）。
    final zoom = canvasViewScaleOf(viewTransform);
    final px = 1 / (zoom > 0 ? zoom : 1);
    final glyph = Paint()
      ..color = handleOutlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * px
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final glyphFill = Paint()..color = handleOutlineColor;
    void disc(Offset p, double radius) {
      canvas.drawCircle(
        p,
        radius * px,
        Paint()..color = handleColor.withValues(alpha: 0.9),
      );
      canvas.drawCircle(
        p,
        radius * px,
        Paint()
          ..color = handleOutlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * px,
      );
    }

    void arrowHead(Offset tip, Offset dir, {double length = 3.4}) {
      final n = Offset(-dir.dy, dir.dx);
      final spread = length * 0.9;
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(
            tip.dx - dir.dx * length * px + n.dx * spread * px,
            tip.dy - dir.dy * length * px + n.dy * spread * px,
          )
          ..lineTo(
            tip.dx - dir.dx * length * px - n.dx * spread * px,
            tip.dy - dir.dy * length * px - n.dy * spread * px,
          )
          ..close(),
        glyphFill,
      );
    }

    void doubleArrow(Offset p, Offset dir, double half) {
      final a = p - dir * (half - 2.5) * px;
      final b = p + dir * (half - 2.5) * px;
      canvas.drawLine(a, b, glyph);
      arrowHead(p + dir * half * px, dir, length: 3.2);
      arrowHead(p - dir * half * px, -dir, length: 3.2);
    }

    Offset unit(Offset v, [Offset fallback = const Offset(1, 0)]) {
      final d = v.distance;
      return d > 1e-6 ? v / d : fallback;
    }

    // 移動：十字の矢印。
    void moveHandle(Offset p) {
      disc(p, 9);
      for (final dir in const [Offset(1, 0), Offset(0, 1)]) {
        doubleArrow(p, dir, 6.2);
      }
    }

    // 大きさ：[axis]の向きに沿った両向きの矢印。
    void resizeHandle(Offset p, Offset axis) {
      disc(p, 9);
      doubleArrow(p, unit(axis), 6.2);
    }

    // 回す：[centre]を回るカーブした両向きの矢印。
    void rotateHandle(Offset p, Offset centre) {
      disc(p, 13);
      final u = unit(p - centre);
      final arcCentre = p - u * 3.0 * px;
      final radius = 7.5 * px;
      final theta = math.atan2(u.dy, u.dx);
      const half = 1.2;
      canvas.drawArc(
        Rect.fromCircle(center: arcCentre, radius: radius),
        theta - half,
        half * 2,
        false,
        glyph,
      );
      for (final (angle, sign) in [(theta + half, 1.0), (theta - half, -1.0)]) {
        final q = arcCentre + Offset(math.cos(angle), math.sin(angle)) * radius;
        final dir = Offset(-math.sin(angle), math.cos(angle)) * sign;
        arrowHead(q + dir * 1.5 * px, dir, length: 4.2);
      }
    }

    Offset along(double angle) => Offset(math.cos(angle), math.sin(angle));

    switch (r.type) {
      case RulerType.line:
        final c = ts(r.position);
        final len = size.longestSide;
        final dir = Offset.fromDirection(r.rotation, len);
        canvas.drawLine(c - dir, c + dir, paint);
        moveHandle(c);
        rotateHandle(
          ts(r.position) + Offset.fromDirection(r.rotation, 220 * sx),
          c,
        );
      case RulerType.ellipse:
        final rx = (r.settings.radiusX ?? 200) * sx;
        final ry = (r.settings.radiusY ?? 120) * sy;
        final c = ts(r.position);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(r.rotation);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
          paint,
        );
        canvas.restore();
        moveHandle(c);
        resizeHandle(
          c + _rotateOffset(Offset(rx, 0), r.rotation),
          along(r.rotation),
        );
        resizeHandle(
          c + _rotateOffset(Offset(0, ry), r.rotation),
          along(r.rotation + math.pi / 2),
        );
        // 回すハンドルは大きさのハンドルから画面で離す（キャンバスの50pxでは、
        // 大きな作品を小さく表示すると2つが重なった）。
        rotateHandle(
          c +
              _rotateOffset(
                Offset(rx + ellipseRulerRotateGap(px / sx) * sx, 0),
                r.rotation,
              ),
          c,
        );
      case RulerType.radial:
        final divs = r.settings.divisions ?? 12;
        final c = ts(r.position);
        final len = size.longestSide;
        for (int i = 0; i < divs; i++) {
          final a = (i / divs) * 3.14159265 * 2 + r.rotation;
          canvas.drawLine(c, c + Offset.fromDirection(a, len), paint);
        }
        moveHandle(c);
        rotateHandle(c + Offset.fromDirection(r.rotation, 160 * sx), c);
      case RulerType.onePointPerspective:
        final vp = ts(r.settings.vanishingPoint1 ?? r.position);
        for (int i = 0; i <= 8; i++) {
          final t = i / 8.0;
          canvas.drawLine(
            vp,
            Offset(size.width * t, i.isEven ? 0 : size.height),
            paint,
          );
        }
        moveHandle(vp);
      case RulerType.twoPointPerspective:
        for (final vpp in [
          r.settings.vanishingPoint1 ?? const Offset(200, 540),
          r.settings.vanishingPoint2 ?? const Offset(1720, 540),
        ]) {
          final vp = ts(vpp);
          for (int i = 0; i <= 6; i++) {
            canvas.drawLine(
              vp,
              Offset(size.width * (i / 6.0), i.isEven ? 0 : size.height),
              paint,
            );
          }
          moveHandle(vp);
        }
      case RulerType.threePointPerspective:
        for (final vpp in [
          r.settings.vanishingPoint1 ?? const Offset(200, 540),
          r.settings.vanishingPoint2 ?? const Offset(1720, 540),
          r.settings.vanishingPoint3 ?? const Offset(960, 100),
        ]) {
          final vp = ts(vpp);
          for (int i = 0; i <= 4; i++) {
            canvas.drawLine(
              vp,
              Offset(size.width * (i / 4.0), i.isEven ? 0 : size.height),
              paint,
            );
          }
          moveHandle(vp);
        }
      case RulerType.fisheyePerspective:
        final radius = r.settings.radiusX ?? 300;
        final c = ts(r.position);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(r.rotation);
        canvas.scale(sx, sy);
        canvas.drawPath(
          fisheyeGuidePath(radius),
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = paint.strokeWidth / sx,
        );
        canvas.restore();
        moveHandle(c);
        resizeHandle(
          c + _rotateOffset(Offset(radius * sx, 0), r.rotation),
          along(r.rotation),
        );
        rotateHandle(c + _rotateOffset(Offset(0, -radius * sy), r.rotation), c);
      case RulerType.mirror || RulerType.parallel:
        final c = ts(r.position);
        final len = size.longestSide;
        final dir = Offset.fromDirection(r.rotation, len);
        canvas.drawLine(c - dir, c + dir, paint);
        moveHandle(c);
        rotateHandle(c + Offset.fromDirection(r.rotation, 220 * sx), c);
      case RulerType.radialMirror || RulerType.rotationalSymmetry:
        final divs = (r.settings.divisions ?? 6).clamp(2, 16);
        final c = ts(r.position);
        final len = size.longestSide;
        for (int i = 0; i < divs; i++) {
          final a = r.rotation + i * math.pi * 2 / divs;
          canvas.drawLine(
            c - Offset.fromDirection(a, len),
            c + Offset.fromDirection(a, len),
            paint,
          );
        }
        moveHandle(c);
        rotateHandle(c + Offset.fromDirection(r.rotation, 220 * sx), c);
      case RulerType.concentricEllipse:
        final rx = (r.settings.radiusX ?? 200) * sx;
        final ry = (r.settings.radiusY ?? (r.settings.radiusX ?? 200)) * sy;
        final c = ts(r.position);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(r.rotation);
        for (final scale in const [0.5, 1.0, 1.5]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: rx * 2 * scale,
              height: ry * 2 * scale,
            ),
            paint,
          );
        }
        canvas.restore();
        moveHandle(c);
        resizeHandle(
          c + _rotateOffset(Offset(rx, 0), r.rotation),
          along(r.rotation),
        );
        resizeHandle(
          c + _rotateOffset(Offset(0, ry), r.rotation),
          along(r.rotation + math.pi / 2),
        );
        rotateHandle(
          c +
              _rotateOffset(
                Offset(rx + ellipseRulerRotateGap(px / sx) * sx, 0),
                r.rotation,
              ),
          c,
        );
      case RulerType.curve:
        final samples = RulerEngine.curveSamples(r);
        final path = Path();
        for (var i = 0; i < samples.length; i++) {
          final q = ts(samples[i]);
          if (i == 0) {
            path.moveTo(q.dx, q.dy);
          } else {
            path.lineTo(q.dx, q.dy);
          }
        }
        canvas.drawPath(path, paint);
        for (final pt in RulerEngine.curveControlPoints(r)) {
          moveHandle(ts(pt));
        }
      case RulerType.circle:
        break;
      case RulerType.goldenSpiral ||
          RulerType.phiGrid ||
          RulerType.goldenTriangles ||
          RulerType.ruleOfThirds ||
          RulerType.diagonalMethod ||
          RulerType.dynamicSymmetry:
        // Composition guides are drawn by the overlay path above.
        break;
    }
  }

  void _paintCompositionGuide(Canvas canvas, Rect drawingRect, Ruler ruler) {
    if (drawingRect.width <= 0 || drawingRect.height <= 0) return;

    final canvasPx = canvasPixelSizeOf(project);
    final sx = drawingRect.width / canvasPx.width;
    final sy = drawingRect.height / canvasPx.height;
    final frameWidth = (ruler.settings.guideWidth ?? canvasPx.width * 0.8) * sx;
    final frameHeight =
        (ruler.settings.guideHeight ?? canvasPx.height * 0.8) * sy;
    final centre =
        drawingRect.topLeft +
        Offset(ruler.position.dx * sx, ruler.position.dy * sy);
    final frame = Rect.fromCenter(
      center: Offset.zero,
      width: frameWidth,
      height: frameHeight,
    );
    final left = frame.left;
    final top = frame.top;
    final right = frame.right;
    final bottom = frame.bottom;
    final width = frame.width;
    final height = frame.height;
    final tl = frame.topLeft;
    final tr = frame.topRight;
    final bl = frame.bottomLeft;
    final br = frame.bottomRight;

    final line = Paint()
      ..color = handleColor.withValues(alpha: 0.62)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round;
    final secondary = Paint()
      ..color = handleColor.withValues(alpha: 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final framePaint = Paint()
      ..color = handleColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    Offset foot(Offset point, Offset a, Offset b) {
      final d = b - a;
      final length2 = d.dx * d.dx + d.dy * d.dy;
      if (length2 <= 0) return a;
      final rel = point - a;
      final t = ((rel.dx * d.dx + rel.dy * d.dy) / length2)
          .clamp(0.0, 1.0)
          .toDouble();
      return a + d * t;
    }

    // Guides are drawn inside their own transformable frame, not stretched to
    // the full canvas. The frame itself remains an overlay and is never saved.
    canvas.save();
    canvas.clipRect(drawingRect);
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(ruler.rotation);
    if (ruler.settings.flipHorizontal) canvas.scale(-1, 1);
    canvas.clipRect(frame);

    switch (ruler.type) {
      case RulerType.goldenSpiral:
        final phi = (1 + math.sqrt(5)) / 2;
        final growth = math.log(phi) / (math.pi / 2);
        final spiralCentre = Offset(left + width * 0.56, top + height * 0.48);
        final radius = math.min(width, height).toDouble() * 0.48;
        final path = Path();
        const samples = 900;
        for (var i = 0; i <= samples; i++) {
          final angle = (i / samples) * math.pi * 6;
          final radiusAtAngle = radius * math.exp(-growth * angle);
          final point =
              spiralCentre +
              Offset(
                math.cos(angle) * radiusAtAngle,
                math.sin(angle) * radiusAtAngle,
              );
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        canvas.drawPath(path, line);
      case RulerType.phiGrid:
        void vertical(double x, Paint p) =>
            canvas.drawLine(Offset(x, top), Offset(x, bottom), p);
        void horizontal(double y, Paint p) =>
            canvas.drawLine(Offset(left, y), Offset(right, y), p);
        vertical(left + width * 0.381966, line);
        vertical(left + width * 0.618034, line);
        horizontal(top + height * 0.381966, line);
        horizontal(top + height * 0.618034, line);
      case RulerType.ruleOfThirds:
        for (final fraction in const [1 / 3, 2 / 3]) {
          canvas.drawLine(
            Offset(left + width * fraction, top),
            Offset(left + width * fraction, bottom),
            line,
          );
          canvas.drawLine(
            Offset(left, top + height * fraction),
            Offset(right, top + height * fraction),
            line,
          );
        }
      case RulerType.goldenTriangles:
        canvas.drawLine(tl, br, line);
        canvas.drawLine(tr, foot(tr, tl, br), line);
        canvas.drawLine(bl, foot(bl, tl, br), line);
      case RulerType.diagonalMethod:
        canvas.drawLine(tl, br, line);
        canvas.drawLine(tr, bl, line);
        for (final fraction in const [0.381966, 0.618034]) {
          canvas.drawLine(
            tl,
            Offset(left + width * fraction, bottom),
            secondary,
          );
          canvas.drawLine(bl, Offset(left + width * fraction, top), secondary);
          canvas.drawLine(
            tr,
            Offset(left + width * (1 - fraction), bottom),
            secondary,
          );
          canvas.drawLine(
            br,
            Offset(left + width * (1 - fraction), top),
            secondary,
          );
        }
      case RulerType.dynamicSymmetry:
        for (final fraction in const [0.381966, 0.618034]) {
          final x = left + width * fraction;
          final y = top + height * fraction;
          canvas.drawLine(Offset(x, top), Offset(x, bottom), secondary);
          canvas.drawLine(Offset(left, y), Offset(right, y), secondary);
        }
        canvas.drawLine(tl, br, line);
        canvas.drawLine(tr, bl, line);
        canvas.drawLine(tr, foot(tr, tl, br), secondary);
        canvas.drawLine(bl, foot(bl, tl, br), secondary);
        canvas.drawLine(tl, foot(tl, tr, bl), secondary);
        canvas.drawLine(br, foot(br, tr, bl), secondary);
      case RulerType.line ||
          RulerType.circle ||
          RulerType.ellipse ||
          RulerType.radial ||
          RulerType.onePointPerspective ||
          RulerType.twoPointPerspective ||
          RulerType.threePointPerspective ||
          RulerType.fisheyePerspective ||
          RulerType.mirror ||
          RulerType.radialMirror ||
          RulerType.rotationalSymmetry ||
          RulerType.parallel ||
          RulerType.concentricEllipse ||
          RulerType.curve:
        break;
    }

    canvas.drawRect(frame, framePaint);
    canvas.restore();

    // Handles are painted after restoring the frame transform so their touch
    // targets remain a comfortable, constant size at every canvas zoom.
    final zoom = canvasViewScaleOf(viewTransform);
    final px = 1 / (zoom > 0 ? zoom : 1);
    final handles = compositionGuideHandlePositions(
      ruler,
      rotateHandleGap: 42 * px / sx,
    );
    Offset screen(Offset point) =>
        drawingRect.topLeft + Offset(point.dx * sx, point.dy * sy);
    final centreHandle = screen(handles['move']!);
    final rotateHandle = screen(handles['rotate']!);
    final corners = [
      screen(handles['resizeTL']!),
      screen(handles['resizeTR']!),
      screen(handles['resizeBR']!),
      screen(handles['resizeBL']!),
    ];

    final handleFill = Paint()..color = handleColor;
    final handleOutline = Paint()
      ..color = handleOutlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * px;
    final glyph = Paint()
      ..color = handleOutlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * px
      ..strokeCap = StrokeCap.round;

    final framePath = Path()
      ..moveTo(corners[0].dx, corners[0].dy)
      ..lineTo(corners[1].dx, corners[1].dy)
      ..lineTo(corners[2].dx, corners[2].dy)
      ..lineTo(corners[3].dx, corners[3].dy)
      ..close();
    // A subtle outer frame makes the resize corners discoverable even where
    // the guide lines do not cross.
    canvas.drawPath(
      framePath,
      Paint()
        ..color = handleColor.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * px,
    );

    for (final corner in corners) {
      final handleRect = Rect.fromCenter(
        center: corner,
        width: 12 * px,
        height: 12 * px,
      );
      canvas.drawRect(handleRect, handleFill);
      canvas.drawRect(handleRect, handleOutline);
    }

    final topEdgeMid = (corners[0] + corners[1]) / 2;
    canvas.drawLine(
      topEdgeMid,
      rotateHandle,
      Paint()
        ..color = handleColor.withValues(alpha: 0.65)
        ..strokeWidth = 1.0 * px,
    );
    canvas.drawCircle(centreHandle, 9 * px, handleFill);
    canvas.drawCircle(centreHandle, 9 * px, handleOutline);
    canvas.drawLine(
      centreHandle - Offset(4 * px, 0),
      centreHandle + Offset(4 * px, 0),
      glyph,
    );
    canvas.drawLine(
      centreHandle - Offset(0, 4 * px),
      centreHandle + Offset(0, 4 * px),
      glyph,
    );

    canvas.drawCircle(rotateHandle, 12 * px, handleFill);
    canvas.drawCircle(rotateHandle, 12 * px, handleOutline);
    final arcRect = Rect.fromCircle(center: rotateHandle, radius: 6.5 * px);
    canvas.drawArc(arcRect, -math.pi * 0.8, math.pi * 1.45, false, glyph);
    canvas.drawLine(
      rotateHandle + Offset(5 * px, -4 * px),
      rotateHandle + Offset(7.5 * px, -1 * px),
      glyph,
    );
    canvas.drawLine(
      rotateHandle + Offset(5 * px, -4 * px),
      rotateHandle + Offset(2 * px, -3.5 * px),
      glyph,
    );
  }

  Offset _rotateOffset(Offset v, double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
  }

  /// belowImage/aboveImage（フレーム全体サイズの合成済み画像）を描画領域へ
  /// スケールして描画する。不透明度・ブレンドモードは合成時に既に各レイヤーへ
  /// 適用済みのため、ここではスケーリングのみ行う。
  /// The glasses filter's lens area, with the stroke in progress painted
  /// on it (or, for the eraser, cut out of it).
  void _paintLensMask(Canvas canvas, Rect drawingRect) {
    if (lensMaskImage == null && lensStroke.isEmpty) return;
    final canvasPx = canvasPixelSizeOf(project);
    final sx = drawingRect.width / canvasPx.width;
    final sy = drawingRect.height / canvasPx.height;
    canvas.saveLayer(drawingRect, Paint());
    _drawFrameImage(canvas, drawingRect, lensMaskImage, Paint());
    if (lensStroke.isNotEmpty) {
      Offset at(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
      final paint = Paint()
        ..color = const Color(0x66FF4081)
        ..blendMode = lensStrokeErases ? BlendMode.clear : BlendMode.src
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        // The canvas is drawn zoomed by [transform]; the pen is not.
        ..strokeWidth =
            lensStrokeScreenRadius *
            2 /
            math.max(canvasViewScaleOf(transform), 1e-6);
      if (lensStroke.length == 1) {
        canvas.drawPoints(ui.PointMode.points, [at(lensStroke.first)], paint);
      } else {
        final path = Path()
          ..moveTo(at(lensStroke.first).dx, at(lensStroke.first).dy);
        for (final p in lensStroke.skip(1)) {
          final q = at(p);
          path.lineTo(q.dx, q.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  /// The selection with the stroke being drawn on the selection layer: the
  /// stroke in the selection colour (the eraser cuts it out instead).
  void _paintSelectionWithStroke(Canvas canvas, Rect drawingRect) {
    final canvasPx = canvasPixelSizeOf(project);
    final sx = drawingRect.width / canvasPx.width;
    final sy = drawingRect.height / canvasPx.height;
    canvas.saveLayer(drawingRect, Paint());
    _drawFrameImage(canvas, drawingRect, selectionOverlayImage, Paint());
    Offset at(Offset p) => drawingRect.topLeft + Offset(p.dx * sx, p.dy * sy);
    final paint = Paint()
      ..color = kSelectionTint
      ..blendMode = selectionPaintErases ? BlendMode.clear : BlendMode.src
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = selectionPaintRadius * 2 * sx;
    final stroke = selectionPaintStroke;
    if (stroke.length == 1) {
      canvas.drawPoints(ui.PointMode.points, [at(stroke.first)], paint);
    } else {
      final path = Path()..moveTo(at(stroke.first).dx, at(stroke.first).dy);
      for (final p in stroke.skip(1)) {
        final q = at(p);
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  /// The selection's edge ([contour], in canvas pixels, with its cached
  /// [metrics]) as the moving dashed line: a white line with black dashes
  /// stepping along it, so it reads on a picture of any brightness — the
  /// way other drawing apps draw it. The line's thickness and dash length
  /// are fixed on the screen ([kSelectionAntsStrokeScreenPx] and
  /// [kSelectionAntsDashScreenPx] logical pixels) whatever the canvas
  /// zoom or rotation; only the edge's place follows the canvas. While
  /// the selection is dragged ([follow]) the edge moves with its pixels,
  /// and the thickness stays fixed on the screen then too.
  void _paintSelectionMarchingAnts(
    Canvas canvas,
    Rect drawingRect,
    Path contour,
    List<ui.PathMetric>? metrics, {
    Matrix4? follow,
  }) {
    final canvasPx = canvasPixelSizeOf(project);
    if (canvasPx.width <= 0 || canvasPx.height <= 0) return;
    final sx = drawingRect.width / canvasPx.width;
    final sy = drawingRect.height / canvasPx.height;
    // Screen logical pixels per canvas pixel, the drag's own scale
    // included, so the thickness can be divided back to screen size.
    final screenPerCanvasPx =
        canvasViewScaleOf(viewTransform) *
        sx *
        (follow == null ? 1 : canvasViewScaleOf(follow));
    final scale = screenPerCanvasPx > 0 ? screenPerCanvasPx : 1.0;
    final strokeWidth = selectionAntsStrokeCanvasPx(screenPerCanvasPx);
    final dash = selectionAntsDashCanvasPx(screenPerCanvasPx);
    final phase = (selectionAntsPhase?.value ?? 0) / scale;
    canvas.save();
    // Clipped to the canvas, but by the line's own thickness more, so an
    // edge along the canvas border is not cut in half.
    canvas.clipRect(
      drawingRect.inflate(
        kSelectionAntsStrokeScreenPx / canvasViewScaleOf(viewTransform),
      ),
    );
    canvas.translate(drawingRect.left, drawingRect.top);
    canvas.scale(sx, sy);
    if (follow != null) canvas.transform(follow.storage);
    canvas.drawPath(
      contour,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = strokeWidth
        ..color = const Color(0xFFFFFFFF),
    );
    final black = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth
      ..color = const Color(0xFF000000);
    for (final metric in metrics ?? contour.computeMetrics()) {
      // Black where the distance along the edge, less the phase, falls
      // in the first half of each black-and-white period: as the phase
      // steps, the dashes travel round the edge.
      var start = phase % (dash * 2) - dash * 2;
      while (start < metric.length) {
        final from = start < 0 ? 0.0 : start;
        final to = start + dash > metric.length ? metric.length : start + dash;
        if (to > from) {
          canvas.drawPath(metric.extractPath(from, to), black);
        }
        start += dash * 2;
      }
    }
    canvas.restore();
  }

  void _drawFrameImage(
    Canvas canvas,
    Rect drawingRect,
    ui.Image? image,
    Paint paint,
  ) {
    if (image == null) return;
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(image, src, drawingRect, paint);
  }

  void _paintBackground(Canvas canvas, Rect rect) {
    if (background == CanvasBackground.white) {
      // 新規プロジェクト作成画面で選択した背景色（Project.backgroundColor）
      // をキャンバス表示にも反映する（export_screen.dartの書き出し処理も
      // 同じくproject.backgroundColorを参照しており、表示・書き出しの
      // 両方で設定が一致する）。
      final color = project != null
          ? Color(project!.backgroundColor)
          : ThemeService.activeColorScheme.onSurface;
      // A see-through background colour shows the checkerboard under it,
      // as the frame previews and the colour choices do.
      if (project != null && (project!.backgroundColor >>> 24) != 0xFF) {
        _paintChecker(canvas, rect);
      }
      canvas.drawRect(rect, Paint()..color = color);
    } else {
      _paintChecker(canvas, rect);
    }
  }

  void _paintChecker(Canvas canvas, Rect rect) {
    final rawX = transform.getTranslation().x % _checkerSize;
    final rawY = transform.getTranslation().y % _checkerSize;
    final offsetX = rawX < 0 ? rawX + _checkerSize : rawX;
    final offsetY = rawY < 0 ? rawY + _checkerSize : rawY;
    final modX =
        ((rect.left - offsetX) % _checkerSize + _checkerSize) % _checkerSize;
    final modY =
        ((rect.top - offsetY) % _checkerSize + _checkerSize) % _checkerSize;
    final startX = rect.left - modX;
    final startY = rect.top - modY;
    final cols = ((rect.right - startX) / _checkerSize).ceil() + 1;
    final rows = ((rect.bottom - startY) / _checkerSize).ceil() + 1;
    final gridCol0 = ((startX - offsetX) / _checkerSize).round();
    final gridRow0 = ((startY - offsetY) / _checkerSize).round();
    canvas.save();
    canvas.clipRect(rect);
    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        canvas.drawRect(
          Rect.fromLTWH(
            startX + col * _checkerSize,
            startY + row * _checkerSize,
            _checkerSize,
            _checkerSize,
          ),
          Paint()
            ..color = ((gridRow0 + row) + (gridCol0 + col)).isEven
                ? const Color.fromARGB(255, 242, 242, 242)
                : const Color.fromARGB(255, 167, 167, 167),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CanvasPainter old) =>
      old.part != part ||
      old.liveRect != liveRect ||
      old.fullSize != fullSize ||
      old.paperLift != paperLift ||
      old.compositeImage != compositeImage ||
      // 中身の変更はrepaint通知で描き直す。ここでは入れ替えだけ見る。
      !identical(old.liveStrokeTiles, liveStrokeTiles) ||
      old.belowImage != belowImage ||
      old.abovePicture != abovePicture ||
      old.exactCurrentBlend != exactCurrentBlend ||
      old.currentLayerOpacity != currentLayerOpacity ||
      old.currentLayerTint != currentLayerTint ||
      old.currentLayerBlendMode != currentLayerBlendMode ||
      old.background != background ||
      // project.backgroundColorの変更がキャンバスへ反映されない不具合の
      // 原因（projectがshouldRepaintの比較対象から漏れていたため、背景色
      // だけが変わっても再描画がスキップされていた）。
      old.project?.backgroundColor != project?.backgroundColor ||
      old.transform != transform ||
      old.onionImages != onionImages ||
      old.selectionStart != selectionStart ||
      old.selectionEnd != selectionEnd ||
      old.selectionOverlayImage != selectionOverlayImage ||
      old.selectionClip != selectionClip ||
      !identical(old.selectionLayerContourPath, selectionLayerContourPath) ||
      old.currentIsSelectionLayer != currentIsSelectionLayer ||
      old.editingSelectionLayer != editingSelectionLayer ||
      !identical(old.selectionContourPath, selectionContourPath) ||
      !identical(old.selectionAntsPhase, selectionAntsPhase) ||
      old.lensMaskImage != lensMaskImage ||
      old.lensStroke != lensStroke ||
      old.selectionPaintStroke != selectionPaintStroke ||
      old.selectionPaintRadius != selectionPaintRadius ||
      old.selectionPaintErases != selectionPaintErases ||
      old.lensStrokeScreenRadius != lensStrokeScreenRadius ||
      old.lensStrokeErases != lensStrokeErases ||
      old.lassoPoints != lassoPoints ||
      old.activeRuler != activeRuler ||
      old.shapeKind != shapeKind ||
      old.shapeStart != shapeStart ||
      old.shapeEnd != shapeEnd ||
      old.shapePen != shapePen ||
      old.moveDelta != moveDelta ||
      old.textDragRect != textDragRect ||
      old.floatingSelectionImage != floatingSelectionImage ||
      old.selectionTransformLive != selectionTransformLive ||
      old.selectionTransformBounds != selectionTransformBounds ||
      old.selectionOverlayTransform != selectionOverlayTransform ||
      old.selectionAffordanceBounds != selectionAffordanceBounds ||
      !identical(old.imagePlacement, imagePlacement) ||
      old.placementOpacityLocked != placementOpacityLocked ||
      old.meshRows != meshRows ||
      old.meshCols != meshCols ||
      old.meshControlPoints != meshControlPoints ||
      old.meshSourceImage != meshSourceImage ||
      old.meshBaseImage != meshBaseImage ||
      old.meshSourceBounds != meshSourceBounds ||
      old.showMeshHandles != showMeshHandles ||
      old.project?.drawingAreaScale != project?.drawingAreaScale ||
      old.viewTransform != viewTransform ||
      old.viewFlipHorizontal != viewFlipHorizontal ||
      old.viewFlipVertical != viewFlipVertical ||
      old.project?.exportWidth != project?.exportWidth ||
      old.project?.exportHeight != project?.exportHeight ||
      old.project?.drawingAreaScale != project?.drawingAreaScale ||
      old.handleColor != handleColor ||
      old.handleOutlineColor != handleOutlineColor ||
      old.extendedAreaWarningColor != extendedAreaWarningColor ||
      old.filterGizmo != filterGizmo ||
      old.filterGizmoReachAngle != filterGizmoReachAngle ||
      old.filterGizmoReachAngleFixed != filterGizmoReachAngleFixed ||
      !identical(old.autoLineartGraph, autoLineartGraph) ||
      old.autoLineartActivePoint != autoLineartActivePoint ||
      old.autoLineartColor != autoLineartColor;
}

/// Why a tool that rewrites a layer's pixels was refused on it.
/// スポイトで拾う色：重ねたレイヤーの画素（乗算済みのRGBA。不透明な紙が
/// あれば紙ごと合成したもの）を、見えている色にする（乗算を戻した色と
/// その不透明度）。以前は乗算済みの値をそのまま色にしていて、薄い線を
/// 拾うとほとんど黒になった（不透明度25%の赤が#3E0202）。
Color eyedropperColor(int r, int g, int b, int a) {
  if (a == 0) return const Color(0x00000000);
  int straight(int premultiplied) =>
      ((premultiplied * 255 + a ~/ 2) ~/ a).clamp(0, 255);
  return Color.fromARGB(a, straight(r), straight(g), straight(b));
}

/// 描き込む先：タイル・レイヤーのキー・コマ・選択範囲・不透明度ロック。
typedef _CommitTarget = ({
  TileManager tiles,
  String key,
  app_undo.HistoryFrame frame,
  Uint8List? selection,
  bool locksOpacity,
});

/// How a tone or stamp stroke gets drawn: [now] when its texture is already
/// at hand, else [later] (null when it cannot be made).
typedef _SubToolStrokeMaker = ({
  LiveSubToolStroke? now,
  Future<LiveSubToolStroke?> Function() later,
});

/// One tone or stamp stroke. The points that arrive before it can be drawn
/// (its texture loading, an earlier commit writing) wait in [pending].
class _SubToolStrokeJob {
  _SubToolStrokeJob(this.target);

  final _CommitTarget target;
  final List<Offset> pending = [];

  /// Set once the stroke draws on the tiles (its undo recording is open).
  LiveSubToolStroke? live;

  /// The pointer was lifted.
  bool lifted = false;

  /// Given up (another finger, the OS took the pointer, a new stroke).
  bool cancelled = false;
}

enum _LayerRefusal {
  /// The layer is locked.
  locked,

  /// A timeline material's layer (made again from the material).
  material,

  /// A text placed with the text tool (made again from the text).
  text,

  /// The selection layer is in use and the tool cannot draw a selection.
  selectionLayer,
}

/// What the lasso's 「線に吸着」 reads: the picture as RGBA, with every
/// visible layer as the reference each of those layers on its own, and the
/// breaks in its strokes being joined in the background (null when the gap
/// tolerance is 0).
typedef _LassoSnapReference = ({
  Uint8List rgba,
  List<BucketLayerPixels>? layers,
  Future<LassoSnapJoins>? joins,
});
