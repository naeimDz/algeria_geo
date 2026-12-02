import 'dart:io';

import 'package:algeria_geo_core/geometry.dart';

/// Micro-benchmarks for `algeria_geo_core` (cold init, geofencing, proximity,
/// legacy migration, and adjacency graph queries).
///
/// Run with `dart run tool/benchmark.dart` (JIT) or compile with `dart compile exe`.
void main() {
  stdout.writeln('=== algeria_geo_core Benchmarks ===');
  stdout.writeln(
      'Dart: ${Platform.version.split(' ').first} | OS: ${Platform.operatingSystem}');
  stdout.writeln('');

  // 1. Cold initialization timings
  final swGeo = Stopwatch()..start();
  final geo = AlgeriaGeo.instance;
  swGeo.stop();

  final swGeom = Stopwatch()..start();
  final geom = AlgeriaGeometry.instance;
  swGeom.stop();

  stdout.writeln(
    'Cold init | AlgeriaGeo (69/538/1,541):      '
    '${(swGeo.elapsedMicroseconds / 1000.0).toStringAsFixed(2)} ms',
  );
  stdout.writeln(
    'Cold init | AlgeriaGeometry (69 polygons):  '
    '${(swGeom.elapsedMicroseconds / 1000.0).toStringAsFixed(2)} ms',
  );
  stdout.writeln('');

  // Sample coordinates spanning North, Highlands, South, and Mediterranean Sea.
  const coords = <(double, double)>[
    (36.7538, 3.0588), // Algiers (16)
    (35.2140, 4.1790), // Bou Saada (68)
    (34.1128, 2.1023), // Aflou (59)
    (35.6971, -0.6308), // Oran (31)
    (22.7850, 5.5228), // Tamanrasset (11)
    (27.6711, -8.1474), // Tindouf (37)
    (38.5000, 3.0000), // Mediterranean Sea (outside borders -> null)
  ];

  // 2. Offline Point-in-Polygon (`wilayaAtCoordinate`)
  _bench(
    'wilayaAtCoordinate (Ray-Casting)',
    warmup: 500,
    iterations: 5000,
    action: (i) {
      final pt = coords[i % coords.length];
      return geom.wilayaAtCoordinate(pt.$1, pt.$2)?.code;
    },
  );

  // 3. Linear Haversine nearest commune (1,541 points)
  _bench(
    'findNearestCommune (linear 1,541 Haversine)',
    warmup: 100,
    iterations: 1000,
    action: (i) {
      final pt = coords[i % coords.length];
      return geo.findNearestCommune(pt.$1, pt.$2).commune.code;
    },
  );

  // 4. Radius query (30 km around Algiers / Bou Saada / Oran)
  _bench(
    'communesWithinRadius (30 km, linear 1,541)',
    warmup: 100,
    iterations: 1000,
    action: (i) {
      final pt = coords[i % 4];
      return geo.communesWithinRadius(pt.$1, pt.$2, radiusKm: 30.0).length;
    },
  );

  // 5. Legacy 58 -> 69 migration
  const legacyCases = <(String, String)>[
    ('28', 'بوسعادة'),
    ('03', 'Aflou'),
    ('17', 'Ain Oussera'),
    ('16', 'Bab El Oued'),
    ('05', 'Barika'),
  ];
  _bench(
    'migrateLegacyAddress (58 -> 69)',
    warmup: 200,
    iterations: 2000,
    action: (i) {
      final c = legacyCases[i % legacyCases.length];
      return geo
          .migrateLegacyAddress(
            legacyWilayaCode: c.$1,
            communeQuery: c.$2,
            fromEra: 58,
          )
          ?.resolvedWilaya
          .code;
    },
  );

  // 6. Adjacency Graph BFS (`shortestWilayaPath` & `wilayasWithinHops`)
  _bench(
    'shortestWilayaPath (BFS 16 -> 11)',
    warmup: 500,
    iterations: 10000,
    action: (_) => geo.shortestWilayaPath('16', '11').length,
  );

  _bench(
    'wilayasWithinHops (68, maxHops=2)',
    warmup: 500,
    iterations: 10000,
    action: (_) => geo.wilayasWithinHops('68', maxHops: 2).length,
  );

  _bench(
    'isContiguousSubset (8 wilayas)',
    warmup: 500,
    iterations: 10000,
    action: (_) => geo.isContiguousSubset(
      const ['68', '28', '17', '07', '60', '65', '66', '51'],
    ),
  );
}

void _bench(
  String label, {
  required int warmup,
  required int iterations,
  required Object? Function(int i) action,
}) {
  Object? sink;
  for (var i = 0; i < warmup; i++) {
    sink = action(i);
  }

  final samplesUs = List<int>.filled(iterations, 0);
  final totalSw = Stopwatch()..start();
  final itemSw = Stopwatch();
  for (var i = 0; i < iterations; i++) {
    itemSw
      ..reset()
      ..start();
    sink = action(i);
    itemSw.stop();
    samplesUs[i] = itemSw.elapsedMicroseconds;
  }
  totalSw.stop();

  samplesUs.sort();
  final meanUs = totalSw.elapsedMicroseconds / iterations;
  final p50Us = samplesUs[iterations ~/ 2];
  final p95Us = samplesUs[(iterations * 95) ~/ 100];
  final opsPerSec =
      meanUs > 0 ? (1000000.0 / meanUs).toStringAsFixed(0) : 'inf';

  if (sink == Object()) stdout.write(''); // Prevent dead-code elimination.

  stdout.writeln(
    '${label.padRight(44)} | '
    'mean=${meanUs.toStringAsFixed(1).padLeft(6)} µs | '
    'p50=${p50Us.toString().padLeft(4)} µs | '
    'p95=${p95Us.toString().padLeft(4)} µs | '
    '$opsPerSec ops/s',
  );
}
