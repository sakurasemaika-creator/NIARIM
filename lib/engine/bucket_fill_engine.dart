import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'open_stroke_join.dart';
import 'premultiplied.dart';

/// One layer's pixels for [BucketFillEngine.joinsForLayers]: the
/// premultiplied RGBA of the part of the canvas where the layer has any
/// paint, [width] × [height] from ([left], [top]).
class BucketLayerPixels {
  const BucketLayerPixels({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int left;
  final int top;
  final int width;
  final int height;
  final Uint8List rgba;

  /// The painted part of [rgba] ([canvasWidth] wide, the whole canvas), or
  /// null when nothing is painted.
  static BucketLayerPixels? crop(
    Uint8List rgba,
    int canvasWidth,
    int canvasHeight,
  ) {
    var minX = canvasWidth, minY = canvasHeight, maxX = -1, maxY = -1;
    for (var y = 0; y < canvasHeight; y++) {
      final row = y * canvasWidth;
      for (var x = 0; x < canvasWidth; x++) {
        if (rgba[(row + x) * 4 + 3] == 0) continue;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (maxX < 0) return null;
    final w = maxX - minX + 1, h = maxY - minY + 1;
    final out = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      final from = ((minY + y) * canvasWidth + minX) * 4;
      out.setRange(y * w * 4, (y + 1) * w * 4, rgba, from);
    }
    return BucketLayerPixels(
      left: minX,
      top: minY,
      width: w,
      height: h,
      rgba: out,
    );
  }
}

/// [BucketFillEngine.joinsForLayers] for `compute()`.
Uint8List? bucketLayerJoinsInIsolate(
  ({
    List<BucketLayerPixels> layers,
    Uint8List canvasData,
    int width,
    int height,
    int startX,
    int startY,
    double tolerance,
  })
  args,
) => BucketFillEngine().joinsForLayers(
  layers: args.layers,
  canvasData: args.canvasData,
  width: args.width,
  height: args.height,
  startX: args.startX,
  startY: args.startY,
  tolerance: args.tolerance,
);

/// バケツ塗りエンジン
/// 仕様：03_描画エンジン.md / 17_ブラシ仕様.md
class BucketFillEngine {
  /// ベタ塗り：指定座標からフラッドフィル
  Uint8List fill({
    required Uint8List canvasData,
    required int width,
    required int height,
    required int startX,
    required int startY,
    required ui.Color fillColor,
    Uint8List? selectionMask,
    double tolerance = 30.0,
    // バケツ塗り詳細設定（設定画面「バケツ塗り」で調整）。
    // 拡張px：フラッドフィルで検出した領域の境界を、外側へ指定px分だけ
    // 広げて塗り残し（線画とのわずかな隙間）をカバーする。0なら従来通り。
    int expandPx = 0,
    // 線の下まで潜る：拡張分を線画の上から直接上書きするのではなく、
    // 既存ピクセルの下（背後）へ塗り色を合成する。線画が完全不透明な
    // 部分は見た目が変わらず、アンチエイリアスの半透明部分だけ塗り色が
    // 透けて隙間を埋める。falseなら拡張分もベタで上書きする。
    bool fillUnderLine = false,
    // 途切れた線をつなぐ線（[joinsForLayers]）。線と同じく塗りを止め、塗った所に
    // 接する分はそれ自体も塗る。
    Uint8List? joins,
  }) {
    if (startX < 0 || startX >= width || startY < 0 || startY >= height) {
      return canvasData;
    }
    if (joins != null && joins[startY * width + startX] != 0) {
      return Uint8List.fromList(canvasData);
    }
    final result = Uint8List.fromList(canvasData);
    final startIdx = (startY * width + startX) * 4;
    final targetR = result[startIdx];
    final targetG = result[startIdx + 1];
    final targetB = result[startIdx + 2];
    final targetA = result[startIdx + 3];

    final fillR = (fillColor.r * 255).round();
    final fillG = (fillColor.g * 255).round();
    final fillB = (fillColor.b * 255).round();
    final fillA = (fillColor.a * 255).round();

    if (targetR == fillR &&
        targetG == fillG &&
        targetB == fillB &&
        targetA == fillA) {
      return result;
    }

    // Set<int>はハッシュ計算・ボクシングのオーバーヘッドが大きいため、
    // 訪問済み管理にはUint8Listのビットマップを使う（低スペック端末対策：
    // バケツ塗りは連続ドラッグ中に逐次呼ばれるため速度が重要）。
    final visited = Uint8List(width * height);
    // 拡張処理の起点となる「本来の塗り領域」マスク（許容誤差内で一致した
    // ピクセルのみ。トーンの透明部分の有無に関わらずベタ塗りは常にここが基準）。
    final matched = Uint8List(width * height);
    final startPos = startY * width + startX;
    visited[startPos] = 1;
    final stack = <int>[startPos];

    while (stack.isNotEmpty) {
      final pos = stack.removeLast();
      final x = pos % width;
      final y = pos ~/ width;

      if (selectionMask != null && selectionMask[pos] == 0) continue;
      if (joins != null && joins[pos] != 0) continue;

      final idx = pos * 4;
      if (!_colorMatch(
        result[idx],
        result[idx + 1],
        result[idx + 2],
        result[idx + 3],
        targetR,
        targetG,
        targetB,
        targetA,
        tolerance,
      )) {
        continue;
      }

      result[idx] = fillR;
      result[idx + 1] = fillG;
      result[idx + 2] = fillB;
      result[idx + 3] = fillA;
      matched[pos] = 1;

      void tryAdd(int newPos) {
        if (visited[newPos] == 0) {
          visited[newPos] = 1;
          stack.add(newPos);
        }
      }

      if (x > 0) tryAdd(pos - 1);
      if (x < width - 1) tryAdd(pos + 1);
      if (y > 0) tryAdd(pos - width);
      if (y < height - 1) tryAdd(pos + width);
    }

    final joined = joins == null
        ? null
        : _joinPixels(
            joins,
            matched,
            canvasData,
            width,
            height,
            selectionMask,
            tolerance,
            targetR,
            targetG,
            targetB,
            targetA,
          );
    if (joined != null) {
      for (final pos in joined) {
        final idx = pos * 4;
        result[idx] = fillR;
        result[idx + 1] = fillG;
        result[idx + 2] = fillB;
        result[idx + 3] = fillA;
      }
    }

    if (expandPx > 0) {
      _expandFill(
        result: result,
        matched: matched,
        width: width,
        height: height,
        fillR: fillR,
        fillG: fillG,
        fillB: fillB,
        fillA: fillA,
        expandPx: expandPx,
        underLine: fillUnderLine,
        selectionMask: selectionMask,
        alsoSettled: joined,
      );
    }
    return result;
  }

  /// トーン塗り：フラッドフィルした領域にトーンテクスチャをループ配置
  /// 修正：トーン透明部分のピクセルもvisitedに追加して無限ループを防止
  Uint8List fillWithTone({
    required Uint8List canvasData,
    required int width,
    required int height,
    required int startX,
    required int startY,
    required ui.Color toneColor,
    required Uint8List toneTexture,
    required int toneWidth,
    required int toneHeight,
    Uint8List? selectionMask,
    double tolerance = 30.0,
    int expandPx = 0,
    bool fillUnderLine = false,
    Uint8List? joins,
  }) {
    if (startX < 0 || startX >= width || startY < 0 || startY >= height) {
      return canvasData;
    }
    if (joins != null && joins[startY * width + startX] != 0) {
      return Uint8List.fromList(canvasData);
    }
    final result = Uint8List.fromList(canvasData);
    final toneColorR = (toneColor.r * 255).round();
    final toneColorG = (toneColor.g * 255).round();
    final toneColorB = (toneColor.b * 255).round();
    final toneColorA = (toneColor.a * 255).round();
    final startIdx = (startY * width + startX) * 4;
    final targetR = result[startIdx];
    final targetG = result[startIdx + 1];
    final targetB = result[startIdx + 2];
    final targetA = result[startIdx + 3];

    // Set<int>はハッシュ計算・ボクシングのオーバーヘッドが大きいため、
    // 訪問済み管理にはUint8Listのビットマップを使う（低スペック端末対策）。
    final visited = Uint8List(width * height);
    final matched = Uint8List(width * height);
    final startPos = startY * width + startX;
    visited[startPos] = 1;
    final stack = <int>[startPos];

    while (stack.isNotEmpty) {
      final pos = stack.removeLast();
      final x = pos % width;
      final y = pos ~/ width;

      if (selectionMask != null && selectionMask[pos] == 0) continue;
      if (joins != null && joins[pos] != 0) continue;

      final idx = pos * 4;
      if (!_colorMatch(
        result[idx],
        result[idx + 1],
        result[idx + 2],
        result[idx + 3],
        targetR,
        targetG,
        targetB,
        targetA,
        tolerance,
      )) {
        continue;
      }
      matched[pos] = 1;

      // トーンテクスチャをループ配置（透明部分はスキップするが必ずvisited済みにする）
      final tx = x % toneWidth;
      final ty = y % toneHeight;
      final toneIdx = (ty * toneWidth + tx) * 4;
      compositeMaskedColor(
        result,
        idx,
        toneColorR,
        toneColorG,
        toneColorB,
        toneColorA,
        toneTexture[toneIdx + 3],
      );
      // 透明部分でも隣接ピクセルへ伝播（塗らないが領域は走査する）

      void tryAdd(int newPos) {
        if (visited[newPos] == 0) {
          visited[newPos] = 1;
          stack.add(newPos);
        }
      }

      if (x > 0) tryAdd(pos - 1);
      if (x < width - 1) tryAdd(pos + 1);
      if (y > 0) tryAdd(pos - width);
      if (y < height - 1) tryAdd(pos + width);
    }

    final joined = joins == null
        ? null
        : _joinPixels(
            joins,
            matched,
            canvasData,
            width,
            height,
            selectionMask,
            tolerance,
            targetR,
            targetG,
            targetB,
            targetA,
          );
    if (joined != null) {
      for (final pos in joined) {
        final toneIdx =
            ((pos ~/ width) % toneHeight * toneWidth +
                (pos % width) % toneWidth) *
            4;
        compositeMaskedColor(
          result,
          pos * 4,
          toneColorR,
          toneColorG,
          toneColorB,
          toneColorA,
          toneTexture[toneIdx + 3],
        );
      }
    }

    if (expandPx > 0) {
      // トーン塗りの拡張分は境界に最も近いトーン色（塗り開始色）をそのまま
      // ベタで広げる（拡張部分だけトーン柄が途切れると不自然なため）。
      _expandFill(
        result: result,
        matched: matched,
        width: width,
        height: height,
        fillR: toneColorR,
        fillG: toneColorG,
        fillB: toneColorB,
        fillA: toneColorA,
        expandPx: expandPx,
        underLine: fillUnderLine,
        selectionMask: selectionMask,
        alsoSettled: joined,
      );
    }
    return result;
  }

  /// 途切れた線をつなぐ線（[joins]）のうち、塗った所（[matched]）に接して
  /// 塗る画素（選択範囲の外は除く）。つなぐ線が別のレイヤーの線の上を
  /// 通る所（押した所の色と違う画素）は線のままにし、そこを伝って先へは
  /// 広げない。
  List<int> _joinPixels(
    Uint8List joins,
    Uint8List matched,
    Uint8List canvasData,
    int width,
    int height,
    Uint8List? selectionMask,
    double tolerance,
    int tr,
    int tg,
    int tb,
    int ta,
  ) {
    final open = Uint8List(joins.length);
    for (var p = 0; p < joins.length; p++) {
      if (joins[p] == 0) continue;
      final i = p * 4;
      if (_colorMatch(
        canvasData[i],
        canvasData[i + 1],
        canvasData[i + 2],
        canvasData[i + 3],
        tr,
        tg,
        tb,
        ta,
        tolerance,
      )) {
        open[p] = 1;
      }
    }
    return [
      for (final pos in joinPixelsReached(
        open,
        width,
        height,
        (i) => matched[i] != 0,
      ))
        if (selectionMask == null || selectionMask[pos] != 0) pos,
    ];
  }

  /// [startX], [startY]から塗るときに、途切れた線をつなぐ線。[layers]
  /// （見えているレイヤーそれぞれを1枚ずつ描いた乗算済みのRGBAの、描いて
  /// ある所）ごとに、
  /// そのレイヤーの絵だけで線を決めてつなぎ（[openStrokeJoins]）、全部の
  /// レイヤーの分を合わせる。別々のレイヤーの線どうしはつながない（重ねた
  /// 絵では1本につながって見えても）。レイヤーの線は、そのレイヤーの画素を
  /// 押した所の色（[canvasData]の色）の上に重ねたとき、許容誤差を超えて
  /// 色が変わる画素。つなぐ所が無ければnull。
  Uint8List? joinsForLayers({
    required List<BucketLayerPixels> layers,
    required Uint8List canvasData,
    required int width,
    required int height,
    required int startX,
    required int startY,
    double tolerance = 30.0,
  }) {
    if (startX < 0 || startX >= width || startY < 0 || startY >= height) {
      return null;
    }
    final startIdx = (startY * width + startX) * 4;
    final tr = canvasData[startIdx];
    final tg = canvasData[startIdx + 1];
    final tb = canvasData[startIdx + 2];
    final ta = canvasData[startIdx + 3];
    final n = width * height;
    Uint8List? all;
    for (final layer in layers) {
      final lines = Uint8List(n);
      var any = false;
      final rgba = layer.rgba;
      for (var y = 0; y < layer.height; y++) {
        final row = (layer.top + y) * width + layer.left;
        for (var x = 0; x < layer.width; x++) {
          final i = (y * layer.width + x) * 4;
          final a = rgba[i + 3];
          if (a == 0) continue;
          final keep = 255 - a;
          if (!_colorMatch(
            rgba[i] + premultipliedChannel(tr, keep),
            rgba[i + 1] + premultipliedChannel(tg, keep),
            rgba[i + 2] + premultipliedChannel(tb, keep),
            a + premultipliedChannel(ta, keep),
            tr,
            tg,
            tb,
            ta,
            tolerance,
          )) {
            lines[row + x] = 1;
            any = true;
          }
        }
      }
      if (!any) continue;
      final joins = openStrokeJoins(lines, width, height);
      if (joins == null) continue;
      final merged = all ??= Uint8List(n);
      for (var p = 0; p < n; p++) {
        if (joins[p] != 0) merged[p] = 1;
      }
    }
    if (all == null) return null;
    return _dropPocketJoins(
      all,
      canvasData,
      width,
      height,
      startY * width + startX,
      tolerance,
      tr,
      tg,
      tb,
      ta,
    );
  }

  /// 押した所を囲む線ではなく、囲まれた絵の中の開いた線（顔の中の口の
  /// 弧など）を閉じてしまうつなぎを外す。そのつなぎがあると、弧とつなぎに
  /// 挟まれた小さな白い部分だけ塗り残る。つなぎを1つ外しても塗りが
  /// キャンバスの端へ漏れず、増える範囲が元の塗り範囲の1割以下なら、
  /// そのつなぎは囲いのためではなく小さな窪みを作っているだけなので外す。
  /// 囲いのつなぎを外すと端まで漏れるか、大きく広がるので残る。
  Uint8List? _dropPocketJoins(
    Uint8List joins,
    Uint8List canvasData,
    int width,
    int height,
    int start,
    double tolerance,
    int tr,
    int tg,
    int tb,
    int ta,
  ) {
    final n = width * height;
    final passable = Uint8List(n);
    for (var p = 0; p < n; p++) {
      final i = p * 4;
      if (_colorMatch(
        canvasData[i],
        canvasData[i + 1],
        canvasData[i + 2],
        canvasData[i + 3],
        tr,
        tg,
        tb,
        ta,
        tolerance,
      )) {
        passable[p] = 1;
      }
    }
    if (passable[start] == 0 || joins[start] != 0) return joins;

    // つなぎの塊ごとに番号を付ける（8近傍）。
    final component = Int32List(n)..fillRange(0, n, -1);
    final components = <List<int>>[];
    for (var p = 0; p < n; p++) {
      if (joins[p] == 0 || component[p] >= 0) continue;
      final id = components.length;
      final pixels = <int>[];
      final stack = <int>[p];
      component[p] = id;
      while (stack.isNotEmpty) {
        final q = stack.removeLast();
        pixels.add(q);
        final x = q % width, y = q ~/ width;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx, ny = y + dy;
            if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
            final r = ny * width + nx;
            if (joins[r] == 0 || component[r] >= 0) continue;
            component[r] = id;
            stack.add(r);
          }
        }
      }
      components.add(pixels);
    }
    if (components.isEmpty) return joins;

    ({Uint8List seen, int count, bool touchesEdge}) flood(int exclude) {
      final seen = Uint8List(n);
      var count = 0;
      var touchesEdge = false;
      final stack = <int>[start];
      seen[start] = 1;
      while (stack.isNotEmpty) {
        final q = stack.removeLast();
        count++;
        final x = q % width, y = q ~/ width;
        if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
          touchesEdge = true;
        }
        void add(int r) {
          if (seen[r] != 0 || passable[r] == 0) return;
          if (joins[r] != 0 && component[r] != exclude) return;
          seen[r] = 1;
          stack.add(r);
        }

        if (x > 0) add(q - 1);
        if (x < width - 1) add(q + 1);
        if (y > 0) add(q - width);
        if (y < height - 1) add(q + width);
      }
      return (seen: seen, count: count, touchesEdge: touchesEdge);
    }

    final base = flood(-1);
    // 押した所が囲まれていない（端まで届く）ときは、どのつなぎも
    // 外の塗りを中へ漏らさないために必要なので全部残す。
    if (base.touchesEdge) return joins;

    var dropped = false;
    for (var id = 0; id < components.length; id++) {
      // 元の塗り範囲に接していないつなぎは判定に影響しない。
      var adjacent = false;
      for (final q in components[id]) {
        final x = q % width, y = q ~/ width;
        if ((x > 0 && base.seen[q - 1] != 0) ||
            (x < width - 1 && base.seen[q + 1] != 0) ||
            (y > 0 && base.seen[q - width] != 0) ||
            (y < height - 1 && base.seen[q + width] != 0)) {
          adjacent = true;
          break;
        }
      }
      if (!adjacent) continue;
      final without = flood(id);
      if (without.touchesEdge) continue;
      final grown = without.count - base.count - components[id].length;
      if (grown <= math.max(64, base.count ~/ 10)) {
        for (final q in components[id]) {
          joins[q] = 0;
        }
        dropped = true;
      }
    }
    if (!dropped) return joins;
    return joins.any((v) => v != 0) ? joins : null;
  }

  /// [matched]（本来の塗り領域）の境界から外側へ[expandPx]分だけ塗り色を
  /// 広げる（多段階の4近傍膨張）。[underLine]がtrueの場合は既存ピクセルを
  /// 上に残したまま背後へ合成し（src-over: 既存 over 塗り色）、falseの
  /// 場合はベタで上書きする。
  void _expandFill({
    required Uint8List result,
    required Uint8List matched,
    required int width,
    required int height,
    required int fillR,
    required int fillG,
    required int fillB,
    required int fillA,
    required int expandPx,
    required bool underLine,
    Uint8List? selectionMask,
    List<int>? alsoSettled,
  }) {
    final settled = Uint8List.fromList(matched);
    // 線をつなぐ線の所は塗ってあるので、広げる先にしない。
    if (alsoSettled != null) {
      for (final pos in alsoSettled) {
        settled[pos] = 1;
      }
    }
    var frontier = <int>[];
    for (int i = 0; i < matched.length; i++) {
      if (matched[i] != 0) frontier.add(i);
    }
    for (int step = 0; step < expandPx && frontier.isNotEmpty; step++) {
      final next = <int>[];
      for (final pos in frontier) {
        final x = pos % width;
        final y = pos ~/ width;

        void tryExpand(int newPos) {
          if (settled[newPos] != 0) return;
          if (selectionMask != null && selectionMask[newPos] == 0) return;
          settled[newPos] = 1;
          final idx = newPos * 4;
          if (underLine) {
            final srcA = result[idx + 3] / 255.0;
            final invA = 1.0 - srcA;
            result[idx] = (result[idx] * srcA + fillR * invA).round().clamp(
              0,
              255,
            );
            result[idx + 1] = (result[idx + 1] * srcA + fillG * invA)
                .round()
                .clamp(0, 255);
            result[idx + 2] = (result[idx + 2] * srcA + fillB * invA)
                .round()
                .clamp(0, 255);
            result[idx + 3] = (result[idx + 3] + fillA * invA).round().clamp(
              0,
              255,
            );
          } else {
            result[idx] = fillR;
            result[idx + 1] = fillG;
            result[idx + 2] = fillB;
            result[idx + 3] = fillA;
          }
          next.add(newPos);
        }

        if (x > 0) tryExpand(pos - 1);
        if (x < width - 1) tryExpand(pos + 1);
        if (y > 0) tryExpand(pos - width);
        if (y < height - 1) tryExpand(pos + width);
      }
      frontier = next;
    }
  }

  /// 自動選択（マジックワンド）：指定座標からフラッドフィルし、色を変更せず
  /// 選択マスク（1byte/px、1=選択・0=非選択）のみを返す。
  Uint8List selectionMask({
    required Uint8List canvasData,
    required int width,
    required int height,
    required int startX,
    required int startY,
    double tolerance = 30.0,
    bool softEdge = true,
  }) {
    final mask = Uint8List(width * height);
    if (startX < 0 || startX >= width || startY < 0 || startY >= height) {
      return mask;
    }
    final startIdx = (startY * width + startX) * 4;
    final targetR = canvasData[startIdx];
    final targetG = canvasData[startIdx + 1];
    final targetB = canvasData[startIdx + 2];
    final targetA = canvasData[startIdx + 3];

    final visited = Uint8List(width * height);
    final startPos = startY * width + startX;
    visited[startPos] = 1;
    final stack = <int>[startPos];
    var minX = width, minY = height, maxX = -1, maxY = -1;

    while (stack.isNotEmpty) {
      final pos = stack.removeLast();
      final x = pos % width;
      final y = pos ~/ width;

      final idx = pos * 4;
      if (!_colorMatch(
        canvasData[idx],
        canvasData[idx + 1],
        canvasData[idx + 2],
        canvasData[idx + 3],
        targetR,
        targetG,
        targetB,
        targetA,
        tolerance,
      )) {
        continue;
      }

      mask[pos] = 1;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;

      void tryAdd(int newPos) {
        if (visited[newPos] == 0) {
          visited[newPos] = 1;
          stack.add(newPos);
        }
      }

      if (x > 0) tryAdd(pos - 1);
      if (x < width - 1) tryAdd(pos + 1);
      if (y > 0) tryAdd(pos - width);
      if (y < height - 1) tryAdd(pos + width);
    }
    if (softEdge && maxX >= 0) {
      for (var pass = 1; pass <= 2; pass++) {
        // 縁はpass画素まで外に出る：選んだ所の外接矩形をその分だけ広げて探す。
        final taken = _takeSoftEdge(
          mask,
          canvasData,
          width,
          height,
          math.max(0, minX - pass),
          math.max(0, minY - pass),
          math.min(width - 1, maxX + pass),
          math.min(height - 1, maxY + pass),
        );
        if (!taken) break;
      }
    }
    return mask;
  }

  /// 選んだ所のすぐ外の、選んだ色と外の色の間の色の画素（ペンの柔らかい縁）を
  /// 選択に入れる。入れなかった頃は、選んで動かすと元の場所に薄い輪が残った。
  ///
  /// 画素は乗算済みのRGBAで比べるので、透明なレイヤーの上の縁（同じ色で薄い）
  /// も、紙の上の縁（選んだ色と紙の色が混ざった色）も同じ式で見分けられる：
  /// 内側の隣の色Iと、反対側の外の隣の色Oを結ぶ線の上（両端を除く）にある色。
  /// 1つでも入れたらtrue。
  static bool _takeSoftEdge(
    Uint8List mask,
    Uint8List rgba,
    int w,
    int h,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    final taken = <int>[];
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final p = y * w + x;
        if (mask[p] != 0) continue;
        for (var d = 0; d < 4; d++) {
          final dx = d == 0 ? -1 : (d == 1 ? 1 : 0);
          final dy = d == 2 ? -1 : (d == 3 ? 1 : 0);
          final ix = x + dx, iy = y + dy; // inside neighbour
          final ox = x - dx, oy = y - dy; // outside neighbour, across p
          if (ix < 0 || ix >= w || iy < 0 || iy >= h) continue;
          if (ox < 0 || ox >= w || oy < 0 || oy >= h) continue;
          final i = iy * w + ix, o = oy * w + ox;
          if (mask[i] == 0 || mask[o] != 0) continue;
          if (_between(rgba, i * 4, p * 4, o * 4)) {
            taken.add(p);
            break;
          }
        }
      }
    }
    for (final p in taken) {
      mask[p] = 1;
    }
    return taken.isNotEmpty;
  }

  /// [p]の色が[i]と[o]の色を結ぶ線の上（両端の近くを除く）にあるか。
  static bool _between(Uint8List c, int i, int p, int o) {
    var span = 0.0, along = 0.0;
    for (var k = 0; k < 4; k++) {
      final d = (c[o + k] - c[i + k]).toDouble();
      span += d * d;
      along += (c[p + k] - c[i + k]) * d;
    }
    // 内と外がほとんど同じ色なら、縁ではない。
    if (span < 24 * 24) return false;
    final t = along / span;
    if (t <= 0.02 || t >= 0.98) return false;
    var off = 0.0;
    for (var k = 0; k < 4; k++) {
      final e = c[p + k] - (c[i + k] + t * (c[o + k] - c[i + k]));
      off += e * e;
    }
    return off <= 16 * 16;
  }

  bool _colorMatch(
    int r,
    int g,
    int b,
    int a,
    int tr,
    int tg,
    int tb,
    int ta,
    double tolerance,
  ) {
    return (r - tr).abs() <= tolerance &&
        (g - tg).abs() <= tolerance &&
        (b - tb).abs() <= tolerance &&
        (a - ta).abs() <= tolerance;
  }
}
