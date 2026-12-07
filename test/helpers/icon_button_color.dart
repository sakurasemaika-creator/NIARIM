import 'package:flutter/material.dart';
import 'package:niarim/widgets/resize_corner_glyph.dart';

/// The colour an [IconButton]'s icon is drawn in: a Material [Icon] or the
/// resize corner glyph (the floating preview and the focus window).
Color? iconButtonColor(IconButton button) => switch (button.icon) {
  final Icon icon => icon.color,
  final ResizeCornerGlyph glyph => glyph.color,
  _ => null,
};
