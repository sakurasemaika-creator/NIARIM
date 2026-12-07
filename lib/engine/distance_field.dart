import 'dart:math' as math;
import 'dart:typed_data';

/// The distance from each pixel to the nearest seed (exact, Euclidean;
/// Felzenszwalb and Huttenlocher's two passes). A pixel is a seed where
/// [seeds] is not 0; without any seed every distance is 1e10.
Float64List distanceToSeeds(Uint8List seeds, int width, int height) {
  const far = 1e20;
  final grid = Float64List(width * height);
  for (var i = 0; i < grid.length; i++) {
    grid[i] = seeds[i] != 0 ? 0 : far;
  }
  final size = math.max(width, height);
  final f = Float64List(size), d = Float64List(size);
  final v = Int32List(size), z = Float64List(size + 1);
  void pass(int count) {
    var k = 0;
    v[0] = 0;
    z[0] = -far;
    z[1] = far;
    for (var q = 1; q < count; q++) {
      final fq = f[q] + q * q;
      var at = v[k];
      var s = (fq - (f[at] + at * at)) / (2 * q - 2 * at);
      while (s <= z[k]) {
        k--;
        at = v[k];
        s = (fq - (f[at] + at * at)) / (2 * q - 2 * at);
      }
      k++;
      v[k] = q;
      z[k] = s;
      z[k + 1] = far;
    }
    k = 0;
    for (var q = 0; q < count; q++) {
      while (z[k + 1] < q) {
        k++;
      }
      final dq = q - v[k];
      d[q] = dq * dq + f[v[k]];
    }
  }

  // Down the columns, a few side by side (each read a row at a time, not a
  // column at a time). A column without a seed gives what every such
  // column gives.
  const block = 8;
  final columns = Float64List(block * height);
  Float64List? seedless;
  for (var x0 = 0; x0 < width; x0 += block) {
    final count = math.min(block, width - x0);
    for (var y = 0; y < height; y++) {
      final row = y * width + x0;
      for (var c = 0; c < count; c++) {
        columns[c * height + y] = grid[row + c];
      }
    }
    for (var c = 0; c < count; c++) {
      final at = c * height;
      var seeded = false;
      for (var y = 0; y < height; y++) {
        if (columns[at + y] != far) {
          seeded = true;
          break;
        }
      }
      if (!seeded && seedless != null) {
        columns.setRange(at, at + height, seedless);
        continue;
      }
      f.setRange(0, height, columns, at);
      pass(height);
      columns.setRange(at, at + height, d);
      if (!seeded) seedless = Float64List.fromList(d.sublist(0, height));
    }
    for (var y = 0; y < height; y++) {
      final row = y * width + x0;
      for (var c = 0; c < count; c++) {
        grid[row + c] = columns[c * height + y];
      }
    }
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      f[x] = grid[y * width + x];
    }
    pass(width);
    for (var x = 0; x < width; x++) {
      grid[y * width + x] = math.sqrt(d[x]);
    }
  }
  return grid;
}
