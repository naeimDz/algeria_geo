import 'dart:typed_data';

import 'models.dart';

/// Compact closed 2D polygon ring stored as flat parallel `Float64List` arrays
/// for cache-friendly point-in-polygon ray-casting and rendering.
class PolygonRing {
  /// Creates a ring from equal-length [xs] and [ys] coordinate arrays.
  const PolygonRing({
    required this.xs,
    required this.ys,
  });

  /// Horizontal coordinates in SVG canvas space.
  final Float64List xs;

  /// Vertical coordinates in SVG canvas space.
  final Float64List ys;

  /// Number of vertices in this ring.
  int get length => xs.length;

  /// Pure Dart ray-casting point-in-polygon test.
  bool containsPoint(double px, double py) {
    final n = xs.length;
    if (n < 3) return false;
    var inside = false;
    for (var i = 0, j = n - 1; i < n; j = i++) {
      final yi = ys[i];
      final yj = ys[j];
      if ((yi > py) != (yj > py)) {
        final xi = xs[i];
        final xj = xs[j];
        final intersectX = (xj - xi) * (py - yi) / (yj - yi) + xi;
        if (px < intersectX) {
          inside = !inside;
        }
      }
    }
    return inside;
  }
}

/// Pure Dart vector polygon representation for one Algerian wilaya.
class WilayaPolygon {
  /// Creates a [WilayaPolygon].
  const WilayaPolygon({
    required this.code,
    required this.svgPathData,
    required this.rings,
    required this.bounds,
  });

  /// Zero-padded 69-system wilaya code (`"01"`..`"69"`).
  final String code;

  /// Original compact SVG path `d` attribute.
  final String svgPathData;

  /// Decoded polygon rings in SVG canvas space (`0..10000` × `0..9999`).
  final List<PolygonRing> rings;

  /// Axis-aligned bounding box for fast AABB rejection before ray-casting.
  final GeoRect bounds;

  /// Returns true if `(x, y)` lies inside this wilaya's polygon (even-odd rule).
  bool containsSvgPoint(double x, double y) {
    if (!bounds.contains(x, y)) return false;
    var inside = false;
    for (final ring in rings) {
      if (ring.containsPoint(x, y)) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// Zero-dependency Pure Dart decoder for SVG `M/m/L/l/H/h/V/v/Z/z` path data.
class SvgPathRingDecoder {
  const SvgPathRingDecoder._();

  static final RegExp _tokenRegex = RegExp(
    r'([MmLlHhVvZz])|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)',
  );

  /// Decodes an SVG `d` string into closed [PolygonRing]s.
  static List<PolygonRing> decode(String d) {
    final tokens = _tokenRegex
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList(growable: false);

    final rings = <PolygonRing>[];
    var curXs = <double>[];
    var curYs = <double>[];

    var index = 0;
    var cmd = '';
    var curX = 0.0;
    var curY = 0.0;
    var startX = 0.0;
    var startY = 0.0;

    bool isCommand(String t) => t.length == 1 && 'MmLlHhVvZz'.contains(t);
    bool hasNextNumber() => index < tokens.length && !isCommand(tokens[index]);
    double nextNum() => double.parse(tokens[index++]);

    void commitRing() {
      if (curXs.length >= 3) {
        rings.add(
          PolygonRing(
            xs: Float64List.fromList(curXs),
            ys: Float64List.fromList(curYs),
          ),
        );
      }
      curXs = <double>[];
      curYs = <double>[];
    }

    while (index < tokens.length) {
      final token = tokens[index];
      if (isCommand(token)) {
        cmd = token;
        index++;
        if (cmd == 'Z' || cmd == 'z') {
          curX = startX;
          curY = startY;
          commitRing();
          continue;
        }
      }

      if (cmd.isEmpty || !hasNextNumber()) {
        if (!isCommand(token)) index++;
        continue;
      }

      switch (cmd) {
        case 'M':
          commitRing();
          curX = nextNum();
          curY = nextNum();
          startX = curX;
          startY = curY;
          curXs.add(curX);
          curYs.add(curY);
          cmd = 'L';
        case 'm':
          commitRing();
          curX += nextNum();
          curY += nextNum();
          startX = curX;
          startY = curY;
          curXs.add(curX);
          curYs.add(curY);
          cmd = 'l';
        case 'L':
          while (hasNextNumber()) {
            curX = nextNum();
            curY = nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
        case 'l':
          while (hasNextNumber()) {
            curX += nextNum();
            curY += nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
        case 'H':
          while (hasNextNumber()) {
            curX = nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
        case 'h':
          while (hasNextNumber()) {
            curX += nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
        case 'V':
          while (hasNextNumber()) {
            curY = nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
        case 'v':
          while (hasNextNumber()) {
            curY += nextNum();
            curXs.add(curX);
            curYs.add(curY);
          }
      }
    }

    commitRing();
    return List<PolygonRing>.unmodifiable(rings);
  }
}
