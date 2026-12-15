import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/blend_math.dart';
import 'package:niarim/models/layer.dart';
void main(){
 test('multiply stroke blend composites semi-transparent paint onto premultiplied pixels',(){
  final pixels=Uint8List.fromList([0,0,255,255]);
  blendPremultipliedPixel(pixels,0,255,0,0,128,LayerBlendMode.multiply,Float64List(3));
  expect(pixels[0],0);expect(pixels[1],0);expect(pixels[2],127);expect(pixels[3],255);
 });
 test('screen blend preserves alpha over transparent backdrop',(){
  final pixels=Uint8List(4);
  blendPremultipliedPixel(pixels,0,20,80,200,128,LayerBlendMode.screen,Float64List(3));
  expect(pixels[3],128);expect(pixels[0],closeTo(10,1));expect(pixels[1],closeTo(40,1));expect(pixels[2],closeTo(100,1));
 });
}
