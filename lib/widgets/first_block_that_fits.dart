import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'action_beside_or_below.dart' show widestWordOf;

/// Shows the first of [children] that fits the box it is given: no taller
/// than the box at the box's width, and with no word wider than that width
/// (a word wider than a line would be split between its letters). Without
/// one, of those no taller than the box the one whose widest word is the
/// least too wide; without that, the last.
///
/// For words that must stay readable in a box whose size comes from the
/// layout around them (a card of a list keeps the size of the other cards):
/// give the usual form first and smaller forms after it. The box must have a
/// bounded width.
///
/// Each form is measured at the box's width with no limit on its height, and
/// the chosen one is then laid out with the box's height as its limit, so a
/// [Column] with [MainAxisSize.max] can centre its words in the box.
///
/// Its intrinsic height is the last child's: the least it needs, so a
/// parent that sizes itself from its children's intrinsic heights
/// ([IntrinsicHeight], a [Stack]) is not grown by the larger forms.
///
/// Only the chosen child is painted, hit-tested, announced to screen readers
/// and visible to widget-test finders. Children must support dry layout and
/// intrinsic sizes (no [LayoutBuilder]).
class FirstBlockThatFits extends MultiChildRenderObjectWidget {
  const FirstBlockThatFits({super.key, required super.children})
    : assert(children.length > 0);

  @override
  MultiChildRenderObjectElement createElement() =>
      _FirstBlockThatFitsElement(this);

  @override
  RenderFirstBlockThatFits createRenderObject(BuildContext context) =>
      RenderFirstBlockThatFits();
}

class _FirstBlockThatFitsElement extends MultiChildRenderObjectElement {
  _FirstBlockThatFitsElement(FirstBlockThatFits super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final chosen = (renderObject as RenderFirstBlockThatFits).chosenIndex;
    var index = 0;
    for (final child in children) {
      if (index == chosen) visitor(child);
      index++;
    }
  }
}

class _FirstBlockParentData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [FirstBlockThatFits].
class RenderFirstBlockThatFits extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FirstBlockParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FirstBlockParentData> {
  /// The index of the child that is shown.
  int get chosenIndex => _chosenIndex;
  int _chosenIndex = 0;
  RenderBox? _chosen;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FirstBlockParentData) {
      child.parentData = _FirstBlockParentData();
    }
  }

  (int, RenderBox) _pick(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    final first = firstChild!;
    if (!width.isFinite) return (0, first);
    final natural = BoxConstraints(maxWidth: width);
    // Among the forms no taller than the box, the one whose widest word is
    // the least too wide (the first that has none too wide).
    (int, RenderBox)? best;
    var bestExcess = double.infinity;
    var index = 0;
    RenderBox? child = first;
    RenderBox last = first;
    while (child != null) {
      last = child;
      if (child.getDryLayout(natural).height <= height + 0.01) {
        final excess = math.max(0.0, widestWordOf(child) - width - 0.5);
        if (excess == 0) return (index, child);
        if (excess < bestExcess) {
          best = (index, child);
          bestExcess = excess;
        }
      }
      child = childAfter(child);
      index++;
    }
    return best ?? (index - 1, last);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (_, child) = _pick(constraints);
    return constraints.constrain(
      child.getDryLayout(
        BoxConstraints(
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight,
        ),
      ),
    );
  }

  @override
  void performLayout() {
    final (index, chosen) = _pick(constraints);
    _chosenIndex = index;
    _chosen = chosen;
    final natural = BoxConstraints(maxWidth: constraints.maxWidth);
    final filling = natural.copyWith(maxHeight: constraints.maxHeight);
    // Every form is laid out (finders and the layout of the others stay
    // valid); only the chosen one is drawn.
    var child = firstChild;
    while (child != null) {
      final shown = identical(child, chosen);
      child.layout(shown ? filling : natural, parentUsesSize: shown);
      (child.parentData! as _FirstBlockParentData).offset = Offset.zero;
      child = childAfter(child);
    }
    size = constraints.constrain(chosen.size);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      lastChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(0, lastChild!.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _chosen?.getDistanceToActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    final chosen = _chosen;
    if (chosen != null) context.paintChild(chosen, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final chosen = _chosen;
    if (chosen == null) return false;
    return chosen.hitTest(result, position: position);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final chosen = _chosen;
    if (chosen != null) visitor(chosen);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {}
}
