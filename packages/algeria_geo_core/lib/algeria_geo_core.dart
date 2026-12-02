/// Pure Dart offline geospatial core for Algeria's 69 wilayas, 538 indexed
/// daïras, and 1,541 communes.
///
/// This lightweight entrypoint intentionally excludes SVG polygon geometry so
/// backend services and CLI tools can tree-shake map vertices. For offline
/// point-in-polygon geofencing and polygon rings, import
/// `package:algeria_geo_core/geometry.dart`.
library;

export 'src/algeria_geo.dart';
export 'src/models.dart';
export 'src/text_normalizer.dart';
