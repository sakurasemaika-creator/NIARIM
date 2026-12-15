import 'dart:convert';

import 'autofill_gradient.dart';
import 'layer.dart' show LayerBlendMode;

class AutofillPreset {
  final String id;
  final String name;
  final bool nameCustomized;
  final String? thumbnailPath;

  /// Background-transparent reference line art used only while setting up
  /// this preset: tapping it places each part (see
  /// [AutofillPart.referenceX]). A path on this device only, like
  /// [thumbnailPath]; never shared.
  final String? referenceImagePath;
  final List<AutofillPart> parts;
  final bool isFavorite;

  const AutofillPreset({
    required this.id,
    required this.name,
    this.nameCustomized = false,
    this.thumbnailPath,
    this.referenceImagePath,
    this.parts = const [],
    this.isFavorite = false,
  });

  // thumbnailPathはsentinelパターンで明示的にnullへクリアできるようにする
  // （単純な`?? this.thumbnailPath`だとnullを渡してもクリアできないため。
  // サムネイル画像削除機能で必要）。
  AutofillPreset copyWith({
    String? id,
    String? name,
    bool? nameCustomized,
    Object? thumbnailPath = _sentinel,
    Object? referenceImagePath = _sentinel,
    List<AutofillPart>? parts,
    bool? isFavorite,
  }) {
    return AutofillPreset(
      id: id ?? this.id,
      name: name ?? this.name,
      nameCustomized:
          nameCustomized ??
          (this.nameCustomized || (name != null && name != this.name)),
      thumbnailPath: thumbnailPath == _sentinel
          ? this.thumbnailPath
          : thumbnailPath as String?,
      referenceImagePath: referenceImagePath == _sentinel
          ? this.referenceImagePath
          : referenceImagePath as String?,
      parts: parts ?? this.parts,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  /// Copies a preset as a new item. A layer resolves its part by ID alone.
  AutofillPreset copyWithNewId({
    required String id,
    String? name,
    bool? isFavorite,
  }) => copyWith(
    id: id,
    name: name,
    isFavorite: isFavorite,
    parts: [
      for (var i = 0; i < parts.length; i++)
        parts[i].copyWith(id: '${id}_part_$i'),
    ],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (nameCustomized) 'nameCustomized': true,
    'thumbnailPath': thumbnailPath,
    if (referenceImagePath != null) 'referenceImagePath': referenceImagePath,
    'parts': parts.map((p) => p.toJson()).toList(),
    'isFavorite': isFavorite,
  };

  /// ほかの人へ渡すファイル（.niashare・.niafill）に入れる形。IDと名前と
  /// すべてのパーツを入れ、この端末の画像の場所とお気に入りは入れない。
  Map<String, dynamic> toSharedJson() => copyWith(
    thumbnailPath: null,
    referenceImagePath: null,
    isFavorite: false,
    parts: [
      for (final part in parts)
        part.copyWith(
          isFavorite: false,
          referenceX: null,
          referenceY: null,
          referenceAreaRatio: null,
          referenceParentId: null,
        ),
    ],
  ).toJson();

  /// [other]が同じ名前と同じパーツ（パーツのIDも）を持つか。お気に入りと
  /// サムネイルの画像は比べない（どちらも各端末の整理）。
  bool sameSharedContent(AutofillPreset other) =>
      jsonEncode(toSharedJson()..remove('id')) ==
      jsonEncode(other.toSharedJson()..remove('id'));

  /// 受け取った[received]の中身を、この設定がそのまま持っているか：名前などの
  /// 設定そのものの項目が同じで、[received]のパーツを同じIDで同じ中身・同じ
  /// 順に持つ。[received]に無いこの設定だけのパーツは比べない（上書きしても
  /// 消さずに残すので、比べると同じファイルを受け取り直すたびに違って見える）。
  /// お気に入りとサムネイルの画像も比べない。
  bool holdsSharedContentOf(AutofillPreset received) {
    Map<String, dynamic> head(AutofillPreset preset) => preset.toSharedJson()
      ..remove('id')
      ..remove('parts');
    if (jsonEncode(head(this)) != jsonEncode(head(received))) return false;
    final ids = {for (final part in received.parts) part.id};
    String body(Iterable<AutofillPart> parts) => jsonEncode([
      for (final part in parts)
        part
            .copyWith(
              isFavorite: false,
              referenceX: null,
              referenceY: null,
              referenceAreaRatio: null,
              referenceParentId: null,
            )
            .toJson(),
    ]);
    return body(parts.where((part) => ids.contains(part.id))) ==
        body(received.parts);
  }

  factory AutofillPreset.fromJson(Map<String, dynamic> j) => AutofillPreset(
    id: j['id'] as String,
    name: j['name'] as String,
    nameCustomized: j['nameCustomized'] == true,
    thumbnailPath: j['thumbnailPath'] as String?,
    referenceImagePath: j['referenceImagePath'] as String?,
    parts: (j['parts'] as List<dynamic>? ?? const [])
        .map((e) => AutofillPart.fromJson(e as Map<String, dynamic>))
        .toList(),
    isFavorite: j['isFavorite'] as bool? ?? false,
  );
}

/// 線画色の決定方法。
enum AutofillLineColorMode {
  specified, // 指定色
  sameAsFill, // 塗り色と同じ
  traceAdjust, // 色トレス・線画馴染ませ（元の線画色をHSLシフトして塗り色に馴染ませる）
}

class AutofillPart {
  final String id;
  final String name;
  final bool nameCustomized;
  // ARGB int値（例: 0xFFFF0000 = 赤）。gradientが設定されている場合は
  // グラデーションが優先され、colorは使用されない。
  final int color;
  final AutofillGradient? gradient;

  // レイヤー不透明度（自動塗りプリセットで設定する不透明度はレイヤー
  // 不透明度として反映する。塗り色の不透明度は100%固定）。
  final int opacity; // 0〜100
  // ブレンドモード（自動塗りレイヤー・対応する自動塗り用線画レイヤーの
  // 両方へ反映する）。
  final LayerBlendMode blendMode;

  // トーン設定（ONにするとトーン一覧が表示され、選択したトーンを
  // 現在色で描画する。バケツトーンエンジンを使用）。
  final bool useTone;
  final String? toneId;

  // 線画色設定。
  final AutofillLineColorMode lineColorMode;
  final int lineColor; // lineColorMode==specified で使用
  final int lineOpacity; // 0〜100（線画レイヤー不透明度）
  // 色トレス・線画馴染ませ用スライダー（デフォルト値）。
  // 色相・明度と同じく、彩度も「塗り色そのものからのオフセット」として
  // 扱う（0＝塗り色と同じ彩度）。3項目とも塗り色からのオフセットとして
  // 統一されており、挙動が揃っている。
  final double traceHue; // -180〜180、既定 -10
  final double traceSaturation; // -100〜100、既定 +60（塗り色からのオフセット）
  final double traceLightness; // -100〜100、既定 -50

  // 指定色で縁取り：塗り範囲の一番外側（線画に接する部分）へ、指定色・
  // 指定太さのラインを重ねる。フィルターの縁取り（FilterDef.outlineColor/
  // outlineWidth）と同じARGB32・px単位の考え方を踏襲する。
  final bool outlineEnabled;
  final int outlineColor; // ARGB32
  final double outlineWidth; // px、既定6

  /// How far under the line art's soft edge the fill reaches (0〜100,
  /// default 50): a line pixel stops the fill when its opacity is above
  /// [lineAlphaLimit]. Higher values fill further under the edge, so the
  /// gap between the line and the fill (which shows with an outline, or a
  /// line in the fill's colour) gets narrower.
  final double lineGapFill;

  /// Whether the fill joins the lines left open (a stroke whose start and
  /// end do not meet, or that stops just short of another line) before it
  /// finds the areas to fill. Off by default, which fills as before. The
  /// joins are only used to find the areas; the line art is not changed.
  final bool joinOpenStrokes;

  final bool isFavorite;

  /// Where this part was tapped on the preset's reference line art, as
  /// fractions (0..1) of that image. Null when not placed. The position is
  /// the setup-time seed: it says which part sits where relative to the
  /// others, and the reference preview paints the enclosed area there in
  /// [color]. Device-local setup data, excluded from shared files.
  final double? referenceX;
  final double? referenceY;

  /// This part's share (0..1) of the painted reference object, measured
  /// from the reference preview. Only a weak clue when position alone
  /// cannot decide an unseeded area; it never overrides clear adjacency,
  /// because a part (a shadow, say) changes size between scenes.
  /// Device-local setup data, excluded from shared files.
  final double? referenceAreaRatio;

  /// The part that encloses this part on the reference line art (an eye
  /// inside the face, a pupil inside the eye), measured from the
  /// reference preview. Nesting is position evidence: an unseeded area
  /// enclosed by that part belongs to this part rather than to more of
  /// the enclosing part. Null when this part is not nested inside
  /// another. Device-local setup data, excluded from shared files.
  final String? referenceParentId;

  const AutofillPart({
    required this.id,
    required this.name,
    this.nameCustomized = false,
    required this.color,
    this.gradient,
    this.opacity = 100,
    this.blendMode = LayerBlendMode.normal,
    this.useTone = false,
    this.toneId,
    this.lineColorMode = AutofillLineColorMode.specified,
    this.lineColor = 0xFF000000,
    this.lineOpacity = 100,
    this.traceHue = -10,
    this.traceSaturation = 60,
    this.traceLightness = -50,
    this.outlineEnabled = false,
    this.outlineColor = 0xFF000000,
    this.outlineWidth = 6,
    this.lineGapFill = 50,
    this.joinOpenStrokes = false,
    this.isFavorite = false,
    this.referenceX,
    this.referenceY,
    this.referenceAreaRatio,
    this.referenceParentId,
  });

  /// The opacity above which a line-art pixel stops the fill: 128 at the
  /// default, 1 at 0 (any trace of line stops it) and 254 at 100 (only a
  /// fully opaque line does).
  int get lineAlphaLimit =>
      (1 + lineGapFill.clamp(0.0, 100.0) / 100 * 253).round();

  AutofillPart copyWith({
    String? id,
    String? name,
    bool? nameCustomized,
    int? color,
    Object? gradient = _sentinel,
    int? opacity,
    LayerBlendMode? blendMode,
    bool? useTone,
    Object? toneId = _sentinel,
    AutofillLineColorMode? lineColorMode,
    int? lineColor,
    int? lineOpacity,
    double? traceHue,
    double? traceSaturation,
    double? traceLightness,
    bool? outlineEnabled,
    int? outlineColor,
    double? outlineWidth,
    double? lineGapFill,
    bool? joinOpenStrokes,
    bool? isFavorite,
    Object? referenceX = _sentinel,
    Object? referenceY = _sentinel,
    Object? referenceAreaRatio = _sentinel,
    Object? referenceParentId = _sentinel,
  }) {
    return AutofillPart(
      id: id ?? this.id,
      name: name ?? this.name,
      nameCustomized:
          nameCustomized ??
          (this.nameCustomized || (name != null && name != this.name)),
      color: color ?? this.color,
      gradient: identical(gradient, _sentinel)
          ? this.gradient
          : gradient as AutofillGradient?,
      opacity: opacity ?? this.opacity,
      blendMode: blendMode ?? this.blendMode,
      useTone: useTone ?? this.useTone,
      toneId: identical(toneId, _sentinel) ? this.toneId : toneId as String?,
      lineColorMode: lineColorMode ?? this.lineColorMode,
      lineColor: lineColor ?? this.lineColor,
      lineOpacity: lineOpacity ?? this.lineOpacity,
      traceHue: traceHue ?? this.traceHue,
      traceSaturation: traceSaturation ?? this.traceSaturation,
      traceLightness: traceLightness ?? this.traceLightness,
      outlineEnabled: outlineEnabled ?? this.outlineEnabled,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      lineGapFill: lineGapFill ?? this.lineGapFill,
      joinOpenStrokes: joinOpenStrokes ?? this.joinOpenStrokes,
      isFavorite: isFavorite ?? this.isFavorite,
      referenceX: identical(referenceX, _sentinel)
          ? this.referenceX
          : (referenceX as num?)?.toDouble().clamp(0.0, 1.0),
      referenceY: identical(referenceY, _sentinel)
          ? this.referenceY
          : (referenceY as num?)?.toDouble().clamp(0.0, 1.0),
      referenceAreaRatio: identical(referenceAreaRatio, _sentinel)
          ? this.referenceAreaRatio
          : (referenceAreaRatio as num?)?.toDouble().clamp(0.0, 1.0),
      referenceParentId: identical(referenceParentId, _sentinel)
          ? this.referenceParentId
          : referenceParentId as String?,
    );
  }

  /// ✓設定完了マーク判定用。未設定項目が1つでもある場合は保存不可、
  /// すべて設定完了になると保存可能。トーンONなのにトーン未選択の場合のみ
  /// 未設定として扱う（色は常にデフォルト値を持つため必ず設定済みとみなす）。
  bool get isConfigured => !useTone || toneId != null;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (nameCustomized) 'nameCustomized': true,
    'color': color,
    'gradient': gradient?.toJson(),
    'opacity': opacity,
    'blendMode': blendMode.name,
    'useTone': useTone,
    'toneId': toneId,
    'lineColorMode': lineColorMode.name,
    'lineColor': lineColor,
    'lineOpacity': lineOpacity,
    'traceHue': traceHue,
    'traceSaturation': traceSaturation,
    'traceLightness': traceLightness,
    'outlineEnabled': outlineEnabled,
    'outlineColor': outlineColor,
    'outlineWidth': outlineWidth,
    'lineGapFill': lineGapFill,
    if (joinOpenStrokes) 'joinOpenStrokes': true,
    'isFavorite': isFavorite,
    if (referenceX != null) 'referenceX': referenceX,
    if (referenceY != null) 'referenceY': referenceY,
    if (referenceAreaRatio != null) 'referenceAreaRatio': referenceAreaRatio,
    if (referenceParentId != null) 'referenceParentId': referenceParentId,
  };

  factory AutofillPart.fromJson(Map<String, dynamic> j) => AutofillPart(
    id: j['id'] as String,
    name: j['name'] as String,
    nameCustomized: j['nameCustomized'] == true,
    color: j['color'] as int,
    gradient: j['gradient'] == null
        ? null
        : AutofillGradient.fromJson(j['gradient'] as Map<String, dynamic>),
    opacity: j['opacity'] as int? ?? 100,
    blendMode: LayerBlendMode.values.firstWhere(
      (e) => e.name == j['blendMode'],
      orElse: () => LayerBlendMode.normal,
    ),
    useTone: j['useTone'] as bool? ?? false,
    toneId: j['toneId'] as String?,
    lineColorMode: AutofillLineColorMode.values.firstWhere(
      (e) => e.name == j['lineColorMode'],
      orElse: () => AutofillLineColorMode.specified,
    ),
    lineColor: j['lineColor'] as int? ?? 0xFF000000,
    lineOpacity: j['lineOpacity'] as int? ?? 100,
    traceHue: (j['traceHue'] as num?)?.toDouble() ?? -10,
    traceSaturation: (j['traceSaturation'] as num?)?.toDouble() ?? 60,
    traceLightness: (j['traceLightness'] as num?)?.toDouble() ?? -50,
    outlineEnabled: j['outlineEnabled'] as bool? ?? false,
    outlineColor: j['outlineColor'] as int? ?? 0xFF000000,
    outlineWidth: (j['outlineWidth'] as num?)?.toDouble() ?? 6,
    lineGapFill: (j['lineGapFill'] as num?)?.toDouble() ?? 50,
    joinOpenStrokes: j['joinOpenStrokes'] == true,
    isFavorite: j['isFavorite'] as bool? ?? false,
    referenceX: (j['referenceX'] as num?)?.toDouble().clamp(0.0, 1.0),
    referenceY: (j['referenceY'] as num?)?.toDouble().clamp(0.0, 1.0),
    referenceAreaRatio: (j['referenceAreaRatio'] as num?)?.toDouble().clamp(
      0.0,
      1.0,
    ),
    referenceParentId: j['referenceParentId'] as String?,
  );
}

const Object _sentinel = Object();
