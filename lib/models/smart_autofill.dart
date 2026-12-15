/// Saved instructions for 「まとめて塗り分け」 (smart autofill).
///
/// Only the person's instructions are stored: which layers are the line art,
/// which parts take part, and the short seed / divider strokes placed on a
/// few anchor frames. The region decision itself is derived data and is
/// recomputed from the current line art every run, so redrawing a frame and
/// running again follows the new drawing. Coordinates are fractions of the
/// canvas (0..1), so a canvas-size change keeps the strokes in place.
class SmartAutofillGuide {
  const SmartAutofillGuide({
    this.version = 1,
    this.referenceLayerIds = const [],
    this.partIds = const [],
    this.anchors = const [],
  });

  final int version;

  /// Layers whose combined drawing forms the boundaries. Empty means the
  /// default choice (autofill line-art layers, or the visible normal layers
  /// when there are none).
  final List<String> referenceLayerIds;

  /// Parts taking part, in front-to-back order. Label 0 in the engine is
  /// always the background; these are labels 1..n.
  final List<String> partIds;

  /// Anchor frames carrying seed strokes. Several may exist; a run starts
  /// from the nearest anchor of each scene and carries the decision frame by
  /// frame, so a correction anchor repairs its neighbourhood.
  final List<SmartAutofillAnchor> anchors;

  SmartAutofillAnchor? anchorAt(String sceneId, int frameIndex) {
    for (final anchor in anchors) {
      if (anchor.sceneId == sceneId && anchor.frameIndex == frameIndex) {
        return anchor;
      }
    }
    return null;
  }

  /// The anchor nearest to ([sceneId], [frameIndex]) in the same scene.
  SmartAutofillAnchor? nearestAnchor(String sceneId, int frameIndex) {
    SmartAutofillAnchor? best;
    var bestDistance = 1 << 30;
    for (final anchor in anchors) {
      if (anchor.sceneId != sceneId) continue;
      final distance = (anchor.frameIndex - frameIndex).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = anchor;
      }
    }
    return best;
  }

  SmartAutofillGuide copyWith({
    List<String>? referenceLayerIds,
    List<String>? partIds,
    List<SmartAutofillAnchor>? anchors,
  }) => SmartAutofillGuide(
    version: version,
    referenceLayerIds: referenceLayerIds ?? this.referenceLayerIds,
    partIds: partIds ?? this.partIds,
    anchors: anchors ?? this.anchors,
  );

  /// This guide with [anchor] replacing any anchor on the same frame.
  SmartAutofillGuide withAnchor(SmartAutofillAnchor anchor) => copyWith(
    anchors:
        [
          for (final other in anchors)
            if (other.sceneId != anchor.sceneId ||
                other.frameIndex != anchor.frameIndex)
              other,
          anchor,
        ]..sort((a, b) {
          final byScene = a.sceneId.compareTo(b.sceneId);
          return byScene != 0 ? byScene : a.frameIndex.compareTo(b.frameIndex);
        }),
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    if (referenceLayerIds.isNotEmpty) 'referenceLayerIds': referenceLayerIds,
    'partIds': partIds,
    'anchors': [for (final anchor in anchors) anchor.toJson()],
  };

  /// Reads a saved guide. Anything malformed yields null (the work itself
  /// still opens; only the smart-autofill instructions are dropped), and
  /// counts are capped so a damaged or hostile file cannot make a run
  /// allocate without bound.
  static SmartAutofillGuide? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final partIds = _stringList(json['partIds'], max: 64);
    if (partIds == null || partIds.isEmpty) return null;
    final anchorsJson = json['anchors'];
    if (anchorsJson is! List || anchorsJson.length > 512) return null;
    final anchors = <SmartAutofillAnchor>[];
    for (final entry in anchorsJson) {
      final anchor = SmartAutofillAnchor.fromJson(entry);
      if (anchor != null) anchors.add(anchor);
    }
    if (anchors.isEmpty) return null;
    return SmartAutofillGuide(
      version: switch (json['version']) {
        final num v when v.isFinite => v.toInt().clamp(1, 1 << 20),
        _ => 1,
      },
      referenceLayerIds:
          _stringList(json['referenceLayerIds'], max: 64) ?? const [],
      partIds: partIds,
      anchors: anchors,
    );
  }

  static List<String>? _stringList(Object? json, {required int max}) {
    if (json == null) return null;
    if (json is! List || json.length > max) return null;
    final result = <String>[];
    for (final entry in json) {
      if (entry is! String || entry.isEmpty || entry.length > 256) return null;
      if (!result.contains(entry)) result.add(entry);
    }
    return result;
  }
}

/// Seed and divider strokes placed on one frame.
class SmartAutofillAnchor {
  const SmartAutofillAnchor({
    required this.sceneId,
    required this.frameIndex,
    this.strokes = const [],
  });

  final String sceneId;
  final int frameIndex;
  final List<SmartAutofillStroke> strokes;

  Map<String, dynamic> toJson() => {
    'sceneId': sceneId,
    'frameIndex': frameIndex,
    'strokes': [for (final stroke in strokes) stroke.toJson()],
  };

  static SmartAutofillAnchor? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final sceneId = json['sceneId'];
    final frameIndex = json['frameIndex'];
    final strokesJson = json['strokes'];
    if (sceneId is! String || sceneId.isEmpty || sceneId.length > 256) {
      return null;
    }
    if (frameIndex is! num || !frameIndex.isFinite || frameIndex < 0) {
      return null;
    }
    if (strokesJson is! List || strokesJson.length > 1024) return null;
    final strokes = <SmartAutofillStroke>[];
    for (final entry in strokesJson) {
      final stroke = SmartAutofillStroke.fromJson(entry);
      if (stroke != null) strokes.add(stroke);
    }
    if (strokes.isEmpty) return null;
    return SmartAutofillAnchor(
      sceneId: sceneId,
      frameIndex: frameIndex.toInt(),
      strokes: strokes,
    );
  }
}

/// One short stroke. [partId] null is a divider: an invisible boundary used
/// only for the decision, never drawn into the picture. The empty string is
/// the background. Anything else is a part id from the guide.
class SmartAutofillStroke {
  const SmartAutofillStroke({
    required this.partId,
    required this.points,
    this.radius = 0.006,
  });

  static const String backgroundPartId = '';

  final String? partId;

  /// Flat x,y pairs as fractions of the canvas size.
  final List<double> points;

  /// Stroke half-width as a fraction of the canvas long edge.
  final double radius;

  bool get isDivider => partId == null;
  bool get isBackground => partId == backgroundPartId;

  Map<String, dynamic> toJson() => {
    'partId': partId,
    'radius': radius,
    'points': [for (final p in points) double.parse(p.toStringAsFixed(5))],
  };

  static SmartAutofillStroke? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final partId = json['partId'];
    if (partId != null && (partId is! String || partId.length > 256)) {
      return null;
    }
    final pointsJson = json['points'];
    if (pointsJson is! List ||
        pointsJson.length < 2 ||
        pointsJson.length > 4096 ||
        pointsJson.length.isOdd) {
      return null;
    }
    final points = <double>[];
    for (final entry in pointsJson) {
      if (entry is! num || !entry.isFinite) return null;
      points.add(entry.toDouble().clamp(-0.25, 1.25));
    }
    final radius = switch (json['radius']) {
      final num r when r.isFinite => r.toDouble().clamp(0.001, 0.05),
      _ => 0.006,
    };
    return SmartAutofillStroke(
      partId: partId as String?,
      points: points,
      radius: radius,
    );
  }
}
