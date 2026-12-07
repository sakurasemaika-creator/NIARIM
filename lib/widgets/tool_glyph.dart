import 'package:flutter/widgets.dart';

/// One of the tool marks of [ToolGlyphs]: a glyph of the bundled
/// `NiarimToolGlyphs` font (`assets/fonts/NiarimToolGlyphs.otf`, three glyphs
/// of Font Awesome Free 7 Solid, made by `tool/build_tool_glyphs_font.py`).
/// Draw it with [ToolGlyph], not with [Icon]: the marks are wider than tall,
/// and [Icon] would clip them to a square.
@immutable
final class ToolGlyphData {
  const ToolGlyphData(this.data);

  final IconData data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ToolGlyphData && other.data == data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'ToolGlyphData(data: $data)';
}

/// The eraser, bucket fill and shape marks of the toolbar (Material Icons has
/// no fitting glyph for them).
abstract final class ToolGlyphs {
  static const String fontFamily = 'NiarimToolGlyphs';

  static const ToolGlyphData eraser = ToolGlyphData(
    IconData(0xf12d, fontFamily: fontFamily),
  );
  static const ToolGlyphData fillDrip = ToolGlyphData(
    IconData(0xf576, fontFamily: fontFamily),
  );
  static const ToolGlyphData shapes = ToolGlyphData(
    IconData(0xf61f, fontFamily: fontFamily),
  );
}

/// A [ToolGlyphData] mark, laid out at its own width (the font's advance)
/// and [size] tall, the way Font Awesome's `FaIcon` drew these marks.
class ToolGlyph extends Icon {
  const ToolGlyph(
    ToolGlyphData? glyph, {
    super.key,
    super.size,
    super.color,
    super.shadows,
    super.semanticLabel,
    super.textDirection,
    super.applyTextScaling,
    super.blendMode,
  }) : _glyph = glyph,
       super(null);

  final ToolGlyphData? _glyph;

  @override
  IconData? get icon => _glyph?.data;

  @override
  Widget build(BuildContext context) {
    assert(this.textDirection != null || debugCheckHasDirectionality(context));
    final textDirection = this.textDirection ?? Directionality.of(context);
    final iconTheme = IconTheme.of(context);
    final applyTextScaling =
        this.applyTextScaling ?? iconTheme.applyTextScaling ?? false;
    final tentativeIconSize = size ?? iconTheme.size ?? kDefaultFontSize;
    final iconSize = applyTextScaling
        ? MediaQuery.textScalerOf(context).scale(tentativeIconSize)
        : tentativeIconSize;
    final iconFill = fill ?? iconTheme.fill;
    final iconWeight = weight ?? iconTheme.weight;
    final iconGrade = grade ?? iconTheme.grade;
    final iconOpticalSize = opticalSize ?? iconTheme.opticalSize;
    final iconShadows = shadows ?? iconTheme.shadows;

    final icon = _glyph?.data;
    if (icon == null) {
      return Semantics(
        label: semanticLabel,
        child: SizedBox(width: iconSize, height: iconSize),
      );
    }

    final iconOpacity = iconTheme.opacity ?? 1.0;
    Color? iconColor = color ?? iconTheme.color!;
    Paint? foreground;
    if (iconOpacity != 1.0) {
      iconColor = iconColor.withValues(alpha: iconColor.a * iconOpacity);
    }
    if (blendMode != null) {
      foreground = Paint()
        ..blendMode = blendMode!
        ..color = iconColor;
      // Cannot provide both a color and a foreground.
      iconColor = null;
    }

    final fontStyle = TextStyle(
      fontVariations: <FontVariation>[
        if (iconFill != null) FontVariation('FILL', iconFill),
        if (iconWeight != null) FontVariation('wght', iconWeight),
        if (iconGrade != null) FontVariation('GRAD', iconGrade),
        if (iconOpticalSize != null) FontVariation('opsz', iconOpticalSize),
      ],
      inherit: false,
      color: iconColor,
      fontSize: iconSize,
      fontFamily: icon.fontFamily,
      fontWeight: fontWeight,
      package: icon.fontPackage,
      fontFamilyFallback: icon.fontFamilyFallback,
      shadows: iconShadows,
      // The glyph's body is vertically centred within the size × size box.
      height: 1.0,
      leadingDistribution: TextLeadingDistribution.even,
      foreground: foreground,
    );

    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: RichText(
          overflow: TextOverflow.visible, // Never clip.
          textDirection: textDirection,
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: fontStyle,
          ),
        ),
      ),
    );
  }
}
