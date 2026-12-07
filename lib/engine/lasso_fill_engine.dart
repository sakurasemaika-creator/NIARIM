import 'dart:typed_data';
import 'dart:ui' as ui;

import 'open_stroke_join.dart';
import 'premultiplied.dart';

/// 投げ縄塗りの確定処理（低スペック端末でのUIスレッドブロック防止のため
/// compute()経由のバックグラウンドisolateで実行する想定のトップレベル関数）。
Uint8List runLassoFillInIsolate(
  ({
    bool enclosed,
    List<ui.Offset> points,
    ui.Color color,
    Uint8List canvasData,
    int width,
    int height,
    Uint8List? toneTexture,
    int toneTextureWidth,
    int toneTextureHeight,
    Uint8List? selectionMask,
    int lineAlphaLimit,
    bool joinOpenStrokes,
  })
  args,
) {
  final engine = LassoFillEngine();
  return args.enclosed
      ? engine.fillEnclosed(
          points: args.points,
          color: args.color,
          canvasData: args.canvasData,
          width: args.width,
          height: args.height,
          toneTexture: args.toneTexture,
          toneTextureWidth: args.toneTextureWidth,
          toneTextureHeight: args.toneTextureHeight,
          selectionMask: args.selectionMask,
          lineAlphaLimit: args.lineAlphaLimit,
          joinOpenStrokes: args.joinOpenStrokes,
        )
      : engine.fillLasso(
          points: args.points,
          color: args.color,
          canvasData: args.canvasData,
          width: args.width,
          height: args.height,
          toneTexture: args.toneTexture,
          toneTextureWidth: args.toneTextureWidth,
          toneTextureHeight: args.toneTextureHeight,
          selectionMask: args.selectionMask,
        );
}

/// 投げ縄塗りエンジン
/// 仕様：25_投げ縄塗り仕様.md
class LassoFillEngine {
  /// 通常投げ縄塗り：軌跡そのものをベタ/トーンで描画
  Uint8List fillLasso({
    required List<ui.Offset> points,
    required ui.Color color,
    required Uint8List canvasData,
    required int width,
    required int height,
    Uint8List? selectionMask,
    Uint8List? toneTexture,
    int toneTextureWidth = 64,
    int toneTextureHeight = 64,
  }) {
    if (points.length < 3) return canvasData;
    final result = Uint8List.fromList(canvasData);
    final isEraser = color.a == 0;
    final r = (color.r * 255).round();
    final g = (color.g * 255).round();
    final b = (color.b * 255).round();
    final a = (color.a * 255).round();

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        // 投げ縄座標は連続座標なので、各画素の左上端ではなく中心点で
        // 内外判定する。これにより斜辺の外側へ1pxだけはみ出すケースを防ぐ。
        if (!_isInsidePolygon(x + 0.5, y + 0.5, points)) continue;
        if (selectionMask != null && selectionMask[y * width + x] == 0) {
          continue;
        }

        final idx = (y * width + x) * 4;
        if (isEraser) {
          result[idx] = 0;
          result[idx + 1] = 0;
          result[idx + 2] = 0;
          result[idx + 3] = 0;
        } else if (toneTexture != null) {
          final tx = x % toneTextureWidth;
          final ty = y % toneTextureHeight;
          final toneIdx = (ty * toneTextureWidth + tx) * 4;
          compositeMaskedColor(
            result,
            idx,
            r,
            g,
            b,
            a,
            toneTexture[toneIdx + 3],
          );
        } else {
          result[idx] = r;
          result[idx + 1] = g;
          result[idx + 2] = b;
          result[idx + 3] = a;
        }
      }
    }
    return result;
  }

  /// fillEnclosed の囲って塗るモード：囲った範囲内にある閉領域（線で閉じた
  /// 透明な領域）をバケツ塗りと同じ考え方ですべて一括で塗る。閉領域は投げ縄の
  /// 内側に半分以上入っているもので、その領域全体を塗る。投げ縄と絵の間の
  /// 余白のようにキャンバスの端まで続く領域は、9割以上を囲んだときだけ塗る
  /// （投げ縄をキャンバスいっぱいに描いても余白は塗らない）。
  /// 透明色選択時は消しゴム動作（仕様25番共通仕様）
  ///
  /// 不透明度が[lineAlphaLimit]より大きい画素を線とみなす（既定の0は、
  /// 少しでも色のある画素が線）。それ以下の薄い画素（線の縁）も領域に入り、
  /// 塗り色はその画素の後ろへ回して線の見た目を残す。[joinOpenStrokes]なら
  /// 途切れた線をつないでから領域を決める（[openStrokeJoins]。つないだ所は
  /// 線と同じく領域を区切り、塗った領域に接する分はそれ自体も塗る）。
  Uint8List fillEnclosed({
    required List<ui.Offset> points,
    required ui.Color color,
    required Uint8List canvasData,
    required int width,
    required int height,
    Uint8List? selectionMask,
    Uint8List? toneTexture,
    int toneTextureWidth = 64,
    int toneTextureHeight = 64,
    int lineAlphaLimit = 0,
    bool joinOpenStrokes = false,
  }) {
    if (points.length < 3) return canvasData;
    final result = Uint8List.fromList(canvasData);
    final n = width * height;
    final limit = lineAlphaLimit.clamp(0, 254);
    Uint8List? joins;
    if (joinOpenStrokes) {
      final lines = Uint8List(n);
      for (var p = 0; p < n; p++) {
        if (canvasData[p * 4 + 3] > limit) lines[p] = 1;
      }
      joins = openStrokeJoins(lines, width, height);
    }
    // 領域に入る画素（線でもつないだ所でもない）。
    bool open(int p) =>
        canvasData[p * 4 + 3] <= limit && (joins == null || joins[p] == 0);
    final filled = joins == null ? null : Uint8List(n);
    final inside = Uint8List(n);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (_isInsidePolygon(x + 0.5, y + 0.5, points)) {
          inside[y * width + x] = 1;
        }
      }
    }
    // Set<int>はハッシュ計算・ボクシングのオーバーヘッドが大きいため、
    // 訪問済み管理にはUint8Listのビットマップを使う（低スペック端末対策）。
    final visited = Uint8List(n);
    final queue = Int32List(n);
    final isEraser = color.a == 0;
    final r = (color.r * 255).round();
    final g = (color.g * 255).round();
    final b = (color.b * 255).round();
    final a = (color.a * 255).round();

    void paint(int pos) {
      if (selectionMask != null && selectionMask[pos] == 0) return;
      final i = pos * 4;
      final under = result[i + 3];
      if (isEraser) {
        result[i] = 0;
        result[i + 1] = 0;
        result[i + 2] = 0;
        result[i + 3] = 0;
      } else if (under != 0) {
        // 線の薄い縁：塗り色を後ろへ回し、線の見た目を残す。
        final coverage = toneTexture == null
            ? 255
            : toneTexture[((pos ~/ width) %
                              toneTextureHeight *
                              toneTextureWidth +
                          (pos % width) % toneTextureWidth) *
                      4 +
                  3];
        final behind = premultipliedChannel(a, coverage);
        final keep = 255 - under;
        result[i] += premultipliedChannel(
          premultipliedChannel(r, behind),
          keep,
        );
        result[i + 1] += premultipliedChannel(
          premultipliedChannel(g, behind),
          keep,
        );
        result[i + 2] += premultipliedChannel(
          premultipliedChannel(b, behind),
          keep,
        );
        result[i + 3] += premultipliedChannel(behind, keep);
      } else if (toneTexture != null) {
        final tx = (pos % width) % toneTextureWidth;
        final ty = (pos ~/ width) % toneTextureHeight;
        final toneIdx = (ty * toneTextureWidth + tx) * 4;
        compositeMaskedColor(result, i, r, g, b, a, toneTexture[toneIdx + 3]);
      } else {
        result[i] = r;
        result[i + 1] = g;
        result[i + 2] = b;
        result[i + 3] = a;
      }
    }

    for (var seed = 0; seed < n; seed++) {
      if (visited[seed] != 0 || inside[seed] == 0) continue;
      if (!open(seed)) continue; // 線（不透明ピクセル）は境界
      // 透明な領域を投げ縄に関係なく最後までたどり、投げ縄の内側に
      // 半分以上あれば閉領域として塗る。
      var head = 0, tail = 0, within = 0;
      var edge = false;
      visited[seed] = 1;
      queue[tail++] = seed;
      while (head < tail) {
        final pos = queue[head++];
        if (inside[pos] != 0) within++;
        final x = pos % width;
        if (x == 0 || x == width - 1 || pos < width || pos >= n - width) {
          edge = true;
        }
        void visit(int q) {
          if (visited[q] == 0 && open(q)) {
            visited[q] = 1;
            queue[tail++] = q;
          }
        }

        if (x > 0) visit(pos - 1);
        if (x < width - 1) visit(pos + 1);
        if (pos >= width) visit(pos - width);
        if (pos < n - width) visit(pos + width);
      }
      // 投げ縄の外の余白（キャンバスの端まで続く領域）は、ほぼ全部を
      // 囲んだときだけ閉領域とみなす。
      if (edge ? within * 10 < tail * 9 : within * 2 < tail) continue;
      for (var k = 0; k < tail; k++) {
        final pos = queue[k];
        filled?[pos] = 1;
        paint(pos);
      }
    }
    if (joins != null) {
      for (final pos in joinPixelsReached(
        joins,
        width,
        height,
        (i) => filled![i] != 0,
      )) {
        paint(pos);
      }
    }
    return result;
  }

  /// 点が多角形の内側かどうかを判定（Ray casting法）
  bool _isInsidePolygon(double px, double py, List<ui.Offset> polygon) {
    int crossings = 0;
    final n = polygon.length;
    for (int i = 0; i < n; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % n];
      if ((a.dy <= py && b.dy > py) || (b.dy <= py && a.dy > py)) {
        final t = (py - a.dy) / (b.dy - a.dy);
        if (px < a.dx + t * (b.dx - a.dx)) crossings++;
      }
    }
    return crossings % 2 != 0;
  }
}
