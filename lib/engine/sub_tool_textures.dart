import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/stamp.dart';
import '../models/tone.dart';
import 'procedural_texture.dart';

/// The textures the tone and stamp strokes are drawn with, kept so that a
/// stroke with the same tone or stamp starts drawing the moment the pointer
/// is down (making a texture is asynchronous).
///
/// A texture is kept for the very [Tone] or [Stamp] object it was made for:
/// a changed tone or stamp is a new object and gets its texture made again.
class SubToolTextures {
  ({Tone tone, int size, Uint8List texture})? _tone;
  final List<_StampTexture> _stamps = [];

  /// How many stamp textures are kept (the latest ones).
  static const int _keptStamps = 4;

  /// The texture of [tone] at [size] when it is at hand.
  Uint8List? readyTone(Tone tone, int size) {
    // A pattern drawn from its name is made at once.
    if (tone.texturePath == null) {
      return generateBuiltInToneTexture(tone, size: size);
    }
    final kept = _tone;
    if (kept != null && identical(kept.tone, tone) && kept.size == size) {
      return kept.texture;
    }
    return null;
  }

  Future<Uint8List> loadTone(Tone tone, int size) async {
    await ensureToneTextureLoaded(tone, size: size);
    final texture = generateBuiltInToneTexture(tone, size: size);
    _tone = (tone: tone, size: size, texture: texture);
    return texture;
  }

  /// The texture of [stamp] ([texSize] a side, drawn [renderedSize] wide in
  /// [color]) when it is at hand.
  Uint8List? readyStamp(
    Stamp stamp,
    int texSize,
    double renderedSize,
    ui.Color color,
  ) {
    for (final kept in _stamps) {
      if (kept.matches(stamp, texSize, renderedSize, color)) {
        return kept.texture;
      }
    }
    return null;
  }

  Future<Uint8List> loadStamp(
    Stamp stamp,
    int texSize,
    double renderedSize,
    ui.Color color,
  ) async {
    final texture = await generateBuiltInStampTexture(
      stamp,
      size: texSize,
      renderedSize: renderedSize,
      color: color,
    );
    _stamps.removeWhere(
      (kept) => kept.matches(stamp, texSize, renderedSize, color),
    );
    _stamps.insert(
      0,
      _StampTexture(stamp, texSize, renderedSize, color, texture),
    );
    if (_stamps.length > _keptStamps) _stamps.removeLast();
    return texture;
  }
}

class _StampTexture {
  _StampTexture(
    this.stamp,
    this.texSize,
    this.renderedSize,
    this.color,
    this.texture,
  );

  final Stamp stamp;
  final int texSize;
  final double renderedSize;
  final ui.Color color;
  final Uint8List texture;

  /// Whether this texture is the one [generateBuiltInStampTexture] makes for
  /// these (only a flat-filled stamp is drawn in the colour at its size).
  bool matches(Stamp other, int size, double drawn, ui.Color colour) =>
      identical(stamp, other) &&
      texSize == size &&
      (!other.flatFill || (renderedSize == drawn && color == colour));
}
