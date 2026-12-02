import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rows whose ink (a [ListTile]'s selected or tile colour, the press and hover
/// colour of an [InkWell]) can be painted outside the scrolling list they are
/// in.
///
/// A row paints its ink on the nearest [Material] above it, and a Material
/// clips ink only to its own size. When that Material is outside the list
/// (the panel, the sheet, the dialog) and longer than the list along the
/// list's axis, a row scrolled half out of the list paints its colour over the
/// tabs, buttons and margins around the list (DISC087/DISC117). The list is
/// then wrapped in `.clipListInk()`.
///
/// Only lists that can scroll at the current size are looked at. Each problem
/// names the list's creator and the row.
List<String> listInkLeaks(WidgetTester tester) {
  final problems = <String>{};
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return const [];

  void visit(Element element) {
    final widget = element.widget;
    final inks =
        widget is InkWell ||
        widget is InkResponse ||
        widget is ListTile ||
        widget is Ink;
    if (inks) _check(element, problems);
    element.visitChildren(visit);
  }

  root.visitChildren(visit);
  return problems.toList()..sort();
}

void _check(Element row, Set<String> problems) {
  // The scrollables between the row and its ink's Material.
  final lists = <ScrollableState>[];
  Element? host;
  row.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Material) {
      host = ancestor;
      return false;
    }
    if (ancestor is StatefulElement && ancestor.state is ScrollableState) {
      lists.add(ancestor.state as ScrollableState);
    }
    return true;
  });
  final material = host;
  if (material == null || lists.isEmpty) return;
  final hostBox = material.findRenderObject();
  if (hostBox is! RenderBox || !hostBox.attached || !hostBox.hasSize) return;
  final hostRect = hostBox.localToGlobal(Offset.zero) & hostBox.size;
  for (final list in lists) {
    final position = list.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      continue;
    }
    final box = list.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final vertical =
        list.axisDirection == AxisDirection.down ||
        list.axisDirection == AxisDirection.up;
    // The parts of the host outside the list along the list's axis.
    final strips = [
      if (vertical) ...[
        Rect.fromLTRB(hostRect.left, hostRect.top, hostRect.right, rect.top),
        Rect.fromLTRB(
          hostRect.left,
          rect.bottom,
          hostRect.right,
          hostRect.bottom,
        ),
      ] else ...[
        Rect.fromLTRB(hostRect.left, hostRect.top, rect.left, hostRect.bottom),
        Rect.fromLTRB(
          rect.right,
          hostRect.top,
          hostRect.right,
          hostRect.bottom,
        ),
      ],
    ].where((strip) => strip.width > 0.5 && strip.height > 0.5);
    // Ink is painted under the host's children: a strip covered by an opaque
    // surface painted over it (a page's app bar) hides the leak.
    final open = strips.where((strip) => !_covered(material, list, strip));
    if (open.isEmpty) continue;
    // Rows of one list leak the same way: the list is named once.
    problems.add(
      'list ${list.widget.runtimeType} in '
      '${_creator(list.context as Element)} '
      '(${rect.size.width.toStringAsFixed(0)}×'
      '${rect.size.height.toStringAsFixed(0)}) paints ink on '
      '${_creator(material)} '
      '(${hostRect.size.width.toStringAsFixed(0)}×'
      '${hostRect.size.height.toStringAsFixed(0)})',
    );
  }
}

/// Whether an opaque Material inside [host] but outside [list] covers
/// [strip].
bool _covered(Element host, ScrollableState list, Rect strip) {
  final listElement = list.context as Element;
  var covered = false;
  void visit(Element element) {
    if (covered || identical(element, listElement)) return;
    final w = element.widget;
    final opaque = switch (w) {
      Material(type: MaterialType.transparency) => false,
      Material(:final color?) => color.a >= 1,
      Material(type: MaterialType.canvas || MaterialType.card) => true,
      ColoredBox(:final color) => color.a >= 1,
      DecoratedBox(decoration: BoxDecoration(:final color?)) => color.a >= 1,
      _ => false,
    };
    if (opaque) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        final rect = box.localToGlobal(Offset.zero) & box.size;
        if (rect.inflate(0.5).contains(strip.topLeft) &&
            rect.inflate(0.5).contains(strip.bottomRight)) {
          covered = true;
          return;
        }
      }
    }
    element.visitChildren(visit);
  }

  host.visitChildren(visit);
  return covered;
}

/// The nearest ancestors' widget types (where the element sits).
String _creator(Element element) {
  final names = <String>[element.widget.runtimeType.toString()];
  element.visitAncestorElements((a) {
    final name = a.widget.runtimeType.toString();
    if (!name.startsWith('_') &&
        !const {
          'Padding',
          'Builder',
          'KeyedSubtree',
          'Semantics',
          'MediaQuery',
          'DefaultTextStyle',
          'AnimatedDefaultTextStyle',
          'NotificationListener<ScrollNotification>',
          'NotificationListener<ScrollMetricsNotification>',
          'RepaintBoundary',
          'ConstrainedBox',
          'SizedBox',
          'Container',
          'Expanded',
          'Flexible',
          'Column',
          'Row',
          'Align',
          'Center',
          'ClipRRect',
          'ClipRect',
          'DecoratedBox',
          'IconTheme',
          'Theme',
          'Listener',
          'Stack',
          'Positioned',
          'Material',
          'AnimatedPhysicalModel',
          'PhysicalShape',
          'PhysicalModel',
          'CustomPaint',
          'InheritedTheme',
          'ListTileTheme',
          'Focus',
          'MouseRegion',
          'GestureDetector',
          'RawGestureDetector',
          'Scrollable',
          'ScrollConfiguration',
          'PrimaryScrollController',
          'AlwaysShownScrollIndicator',
          'Scrollbar',
          'RawScrollbar',
        }.contains(name)) {
      names.add(name);
    }
    return names.length < 4;
  });
  return names.join(' ← ');
}
