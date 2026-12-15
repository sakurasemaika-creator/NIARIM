import 'dart:math' as math;
import '../models/brush_dynamics_settings.dart';

double combineDualBrushCoverage(double primary,double secondary,BrushDualBlendMode mode){
  final a=primary.clamp(0.0,1.0).toDouble(), b=secondary.clamp(0.0,1.0).toDouble();
  return switch(mode){
    BrushDualBlendMode.multiply=>a*b,
    BrushDualBlendMode.screen=>1-(1-a)*(1-b),
    BrushDualBlendMode.darken=>math.min(a,b),
    BrushDualBlendMode.lighten=>math.max(a,b),
    BrushDualBlendMode.addition=>math.min(1.0,a+b),
    BrushDualBlendMode.subtract=>math.max(0.0,a-b),
    BrushDualBlendMode.difference=>(a-b).abs(),
  };
}
