import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/blend_math.dart';
import 'package:niarim/engine/drawing_engine.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/layer.dart';
void main(){
 test('multiply stroke blend composites semi-transparent paint onto premultiplied pixels',(){
  final pixels=Uint8List.fromList([0,0,255,255]);
  blendPremultipliedPixel(pixels,0,255,0,0,128,LayerBlendMode.multiply,Float64List(3));
  expect(pixels[0],0);expect(pixels[1],0);expect(pixels[2],127);expect(pixels[3],255);
 });
 test('addition uses premultiplied plus compositing at partial opacity',(){
  final pixels=Uint8List.fromList([40,30,20,80]);
  blendPremultipliedPixel(pixels,0,200,100,50,128,LayerBlendMode.addition,Float64List(3));
  expect(pixels[0],140);expect(pixels[1],80);expect(pixels[2],45);expect(pixels[3],208);
 });
 test('screen blend preserves alpha over transparent backdrop',(){
  final pixels=Uint8List(4);
  blendPremultipliedPixel(pixels,0,20,80,200,128,LayerBlendMode.screen,Float64List(3));
  expect(pixels[3],128);expect(pixels[0],closeTo(10,1));expect(pixels[1],closeTo(40,1));expect(pixels[2],closeTo(100,1));
 });

 test('drawing engine applies stroke blend mode across overlapping dabs', () {
  final engine = DrawingEngine(
    tileManager: TileManager(canvasWidth: 128, canvasHeight: 128),
  );
  addTearDown(engine.tileManager.dispose);
  final backdrop = engine.tileManager.getOrCreateTile('layer', 0, 0);
  final center = (64 * TileManager.tileSize + 64) * 4;
  // Opaque blue backdrop, stored as premultiplied RGBA.
  backdrop[center] = 0;
  backdrop[center + 1] = 0;
  backdrop[center + 2] = 255;
  backdrop[center + 3] = 255;

  engine
    ..currentBrush = Brush(
      id: 'stroke-blend-screen-test',
      name: 'stroke blend screen test',
      size: 20,
      opacity: 50,
      spacing: 5,
      stabilization: false,
      stabilizationStrength: 0,
      pixelMode: false,
      fadeMode: FadeMode.off,
      strokeDecay: false,
      strokeBlendMode: LayerBlendMode.screen,
    )
    ..currentColor = const ui.Color(0xFFFF0000);

  engine.beginStroke(
    const StrokePoint(x: 44, y: 64, pressure: 1, tiltX: 0, tiltY: 0),
    'layer',
  );
  engine.continueStroke(
    const StrokePoint(x: 84, y: 64, pressure: 1, tiltX: 0, tiltY: 0),
    'layer',
  );
  engine.endStroke();

  // Screen of red over blue, at 50% opacity: one application produces
  // half-red / full-blue. Overlapping dabs in this one stroke must not
  // compound the blend a second time.
  final result = engine.tileManager.getOrCreateTile('layer', 0, 0);
  expect(result[center], 128);
  expect(result[center + 1], 0);
  expect(result[center + 2], 255);
  expect(result[center + 3], 255);
 });

}
