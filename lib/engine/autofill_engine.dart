import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import '../models/autofill_gradient.dart';
import '../models/autofill_preset.dart';
import 'open_stroke_join.dart';
import 'perceptual_color_mixer.dart';
import 'premultiplied.dart';

enum AutofillMode { smartUpdate, repaint, colorUpdate }

enum AutofillCheckMode { normal, partSeparation, silhouette }

/// 確認モードは自動塗りの保存色とは独立した表示用色を返す。
/// partSeparation はパーツ番号ごとに色相を十分離した高彩度色、
/// silhouette は全パーツ共通の低明度・無彩色を使う。
int autofillCheckColor(AutofillCheckMode mode, int partIndex) {
  switch (mode) {
    case AutofillCheckMode.normal:
      throw ArgumentError('normal mode does not override the part color');
    case AutofillCheckMode.silhouette:
      return 0xFF3D3D3D;
    case AutofillCheckMode.partSeparation:
      // 黄金角で色相を散らし、隣接パーツが似た色になりにくくする。
      final hue = (partIndex * 137.50776405003785) % 360.0;
      final h = hue / 60.0;
      final x = 1.0 - ((h % 2.0) - 1.0).abs();
      double r = 0, g = 0, b = 0;
      if (h < 1) {
        r = 1;
        g = x;
      } else if (h < 2) {
        r = x;
        g = 1;
      } else if (h < 3) {
        g = 1;
        b = x;
      } else if (h < 4) {
        g = x;
        b = 1;
      } else if (h < 5) {
        r = x;
        b = 1;
      } else {
        r = 1;
        b = x;
      }
      // saturation=0.88, value=0.95 相当。黒背景でも白背景でも判別しやすい。
      const saturation = 0.88;
      const value = 0.95;
      int channel(double v) =>
          (((1 - saturation) + saturation * v) * value * 255).round().clamp(
            0,
            255,
          );
      return 0xFF000000 | (channel(r) << 16) | (channel(g) << 8) | channel(b);
  }
}

/// 元RGBAのalpha/形状を一切変えず、確認用RGBだけを差し替える。
/// productionの自動塗りタイルへ書き戻さず表示用bufferにだけ使う前提。
Uint8List applyAutofillCheckColor(Uint8List source, int argb) {
  final out = Uint8List.fromList(source);
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  for (var i = 0; i + 3 < out.length; i += 4) {
    if (out[i + 3] == 0) continue;
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
  }
  return out;
}

/// 自動塗りの本処理（AutofillEngine.execute）をcompute()経由のバックグラウンド
/// isolateで実行するためのトップレベル関数。キャンバス全体を走査する
/// フラッドフィルは自動塗りの中で最も重い処理でありながら、従来はメイン
/// スレッド（UIスレッド）で同期実行していたため、実行中は画面が固まって
/// 見える不具合があった。lasso_fill_engine.dart等、他の重い処理と同じ設計。
///
/// 塗りができたときは、線画を線画色設定の色にした結果
/// （[AutofillEngine.recolorLineartIfNeeded]、既にその色ならnull）も同じ
/// isolateで求めて返す（線画のバッファを別のisolateへもう一度渡さずに済む）。
({Uint8List fill, Uint8List? lines})? runAutofillExecuteInIsolate(
  ({
    AutofillMode mode,
    Uint8List? lineartData,
    Uint8List? existingData,
    int width,
    int height,
    AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth,
    int toneHeight,
  })
  args,
) {
  final engine = AutofillEngine();
  final fill = engine.execute(
    mode: args.mode,
    lineartData: args.lineartData,
    existingData: args.existingData,
    width: args.width,
    height: args.height,
    part: args.part,
    toneTexture: args.toneTexture,
    toneWidth: args.toneWidth,
    toneHeight: args.toneHeight,
  );
  if (fill == null) return null;
  final lineartData = args.lineartData;
  return (
    fill: fill,
    lines: lineartData == null
        ? null
        : engine.recolorLineartIfNeeded(
            lineartData: lineartData,
            width: args.width,
            height: args.height,
            part: args.part,
          ),
  );
}

/// AutofillEngine.colorUpdateをcompute()経由で実行するためのトップレベル関数。
Uint8List runAutofillColorUpdateInIsolate(
  ({
    Uint8List existingData,
    int width,
    int height,
    AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth,
    int toneHeight,
  })
  args,
) {
  return AutofillEngine().colorUpdate(
    existingData: args.existingData,
    width: args.width,
    height: args.height,
    part: args.part,
    toneTexture: args.toneTexture,
    toneWidth: args.toneWidth,
    toneHeight: args.toneHeight,
  );
}

class AutofillEngine {
  /// Gradient colour pairs already prepared for paint-like mixing. A fill
  /// samples the same pair at every pixel, so each pair's mixing path is
  /// built once and reused (see [_lerpColor]).
  final Map<int, AnalogPaintMixer> _gradientMixers = {};

  /// 塗りなおし：形状を破棄して領域再判定→塗りなおす
  /// [toneTexture]が指定され[part].useTone==trueの場合は、単色/グラデーションの
  /// 代わりにトーンパターンで塗る（バケツトーンエンジンと
  /// 同じループ配置方式）。
  Uint8List repaint({
    required Uint8List lineartData,
    required int width,
    required int height,
    required AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    final result = Uint8List(width * height * 4);
    final regionMask = _floodFillRegion(
      lineartData,
      result,
      width,
      height,
      part,
      toneTexture: toneTexture,
      toneWidth: toneWidth,
      toneHeight: toneHeight,
    );
    if (part.outlineEnabled) {
      // 縁取りは塗り範囲そのもの（regionMask、線画で囲まれた領域全体）の
      // 外周のみを対象にする。トーンONの場合resultのアルファはトーン柄で
      // 穴だらけになるため、resultの透明部分をそのまま縁取り対象にすると
      // トーンの穴1つ1つにも縁取りが付いてしまう。regionMask（トーンの
      // 影響を受けない、線画で区切られた領域そのもの）を使うことで、
      // 塗り範囲の本当の外周（線画に接する部分）だけに縁取りを描く。
      _addOutlineRing(
        result,
        regionMask,
        width,
        height,
        color: part.outlineColor,
        widthPx: part.outlineWidth,
      );
    }
    return result;
  }

  /// Paints [mask] (one alpha byte per pixel) with [part]'s colour,
  /// gradient, tone and outline, the same rendering [repaint] gives a
  /// flood-filled region. Auto-fill decides the shape from all
  /// the line-art layers combined and paints it through here.
  Uint8List paintMask({
    required Uint8List mask,
    required int width,
    required int height,
    required AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    final result = Uint8List(width * height * 4);
    final gradient = part.gradient;
    final position = gradient == null
        ? null
        : _gradientPosition(gradient, width, height, (i) => mask[i] != 0);
    final useTone = part.useTone && toneTexture != null;
    final solidColor = 0xFF000000 | (part.color & 0xFFFFFF);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = y * width + x;
        final alpha = mask[pixel];
        if (alpha == 0) continue;
        if (useTone) {
          final toneIdx = ((y % toneHeight) * toneWidth + (x % toneWidth)) * 4;
          if (toneTexture[toneIdx + 3] == 0) continue;
        }
        final argb = gradient != null
            ? _sampleGradient(
                gradient.colors,
                gradient.stops,
                position!(x, y),
                gradient.feather,
              )
            : solidColor;
        final i = pixel * 4;
        result[i] = premultipliedChannel((argb >> 16) & 0xFF, alpha);
        result[i + 1] = premultipliedChannel((argb >> 8) & 0xFF, alpha);
        result[i + 2] = premultipliedChannel(argb & 0xFF, alpha);
        result[i + 3] = alpha;
      }
    }
    if (part.outlineEnabled) {
      _addOutlineRing(
        result,
        [for (final value in mask) value != 0],
        width,
        height,
        color: part.outlineColor,
        widthPx: part.outlineWidth,
      );
    }
    return result;
  }

  /// 差分更新：現在の自動塗り用線画から最新形状を作り直しつつ、
  /// 新旧形状が重なる部分では既存のRGBAをそのまま保持する。
  ///
  /// これにより、線画変更で増えた領域だけは最新のパーツ設定で補完し、
  /// 既にユーザーが手で色・質感を調整した領域は可能な限り壊さない。
  /// 線画から外れた領域は削除されるため、形状のsource of truthは
  /// autoFillLineartのまま維持される。
  Uint8List smartUpdate({
    required Uint8List lineartData,
    required Uint8List existingData,
    required int width,
    required int height,
    required AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    final refreshed = repaint(
      lineartData: lineartData,
      width: width,
      height: height,
      part: part,
      toneTexture: toneTexture,
      toneWidth: toneWidth,
      toneHeight: toneHeight,
    );
    final length = math.min(refreshed.length, existingData.length);
    for (int i = 0; i + 3 < length; i += 4) {
      // 最新線画側で透明になった場所は消す。新旧とも不透明な場所だけ、
      // ユーザーが既存自動塗りへ加えた色調整を保持する。
      if (refreshed[i + 3] != 0 && existingData[i + 3] != 0) {
        refreshed[i] = existingData[i];
        refreshed[i + 1] = existingData[i + 1];
        refreshed[i + 2] = existingData[i + 2];
        refreshed[i + 3] = existingData[i + 3];
      }
    }
    return refreshed;
  }

  /// 色更新：形状維持・不透明度ロックして最新色で塗りつぶす
  Uint8List colorUpdate({
    required Uint8List existingData,
    required int width,
    required int height,
    required AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    final result = Uint8List.fromList(existingData);
    final gradient = part.gradient;
    final position = gradient == null
        ? null
        : _gradientPosition(
            gradient,
            width,
            height,
            (i) => existingData[i * 4 + 3] != 0,
          );
    final useTone = part.useTone && toneTexture != null;
    // 縁取りが有効な場合、既存の不透明範囲（塗り本体＋縁取りリング）の
    // うち「既存データの時点で境界（線画側の外周）に近いピクセル」を
    // 縁取り色として塗り直す。形状（不透明範囲）自体は色更新の定義どおり
    // 一切広げない（縁取りが太くなる変更は「塗りなおし」でのみ反映される）。
    // repaint()側（_addOutlineRing）と異なり、色更新は塗り直し前の
    // Uint8List（トーンの穴あき込みの見た目）しか持たないため、トーンと
    // 縁取りを併用しているパーツでは、トーンの穴の縁にも縁取り色が
    // わずかににじむ近似計算になる（正確な結果が欲しい場合は
    // 「塗りなおし」を使う。repaint()は線画で区切られた領域そのもの
    // ＝トーンの影響を受けないregionMaskを使うため常に正確）。
    final outlineRadius = part.outlineEnabled
        ? part.outlineWidth.round().clamp(1, 100)
        : 0;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        if (result[i + 3] == 0) continue;
        if (useTone) {
          final tx = x % toneWidth;
          final ty = y % toneHeight;
          final toneIdx = (ty * toneWidth + tx) * 4;
          if (toneTexture[toneIdx + 3] == 0) {
            result.fillRange(i, i + 4, 0);
            continue;
          }
        }
        final isOutlinePixel =
            outlineRadius > 0 &&
            _isNearEdge(existingData, width, height, x, y, outlineRadius);
        final argb = isOutlinePixel
            ? part.outlineColor
            : gradient != null
            ? _sampleGradient(
                gradient.colors,
                gradient.stops,
                position!(x, y),
                gradient.feather,
              )
            : part.color;
        final a = result[i + 3];
        result[i] = premultipliedChannel((argb >> 16) & 0xFF, a);
        result[i + 1] = premultipliedChannel((argb >> 8) & 0xFF, a);
        result[i + 2] = premultipliedChannel(argb & 0xFF, a);
      }
    }
    return result;
  }

  /// [regionMask]（線画で区切られた塗り範囲そのもの。トーンの穴あきの
  /// 影響を受けない）の外周から[widthPx]px以内の、塗り範囲の外側の
  /// ピクセルへ[color]を描画し、指定色・指定太さの縁取りリングを重ねる
  /// （[data]の元々の不透明ピクセルは変更しない）。[regionMask]を使う
  /// ことで、トーン柄の穴1つ1つに縁取りが付いてしまうのを防いでいる。
  void _addOutlineRing(
    Uint8List data,
    List<bool> regionMask,
    int width,
    int height, {
    required int color,
    required double widthPx,
  }) {
    final radius = widthPx.round().clamp(1, 100);
    final ca = (color >> 24) & 0xFF;
    final cr = (color >> 16) & 0xFF;
    final cg = (color >> 8) & 0xFF;
    final cb = color & 0xFF;
    final r2 = radius * radius;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final i = y * width + x;
        if (regionMask[i]) continue; // 塗り範囲そのものは保持（トーンの穴を含む）
        bool hit = false;
        for (int dy = -radius; dy <= radius && !hit; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= height) continue;
          final dxMax2 = r2 - dy * dy;
          if (dxMax2 < 0) continue;
          final dxMax = math.sqrt(dxMax2).floor();
          final rowBase = ny * width;
          for (int dx = -dxMax; dx <= dxMax; dx++) {
            final nx = x + dx;
            if (nx < 0 || nx >= width) continue;
            if (regionMask[rowBase + nx]) {
              hit = true;
              break;
            }
          }
        }
        if (hit) {
          final idx = i * 4;
          data[idx] = premultipliedChannel(cr, ca);
          data[idx + 1] = premultipliedChannel(cg, ca);
          data[idx + 2] = premultipliedChannel(cb, ca);
          data[idx + 3] = ca;
        }
      }
    }
  }

  /// (x, y)の不透明ピクセルが、[radius]px以内に透明ピクセル（または画面外）を
  /// 持つか＝塗り範囲の外周付近（縁取りリングとして塗るべき範囲）かどうかを
  /// 判定する（[_addOutlineRing]の外側への拡張＝膨張と対になる、内側からの
  /// 侵食判定）。
  bool _isNearEdge(
    Uint8List data,
    int width,
    int height,
    int x,
    int y,
    int radius,
  ) {
    final r2 = radius * radius;
    for (int dy = -radius; dy <= radius; dy++) {
      final ny = y + dy;
      if (ny < 0 || ny >= height) return true;
      final dxMax2 = r2 - dy * dy;
      if (dxMax2 < 0) continue;
      final dxMax = math.sqrt(dxMax2).floor();
      final rowBase = ny * width;
      for (int dx = -dxMax; dx <= dxMax; dx++) {
        final nx = x + dx;
        if (nx < 0 || nx >= width) return true;
        if (data[(rowBase + nx) * 4 + 3] == 0) return true;
      }
    }
    return false;
  }

  /// 4パターン処理の統合エントリポイント
  Uint8List? execute({
    required AutofillMode mode,
    required Uint8List? lineartData,
    required Uint8List? existingData,
    required int width,
    required int height,
    required AutofillPart part,
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    if (lineartData == null && existingData == null) return null;
    if (existingData == null) {
      return repaint(
        lineartData: lineartData!,
        width: width,
        height: height,
        part: part,
        toneTexture: toneTexture,
        toneWidth: toneWidth,
        toneHeight: toneHeight,
      );
    }
    return switch (mode) {
      AutofillMode.smartUpdate =>
        lineartData != null
            ? smartUpdate(
                lineartData: lineartData,
                existingData: existingData,
                width: width,
                height: height,
                part: part,
                toneTexture: toneTexture,
                toneWidth: toneWidth,
                toneHeight: toneHeight,
              )
            : colorUpdate(
                existingData: existingData,
                width: width,
                height: height,
                part: part,
                toneTexture: toneTexture,
                toneWidth: toneWidth,
                toneHeight: toneHeight,
              ),
      AutofillMode.repaint =>
        lineartData != null
            ? repaint(
                lineartData: lineartData,
                width: width,
                height: height,
                part: part,
                toneTexture: toneTexture,
                toneWidth: toneWidth,
                toneHeight: toneHeight,
              )
            : Uint8List(width * height * 4),
      AutofillMode.colorUpdate => colorUpdate(
        existingData: existingData,
        width: width,
        height: height,
        part: part,
        toneTexture: toneTexture,
        toneWidth: toneWidth,
        toneHeight: toneHeight,
      ),
    };
  }

  /// [recolorLineart]と同じだが、線画が既に線画色設定の色なら（書き戻す
  /// ものが無いので）nullを返す。既定の黒の指定色でも、前に別の色へ
  /// 塗り替えた線画は黒へ戻す必要があるので、設定ではなく線画の画素で決める。
  /// 線の色がレイヤー全体で1色に決まるとき（指定色、グラデーションでない
  /// 「塗り色と同じ」・色トレス）は、線の画素を確かめるだけで済ませる
  /// （違う画素が見つかったらそこで塗り替えへ移る）。
  Uint8List? recolorLineartIfNeeded({
    required Uint8List lineartData,
    required int width,
    required int height,
    required AutofillPart part,
  }) {
    final color = _uniformLineColor(part);
    if (color != null && _linesHaveColor(lineartData, color)) return null;
    return recolorLineart(
      lineartData: lineartData,
      width: width,
      height: height,
      part: part,
    );
  }

  /// [recolorLineart]が全ての線の画素に付ける1つの色。グラデーションに
  /// 合わせて画素ごとに色が変わるときはnull。
  int? _uniformLineColor(AutofillPart part) {
    switch (part.lineColorMode) {
      case AutofillLineColorMode.specified:
        return part.lineColor;
      case AutofillLineColorMode.sameAsFill:
        return part.gradient == null ? part.color : null;
      case AutofillLineColorMode.traceAdjust:
        return part.gradient == null
            ? _traceAdjustColor(
                part.color,
                part.traceHue,
                part.traceSaturation,
                part.traceLightness,
              )
            : null;
    }
  }

  /// 不透明度が0でない全ての画素が、[argb]のRGBをその画素の不透明度で
  /// 乗算した値になっているか（＝[recolorLineart]で何も変わらないか）。
  static bool _linesHaveColor(Uint8List lineartData, int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    // 不透明度ごとの乗算済みの値（4バイトずつ、RGBの3つを使う）。
    final expected = Uint8List(256 * 4);
    for (var a = 1; a < 256; a++) {
      expected[a * 4] = premultipliedChannel(r, a);
      expected[a * 4 + 1] = premultipliedChannel(g, a);
      expected[a * 4 + 2] = premultipliedChannel(b, a);
    }
    for (var i = 3; i < lineartData.length; i += 4) {
      final a = lineartData[i];
      if (a == 0) continue;
      final e = a * 4;
      if (lineartData[i - 3] != expected[e] ||
          lineartData[i - 2] != expected[e + 1] ||
          lineartData[i - 1] != expected[e + 2]) {
        return false;
      }
    }
    return true;
  }

  /// 線画色設定を適用した線画レイヤーのRGBAバッファを返す。
  /// アルファ値（線の形状）はそのまま維持し、不透明ピクセルのRGBのみ差し替える。
  /// 不透明度は「塗り色の不透明度は100%固定」と同じ理由でレイヤー不透明度側
  /// （AutofillPart.lineOpacityをLayer.opacityへ反映）で管理するため、ここでは
  /// アルファを変更しない。
  Uint8List recolorLineart({
    required Uint8List lineartData,
    required int width,
    required int height,
    required AutofillPart part,
  }) {
    final result = Uint8List.fromList(lineartData);
    final gradient = part.gradient;
    final position =
        gradient == null ||
            part.lineColorMode == AutofillLineColorMode.specified
        ? null
        : _gradientPosition(
            gradient,
            width,
            height,
            (i) => lineartData[i * 4 + 3] != 0,
          );
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final idx = (y * width + x) * 4;
        if (result[idx + 3] == 0) continue;
        final int argb;
        switch (part.lineColorMode) {
          case AutofillLineColorMode.specified:
            argb = part.lineColor;
          case AutofillLineColorMode.sameAsFill:
            argb = gradient != null
                ? _sampleGradient(
                    gradient.colors,
                    gradient.stops,
                    position!(x, y),
                    gradient.feather,
                  )
                : part.color;
          case AutofillLineColorMode.traceAdjust:
            final baseArgb = gradient != null
                ? _sampleGradient(
                    gradient.colors,
                    gradient.stops,
                    position!(x, y),
                    gradient.feather,
                  )
                : part.color;
            argb = _traceAdjustColor(
              baseArgb,
              part.traceHue,
              part.traceSaturation,
              part.traceLightness,
            );
        }
        // Layer pixels are premultiplied: the new colour takes the line's
        // own coverage, so anti-aliased edges stay the same colour.
        final a = result[idx + 3];
        result[idx] = premultipliedChannel((argb >> 16) & 0xFF, a);
        result[idx + 1] = premultipliedChannel((argb >> 8) & 0xFF, a);
        result[idx + 2] = premultipliedChannel(argb & 0xFF, a);
      }
    }
    return result;
  }

  /// 線画で区切られた塗り範囲（トーンの穴あきの影響を受けない、領域全体の
  /// 形状マスク）を返す。縁取りリングの外周判定（[_addOutlineRing]）に使う。
  List<bool> _floodFillRegion(
    Uint8List lineartData,
    Uint8List outputData,
    int width,
    int height,
    AutofillPart part, {
    Uint8List? toneTexture,
    int toneWidth = 64,
    int toneHeight = 64,
  }) {
    final gradient = part.gradient;
    final solidColor = 0xFF000000 | (part.color & 0xFFFFFF);
    final useTone = part.useTone && toneTexture != null;

    final visited = List<bool>.filled(width * height, false);
    // How opaque a line pixel must be to stop the fill (the part's gap
    // setting).
    final lineLimit = part.lineAlphaLimit;
    // The joins across the lines' open ends (when the part asks for them):
    // walls for the fill, like the lines.
    Uint8List? joins;
    if (part.joinOpenStrokes) {
      final lines = Uint8List(width * height);
      for (var i = 0; i < lines.length; i++) {
        if (lineartData[i * 4 + 3] > lineLimit) lines[i] = 1;
      }
      joins = openStrokeJoins(lines, width, height);
    }

    bool isLineart(int x, int y) {
      final idx = (y * width + x) * 4;
      return lineartData[idx + 3] > lineLimit ||
          (joins != null && joins[y * width + x] != 0);
    }

    void fill(int startX, int startY) {
      if (isLineart(startX, startY)) return;
      final queue = Queue<(int, int)>()..add((startX, startY));
      visited[startY * width + startX] = true;
      while (queue.isNotEmpty) {
        final (cx, cy) = queue.removeFirst();
        for (final (nx, ny) in [
          (cx - 1, cy),
          (cx + 1, cy),
          (cx, cy - 1),
          (cx, cy + 1),
        ]) {
          if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
          final ni = ny * width + nx;
          if (visited[ni] || isLineart(nx, ny)) continue;
          visited[ni] = true;
          queue.add((nx, ny));
        }
      }
    }

    final outside = List<bool>.filled(width * height, false);
    final outerQueue = Queue<(int, int)>();
    for (int x = 0; x < width; x++) {
      if (!isLineart(x, 0)) {
        outside[x] = true;
        outerQueue.add((x, 0));
      }
      if (!isLineart(x, height - 1)) {
        outside[(height - 1) * width + x] = true;
        outerQueue.add((x, height - 1));
      }
    }
    for (int y = 1; y < height - 1; y++) {
      if (!isLineart(0, y)) {
        outside[y * width] = true;
        outerQueue.add((0, y));
      }
      if (!isLineart(width - 1, y)) {
        outside[y * width + width - 1] = true;
        outerQueue.add((width - 1, y));
      }
    }
    while (outerQueue.isNotEmpty) {
      final (cx, cy) = outerQueue.removeFirst();
      for (final (nx, ny) in [
        (cx - 1, cy),
        (cx + 1, cy),
        (cx, cy - 1),
        (cx, cy + 1),
      ]) {
        if (nx < 0 || nx >= width || ny < 0 || ny >= height) continue;
        final ni = ny * width + nx;
        if (outside[ni] || isLineart(nx, ny)) continue;
        outside[ni] = true;
        outerQueue.add((nx, ny));
      }
    }

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final i = y * width + x;
        if (!outside[i] && !isLineart(x, y) && !visited[i]) {
          fill(x, y);
        }
      }
    }
    if (joins != null) {
      // Where a join closes a gap there is no line over the fill: paint the
      // join's own pixels too.
      for (final p in joinPixelsReached(
        joins,
        width,
        height,
        (i) => visited[i],
      )) {
        visited[p] = true;
      }
    }
    final position = gradient == null
        ? null
        : _gradientPosition(gradient, width, height, (i) => visited[i]);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        if (!visited[index]) continue;
        final coverage = useTone
            ? toneTexture[((y % toneHeight) * toneWidth + x % toneWidth) * 4 +
                  3]
            : 255;
        if (coverage == 0) continue;
        final argb = gradient == null
            ? solidColor
            : _sampleGradient(
                gradient.colors,
                gradient.stops,
                position!(x, y),
                gradient.feather,
              );
        final a = premultipliedChannel((argb >> 24) & 0xFF, coverage);
        final i = index * 4;
        outputData[i] = premultipliedChannel((argb >> 16) & 0xFF, a);
        outputData[i + 1] = premultipliedChannel((argb >> 8) & 0xFF, a);
        outputData[i + 2] = premultipliedChannel(argb & 0xFF, a);
        outputData[i + 3] = a;
      }
    }
    return visited;
  }

  // ─── グラデーション（塗り色設定・グラデーション） ─────────────

  /// Map the part's occupied pixel bounds onto the gradient stops.
  double Function(int, int) _gradientPosition(
    AutofillGradient gradient,
    int width,
    int height,
    bool Function(int) contains,
  ) {
    var left = width, top = height, right = -1, bottom = -1;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!contains(y * width + x)) continue;
        left = math.min(x, left);
        right = math.max(x, right);
        top = math.min(y, top);
        bottom = math.max(y, bottom);
      }
    }
    final spanX = right - left;
    final spanY = bottom - top;
    if (spanX < 0 || spanY < 0) return (_, _) => 0.5;
    if (gradient.type == AutofillGradientType.linear) {
      final angle = gradient.angle * math.pi / 180;
      final dx = math.cos(angle);
      final dy = math.sin(angle);
      final half = (spanX * dx.abs() + spanY * dy.abs()) / 2;
      final cx = (left + right) / 2;
      final cy = (top + bottom) / 2;
      if (half < 1e-9) return (_, _) => 0.5;
      return (x, y) =>
          (0.5 + ((x - cx) * dx + (y - cy) * dy) / (2 * half)).clamp(0.0, 1.0);
    }
    final cx = left + spanX * gradient.centerX;
    final cy = top + spanY * gradient.centerY;
    final dx = math.max((cx - left).abs(), (cx - right).abs());
    final dy = math.max((cy - top).abs(), (cy - bottom).abs());
    final radius = math.sqrt(dx * dx + dy * dy);
    final reversed = gradient.type == AutofillGradientType.radialOutCenter;
    return (x, y) {
      final distX = x - cx;
      final distY = y - cy;
      final t = radius == 0
          ? 0.0
          : (math.sqrt(distX * distX + distY * distY) / radius).clamp(0.0, 1.0);
      return reversed ? 1 - t : t;
    };
  }

  /// [feather]（0.0〜1.0）：1.0なら隣接する2色の境界（stops[i]〜stops[i+1]）
  /// の全区間を使い、隣の色の端（stops[i+1]）まで完全に混ざり切る滑らかな
  /// ブレンドにする。値を下げるほど境界の中央付近だけで急に切り替わる帯状
  /// 表示に近づき、0では中間色を持たない完全な帯（ハードエッジ）になる。
  int _sampleGradient(
    List<int> colors,
    List<double> stops,
    double t, [
    double feather = 1.0,
  ]) {
    if (colors.isEmpty) return 0xFF000000;
    if (colors.length == 1) return colors.first;
    if (t <= stops.first) return colors.first;
    if (t >= stops.last) return colors.last;
    for (int i = 0; i < stops.length - 1; i++) {
      if (t >= stops[i] && t <= stops[i + 1]) {
        final s0 = stops[i], s1 = stops[i + 1];
        final clampedFeather = feather.clamp(0.0, 1.0);
        // 100%（最大）は素直に区間全体を使った線形補間そのものにする
        // （帯計算の丸め等による誤差の余地をなくし、確実に端まで混ざり切る
        // ようにするため）。
        if (clampedFeather >= 0.999) {
          final range = s1 - s0;
          final localT = range > 0 ? (t - s0) / range : 0.0;
          return _lerpColor(colors[i], colors[i + 1], localT);
        }
        final mid = (s0 + s1) / 2;
        final halfBand = (s1 - s0) / 2 * clampedFeather;
        if (halfBand <= 1e-6) {
          return t < mid ? colors[i] : colors[i + 1];
        }
        final localT = ((t - mid) / (2 * halfBand) + 0.5).clamp(0.0, 1.0);
        return _lerpColor(colors[i], colors[i + 1], localT);
      }
    }
    return colors.last;
  }

  /// グラデーションの2色を、油彩風・水彩風混色と同じ絵の具風の
  /// 混ざり方（[AnalogPaintMixer]）で混ぜる。青から黄色へは灰色に
  /// 濁らず緑を通る。アルファ（色ごとの不透明度）は従来どおり
  /// 直線補間し、両端（t=0／1）は指定色そのままになる。
  int _lerpColor(int a, int b, double t) {
    final aa = (a >> 24) & 0xFF;
    final ba = (b >> 24) & 0xFF;
    final alpha = (aa + (ba - aa) * t).round().clamp(0, 255);
    final aRgb = a & 0xFFFFFF;
    final bRgb = b & 0xFFFFFF;
    if (t <= 0 || aRgb == bRgb) return (alpha << 24) | aRgb;
    if (t >= 1) return (alpha << 24) | bRgb;
    final key = (aRgb << 24) | bRgb;
    var mixer = _gradientMixers[key];
    if (mixer == null) {
      if (_gradientMixers.length >= 64) _gradientMixers.clear();
      mixer = _gradientMixers[key] = AnalogPaintMixer(selected: bRgb);
    }
    // belowWeight は「元の色 a の割合」なので、a→b の進行度 t の逆。
    return (alpha << 24) | mixer.mix(aRgb, 1 - t);
  }

  // ─── 色トレス・線画馴染ませ（線画色設定） ─────────────────────
  // 塗り色のHSLへ色相・彩度・明度のオフセットを適用し、線画を塗り色に
  // 馴染ませた色へ変換する（色相・彩度・明度いずれも塗り色からのオフセット
  // として加算する）。

  int _traceAdjustColor(
    int argb,
    double hueOffset,
    double saturationOffset,
    double lightnessOffset,
  ) {
    final r = ((argb >> 16) & 0xFF) / 255.0;
    final g = ((argb >> 8) & 0xFF) / 255.0;
    final b = (argb & 0xFF) / 255.0;
    final (h, s, l) = _rgbToHsl(r, g, b);
    final newH = (h + hueOffset) % 360;
    final newS = (s + saturationOffset / 100.0).clamp(0.0, 1.0);
    final newL = (l + lightnessOffset / 100.0).clamp(0.0, 1.0);
    final (nr, ng, nb) = _hslToRgb(newH < 0 ? newH + 360 : newH, newS, newL);
    return 0xFF000000 |
        ((nr * 255).round().clamp(0, 255) << 16) |
        ((ng * 255).round().clamp(0, 255) << 8) |
        (nb * 255).round().clamp(0, 255);
  }

  (double, double, double) _rgbToHsl(double r, double g, double b) {
    final maxV = math.max(r, math.max(g, b));
    final minV = math.min(r, math.min(g, b));
    final l = (maxV + minV) / 2;
    if (maxV == minV) return (0, 0, l);
    final d = maxV - minV;
    final s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV);
    double h;
    if (maxV == r) {
      h = ((g - b) / d) % 6;
    } else if (maxV == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h *= 60;
    if (h < 0) h += 360;
    return (h, s, l);
  }

  (double, double, double) _hslToRgb(double h, double s, double l) {
    if (s == 0) return (l, l, l);
    final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    final p = 2 * l - q;
    final hk = h / 360;
    double hue2rgb(double t) {
      if (t < 0) t += 1;
      if (t > 1) t -= 1;
      if (t < 1 / 6) return p + (q - p) * 6 * t;
      if (t < 1 / 2) return q;
      if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
      return p;
    }

    return (hue2rgb(hk + 1 / 3), hue2rgb(hk), hue2rgb(hk - 1 / 3));
  }
}
