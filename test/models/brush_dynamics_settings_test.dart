import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/brush_dynamics_settings.dart';
import 'package:niarim/models/layer.dart';

Brush _brush()=>Brush(id:'dynamics',name:'Dynamics',size:12,opacity:80,spacing:5,stabilization:false,stabilizationStrength:0,pixelMode:false,fadeMode:FadeMode.off,strokeDecay:false);
void main(){
 test('legacy brushes default to neutral settings and normal stroke blend',(){
  final b=_brush();expect(b.dynamicsSettings,BrushDynamicsSettings.defaults);
  expect(b.dualBrushPath,isNull);expect(b.strokeBlendMode,LayerBlendMode.normal);
 });
 test('dynamics, dual tip and blend mode survive json round trip',(){
  final original=_brush().copyWith(
   dynamicsSettings:const BrushDynamicsSettings(tiltSizeStrength:-35,tiltOpacityStrength:20,speedSizeStrength:55,speedOpacityStrength:-40,speedReference:2400),
   dualBrushPath:'tip-b.png',dualBrushScale:1.8,dualBrushAngle:-28,
   dualBrushBlendMode:BrushDualBlendMode.screen,strokeBlendMode:LayerBlendMode.multiply,
  );
  final restored=Brush.fromJson(original.toJson());
  expect(restored.dynamicsSettings,original.dynamicsSettings);expect(restored.dualBrushPath,'tip-b.png');
  expect(restored.dualBrushScale,1.8);expect(restored.dualBrushAngle,-28);
  expect(restored.dualBrushBlendMode,BrushDualBlendMode.screen);expect(restored.strokeBlendMode,LayerBlendMode.multiply);
 });
 test('stylus tilt normalization uses the complete 0-90 degree range', () {
  expect(normalizeStylusTiltInput(0, 0), 0);
  expect(normalizeStylusTiltInput(math.pi / 4, 0), closeTo(0.5, 1e-9));
  expect(normalizeStylusTiltInput(0, math.pi / 2), closeTo(1, 1e-9));
  expect(normalizeStylusTiltInput(math.pi, 0), 1);
  expect(normalizeStylusTiltInput(double.nan, 0), 0);
 });
 test('malformed dynamics restore neutral or clamp to supported ranges',(){
  expect(BrushDynamicsSettings.fromJson(null),BrushDynamicsSettings.defaults);
  final d=BrushDynamicsSettings.fromJson({'tiltSizeStrength':-200,'tiltOpacityStrength':120,'speedSizeStrength':'bad','speedOpacityStrength':double.infinity,'speedReference':99999});
  expect(d.tiltSizeStrength,-100);expect(d.tiltOpacityStrength,100);expect(d.speedSizeStrength,0);expect(d.speedOpacityStrength,0);expect(d.speedReference,5000);
 });
}
