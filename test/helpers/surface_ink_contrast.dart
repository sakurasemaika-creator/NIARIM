import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/screens/canvas/widgets/canvas_icon_button.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/color_contrast.dart';
import 'package:niarim/widgets/frame_preview_background.dart';

/// Custom themes whose body text colour differs from the menu text colour
/// (DISC193〜199). Each surface has its own text colour: the paper (panel
/// background) takes the body text, the menu background (cards, sheets,
/// dialogs, menus, fields) takes the menu text. A word or icon drawn with the
/// other surface's colour is unreadable in these themes, because each text
/// colour is the same as the other surface.
const darkMenuTheme = AppThemePreset(
  id: ThemeService.customCurrentId,
  name: 'Dark menu, light paper',
  // The colours used on both surfaces are mid tones, readable on either
  // (|Lc| 40–50): only the two text colours tell the surfaces apart.
  accentColor: Color(0xFF3A9BBA),
  accentTextColor: Color(0xFF3A9BBA),
  textColor: Color(0xFF20242A),
  buttonTextColor: Color(0xFFFFFFFF),
  menuTextColor: Color(0xFFEDEFF2),
  selectionTextColor: Color(0xFFFFFFFF),
  panelBgColor: Color(0xFFF4F1EA),
  menuBgColor: Color(0xFF262B33),
  selectionColor: Color(0xFF2F6F5E),
  updateMarkColor: Color(0xFFD0802A),
);

const lightMenuTheme = AppThemePreset(
  id: ThemeService.customCurrentId,
  name: 'Light menu, dark paper',
  // The colours used on both surfaces are mid tones, readable on either
  // (|Lc| 40–50): only the two text colours tell the surfaces apart.
  accentColor: Color(0xFF3A9BBA),
  accentTextColor: Color(0xFF3A9BBA),
  textColor: Color(0xFFEDEFF2),
  buttonTextColor: Color(0xFFFFFFFF),
  menuTextColor: Color(0xFF20242A),
  selectionTextColor: Color(0xFFFFFFFF),
  panelBgColor: Color(0xFF1E2228),
  menuBgColor: Color(0xFFF1EEE6),
  selectionColor: Color(0xFF2F6F5E),
  updateMarkColor: Color(0xFFD0802A),
);

/// Words and icons on screen whose colour is nearly the same as the surface
/// under them (APCA |Lc| under [minimum]). The surface is the nearest painted
/// ancestor (Material, ColoredBox, DecoratedBox, Ink), blended down to an
/// opaque colour. A word of the other surface's text colour on these themes
/// measures about |Lc| 0–10; the right colour about 90–100.
///
/// Not measured: words on [ignoreBackgrounds] (the selection colour of a
/// selected row, checked on its own by selected_row_ink_test), and the
/// canvas's floating buttons ([CanvasIconButton]), which draw over the
/// picture and carry their own outline for contrast. With [onlyBackgrounds],
/// only the words on those colours are measured.
List<String> surfaceInkProblems(
  WidgetTester tester, {
  double minimum = 30,
  Finder? within,
  Set<Color> ignoreBackgrounds = const {},
  Set<Color>? onlyBackgrounds,
}) {
  final out = <String>{};
  final screen =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final finder = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  for (final e in finder.evaluate()) {
    final p = e.renderObject;
    if (p is! RenderParagraph ||
        !p.attached ||
        !p.hasSize ||
        p.size.isEmpty ||
        !_painted(p)) {
      continue;
    }
    final rect = p.localToGlobal(Offset.zero) & p.size;
    if (!rect.overlaps(screen)) continue;
    // Hidden by a scrollable's viewport.
    var visible = true;
    e.visitAncestorElements((a) {
      if (a is StatefulElement && a.state is ScrollableState) {
        final box = a.renderObject;
        if (box is RenderBox && box.hasSize) {
          final view = box.localToGlobal(Offset.zero) & box.size;
          if (!view.overlaps(rect)) visible = false;
        }
      }
      return visible;
    });
    if (!visible) continue;
    final plain = p.text
        .toPlainText(includeSemanticsLabels: false)
        .replaceAll(RegExp('[⁠​­]'), '');
    if (plain.trim().isEmpty) continue;
    var floating = false;
    e.visitAncestorElements((a) {
      if (a.widget is CanvasIconButton) floating = true;
      return !floating;
    });
    if (floating) continue;
    final behind = _backgroundBehind(e);
    if (behind == null) continue;
    final (:background, :opacity) = behind;
    if (ignoreBackgrounds.any((c) => c.toARGB32() == background.toARGB32())) {
      continue;
    }
    if (onlyBackgrounds != null &&
        !onlyBackgrounds.any((c) => c.toARGB32() == background.toARGB32())) {
      continue;
    }
    final colours = <Color>{};
    void visit(InlineSpan span, Color? inherited) {
      final colour = span.style?.color ?? inherited;
      if (span is TextSpan) {
        final text = (span.text ?? '').replaceAll(RegExp('[⁠​­]'), '');
        if (text.trim().isNotEmpty && colour != null) colours.add(colour);
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, colour);
        }
      }
    }

    visit(p.text, null);
    for (final colour in colours) {
      // Disabled and hint text is drawn thin on purpose: it is measured at
      // full strength (the colour it is made from must still be the right
      // one for the surface).
      final ink = colour.withValues(alpha: 1);
      final drawn = Color.alphaBlend(
        ink.withValues(alpha: opacity),
        background,
      );
      final lc = apcaContrast(drawn, background).abs();
      if (lc < minimum) {
        final glyph = (p.text.style?.fontFamily ?? '').contains(
          'MaterialIcons',
        );
        out.add(
          '${glyph ? 'icon U+${plain.runes.first.toRadixString(16)}' : '"$plain"'} '
          '${_hex(ink)} on ${_hex(background)} (Lc ${lc.toStringAsFixed(0)}) '
          'in ${_place(e)}',
        );
      }
    }
  }
  return out.toList()..sort();
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

bool _painted(RenderObject ro) {
  RenderObject? node = ro;
  while (node != null) {
    if (node is RenderOffstage && node.offstage) return false;
    if (node is RenderOpacity && node.opacity == 0) return false;
    if (node is RenderAnimatedOpacity && node.opacity.value == 0) return false;
    if (node is RenderSliverOpacity && node.opacity == 0) return false;
    node = node.parent;
  }
  return true;
}

({Color background, double opacity})? _backgroundBehind(Element element) {
  final fills = <Color>[];
  var opacity = 1.0;
  var decorative = false;
  var below = element;
  element.visitAncestorElements((a) {
    final w = a.widget;
    final path = below;
    below = a;
    if (w is FramePreviewBackground) {
      decorative = true;
      return false;
    }
    if (fills.isEmpty) {
      if (w is Opacity) opacity *= w.opacity;
      if (w is FadeTransition) opacity *= w.opacity.value;
    }
    // A picture or a gradient under the word (a thumbnail, the start
    // screen's buttons): its colour is not one of the theme's surfaces.
    if (_paintsPicture(a, path)) {
      decorative = true;
      return false;
    }
    final fill = _fillOf(a);
    if (fill != null && fill.a > 0) {
      fills.add(fill);
      if (fill.a >= 1) return false;
    }
    return true;
  });
  if (decorative || fills.isEmpty) return null;
  var background = fills.last.a >= 1
      ? fills.last
      : Color.alphaBlend(fills.last, const Color(0xFF000000));
  for (final fill in fills.reversed.skip(1)) {
    background = Color.alphaBlend(fill, background);
  }
  return (background: background, opacity: opacity);
}

bool _paintsPicture(Element element, Element path) {
  final w = element.widget;
  bool pictured(Decoration? d) => switch (d) {
    BoxDecoration(:final gradient, :final image) =>
      gradient != null || image != null,
    ShapeDecoration(:final gradient, :final image) =>
      gradient != null || image != null,
    _ => false,
  };
  if (w is DecoratedBox) return pictured(w.decoration);
  if (w is Ink) return pictured(w.decoration);
  if (w is Stack) {
    // A word laid over a picture (an image or a painting) in the same stack.
    var picture = false;
    element.visitChildren((child) {
      if (!identical(child, path) && _holdsPicture(child, 6)) picture = true;
    });
    return picture;
  }
  return false;
}

bool _holdsPicture(Element element, int depth) {
  final w = element.widget;
  if (w is RawImage || w is CustomPaint) return true;
  if (depth == 0) return false;
  var found = false;
  element.visitChildren((child) {
    if (!found) found = _holdsPicture(child, depth - 1);
  });
  return found;
}

Color? _fillOf(Element element) {
  final w = element.widget;
  Color? ofDecoration(Decoration? d) => switch (d) {
    BoxDecoration(:final color, gradient: null, image: null) => color,
    ShapeDecoration(:final color, gradient: null, image: null) => color,
    _ => null,
  };
  return switch (w) {
    Material(type: MaterialType.transparency) => null,
    Material(:final color?) => color,
    Material(type: MaterialType.card) => Theme.of(element).cardColor,
    Material(type: MaterialType.canvas) => Theme.of(element).canvasColor,
    ColoredBox(:final color) => color,
    DecoratedBox(:final decoration, position: DecorationPosition.background) =>
      ofDecoration(decoration),
    Ink(:final decoration) => ofDecoration(decoration),
    DecoratedSliver(:final decoration) => ofDecoration(decoration),
    // A filled field paints its own fill (the menu background) under its
    // label, hint and text.
    InputDecorator(:final decoration)
        when decoration.filled ??
            Theme.of(element).inputDecorationTheme.filled =>
      decoration.fillColor ?? Theme.of(element).inputDecorationTheme.fillColor,
    _ => null,
  };
}

/// Widgets declared in the app (lib/), to name where a word is drawn.
final Set<String> _appWidgets = () {
  final names = <String>{};
  final declaration = RegExp(
    r'^(?:abstract |final |base |sealed )*class (\w+)',
    multiLine: true,
  );
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    for (final m in declaration.allMatches(file.readAsStringSync())) {
      names.add(m.group(1)!);
    }
  }
  return names;
}();

String _place(Element element) {
  final app = <String>[];
  final framework = <String>[];
  element.visitAncestorElements((a) {
    final type = a.widget.runtimeType.toString();
    final name = type.split('<').first;
    if (_appWidgets.contains(name)) {
      if (app.isEmpty || app.last != name) app.add(name);
    } else if (framework.length < 2 &&
        app.isEmpty &&
        !name.startsWith('_') &&
        !const {
          'Padding',
          'Builder',
          'KeyedSubtree',
          'Semantics',
          'MediaQuery',
          'DefaultTextStyle',
          'RichText',
          'Text',
          'Icon',
          'IconTheme',
          'Center',
          'Align',
          'SizedBox',
          'ConstrainedBox',
          'Expanded',
          'Flexible',
          'Row',
          'Column',
          'Container',
          'ExcludeSemantics',
          'DefaultSelectionStyle',
          'InheritedCupertinoTheme',
          'CupertinoTheme',
          'Theme',
          'AnimatedTheme',
          'Stack',
          'Positioned',
          'Listener',
          'MouseRegion',
          'Focus',
          'GestureDetector',
          'RawGestureDetector',
          'Tooltip',
          'RawTooltip',
          'OverlayPortal',
          'IconButtonTheme',
        }.contains(name)) {
      framework.add(name);
    }
    return app.length < 3;
  });
  return [...framework, ...app].join(' ← ');
}
