// レイヤーのタイル画像の覚え（デコード済みの画像）は、少なくともレイヤー1枚の
// 全部のタイルを残す。以前は128枚で頭打ちで、135枚の3840×2160のレイヤーは
// 合成のたびに古い順に追い出し合い、ペンを動かすたびに全部のタイルを
// デコードし直していた。覚えは合成の結果を変えないので、覚えを使った合成が
// 覚えの無い合成と1バイトも違わないことも確かめる。
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/tile_manager.dart';

void _fill(Uint8List tile, Random random) {
  for (var i = 0; i < tile.length; i += 4) {
    final alpha = random.nextInt(256);
    tile[i] = random.nextInt(alpha + 1);
    tile[i + 1] = random.nextInt(alpha + 1);
    tile[i + 2] = random.nextInt(alpha + 1);
    tile[i + 3] = alpha;
  }
}

Future<Uint8List> _composite(TileManager tiles, String layer) async {
  final image = await tiles.compositeLayerToImage(layer);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the default keeps a whole layer, up to 7680×4320', () {
    int cap(int w, int h) =>
        TileManager(canvasWidth: w, canvasHeight: h).tileImageCacheMax;
    expect(cap(256, 256), 9); // 1 tile
    expect(cap(1920, 1080), 80); // 40 tiles, two layers
    expect(cap(2560, 1440), 120); // 60 tiles
    expect(cap(2880, 1620), 128); // 84 tiles
    expect(cap(3840, 2160), 143); // 135 tiles
    expect(cap(7680, 4320), 518); // 510 tiles
    expect(cap(19200, 10800), 518);
  });

  testWidgets('a 3840×2160 layer is decoded once, and composites the same', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const width = 3840;
      const height = 2160;
      const layer = 'Scene0001#0#Layer0001';
      final tiles = TileManager(canvasWidth: width, canvasHeight: height);
      final random = Random(1127);
      for (var ty = 0; ty < tiles.tilesY; ty++) {
        for (var tx = 0; tx < tiles.tilesX; tx++) {
          _fill(tiles.getOrCreateTile(layer, tx, ty), random);
        }
      }
      final count = tiles.tilesX * tiles.tilesY;
      expect(count, 135);

      TileManager.debugTileImageDecodes = 0;
      await _composite(tiles, layer);
      expect(TileManager.debugTileImageDecodes, count);

      // One tile drawn on: only that tile is decoded again.
      _fill(tiles.getOrCreateTile(layer, 7, 4), random);
      TileManager.debugTileImageDecodes = 0;
      final drawnOn = await _composite(tiles, layer);
      expect(TileManager.debugTileImageDecodes, 1);
      _fill(tiles.getOrCreateTile(layer, 14, 8), random);
      _fill(tiles.getOrCreateTile(layer, 0, 0), random);
      TileManager.debugTileImageDecodes = 0;
      final drawnOnTwice = await _composite(tiles, layer);
      expect(TileManager.debugTileImageDecodes, 2);

      // The same pixels composited by a tile manager without any cached
      // image.
      final fresh = TileManager(canvasWidth: width, canvasHeight: height);
      for (final entry in tiles.exportAll()[layer]!.entries) {
        final [tx, ty] = entry.key.split(',').map(int.parse).toList();
        fresh.getOrCreateTile(layer, tx, ty).setAll(0, entry.value);
      }
      expect(await _composite(fresh, layer), drawnOnTwice);
      expect(drawnOn, isNot(drawnOnTwice));
      tiles.dispose();
      fresh.dispose();
    });
  });

  // ストローク中の再合成は、直前の合成画像の上に変わったタイルだけを
  // 描き直す（差分合成）。消して透明になった所・タイルごと消えた所も
  // 含め、全タイル描き直した合成と1バイトも違わないこと。
  testWidgets('a redrawn tile composites the same as a full redraw', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const layer = 'L';
      final tiles = TileManager(canvasWidth: 768, canvasHeight: 512);
      final random = Random(42);
      for (var ty = 0; ty < tiles.tilesY; ty++) {
        for (var tx = 0; tx < tiles.tilesX; tx++) {
          _fill(tiles.getOrCreateTile(layer, tx, ty), random);
        }
      }
      final before = await _composite(tiles, layer);

      // One tile partly erased to transparent, one tile removed whole,
      // one tile repainted: only those are redrawn over the previous
      // composite.
      final erased = tiles.getOrCreateTile(layer, 1, 0);
      erased.fillRange(0, erased.length ~/ 2, 0);
      tiles.putTile(layer, '2,1', null);
      _fill(tiles.getOrCreateTile(layer, 0, 1), random);
      final after = await _composite(tiles, layer);
      expect(after, isNot(before));

      final fresh = TileManager(canvasWidth: 768, canvasHeight: 512);
      for (final entry in tiles.exportAll()[layer]!.entries) {
        final [tx, ty] = entry.key.split(',').map(int.parse).toList();
        fresh.getOrCreateTile(layer, tx, ty).setAll(0, entry.value);
      }
      expect(await _composite(fresh, layer), after);
      tiles.dispose();
      fresh.dispose();
    });
  });

  // ストローク中の表示は、変わったタイルだけを受け取って直前の合成画像へ
  // 重ねる。受け取りは合成用の記録を消費しないので、ストローク終わりの
  // 合成は差分合成のままで、全タイル描き直しと1バイトも違わない。
  testWidgets('display stale tiles do not consume the composite diff', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const layer = 'L';
      final tiles = TileManager(canvasWidth: 768, canvasHeight: 512);
      final random = Random(7);
      for (var ty = 0; ty < tiles.tilesY; ty++) {
        for (var tx = 0; tx < tiles.tilesX; tx++) {
          _fill(tiles.getOrCreateTile(layer, tx, ty), random);
        }
      }
      await _composite(tiles, layer);
      expect(tiles.takeDisplayStaleTiles(layer), isNotEmpty);
      expect(tiles.takeDisplayStaleTiles(layer), isEmpty);

      // One tile drawn on: the display takes exactly that tile, and the
      // composite afterwards still diffs (only that tile is decoded).
      _fill(tiles.getOrCreateTile(layer, 1, 1), random);
      expect(tiles.takeDisplayStaleTiles(layer), {'1,1'});
      TileManager.debugTileImageDecodes = 0;
      final after = await _composite(tiles, layer);
      expect(TileManager.debugTileImageDecodes, 1);

      final fresh = TileManager(canvasWidth: 768, canvasHeight: 512);
      for (final entry in tiles.exportAll()[layer]!.entries) {
        final [tx, ty] = entry.key.split(',').map(int.parse).toList();
        fresh.getOrCreateTile(layer, tx, ty).setAll(0, entry.value);
      }
      expect(await _composite(fresh, layer), after);
      tiles.dispose();
      fresh.dispose();
    });
  });

  // 合成が始まる前に変わった分だけを忘れ、合成中に変わった分は残す。
  test('clearing display stale tiles keeps later writes', () {
    final tiles = TileManager(canvasWidth: 768, canvasHeight: 512);
    tiles.getOrCreateTile('L', 0, 0);
    final sequence = tiles.displayStaleSequence;
    tiles.getOrCreateTile('L', 1, 0);
    tiles.clearDisplayStaleTiles('L', upToSequence: sequence);
    expect(tiles.takeDisplayStaleTiles('L'), {'1,0'});
    tiles.dispose();
  });

  // 重ね表示用のタイル画像は、そのタイルの画素そのもの。タイルが消えたら
  // null（表示側はその場所を消すだけにする）。
  testWidgets('display tile image is the tile, or null when gone', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const layer = 'L';
      final tiles = TileManager(canvasWidth: 512, canvasHeight: 512);
      final random = Random(11);
      _fill(tiles.getOrCreateTile(layer, 0, 0), random);
      _fill(tiles.getOrCreateTile(layer, 1, 0), random);
      final image = await tiles.displayTileImage(layer, 1, 0);
      expect(image, isNotNull);
      final bytes = await image!.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      expect(bytes!.buffer.asUint8List(), tiles.exportAll()[layer]!['1,0']);
      expect(await tiles.displayTileImage(layer, 0, 1), isNull);
      tiles.putTile(layer, '1,0', null);
      expect(await tiles.displayTileImage(layer, 1, 0), isNull);
      tiles.dispose();
    });
  });
}
