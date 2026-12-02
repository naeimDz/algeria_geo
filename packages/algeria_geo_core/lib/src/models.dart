import 'dart:math' as math;

import 'generated/geo_data.g.dart';

/// Administrative reform wave in which an Algerian wilaya was created.
enum WilayaEra {
  /// Original 48 wilayas (`01`..`48`, 1984 division).
  historic48(48, '48 التاريخية', '1984 (48)'),

  /// Ten southern wilayas promoted in 2019 (`49`..`58`).
  expanded58(58, '58 (2019)', '2019 (+10)'),

  /// Eleven wilayas promoted in the 2025/2026 reform (`59`..`69`).
  reformed69(69, '69 الجديدة', '2025/26 (+11)');

  const WilayaEra(this.code, this.labelAr, this.labelFr);

  /// Numeric era identifier (`48`, `58`, or `69`).
  final int code;

  /// Arabic display label.
  final String labelAr;

  /// French display label.
  final String labelFr;

  /// Maps an integer era code (`48`, `58`, `69`) to [WilayaEra].
  static WilayaEra fromInt(int value) {
    return switch (value) {
      48 => WilayaEra.historic48,
      58 => WilayaEra.expanded58,
      _ => WilayaEra.reformed69,
    };
  }
}

/// Pure Dart immutable 2D point in SVG canvas space.
class GeoPoint {
  /// Creates a 2D point at ([x], [y]).
  const GeoPoint(this.x, this.y);

  /// Horizontal coordinate.
  final double x;

  /// Vertical coordinate.
  final double y;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'GeoPoint($x, $y)';
}

/// Pure Dart WGS84 geographic coordinate pair.
class LatLng {
  /// Creates a WGS84 coordinate in decimal degrees.
  const LatLng(this.latitude, this.longitude);

  /// Latitude in decimal degrees (`-90..90`).
  final double latitude;

  /// Longitude in decimal degrees (`-180..180`).
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is LatLng &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'LatLng($latitude, $longitude)';
}

/// Pure Dart axis-aligned bounding rectangle.
class GeoRect {
  /// Creates a rectangle spanning `[minX, maxX]` × `[minY, maxY]`.
  const GeoRect({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  /// Left edge.
  final double minX;

  /// Top edge.
  final double minY;

  /// Right edge.
  final double maxX;

  /// Bottom edge.
  final double maxY;

  /// Horizontal span.
  double get width => maxX - minX;

  /// Vertical span.
  double get height => maxY - minY;

  /// Geometric center of the bounding box.
  GeoPoint get center => GeoPoint((minX + maxX) / 2.0, (minY + maxY) / 2.0);

  /// Whether ([x], [y]) lies inside or on the boundary of this rectangle.
  bool contains(double x, double y) =>
      x >= minX && x <= maxX && y >= minY && y <= maxY;

  @override
  bool operator ==(Object other) =>
      other is GeoRect &&
      other.minX == minX &&
      other.minY == minY &&
      other.maxX == maxX &&
      other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, minY, maxX, maxY);
}

/// Geographic bounding box and Web Mercator projector matching Algeria's 69-wilaya map.
class GeoBoundingBox {
  /// Creates a geographic bounding box mapped onto an SVG canvas.
  const GeoBoundingBox({
    required this.minLon,
    required this.minLat,
    required this.maxLon,
    required this.maxLat,
    this.canvasWidth = kSvgCanvasWidth,
    this.canvasHeight = kSvgCanvasHeight,
  });

  /// Minimum longitude (west bound, degrees).
  final double minLon;

  /// Minimum latitude (south bound, degrees).
  final double minLat;

  /// Maximum longitude (east bound, degrees).
  final double maxLon;

  /// Maximum latitude (north bound, degrees).
  final double maxLat;

  /// SVG coordinate width.
  final double canvasWidth;

  /// SVG coordinate height.
  final double canvasHeight;

  /// Default WGS84 bounding box for Algeria (`algeria-69.svg` `data-bbox`).
  static const algeriaDefault = GeoBoundingBox(
    minLon: kGeoMinLon,
    minLat: kGeoMinLat,
    maxLon: kGeoMaxLon,
    maxLat: kGeoMaxLat,
  );

  /// Projects WGS84 `(latitude, longitude)` into the SVG Web Mercator space.
  GeoPoint project(double latitude, double longitude) {
    final yMin = _mercatorY(minLat);
    final yMax = _mercatorY(maxLat);
    final x = ((longitude - minLon) / (maxLon - minLon)) * canvasWidth;
    final y = ((yMax - _mercatorY(latitude)) / (yMax - yMin)) * canvasHeight;
    return GeoPoint(x, y);
  }

  /// Inverse-projects an SVG Web Mercator `(x, y)` point back to WGS84 [LatLng].
  LatLng unproject(double x, double y) {
    final yMin = _mercatorY(minLat);
    final yMax = _mercatorY(maxLat);
    final lon = minLon + (x / canvasWidth) * (maxLon - minLon);
    final mercY = yMax - (y / canvasHeight) * (yMax - yMin);
    final latRad = 2.0 * math.atan(math.exp(mercY)) - math.pi / 2.0;
    return LatLng(latRad * 180.0 / math.pi, lon);
  }

  /// Computes great-circle distance in kilometers between two WGS84 points.
  static double distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;

  static double _mercatorY(double latDeg) {
    final rad = latDeg.clamp(-85.0, 85.0) * math.pi / 180.0;
    return math.log(math.tan(math.pi / 4.0 + rad / 2.0));
  }
}

/// One of Algeria's 69 wilayas with Polylabel visual center and adjacency graph.
class Wilaya {
  /// Creates an immutable [Wilaya] record.
  const Wilaya({
    required this.code,
    required this.nameAr,
    required this.nameFr,
    required this.nameEn,
    required this.phoneCode,
    required this.era,
    required this.dairaCount,
    required this.communeCount,
    required this.labelCenter,
    required this.bounds,
    required this.svgArea,
    required this.neighborCodes,
  });

  /// Zero-padded official code (`"01"`..`"69"`).
  final String code;

  /// Official Arabic name.
  final String nameAr;

  /// Official French name.
  final String nameFr;

  /// ASCII/English transliterated name.
  final String nameEn;

  /// Landline telephone area code (e.g. `"021"`, `"035"`).
  final String phoneCode;

  /// Administrative wave in which this wilaya was created.
  final WilayaEra era;

  /// Number of daïras (`0` for Algiers `16`, which uses circonscriptions).
  final int dairaCount;

  /// Number of communes (baladiyat) attached to this wilaya.
  final int communeCount;

  /// Precomputed Mapbox Polylabel (Pole of Inaccessibility) in SVG space.
  ///
  /// Guaranteed to lie strictly inside the wilaya polygon and maximally
  /// distant from its borders, ideal for placing labels and badges.
  final GeoPoint labelCenter;

  /// Axis-aligned bounding rectangle of this wilaya in SVG space.
  final GeoRect bounds;

  /// Polygon area in SVG canvas square units (useful for relative density scaling).
  final double svgArea;

  /// Sorted zero-padded codes of all bordering wilayas in the 69-wilaya graph.
  final List<String> neighborCodes;

  /// WGS84 geographic coordinate corresponding to [labelCenter].
  LatLng get centerCoordinate =>
      GeoBoundingBox.algeriaDefault.unproject(labelCenter.x, labelCenter.y);
}

/// An Algerian daïra linked across the 69-, 58-, and 48-wilaya divisions.
class Daira {
  /// Creates an immutable [Daira] record.
  const Daira({
    required this.code,
    required this.wilayaCode,
    required this.nameAr,
    required this.nameFr,
    required this.nameEn,
    required this.wilayaCode58,
    required this.wilayaCode48,
  });

  /// Official daïra code.
  final String code;

  /// Current 69-wilaya code (`"01"`..`"69"`).
  final String wilayaCode;

  /// Arabic name.
  final String nameAr;

  /// French name.
  final String nameFr;

  /// English/ASCII name.
  final String nameEn;

  /// Parent wilaya code under the 58-wilaya (2019) division.
  final String wilayaCode58;

  /// Parent wilaya code under the 48-wilaya (1984) division.
  final String wilayaCode48;
}

/// An Algerian commune (baladiya) with postal code, WGS84 GPS, and era mapping.
class Commune {
  /// Creates an immutable [Commune] record.
  const Commune({
    required this.code,
    required this.dairaCode,
    required this.wilayaCode,
    required this.wilayaCode58,
    required this.wilayaCode48,
    required this.nameAr,
    required this.nameFr,
    required this.nameEn,
    required this.postCode,
    required this.latitude,
    required this.longitude,
  });

  /// Official ONS commune code.
  final String code;

  /// Parent daïra code (empty string for Algiers `16` communes).
  final String dairaCode;

  /// Current 69-wilaya code (`"01"`..`"69"`).
  final String wilayaCode;

  /// Parent wilaya code under the 58-wilaya (2019) division.
  final String wilayaCode58;

  /// Parent wilaya code under the 48-wilaya (1984) division.
  final String wilayaCode48;

  /// Arabic name.
  final String nameAr;

  /// French name.
  final String nameFr;

  /// English/ASCII name.
  final String nameEn;

  /// 5-digit Algérie Poste postal code.
  final String postCode;

  /// WGS84 latitude in decimal degrees.
  final double latitude;

  /// WGS84 longitude in decimal degrees.
  final double longitude;

  /// Convenience [LatLng] coordinate pair.
  LatLng get coordinate => LatLng(latitude, longitude);
}

/// Output of migrating a legacy 48- or 58-wilaya reference to the 69-wilaya system.
class WilayaMigrationResult {
  /// Creates a migration resolution report.
  const WilayaMigrationResult({
    required this.fromEra,
    required this.legacyWilayaCode,
    required this.resolvedWilaya,
    required this.wasPromoted,
    required this.reason,
    this.commune,
    this.daira,
  });

  /// Source era (`48` or `58`).
  final int fromEra;

  /// Original wilaya code supplied by the caller.
  final String legacyWilayaCode;

  /// Resolved current wilaya in the 69-wilaya division.
  final Wilaya resolvedWilaya;

  /// Whether the entity moved into a newly created wilaya (`code != legacy`).
  final bool wasPromoted;

  /// Human-readable audit reason describing how the mapping was resolved.
  final String reason;

  /// Matched commune if resolution occurred at commune level.
  final Commune? commune;

  /// Matched daïra if resolution occurred at daïra level.
  final Daira? daira;
}

/// Result of an offline WGS84 nearest-commune or radius search.
class NearestCommuneMatch {
  /// Creates a nearest-commune match.
  const NearestCommuneMatch({
    required this.commune,
    required this.wilaya,
    required this.distanceKm,
  });

  /// Closest commune found.
  final Commune commune;

  /// Parent 69-system wilaya of [commune].
  final Wilaya wilaya;

  /// Great-circle Haversine distance in kilometers.
  final double distanceKm;
}
