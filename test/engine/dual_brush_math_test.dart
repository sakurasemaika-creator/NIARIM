import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/dual_brush_math.dart';
import 'package:niarim/models/brush_dynamics_settings.dart';
void main(){
 test('dual coverage supports mask composition modes',(){
  expect(combineDualBrushCoverage(.5,.4,BrushDualBlendMode.multiply),closeTo(.2,1e-9));
  expect(combineDualBrushCoverage(.5,.4,BrushDualBlendMode.screen),closeTo(.7,1e-9));
  expect(combineDualBrushCoverage(.5,.4,BrushDualBlendMode.darken),.4);
  expect(combineDualBrushCoverage(.5,.4,BrushDualBlendMode.lighten),.5);
  expect(combineDualBrushCoverage(.8,.4,BrushDualBlendMode.addition),1);
  expect(combineDualBrushCoverage(.3,.8,BrushDualBlendMode.subtract),0);
  expect(combineDualBrushCoverage(.8,.3,BrushDualBlendMode.difference),closeTo(.5,1e-9));
 });
}
