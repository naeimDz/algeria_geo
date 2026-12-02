import 'algeria_geo.dart';
import 'generated/geometry_data.g.dart';
import 'geometry_models.dart';
import 'models.dart';
import 'text_normalizer.dart';

/// Pure Dart vector geometry and offline point-in-polygon geofencing engine
/// for Algeria's 69 wilayas.
///
/// Exported via `package:algeria_geo_core/geometry.dart` so server or CLI
/// users who only import `algeria_geo_core.dart` can tree-shake polygon data.
class AlgeriaGeometry {
  AlgeriaGeometry._() {
    final geo = AlgeriaGeo.instance;
    final map = <String, WilayaPolygon>{};
    for (final entry in kWilayaSvgPaths.entries) {
      final code = entry.key;
      final d = entry.value;
      final rings = SvgPathRingDecoder.decode(d);
      final bounds = geo.wilayasByCode[code]?.bounds ?? _boundsOf(rings);
      map[code] = WilayaPolygon(
        code: code,
        svgPathData: d,
        rings: rings,
        bounds: bounds,
      );
    }
    polygonsByCode = Map<String, WilayaPolygon>.unmodifiable(map);
  }

  /// Lazily initialized global singleton instance.
  static final AlgeriaGeometry instance = AlgeriaGeometry._();

  /// Returns the shared [AlgeriaGeometry.instance].
  factory AlgeriaGeometry() => instance;

  /// All 69 decoded wilaya polygons keyed by zero-padded code (`"01"`..`"69"`).
  late final Map<String, WilayaPolygon> polygonsByCode;

  /// Returns the vector polygon for [wilayaCode], or `null` if unknown.
  WilayaPolygon? polygonFor(String wilayaCode) =>
      polygonsByCode[padWilayaCode(wilayaCode)];

  /// Offline point-in-polygon lookup in SVG canvas space (`0..10000` × `0..9999`).
  Wilaya? wilayaAtSvgPoint(double x, double y) {
    final geo = AlgeriaGeo.instance;
    for (final w in geo.wilayas) {
      final poly = polygonsByCode[w.code];
      if (poly != null && poly.containsSvgPoint(x, y)) {
        return w;
      }
    }
    return null;
  }

  /// True offline point-in-polygon reverse geocoding for WGS84 GPS coordinates.
  ///
  /// Projects `(latitude, longitude)` through Web Mercator and tests exact
  /// polygon containment across all 69 wilayas. Returns `null` if the point
  /// falls outside Algeria's borders (e.g. Mediterranean Sea or neighboring country).
  Wilaya? wilayaAtCoordinate(double latitude, double longitude) {
    final pt = AlgeriaGeo.instance.bbox.project(latitude, longitude);
    return wilayaAtSvgPoint(pt.x, pt.y);
  }

  /// Fast O(1) polygon geofence check: whether WGS84 `(latitude, longitude)`
  /// lies inside [wilayaCode]'s boundaries.
  bool isInsideWilaya(String wilayaCode, double latitude, double longitude) {
    final poly = polygonFor(wilayaCode);
    if (poly == null) return false;
    final pt = AlgeriaGeo.instance.bbox.project(latitude, longitude);
    return poly.containsSvgPoint(pt.x, pt.y);
  }

  static GeoRect _boundsOf(List<PolygonRing> rings) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final r in rings) {
      for (var i = 0; i < r.length; i++) {
        final x = r.xs[i];
        final y = r.ys[i];
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
    return GeoRect(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }
}
