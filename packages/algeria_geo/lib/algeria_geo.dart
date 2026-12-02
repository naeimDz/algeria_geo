/// Interactive Flutter map and location picker SDK for Algeria's 69 wilayas
/// and 1,541 communes, built on top of `algeria_geo_core`.
///
/// Re-exports all Pure Dart models, adjacency graph queries, migration tools,
/// and offline point-in-polygon geofencing from `algeria_geo_core/geometry.dart`
/// alongside [AlgeriaMap], [AlgeriaMapController], [AlgeriaColorScale], and
/// [AlgeriaLocationPicker].
library;

export 'package:algeria_geo_core/geometry.dart';

export 'src/color_scale.dart';
export 'src/flutter_path_cache.dart';
export 'src/widgets/algeria_location_picker.dart';
export 'src/widgets/algeria_map.dart';
