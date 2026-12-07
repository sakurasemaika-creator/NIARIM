import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// 見出しの書体（くらむぼん）の文が2行以上に折れたとき、上の行の字と下の
/// 行の字が重なっている所。
///
/// くらむぼんの1行の高さ（ascender 880・descender 120）は1em ちょうどで、
/// アクセントの付いた字（è 917・É 1091・Ó 1113）と下に伸びる字（g −256・
/// ç −278）はその外へ出る。行の高さを指定しない文は行と行が1em で並び、
/// 仏語の「Changer / l’arrière-plan」の è が上の行の g に重なった
/// （2026-12-06）。字ごとの上下の端（[_kuramubonInk]、元の書体の字形から
/// 測った値）と、画面で並んだ字の左右の位置で、上下の行の字の形が重なるか、
/// [clearanceEm]より近いかを見る。
List<String> headingInkCollisions(
  WidgetTester tester, {
  double clearanceEm = 0.02,
  bool withSource = false,
}) {
  final found = <String>[];
  for (final object in tester.allRenderObjects) {
    if (object is! RenderParagraph || !object.attached || !object.hasSize) {
      continue;
    }
    if (object.size.isEmpty) continue;
    final span = object.text;
    if (_primaryFamily(span) != 'Kuramubon') continue;
    final text = span.toPlainText(includeSemanticsLabels: false);
    final maxWidth = object.constraints.maxWidth.isFinite
        ? object.constraints.maxWidth
        : object.size.width;
    final painter = TextPainter(
      text: span,
      textDirection: object.textDirection,
      textAlign: object.textAlign,
      textScaler: object.textScaler,
      maxLines: object.maxLines,
      ellipsis: object.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      strutStyle: object.strutStyle,
      textHeightBehavior: object.textHeightBehavior,
      textWidthBasis: object.textWidthBasis,
      locale: object.locale,
    )..layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics();
    if (lines.length < 2) {
      painter.dispose();
      continue;
    }
    final fontSize = object.textScaler.scale(span.style?.fontSize ?? 14);
    // 行ごとの字：左右の位置と、字の形の上端・下端（画面の座標）。
    final perLine = List.generate(lines.length, (_) => <_Ink>[]);
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit == 0x20 ||
          unit == 0x0A ||
          (unit >= 0x2060 && unit <= 0x2064) ||
          unit == 0x200B ||
          (unit >= 0xDC00 && unit <= 0xDFFF)) {
        continue;
      }
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      );
      if (boxes.isEmpty) continue;
      final box = boxes.first;
      final mid = (box.top + box.bottom) / 2;
      final line = lines.indexWhere(
        (l) =>
            mid >= l.baseline - l.ascent - 0.5 &&
            mid <= l.baseline + l.descent + 0.5,
      );
      if (line < 0) continue;
      final (top, bottom) = _kuramubonInk[unit] ?? (870, -130);
      final baseline = lines[line].baseline;
      perLine[line].add(
        _Ink(
          String.fromCharCode(unit),
          box.left,
          box.right,
          baseline - top / 1000 * fontSize,
          baseline - bottom / 1000 * fontSize,
        ),
      );
    }
    painter.dispose();
    final clearance = clearanceEm * fontSize;
    collide:
    for (var l = 1; l < perLine.length; l++) {
      for (final upper in perLine[l - 1]) {
        for (final lower in perLine[l]) {
          if (upper.right <= lower.left || lower.right <= upper.left) {
            continue;
          }
          if (upper.bottom + clearance > lower.top) {
            final label = text.replaceAll('\n', ' ');
            found.add(
              '「${label.length > 40 ? '${label.substring(0, 40)}…' : label}」'
              ' ${upper.char}/${lower.char}'
              ' ${fontSize.toStringAsFixed(1)}px'
              ' 行間${((lines[l].baseline - lines[l - 1].baseline) / fontSize).toStringAsFixed(2)}'
              '${withSource ? ' ${_source(object)}' : ''}',
            );
            break collide;
          }
        }
      }
    }
  }
  return found;
}

class _Ink {
  _Ink(this.char, this.left, this.right, this.top, this.bottom);
  final String char;
  final double left;
  final double right;
  final double top;
  final double bottom;
}

String? _primaryFamily(InlineSpan span) {
  final root = span.style?.fontFamily;
  if (root != null) return root;
  String? first;
  span.visitChildren((child) {
    if (child is TextSpan && (child.text?.trim().isNotEmpty ?? false)) {
      first = child.style?.fontFamily;
      return false;
    }
    return true;
  });
  return first;
}

String _source(RenderObject object) {
  final creator = object.debugCreator;
  if (creator is! DebugCreator) return '';
  final names = <String>[];
  creator.element.visitAncestorElements((e) {
    final t = e.widget.runtimeType.toString();
    if (!t.startsWith('_') && !_plumbing.contains(t)) names.add(t);
    return names.length < 4;
  });
  return names.join('<');
}

const _plumbing = {
  'Semantics',
  'Padding',
  'DefaultTextStyle',
  'Builder',
  'MediaQuery',
  'Flexible',
  'Expanded',
  'ConstrainedBox',
  'Align',
  'SizedBox',
  'Container',
  'ColoredBox',
  'Center',
  'Row',
  'Column',
  'Stack',
  'Positioned',
  'KeyedSubtree',
  'RepaintBoundary',
  'IconTheme',
  'Listener',
  'MouseRegion',
  'AnimatedDefaultTextStyle',
  'IgnorePointer',
  'Opacity',
  'LayoutBuilder',
  'Directionality',
  'CustomMultiChildLayout',
  'LayoutId',
  'Material',
  'InkWell',
  'Ink',
  'GestureDetector',
  'RawGestureDetector',
  'Focus',
  'Actions',
  'Shortcuts',
  'MergeSemantics',
  'ExcludeSemantics',
  'Tooltip',
  'TooltipVisibility',
  'FocusTrap',
  'Flex',
  'DecoratedBox',
  'ClipRRect',
  'ClipRect',
  'PhysicalModel',
  'PhysicalShape',
  'AnimatedPhysicalModel',
  'Offstage',
  'Visibility',
  'TickerMode',
  'NotificationListener',
  'ListTileTheme',
  'IntrinsicWidth',
  'IntrinsicHeight',
  'UnconstrainedBox',
  'FittedBox',
  'Transform',
  'InheritedTheme',
  'Theme',
  'IconButtonTheme',
  'SafeArea',
  'DefaultSelectionStyle',
  'IndexedSemantics',
  'FocusTraversalGroup',
};

/// くらむぼんの字形の上端・下端（em の1000分の1、元の書体 Version 1.02 から
/// fontTools で測った値）。表に無い字（かな・漢字・記号）は上870・下−130。
const Map<int, (int, int)> _kuramubonInk = {
  0x21: (848, -4),
  0x22: (865, 492),
  0x23: (847, -4),
  0x24: (859, -55),
  0x25: (782, 15),
  0x26: (788, 13),
  0x27: (865, 494),
  0x28: (862, -25),
  0x29: (863, -24),
  0x2A: (864, 433),
  0x2B: (674, 82),
  0x2C: (207, -134),
  0x2D: (485, 270),
  0x2E: (212, -13),
  0x2F: (780, -7),
  0x30: (771, -13),
  0x31: (775, -2),
  0x32: (779, -1),
  0x33: (771, -14),
  0x34: (764, -2),
  0x35: (758, -11),
  0x36: (762, -11),
  0x37: (760, -5),
  0x38: (773, -14),
  0x39: (771, -2),
  0x3A: (653, 110),
  0x3B: (651, -13),
  0x3C: (734, 80),
  0x3D: (600, 205),
  0x3E: (726, 71),
  0x3F: (861, -3),
  0x40: (710, -71),
  0x41: (768, -7),
  0x42: (772, -12),
  0x43: (770, -11),
  0x44: (767, -13),
  0x45: (765, -5),
  0x46: (765, -10),
  0x47: (775, -12),
  0x48: (753, -8),
  0x49: (767, -8),
  0x4A: (768, -14),
  0x4B: (752, -9),
  0x4C: (765, -6),
  0x4D: (764, -7),
  0x4E: (766, -5),
  0x4F: (779, -16),
  0x50: (768, -8),
  0x51: (782, -12),
  0x52: (769, -6),
  0x53: (775, -12),
  0x54: (766, -8),
  0x55: (766, -11),
  0x56: (766, -7),
  0x57: (766, -6),
  0x58: (766, -6),
  0x59: (765, -6),
  0x5A: (765, -6),
  0x5B: (877, -37),
  0x5C: (777, -5),
  0x5D: (877, -36),
  0x5E: (803, 412),
  0x5F: (199, -26),
  0x60: (954, 788),
  0x61: (574, -12),
  0x62: (790, -13),
  0x63: (575, -9),
  0x64: (778, -13),
  0x65: (573, -12),
  0x66: (799, -8),
  0x67: (567, -256),
  0x68: (800, -8),
  0x69: (789, -7),
  0x6A: (790, -263),
  0x6B: (797, -9),
  0x6C: (794, -8),
  0x6D: (573, -8),
  0x6E: (572, -8),
  0x6F: (576, -16),
  0x70: (571, -249),
  0x71: (568, -245),
  0x72: (562, -9),
  0x73: (582, -14),
  0x74: (719, -8),
  0x75: (568, -15),
  0x76: (567, -9),
  0x77: (572, -9),
  0x78: (566, -8),
  0x79: (566, -239),
  0x7A: (564, -6),
  0x7B: (871, -37),
  0x7C: (790, 15),
  0x7D: (866, -43),
  0x7E: (577, 202),
  0xA1: (668, -183),
  0xA2: (859, -56),
  0xA3: (812, 17),
  0xA4: (832, 11),
  0xA5: (791, 19),
  0xA6: (789, 15),
  0xA7: (788, 7),
  0xA8: (846, 706),
  0xA9: (781, 6),
  0xAA: (582, -17),
  0xAB: (797, 47),
  0xAC: (326, 1),
  0xAD: (486, 269),
  0xAE: (801, 380),
  0xAF: (872, 765),
  0xB0: (803, 421),
  0xB1: (725, 56),
  0xB2: (932, 341),
  0xB3: (931, 335),
  0xB4: (859, 691),
  0xB5: (670, -260),
  0xB6: (790, 15),
  0xB7: (468, 220),
  0xB8: (77, -222),
  0xB9: (933, 343),
  0xBA: (582, -21),
  0xBB: (798, 47),
  0xBC: (780, -5),
  0xBD: (779, -5),
  0xBE: (779, -5),
  0xBF: (681, -181),
  0xC0: (1094, -12),
  0xC1: (1092, -11),
  0xC2: (1063, -11),
  0xC3: (1080, -12),
  0xC4: (1050, -11),
  0xC5: (1152, -11),
  0xC6: (762, -11),
  0xC7: (783, -277),
  0xC8: (1094, -11),
  0xC9: (1091, -12),
  0xCA: (1062, -12),
  0xCB: (1049, -11),
  0xCC: (1098, -12),
  0xCD: (1096, -12),
  0xCE: (1069, -11),
  0xCF: (1054, -12),
  0xD0: (772, -11),
  0xD1: (1077, -11),
  0xD2: (1115, -21),
  0xD3: (1113, -21),
  0xD4: (1084, -21),
  0xD5: (1102, -21),
  0xD6: (1071, -21),
  0xD7: (647, 99),
  0xD8: (789, -27),
  0xD9: (1094, -22),
  0xDA: (1092, -21),
  0xDB: (1063, -21),
  0xDC: (1051, -21),
  0xDD: (1091, -12),
  0xDE: (758, -12),
  0xDF: (771, -20),
  0xE0: (917, -17),
  0xE1: (893, -16),
  0xE2: (887, -17),
  0xE3: (906, -17),
  0xE4: (872, -17),
  0xE6: (583, -15),
  0xE7: (582, -278),
  0xE8: (917, -21),
  0xE9: (915, -21),
  0xEA: (887, -21),
  0xEB: (872, -21),
  0xEC: (907, -11),
  0xED: (882, -11),
  0xEE: (876, -11),
  0xEF: (863, -11),
  0xF0: (813, -26),
  0xF1: (902, -12),
  0xF2: (917, -22),
  0xF3: (915, -21),
  0xF4: (887, -21),
  0xF5: (906, -21),
  0xF6: (871, -21),
  0xF7: (711, 45),
  0xF8: (589, -28),
  0xF9: (907, -22),
  0xFA: (905, -22),
  0xFB: (875, -22),
  0xFC: (864, -22),
  0xFD: (905, -280),
  0xFE: (813, -254),
  0xFF: (863, -281),
  0x131: (572, -10),
  0x141: (758, -11),
  0x142: (817, -11),
  0x152: (772, -21),
  0x153: (584, -22),
  0x160: (1138, -21),
  0x161: (943, -21),
  0x178: (1049, -12),
  0x17D: (1115, -12),
  0x17E: (933, -12),
  0x2010: (485, 270),
  0x2011: (485, 270),
  0x2012: (486, 270),
  0x2013: (486, 270),
  0x2014: (487, 268),
  0x2015: (494, 277),
  0x2018: (678, 286),
  0x2019: (865, 477),
  0x201A: (207, -133),
  0x201C: (680, 286),
  0x201D: (865, 474),
  0x201E: (211, -136),
  0x2020: (794, 127),
  0x2021: (794, 127),
  0x2022: (541, 197),
  0x2025: (500, 269),
  0x2026: (497, 262),
  0x2039: (797, 49),
  0x203A: (795, 47),
};
