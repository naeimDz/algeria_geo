import 'dart:collection';

import 'generated/geo_data.g.dart';
import 'models.dart';
import 'text_normalizer.dart';

/// Synchronous, zero-dependency Pure Dart geospatial core for Algeria's
/// 69 wilayas, 538 indexed daïras, and 1,541 communes.
///
/// Works identically across Flutter, Dart VM servers (Dart Frog / Serverpod),
/// Web/Wasm, and CLI tools without `AssetBundle` or `dart:io`.
class AlgeriaGeo {
  AlgeriaGeo._() {
    final parsedDairas = <Daira>[];
    final dairasMap = <String, List<Daira>>{};
    for (final line in kDairasTable.split('\n')) {
      if (line.isEmpty) continue;
      final p = line.split('|');
      final d = Daira(
        code: p[0],
        wilayaCode: p[1],
        nameAr: p[2],
        nameFr: p[3],
        nameEn: p[4],
        wilayaCode58: p[5],
        wilayaCode48: p[6],
      );
      parsedDairas.add(d);
      dairasMap.putIfAbsent(d.wilayaCode, () => <Daira>[]).add(d);
    }

    final parsedCommunes = <Commune>[];
    final communesMap = <String, List<Commune>>{};
    final communeCodeMap = <String, Commune>{};
    final postCodeMap = <String, List<Commune>>{};
    for (final line in kCommunesTable.split('\n')) {
      if (line.isEmpty) continue;
      final p = line.split('|');
      final c = Commune(
        code: p[0],
        dairaCode: p[1],
        wilayaCode: p[2],
        wilayaCode58: p[3],
        wilayaCode48: p[4],
        nameAr: p[5],
        nameFr: p[6],
        nameEn: p[7],
        postCode: p[8],
        latitude: double.parse(p[9]),
        longitude: double.parse(p[10]),
      );
      parsedCommunes.add(c);
      communesMap.putIfAbsent(c.wilayaCode, () => <Commune>[]).add(c);
      communeCodeMap[c.code] = c;
      if (c.postCode.isNotEmpty) {
        postCodeMap.putIfAbsent(c.postCode, () => <Commune>[]).add(c);
      }
    }

    final parsedWilayas = <Wilaya>[];
    final wilayaCodeMap = <String, Wilaya>{};
    for (final line in kWilayasTable.split('\n')) {
      if (line.isEmpty) continue;
      final p = line.split('|');
      final neighbors = p[15].isEmpty
          ? const <String>[]
          : List<String>.unmodifiable(p[15].split(','));
      final w = Wilaya(
        code: p[0],
        nameAr: p[1],
        nameFr: p[2],
        nameEn: p[3],
        phoneCode: p[4],
        era: WilayaEra.fromInt(int.parse(p[5])),
        dairaCount: int.parse(p[6]),
        communeCount: int.parse(p[7]),
        labelCenter: GeoPoint(double.parse(p[8]), double.parse(p[9])),
        bounds: GeoRect(
          minX: double.parse(p[10]),
          minY: double.parse(p[11]),
          maxX: double.parse(p[12]),
          maxY: double.parse(p[13]),
        ),
        svgArea: double.parse(p[14]),
        neighborCodes: neighbors,
      );
      parsedWilayas.add(w);
      wilayaCodeMap[w.code] = w;
    }

    wilayas = List<Wilaya>.unmodifiable(parsedWilayas);
    wilayasByCode = Map<String, Wilaya>.unmodifiable(wilayaCodeMap);
    dairas = List<Daira>.unmodifiable(parsedDairas);
    dairasByWilaya = Map<String, List<Daira>>.unmodifiable({
      for (final e in dairasMap.entries)
        e.key: List<Daira>.unmodifiable(e.value),
    });
    communes = List<Commune>.unmodifiable(parsedCommunes);
    communesByWilaya = Map<String, List<Commune>>.unmodifiable({
      for (final e in communesMap.entries)
        e.key: List<Commune>.unmodifiable(e.value),
    });
    communesByCode = Map<String, Commune>.unmodifiable(communeCodeMap);
    communesByPostCode = Map<String, List<Commune>>.unmodifiable({
      for (final e in postCodeMap.entries)
        e.key: List<Commune>.unmodifiable(e.value),
    });
  }

  /// Lazily initialized global singleton instance.
  static final AlgeriaGeo instance = AlgeriaGeo._();

  /// Returns the shared [AlgeriaGeo.instance].
  factory AlgeriaGeo() => instance;

  /// SVG canvas bounds (`0..10000` × `0..9999`).
  GeoRect get viewBox => const GeoRect(
        minX: 0,
        minY: 0,
        maxX: kSvgCanvasWidth,
        maxY: kSvgCanvasHeight,
      );

  /// WGS84 geographic bounding box matching [viewBox].
  GeoBoundingBox get bbox => GeoBoundingBox.algeriaDefault;

  /// All 69 wilayas sorted by official code (`"01"`..`"69"`).
  late final List<Wilaya> wilayas;

  /// Fast O(1) wilaya lookup by zero-padded code (`"01"`..`"69"`).
  late final Map<String, Wilaya> wilayasByCode;

  /// All 538 indexed daïras across Algeria.
  ///
  /// Note: Algiers (`"16"`) is organized into circonscriptions administratives
  /// rather than standard daïras and therefore has `0` entries in this table.
  late final List<Daira> dairas;

  /// Daïras grouped by 69-system wilaya code.
  late final Map<String, List<Daira>> dairasByWilaya;

  /// All 1,541 communes across Algeria.
  late final List<Commune> communes;

  /// Communes grouped by 69-system wilaya code.
  late final Map<String, List<Commune>> communesByWilaya;

  /// Fast O(1) commune lookup by ONS commune code.
  late final Map<String, Commune> communesByCode;

  /// Fast lookup of communes sharing a 5-digit postal code.
  late final Map<String, List<Commune>> communesByPostCode;

  // -------------------------------------------------------------------------
  // Lookups & Bilingual Search (with Algerian Aliases)
  // -------------------------------------------------------------------------

  /// Looks up a wilaya by numeric or zero-padded code (`"6"` or `"06"`).
  Wilaya? wilayaByCode(String code) => wilayasByCode[padWilayaCode(code)];

  /// Returns all wilayas created during [era].
  List<Wilaya> wilayasByEra(WilayaEra era) =>
      wilayas.where((w) => w.era == era).toList(growable: false);

  /// Returns all daïras belonging to [wilayaCode] (empty for Algiers `"16"`).
  List<Daira> dairasOf(String wilayaCode) =>
      dairasByWilaya[padWilayaCode(wilayaCode)] ?? const <Daira>[];

  /// Returns all communes belonging to [wilayaCode].
  List<Commune> communesOf(String wilayaCode) =>
      communesByWilaya[padWilayaCode(wilayaCode)] ?? const <Commune>[];

  /// Returns all communes matching a 5-digit Algérie Poste [postCode].
  List<Commune> communesByPostalCode(String postCode) =>
      communesByPostCode[postCode.trim()] ?? const <Commune>[];

  /// Searches wilayas by code, phone code, Algerian aliases (`BBA`, `SBA`,
  /// `Wargla`, `Boussaada`), and normalized Arabic/French/English names.
  List<Wilaya> searchWilayas(String query, {WilayaEra? eraFilter}) {
    final normalized = normalizeGeoText(query);
    final aliasTarget = kAlgeriaWilayaAliases[normalized];
    return wilayas.where((w) {
      if (eraFilter != null && w.era != eraFilter) return false;
      if (normalized.isEmpty) return true;
      if (aliasTarget != null && w.code == aliasTarget) return true;
      return w.code.contains(normalized) ||
          w.phoneCode.contains(normalized) ||
          normalizeGeoText(w.nameAr).contains(normalized) ||
          normalizeGeoText(w.nameFr).contains(normalized) ||
          normalizeGeoText(w.nameEn).contains(normalized);
    }).toList(growable: false);
  }

  /// Searches communes by Arabic/French/English name, ONS code, or postal code.
  List<Commune> searchCommunes(String query, {String? wilayaCode}) {
    final normalized = normalizeGeoText(query);
    final pool = wilayaCode == null ? communes : communesOf(wilayaCode);
    if (normalized.isEmpty) return pool;
    return pool.where((c) {
      return c.code.contains(normalized) ||
          c.postCode.contains(normalized) ||
          normalizeGeoText(c.nameAr).contains(normalized) ||
          normalizeGeoText(c.nameFr).contains(normalized) ||
          normalizeGeoText(c.nameEn).contains(normalized);
    }).toList(growable: false);
  }

  // -------------------------------------------------------------------------
  // Wilaya Adjacency Graph & BFS Topology
  // -------------------------------------------------------------------------

  /// Returns all wilayas directly bordering [wilayaCode] in the 69-wilaya map.
  List<Wilaya> neighborsOf(String wilayaCode) {
    final w = wilayaByCode(wilayaCode);
    if (w == null) return const <Wilaya>[];
    return w.neighborCodes
        .map((c) => wilayasByCode[c])
        .whereType<Wilaya>()
        .toList(growable: false);
  }

  /// Whether [codeA] and [codeB] share a land border in the 69-wilaya system.
  bool areAdjacent(String codeA, String codeB) {
    final a = wilayaByCode(codeA);
    if (a == null) return false;
    return a.neighborCodes.contains(padWilayaCode(codeB));
  }

  /// Returns all wilayas reachable from [originCode] within [maxHops] border
  /// crossings, mapped to their exact shortest hop distance (`0..maxHops`).
  Map<Wilaya, int> wilayasWithinHops(
    String originCode, {
    int maxHops = 1,
    bool includeOrigin = false,
  }) {
    final start = wilayaByCode(originCode);
    if (start == null || maxHops < 0) return const <Wilaya, int>{};

    final distances = <String, int>{start.code: 0};
    final queue = Queue<String>()..add(start.code);

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      final dist = distances[current]!;
      if (dist >= maxHops) continue;
      final wilaya = wilayasByCode[current]!;
      for (final nextCode in wilaya.neighborCodes) {
        if (!distances.containsKey(nextCode)) {
          distances[nextCode] = dist + 1;
          queue.add(nextCode);
        }
      }
    }

    final result = <Wilaya, int>{};
    for (final entry in distances.entries) {
      if (!includeOrigin && entry.value == 0) continue;
      final w = wilayasByCode[entry.key];
      if (w != null) result[w] = entry.value;
    }
    return Map<Wilaya, int>.unmodifiable(result);
  }

  /// Computes a shortest border-crossing chain of wilayas from [fromCode] to
  /// [toCode] (inclusive) using unweighted BFS on the 69-wilaya adjacency graph.
  List<Wilaya> shortestWilayaPath(String fromCode, String toCode) {
    final start = wilayaByCode(fromCode);
    final goal = wilayaByCode(toCode);
    if (start == null || goal == null) return const <Wilaya>[];
    if (start.code == goal.code) return <Wilaya>[start];

    final parent = <String, String?>{start.code: null};
    final queue = Queue<String>()..add(start.code);

    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      if (cur == goal.code) break;
      for (final next in wilayasByCode[cur]!.neighborCodes) {
        if (!parent.containsKey(next)) {
          parent[next] = cur;
          queue.add(next);
        }
      }
    }

    if (!parent.containsKey(goal.code)) return const <Wilaya>[];
    final path = <Wilaya>[];
    String? step = goal.code;
    while (step != null) {
      path.add(wilayasByCode[step]!);
      step = parent[step];
    }
    return List<Wilaya>.unmodifiable(path.reversed);
  }

  /// Whether the subset [wilayaCodes] forms a single geographically contiguous
  /// region (no disconnected islands) on the 69-wilaya adjacency graph.
  bool isContiguousSubset(Iterable<String> wilayaCodes) {
    final target =
        wilayaCodes.map(padWilayaCode).where(wilayasByCode.containsKey).toSet();
    if (target.length <= 1) return true;
    final start = target.first;
    final visited = <String>{start};
    final queue = Queue<String>()..add(start);
    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      for (final neighbor in wilayasByCode[cur]!.neighborCodes) {
        if (target.contains(neighbor) && visited.add(neighbor)) {
          queue.add(neighbor);
        }
      }
    }
    return visited.length == target.length;
  }

  /// Great-circle Haversine distance (km) between the Polylabel centers of
  /// two wilayas.
  double? distanceBetweenWilayasKm(String codeA, String codeB) {
    final a = wilayaByCode(codeA);
    final b = wilayaByCode(codeB);
    if (a == null || b == null) return null;
    final ca = a.centerCoordinate;
    final cb = b.centerCoordinate;
    return GeoBoundingBox.distanceKm(
      ca.latitude,
      ca.longitude,
      cb.latitude,
      cb.longitude,
    );
  }

  // -------------------------------------------------------------------------
  // Legacy 48/58 -> 69 Address Migration
  // -------------------------------------------------------------------------

  /// Migrates a commune by its official ONS [communeCode] to the 69-wilaya system.
  WilayaMigrationResult? migrateCommuneCodeTo69(
    String communeCode, {
    int fromEra = 58,
  }) {
    final commune = communesByCode[communeCode.trim()];
    if (commune == null) return null;
    final resolved = wilayasByCode[commune.wilayaCode];
    if (resolved == null) return null;
    final legacyCode =
        fromEra == 48 ? commune.wilayaCode48 : commune.wilayaCode58;
    return WilayaMigrationResult(
      fromEra: fromEra,
      legacyWilayaCode: legacyCode,
      resolvedWilaya: resolved,
      commune: commune,
      wasPromoted: legacyCode != resolved.code,
      reason: legacyCode == resolved.code
          ? 'Commune remained in wilaya ${resolved.code} (${resolved.nameFr}).'
          : 'Commune ${commune.nameFr} migrated from wilaya $legacyCode to ${resolved.code} (${resolved.nameFr}).',
    );
  }

  /// Resolves a legacy 48- or 58-wilaya address (`legacyWilayaCode` + optional
  /// postal code, commune, or daïra) into the current 69-wilaya division.
  WilayaMigrationResult? migrateLegacyAddress({
    required String legacyWilayaCode,
    String? communeQuery,
    String? dairaQuery,
    String? postCode,
    int fromEra = 58,
  }) {
    final legacy = padWilayaCode(legacyWilayaCode);

    bool matchesLegacy(Commune c) =>
        fromEra == 48 ? c.wilayaCode48 == legacy : c.wilayaCode58 == legacy;

    if (postCode != null && postCode.trim().isNotEmpty) {
      final byPost = communesByPostalCode(postCode).where(matchesLegacy);
      if (byPost.isNotEmpty) {
        return migrateCommuneCodeTo69(byPost.first.code, fromEra: fromEra);
      }
    }

    if (communeQuery != null && communeQuery.trim().isNotEmpty) {
      final q = normalizeGeoText(communeQuery);
      final candidates = communes.where(matchesLegacy);
      final exact = candidates.where(
        (c) =>
            normalizeGeoText(c.nameAr) == q ||
            normalizeGeoText(c.nameFr) == q ||
            normalizeGeoText(c.nameEn) == q ||
            c.code == communeQuery.trim(),
      );
      final match = exact.isNotEmpty
          ? exact.first
          : candidates
              .where(
                (c) =>
                    normalizeGeoText(c.nameAr).contains(q) ||
                    normalizeGeoText(c.nameFr).contains(q) ||
                    normalizeGeoText(c.nameEn).contains(q),
              )
              .firstOrNull;
      if (match != null) {
        return migrateCommuneCodeTo69(match.code, fromEra: fromEra);
      }
    }

    if (dairaQuery != null && dairaQuery.trim().isNotEmpty) {
      final q = normalizeGeoText(dairaQuery);
      final matchedDaira = dairas
          .where(
            (d) =>
                (fromEra == 48
                    ? d.wilayaCode48 == legacy
                    : d.wilayaCode58 == legacy) &&
                (normalizeGeoText(d.nameAr).contains(q) ||
                    normalizeGeoText(d.nameFr).contains(q) ||
                    normalizeGeoText(d.nameEn).contains(q) ||
                    d.code == dairaQuery.trim()),
          )
          .firstOrNull;
      if (matchedDaira != null) {
        final resolved = wilayasByCode[matchedDaira.wilayaCode];
        if (resolved != null) {
          return WilayaMigrationResult(
            fromEra: fromEra,
            legacyWilayaCode: legacy,
            resolvedWilaya: resolved,
            daira: matchedDaira,
            wasPromoted: legacy != resolved.code,
            reason: legacy == resolved.code
                ? 'Daïra ${matchedDaira.nameFr} remained in wilaya ${resolved.code}.'
                : 'Daïra ${matchedDaira.nameFr} migrated from wilaya $legacy to ${resolved.code} (${resolved.nameFr}).',
          );
        }
      }
    }

    final fallback = wilayasByCode[legacy];
    if (fallback == null) return null;
    return WilayaMigrationResult(
      fromEra: fromEra,
      legacyWilayaCode: legacy,
      resolvedWilaya: fallback,
      wasPromoted: false,
      reason:
          'No promoted commune/daïra specified; kept wilaya ${fallback.code}.',
    );
  }

  // -------------------------------------------------------------------------
  // Proximity & Radius Search (Offline Haversine)
  // -------------------------------------------------------------------------

  /// Finds the nearest commune across all 1,541 WGS84 points using Haversine distance.
  NearestCommuneMatch findNearestCommune(double latitude, double longitude) {
    Commune? best;
    var bestDist = double.infinity;
    for (final c in communes) {
      final dist = GeoBoundingBox.distanceKm(
        latitude,
        longitude,
        c.latitude,
        c.longitude,
      );
      if (dist < bestDist) {
        bestDist = dist;
        best = c;
      }
    }
    final chosen = best ?? communes.first;
    final wilaya = wilayasByCode[chosen.wilayaCode] ?? wilayas.first;
    return NearestCommuneMatch(
      commune: chosen,
      wilaya: wilaya,
      distanceKm: bestDist,
    );
  }

  /// Returns all communes within [radiusKm] of `(latitude, longitude)`, sorted
  /// from closest to farthest.
  List<NearestCommuneMatch> communesWithinRadius(
    double latitude,
    double longitude, {
    required double radiusKm,
    int? limit,
  }) {
    final matches = <NearestCommuneMatch>[];
    for (final c in communes) {
      final dist = GeoBoundingBox.distanceKm(
        latitude,
        longitude,
        c.latitude,
        c.longitude,
      );
      if (dist <= radiusKm) {
        final w = wilayasByCode[c.wilayaCode];
        if (w != null) {
          matches.add(
            NearestCommuneMatch(commune: c, wilaya: w, distanceKm: dist),
          );
        }
      }
    }
    matches.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    if (limit != null && matches.length > limit) {
      return List<NearestCommuneMatch>.unmodifiable(matches.take(limit));
    }
    return List<NearestCommuneMatch>.unmodifiable(matches);
  }

  /// Pads single-digit wilaya codes (`"6"` -> `"06"`).
  static String padCode(String code) => padWilayaCode(code);

  /// Normalizes Arabic/French text for tolerant matching.
  static String normalizeText(String input) => normalizeGeoText(input);
}
