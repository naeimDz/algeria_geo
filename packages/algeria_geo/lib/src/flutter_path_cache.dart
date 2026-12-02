import 'dart:ui';

import 'package:algeria_geo_core/geometry.dart';

/// Lazily converts Pure Dart [WilayaPolygon] rings from `algeria_geo_core`
/// into native Skia/Impeller [Path] objects and caches them for 60fps painting.
class FlutterWilayaPathCache {
  FlutterWilayaPathCache._() {
    final map = <String, Path>{};
    for (final entry in AlgeriaGeometry.instance.polygonsByCode.entries) {
      map[entry.key] = _buildPath(entry.value);
    }
    pathsByCode = Map<String, Path>.unmodifiable(map);
  }

  /// Global lazily initialized path cache.
  static final FlutterWilayaPathCache instance = FlutterWilayaPathCache._();

  /// Cached native Flutter [Path] keyed by 69-system wilaya code (`"01"`..`"69"`).
  late final Map<String, Path> pathsByCode;

  /// Returns the cached [Path] for [wilayaCode], or `null` if unknown.
  Path? pathFor(String wilayaCode) => pathsByCode[padWilayaCode(wilayaCode)];

  static Path _buildPath(WilayaPolygon polygon) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final ring in polygon.rings) {
      final n = ring.length;
      if (n < 3) continue;
      path.moveTo(ring.xs[0], ring.ys[0]);
      for (var i = 1; i < n; i++) {
        path.lineTo(ring.xs[i], ring.ys[i]);
      }
      path.close();
    }
    return path;
  }
}
