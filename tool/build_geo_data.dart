import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// Build-time geospatial generator for `algeria_geo_core`.
///
/// Reads raw datasets from `data/` and computes:
/// 1. Exact polygon rings from `data/algeria-69.svg`
/// 2. Mapbox Polylabel (Pole of Inaccessibility) visual centers for all 69 wilayas
/// 3. Verified Wilaya Adjacency Graph (shared/touching polygon borders)
/// 4. Bounding boxes and shoelace areas
/// 5. Compact Pure Dart generated tables in `packages/algeria_geo_core/lib/src/generated/`
void main() {
  final root = Directory.current;
  final dataDir = Directory('${root.path}/data');
  final outDir = Directory(
    '${root.path}/packages/algeria_geo_core/lib/src/generated',
  );
  outDir.createSync(recursive: true);

  final svgText = File('${dataDir.path}/algeria-69.svg').readAsStringSync();
  final wilayasRaw =
      jsonDecode(File('${dataDir.path}/wilayas.json').readAsStringSync())
          as List<dynamic>;
  final dairasRaw =
      jsonDecode(File('${dataDir.path}/dairas.json').readAsStringSync())
          as List<dynamic>;
  final communesRaw =
      jsonDecode(File('${dataDir.path}/communes.json').readAsStringSync())
          as List<dynamic>;

  final parsedSvg = _parseSvg(svgText);
  if (parsedSvg.shapes.length != 69) {
    stderr.writeln('Expected 69 SVG shapes, got ${parsedSvg.shapes.length}');
    exit(1);
  }

  // Compute Polylabel, bounds, and area for each wilaya.
  final computedByCode = <String, _ComputedPolygon>{};
  for (final entry in parsedSvg.shapes.entries) {
    final code = entry.key;
    final shape = entry.value;
    final rings = _decodeSvgRings(shape.d);
    if (rings.isEmpty) {
      stderr.writeln('Wilaya $code has empty polygon rings!');
      exit(1);
    }
    // Use largest ring by absolute area for Polylabel placement.
    var primaryRing = rings.first;
    var maxArea = _ringArea(primaryRing).abs();
    var totalArea = 0.0;
    for (final ring in rings) {
      final a = _ringArea(ring).abs();
      totalArea += a;
      if (a > maxArea) {
        maxArea = a;
        primaryRing = ring;
      }
    }
    final bounds = _computeBounds(rings);
    final polylabel = _polylabel(primaryRing, precision: 1.0);
    if (polylabel.distance <= 0) {
      stderr.writeln(
        'WARNING: Wilaya $code polylabel distance <= 0 (${polylabel.distance})',
      );
    }
    computedByCode[code] = _ComputedPolygon(
      code: code,
      d: shape.d,
      dairaCount: shape.dairaCount,
      communeCount: shape.communeCount,
      rings: rings,
      bounds: bounds,
      labelX: polylabel.x,
      labelY: polylabel.y,
      labelDistance: polylabel.distance,
      svgArea: totalArea,
    );
  }

  // Compute pairwise polygon border distances to extract the Wilaya Adjacency Graph.
  // Two wilayas are adjacent if their boundaries touch or lie within `borderThreshold`
  // in the 10000x9999 SVG space (10 units ~= 2 km).
  const double borderThreshold = 12.0;
  final codes = computedByCode.keys.toList()..sort();
  final adjacency = <String, List<String>>{
    for (final c in codes) c: <String>[],
  };
  final nearMisses = <String>[];

  for (var i = 0; i < codes.length; i++) {
    final a = computedByCode[codes[i]]!;
    for (var j = i + 1; j < codes.length; j++) {
      final b = computedByCode[codes[j]]!;
      if (!a.bounds.overlapsExpanded(b.bounds, 35.0)) continue;
      final dist = _minPolygonDistance(a.rings, b.rings);
      if (dist <= borderThreshold) {
        adjacency[a.code]!.add(b.code);
        adjacency[b.code]!.add(a.code);
      } else if (dist <= 30.0) {
        nearMisses.add(
          '${a.code}-${b.code}: ${dist.toStringAsFixed(2)}',
        );
      }
    }
  }

  for (final list in adjacency.values) {
    list.sort();
  }

  // Verify graph connectivity (all 69 wilayas reachable in 1 connected component).
  final visited = <String>{};
  final queue = Queue<String>()..add('16');
  visited.add('16');
  while (queue.isNotEmpty) {
    final cur = queue.removeFirst();
    for (final next in adjacency[cur]!) {
      if (visited.add(next)) {
        queue.add(next);
      }
    }
  }
  if (visited.length != 69) {
    stderr.writeln(
      'ERROR: Adjacency graph is disconnected! Reached ${visited.length}/69 wilayas.',
    );
    exit(1);
  }

  // Print diagnostic summary for geographic verification.
  stdout.writeln('=== Algeria 69 Build-Time Geo Report ===');
  stdout.writeln(
    'Connected component: ${visited.length}/69 | Total undirected edges: '
    '${adjacency.values.fold<int>(0, (s, l) => s + l.length) ~/ 2}',
  );
  if (nearMisses.isNotEmpty) {
    stdout.writeln(
      'Near-border non-adjacent pairs (12..30 SVG units): ${nearMisses.join(', ')}',
    );
  }
  for (final sample in [
    '16',
    '31',
    '25',
    '11',
    '37',
    '59',
    '60',
    '61',
    '62',
    '63',
    '64',
    '65',
    '66',
    '67',
    '68',
    '69'
  ]) {
    final poly = computedByCode[sample]!;
    stdout.writeln(
      'Wilaya $sample: neighbors=${adjacency[sample]} '
      'polylabel=(${poly.labelX.toStringAsFixed(1)}, ${poly.labelY.toStringAsFixed(1)}, d=${poly.labelDistance.toStringAsFixed(1)})',
    );
  }

  // Validate TSV-safety (`|` and `\n` must not appear in source strings).
  String sanitizeCell(Object? value) {
    final s = (value ?? '')
        .toString()
        .replaceAll('\r', '')
        .replaceAll('\n', ' ')
        .trim();
    if (s.contains('|')) {
      throw StateError('Unexpected pipe character in dataset value: $s');
    }
    return s;
  }

  // Build `geo_data.g.dart` (NO SVG path strings so backend users tree-shake geometry!).
  final wilayaRows = StringBuffer();
  for (final raw in wilayasRaw) {
    final m = raw as Map<String, dynamic>;
    final code = sanitizeCell(m['code']);
    final poly = computedByCode[code]!;
    final neighbors = adjacency[code]!.join(',');
    wilayaRows.writeln(
      [
        code,
        sanitizeCell(m['name_ar']),
        sanitizeCell(m['name_fr']),
        sanitizeCell(m['name_en']),
        sanitizeCell(m['phone_code']),
        (m['era'] as num).toInt().toString(),
        poly.dairaCount.toString(),
        poly.communeCount.toString(),
        poly.labelX.toStringAsFixed(2),
        poly.labelY.toStringAsFixed(2),
        poly.bounds.minX.toStringAsFixed(2),
        poly.bounds.minY.toStringAsFixed(2),
        poly.bounds.maxX.toStringAsFixed(2),
        poly.bounds.maxY.toStringAsFixed(2),
        poly.svgArea.toStringAsFixed(1),
        neighbors,
      ].join('|'),
    );
  }

  final dairaRows = StringBuffer();
  for (final raw in dairasRaw) {
    final m = raw as Map<String, dynamic>;
    dairaRows.writeln(
      [
        sanitizeCell(m['code']),
        sanitizeCell(m['wilaya_code']),
        sanitizeCell(m['name_ar']),
        sanitizeCell(m['name_fr']),
        sanitizeCell(m['name_en']),
        sanitizeCell(m['wilaya_code_58']),
        sanitizeCell(m['wilaya_code_48']),
      ].join('|'),
    );
  }

  final communeRows = StringBuffer();
  for (final raw in communesRaw) {
    final m = raw as Map<String, dynamic>;
    communeRows.writeln(
      [
        sanitizeCell(m['code']),
        sanitizeCell(m['daira_code']),
        sanitizeCell(m['wilaya_code']),
        sanitizeCell(m['wilaya_code_58']),
        sanitizeCell(m['wilaya_code_48']),
        sanitizeCell(m['name_ar']),
        sanitizeCell(m['name_fr']),
        sanitizeCell(m['name_en']),
        sanitizeCell(m['post_code']),
        ((m['latitude'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(6),
        ((m['longitude'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(6),
      ].join('|'),
    );
  }

  final geoDataCode = '''// GENERATED CODE - DO NOT MODIFY BY HAND.
// Generated by tool/build_geo_data.dart from data/*.json and data/algeria-69.svg.
// Includes precomputed Mapbox Polylabel centers and verified Wilaya Adjacency Graph.

/// SVG canvas width of `algeria-69.svg`.
const double kSvgCanvasWidth = ${parsedSvg.viewBoxWidth};

/// SVG canvas height of `algeria-69.svg`.
const double kSvgCanvasHeight = ${parsedSvg.viewBoxHeight};

/// WGS84 geographic bounding box matching `algeria-69.svg`.
const double kGeoMinLon = ${parsedSvg.minLon};
const double kGeoMinLat = ${parsedSvg.minLat};
const double kGeoMaxLon = ${parsedSvg.maxLon};
const double kGeoMaxLat = ${parsedSvg.maxLat};

/// Compact pipe-delimited table of Algeria's 69 wilayas with Polylabel & Adjacency.
/// Columns:
/// code|nameAr|nameFr|nameEn|phoneCode|era|dairaCount|communeCount|labelX|labelY|minX|minY|maxX|maxY|svgArea|neighborsCsv
const String kWilayasTable = r"""
${wilayaRows.toString().trimRight()}
""";

/// Compact pipe-delimited table of Algeria's 538 dairas.
/// Columns: code|wilayaCode|nameAr|nameFr|nameEn|wilayaCode58|wilayaCode48
const String kDairasTable = r"""
${dairaRows.toString().trimRight()}
""";

/// Compact pipe-delimited table of Algeria's 1,541 communes.
/// Columns: code|dairaCode|wilayaCode|wilayaCode58|wilayaCode48|nameAr|nameFr|nameEn|postCode|lat|lon
const String kCommunesTable = r"""
${communeRows.toString().trimRight()}
""";
''';

  File('${outDir.path}/geo_data.g.dart').writeAsStringSync(geoDataCode);

  // Build `geometry_data.g.dart` (imported ONLY by `geometry.dart` for tree-shaking).
  final geomBuf = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND.')
    ..writeln(
        '// Generated by tool/build_geo_data.dart from data/algeria-69.svg.')
    ..writeln('')
    ..writeln(
        '/// Compact SVG path definitions (`d` attribute) keyed by 69-system wilaya code.')
    ..writeln('const Map<String, String> kWilayaSvgPaths = <String, String>{');
  for (final code in codes) {
    final d = computedByCode[code]!.d;
    geomBuf.writeln("  '$code': '$d',");
  }
  geomBuf.writeln('};');

  File('${outDir.path}/geometry_data.g.dart')
      .writeAsStringSync(geomBuf.toString());

  stdout.writeln(
    'Generated geo_data.g.dart (${File('${outDir.path}/geo_data.g.dart').lengthSync()} bytes) '
    'and geometry_data.g.dart (${File('${outDir.path}/geometry_data.g.dart').lengthSync()} bytes).',
  );
}

// ---------------------------------------------------------------------------
// SVG Parser
// ---------------------------------------------------------------------------

class _RawShape {
  const _RawShape({
    required this.code,
    required this.dairaCount,
    required this.communeCount,
    required this.d,
  });

  final String code;
  final int dairaCount;
  final int communeCount;
  final String d;
}

class _ParsedSvg {
  const _ParsedSvg({
    required this.viewBoxWidth,
    required this.viewBoxHeight,
    required this.minLon,
    required this.minLat,
    required this.maxLon,
    required this.maxLat,
    required this.shapes,
  });

  final double viewBoxWidth;
  final double viewBoxHeight;
  final double minLon;
  final double minLat;
  final double maxLon;
  final double maxLat;
  final Map<String, _RawShape> shapes;
}

_ParsedSvg _parseSvg(String svg) {
  final vbMatch = RegExp(r'viewBox="([^"]+)"').firstMatch(svg);
  var vbW = 10000.0;
  var vbH = 9999.0;
  if (vbMatch != null) {
    final p = vbMatch
        .group(1)!
        .trim()
        .split(RegExp(r'[\s,]+'))
        .map(double.parse)
        .toList();
    if (p.length == 4) {
      vbW = p[2];
      vbH = p[3];
    }
  }

  final bboxMatch = RegExp(r'data-bbox="([^"]+)"').firstMatch(svg);
  var minLon = -8.6689;
  var minLat = 18.9681;
  var maxLon = 11.9973;
  var maxLat = 37.0883;
  if (bboxMatch != null) {
    final p = bboxMatch
        .group(1)!
        .trim()
        .split(RegExp(r'[\s,]+'))
        .map(double.parse)
        .toList();
    if (p.length == 4) {
      minLon = p[0];
      minLat = p[1];
      maxLon = p[2];
      maxLat = p[3];
    }
  }

  final pathTagRegex = RegExp(r'<path\b([^>]+?)/?>');
  final attrRegex = RegExp(r'([a-zA-Z0-9_-]+)="([^"]*)"');
  final shapes = <String, _RawShape>{};

  for (final m in pathTagRegex.allMatches(svg)) {
    final attrs = <String, String>{};
    for (final am in attrRegex.allMatches(m.group(1)!)) {
      attrs[am.group(1)!] = am.group(2)!;
    }
    final code = attrs['data-code'];
    final d = attrs['d'];
    if (code == null || d == null || d.isEmpty) continue;
    shapes[code] = _RawShape(
      code: code,
      dairaCount: int.tryParse(attrs['data-dairas'] ?? '') ?? 0,
      communeCount: int.tryParse(attrs['data-communes'] ?? '') ?? 0,
      d: d,
    );
  }

  return _ParsedSvg(
    viewBoxWidth: vbW,
    viewBoxHeight: vbH,
    minLon: minLon,
    minLat: minLat,
    maxLon: maxLon,
    maxLat: maxLat,
    shapes: shapes,
  );
}

class _Pt {
  const _Pt(this.x, this.y);
  final double x;
  final double y;
}

class _BBox {
  const _BBox(this.minX, this.minY, this.maxX, this.maxY);
  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  bool overlapsExpanded(_BBox other, double margin) {
    return minX - margin <= other.maxX &&
        maxX + margin >= other.minX &&
        minY - margin <= other.maxY &&
        maxY + margin >= other.minY;
  }
}

class _ComputedPolygon {
  const _ComputedPolygon({
    required this.code,
    required this.d,
    required this.dairaCount,
    required this.communeCount,
    required this.rings,
    required this.bounds,
    required this.labelX,
    required this.labelY,
    required this.labelDistance,
    required this.svgArea,
  });

  final String code;
  final String d;
  final int dairaCount;
  final int communeCount;
  final List<List<_Pt>> rings;
  final _BBox bounds;
  final double labelX;
  final double labelY;
  final double labelDistance;
  final double svgArea;
}

List<List<_Pt>> _decodeSvgRings(String d) {
  final tokenRegex = RegExp(
    r'([MmLlHhVvZz])|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)',
  );
  final tokens = tokenRegex.allMatches(d).map((m) => m.group(0)!).toList();
  final rings = <List<_Pt>>[];
  var current = <_Pt>[];

  var i = 0;
  var cmd = '';
  var curX = 0.0;
  var curY = 0.0;
  var startX = 0.0;
  var startY = 0.0;

  bool isCmd(String t) => t.length == 1 && 'MmLlHhVvZz'.contains(t);
  bool hasNum() => i < tokens.length && !isCmd(tokens[i]);
  double nextNum() => double.parse(tokens[i++]);

  void commitRing() {
    if (current.length >= 3) {
      rings.add(current);
    }
    current = <_Pt>[];
  }

  while (i < tokens.length) {
    final t = tokens[i];
    if (isCmd(t)) {
      cmd = t;
      i++;
      if (cmd == 'Z' || cmd == 'z') {
        curX = startX;
        curY = startY;
        commitRing();
        continue;
      }
    }
    if (cmd.isEmpty || !hasNum()) {
      if (!isCmd(t)) i++;
      continue;
    }
    switch (cmd) {
      case 'M':
        commitRing();
        curX = nextNum();
        curY = nextNum();
        startX = curX;
        startY = curY;
        current.add(_Pt(curX, curY));
        cmd = 'L';
      case 'm':
        commitRing();
        curX += nextNum();
        curY += nextNum();
        startX = curX;
        startY = curY;
        current.add(_Pt(curX, curY));
        cmd = 'l';
      case 'L':
        while (hasNum()) {
          curX = nextNum();
          curY = nextNum();
          current.add(_Pt(curX, curY));
        }
      case 'l':
        while (hasNum()) {
          curX += nextNum();
          curY += nextNum();
          current.add(_Pt(curX, curY));
        }
      case 'H':
        while (hasNum()) {
          curX = nextNum();
          current.add(_Pt(curX, curY));
        }
      case 'h':
        while (hasNum()) {
          curX += nextNum();
          current.add(_Pt(curX, curY));
        }
      case 'V':
        while (hasNum()) {
          curY = nextNum();
          current.add(_Pt(curX, curY));
        }
      case 'v':
        while (hasNum()) {
          curY += nextNum();
          current.add(_Pt(curX, curY));
        }
    }
  }
  commitRing();
  return rings;
}

_BBox _computeBounds(List<List<_Pt>> rings) {
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  for (final r in rings) {
    for (final p in r) {
      if (p.x < minX) minX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.x > maxX) maxX = p.x;
      if (p.y > maxY) maxY = p.y;
    }
  }
  return _BBox(minX, minY, maxX, maxY);
}

double _ringArea(List<_Pt> ring) {
  var area = 0.0;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    area += (ring[j].x + ring[i].x) * (ring[j].y - ring[i].y);
  }
  return area / 2.0;
}

// ---------------------------------------------------------------------------
// Mapbox Polylabel (Pole of Inaccessibility)
// ---------------------------------------------------------------------------

class _PolylabelResult {
  const _PolylabelResult(this.x, this.y, this.distance);
  final double x;
  final double y;
  final double distance;
}

class _Cell {
  _Cell(this.x, this.y, this.h, List<_Pt> ring)
      : d = _pointToRingSignedDist(x, y, ring) {
    max = d + h * math.sqrt2;
  }

  final double x;
  final double y;
  final double h;
  final double d;
  late final double max;
}

class _MaxHeap {
  final List<_Cell> _items = <_Cell>[];

  bool get isNotEmpty => _items.isNotEmpty;

  void push(_Cell cell) {
    _items.add(cell);
    var idx = _items.length - 1;
    while (idx > 0) {
      final parent = (idx - 1) >> 1;
      if (_items[idx].max <= _items[parent].max) break;
      final tmp = _items[idx];
      _items[idx] = _items[parent];
      _items[parent] = tmp;
      idx = parent;
    }
  }

  _Cell pop() {
    final top = _items.first;
    final last = _items.removeLast();
    if (_items.isNotEmpty) {
      _items[0] = last;
      var idx = 0;
      final len = _items.length;
      while (true) {
        final left = (idx << 1) + 1;
        final right = left + 1;
        var largest = idx;
        if (left < len && _items[left].max > _items[largest].max) {
          largest = left;
        }
        if (right < len && _items[right].max > _items[largest].max) {
          largest = right;
        }
        if (largest == idx) break;
        final tmp = _items[idx];
        _items[idx] = _items[largest];
        _items[largest] = tmp;
        idx = largest;
      }
    }
    return top;
  }
}

_PolylabelResult _polylabel(List<_Pt> ring, {double precision = 1.0}) {
  final bbox = _computeBounds([ring]);
  final width = bbox.maxX - bbox.minX;
  final height = bbox.maxY - bbox.minY;
  final cellSize = math.min(width, height);
  var h = cellSize / 2.0;

  if (cellSize == 0) {
    return _PolylabelResult(bbox.minX, bbox.minY, 0);
  }

  final heap = _MaxHeap();

  // Cover polygon bounding box with initial cells.
  for (var x = bbox.minX; x < bbox.maxX; x += cellSize) {
    for (var y = bbox.minY; y < bbox.maxY; y += cellSize) {
      heap.push(_Cell(x + h, y + h, h, ring));
    }
  }

  // Start with centroid cell as best candidate.
  var bestCell = _getCentroidCell(ring);
  final bboxCell =
      _Cell(bbox.minX + width / 2, bbox.minY + height / 2, 0, ring);
  if (bboxCell.d > bestCell.d) {
    bestCell = bboxCell;
  }

  while (heap.isNotEmpty) {
    final cell = heap.pop();
    if (cell.d > bestCell.d) {
      bestCell = cell;
    }
    if (cell.max - bestCell.d <= precision) continue;

    h = cell.h / 2.0;
    heap.push(_Cell(cell.x - h, cell.y - h, h, ring));
    heap.push(_Cell(cell.x + h, cell.y - h, h, ring));
    heap.push(_Cell(cell.x - h, cell.y + h, h, ring));
    heap.push(_Cell(cell.x + h, cell.y + h, h, ring));
  }

  return _PolylabelResult(bestCell.x, bestCell.y, bestCell.d);
}

_Cell _getCentroidCell(List<_Pt> ring) {
  var area = 0.0;
  var x = 0.0;
  var y = 0.0;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i];
    final b = ring[j];
    final f = a.x * b.y - b.x * a.y;
    x += (a.x + b.x) * f;
    y += (a.y + b.y) * f;
    area += f * 3.0;
  }
  if (area == 0) {
    return _Cell(ring.first.x, ring.first.y, 0, ring);
  }
  return _Cell(x / area, y / area, 0, ring);
}

double _pointToRingSignedDist(double px, double py, List<_Pt> ring) {
  var inside = false;
  var minDistSq = double.infinity;

  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i];
    final b = ring[j];
    if ((a.y > py) != (b.y > py) &&
        px < (b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x) {
      inside = !inside;
    }
    final distSq = _segDistSq(px, py, a.x, a.y, b.x, b.y);
    if (distSq < minDistSq) {
      minDistSq = distSq;
    }
  }
  return (inside ? 1.0 : -1.0) * math.sqrt(minDistSq);
}

double _segDistSq(
  double px,
  double py,
  double ax,
  double ay,
  double bx,
  double by,
) {
  var x = ax;
  var y = ay;
  var dx = bx - x;
  var dy = by - y;
  if (dx != 0 || dy != 0) {
    final t = ((px - x) * dx + (py - y) * dy) / (dx * dx + dy * dy);
    if (t > 1) {
      x = bx;
      y = by;
    } else if (t > 0) {
      x += dx * t;
      y += dy * t;
    }
  }
  dx = px - x;
  dy = py - y;
  return dx * dx + dy * dy;
}

// ---------------------------------------------------------------------------
// Polygon-to-Polygon Border Distance for Adjacency Extraction
// ---------------------------------------------------------------------------

double _minPolygonDistance(List<List<_Pt>> ringsA, List<List<_Pt>> ringsB) {
  var minDistSq = double.infinity;

  for (final ra in ringsA) {
    for (final rb in ringsB) {
      // Check vertices of A against segments of B.
      for (final pa in ra) {
        for (var i = 0, j = rb.length - 1; i < rb.length; j = i++) {
          final d2 = _segDistSq(
            pa.x,
            pa.y,
            rb[j].x,
            rb[j].y,
            rb[i].x,
            rb[i].y,
          );
          if (d2 < minDistSq) {
            minDistSq = d2;
            if (minDistSq <= 1.0) return math.sqrt(minDistSq);
          }
        }
      }
      // Check vertices of B against segments of A.
      for (final pb in rb) {
        for (var i = 0, j = ra.length - 1; i < ra.length; j = i++) {
          final d2 = _segDistSq(
            pb.x,
            pb.y,
            ra[j].x,
            ra[j].y,
            ra[i].x,
            ra[i].y,
          );
          if (d2 < minDistSq) {
            minDistSq = d2;
            if (minDistSq <= 1.0) return math.sqrt(minDistSq);
          }
        }
      }
    }
  }
  return math.sqrt(minDistSq);
}
