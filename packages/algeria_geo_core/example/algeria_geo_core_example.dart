import 'package:algeria_geo_core/geometry.dart';

void main() {
  final geo = AlgeriaGeo.instance;
  final geom = AlgeriaGeometry.instance;

  final migrated = geo.migrateLegacyAddress(
    legacyWilayaCode: '28',
    communeQuery: 'بوسعادة',
    fromEra: 58,
  );
  print(
    'Migration: 28 (بوسعادة) -> '
    '${migrated?.resolvedWilaya.code} ${migrated?.resolvedWilaya.nameAr} '
    '(promoted=${migrated?.wasPromoted})',
  );

  final borders = geo.neighborsOf('68').map((w) => '${w.code}:${w.nameFr}');
  print('Neighbors of 68: ${borders.join(', ')}');

  final path =
      geo.shortestWilayaPath('16', '11').map((w) => w.code).join(' -> ');
  print('Shortest border path 16 -> 11: $path');

  final gpsHit = geom.wilayaAtCoordinate(36.7538, 3.0588);
  print(
      'GPS (36.7538, 3.0588) inside wilaya: ${gpsHit?.code} ${gpsHit?.nameFr}');
}
