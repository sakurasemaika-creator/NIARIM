import 'dart:convert';

final _invalid = RegExp(
  r'[\\/:*?"<>|\x00-\x1f\x7f-\x9f\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]',
);
final _edgeDotsAndSpaces = RegExp(r'^[ .]+|[ .]+$');
final _reserved = RegExp(
  r'^(con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])([ .]|$)',
  caseSensitive: false,
);

/// A file-name stem (no extension) that can be written on every platform
/// NIARIM runs on, made from a user-chosen [name].
///
/// Names have no length limit in the app, and a received file can carry
/// any name at all, so writing `$name.niashare` (and the brush / tone /
/// stamp / theme equivalents) failed outright for a long name (the
/// 255-byte file-name limit), a Windows reserved name (`CON.niashare`
/// cannot be created on Windows even with an extension), a name of only
/// dots or spaces, and control or bidi-override characters. The name
/// inside the file is untouched; only the file's own name is made
/// portable. [fallback] is used when nothing usable remains.
String portableFileStem(String name, {required String fallback}) {
  var stem = name.replaceAll(_invalid, '_').replaceAll(_edgeDotsAndSpaces, '');
  // Cap by bytes, not characters, without splitting a character: the
  // extension and any numbering suffix still have to fit in 255 bytes.
  final buffer = StringBuffer();
  var byteCount = 0;
  for (final rune in stem.runes) {
    final character = String.fromCharCode(rune);
    final count = utf8.encode(character).length;
    if (byteCount + count > 120) break;
    buffer.write(character);
    byteCount += count;
  }
  stem = buffer.toString().replaceAll(_edgeDotsAndSpaces, '');
  if (stem.isEmpty) return fallback;
  return _reserved.hasMatch(stem) ? '_$stem' : stem;
}
