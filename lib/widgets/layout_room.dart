import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Takes the room [child] would take and shows nothing of it: it is not
/// drawn, takes no taps, is not read aloud and is not seen by widget-test
/// finders.
///
/// For a card that keeps the size of the other cards of its list whatever it
/// shows (a hidden work's card keeps the room of a work's title, creator and
/// counts): put this with the card's own content in a [Stack], so the card is
/// as tall as the larger of the two.
class LayoutRoom extends SingleChildRenderObjectWidget {
  const LayoutRoom({super.key, required Widget super.child});

  @override
  SingleChildRenderObjectElement createElement() => _LayoutRoomElement(this);

  @override
  RenderLayoutRoom createRenderObject(BuildContext context) =>
      RenderLayoutRoom();
}

class _LayoutRoomElement extends SingleChildRenderObjectElement {
  _LayoutRoomElement(LayoutRoom super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}
}

/// The render object of [LayoutRoom]: sized as its child, nothing else.
class RenderLayoutRoom extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {}

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}
