# Real-World Use Cases & End-to-End Scenarios

This guide walks through a complete production scenario showing how **`algeria_geo_core`** (Pure Dart backend/CLI) and **`algeria_geo`** (Flutter UI) work together across an Algerian multi-wilaya application — using every feature currently available in the SDK.

> **Try all scenarios interactively:** [Live Web Sandbox](https://naeimdz.github.io/algeria_geo/) ([source](https://github.com/naeimDz/algeria_geo/blob/main/packages/algeria_geo/example/lib/main.dart))

---

## Reference Scenario: National Logistics & E-Commerce Platform (`DzDispatch`)

Imagine building an e-commerce & courier platform operating across all **69 wilayas**:
- Your **Dart server / data pipeline** (`Dart Frog`, `Shelf`, `Serverpod`, or CLI) validates checkout addresses, migrates legacy `48/58` customer records, validates driver GPS check-ins offline, and checks regional delivery zone contiguity.
- Your **Flutter operations dashboard & mobile app** renders interactive 69-wilaya coverage maps, OKLab performance heatmaps, cascading AR/FR address pickers, and exports PNG charts for management reports.

---

### 1. Checkout Address Selection & Tolerant Bilingual Search (Flutter + Core)

**Problem:** Users type wilayas in Arabic (`بوسعادة`), French with or without accents (`Bejaia`), postal codes (`28030`), or local shorthand (`BBA`, `SBA`, `OEB`, `Wargla`, `Dzayer`).

**Flutter UI (`AlgeriaLocationPicker`):**

```dart
import 'package:algeria_geo/algeria_geo.dart';
import 'package:flutter/material.dart';

class CheckoutAddressStep extends StatelessWidget {
  const CheckoutAddressStep({super.key, required this.onSelected});

  final ValueChanged<AlgeriaLocationSelection> onSelected;

  @override
  Widget build(BuildContext context) {
    return AlgeriaLocationPicker(
      initialWilayaCode: '16',
      arabicPrimary: true, // Show Arabic first, false for French first
      onChanged: (selection) {
        final wilaya = selection.wilaya;
        final commune = selection.commune;
        debugPrint(
          'Selected: ${wilaya.code} ${wilaya.nameAr} / '
          '${commune?.nameFr} (${commune?.postCode})',
        );
        onSelected(selection);
      },
    );
  }
}
```

**Headless / Custom UI Lookup (`algeria_geo_core.dart`):**

```dart
import 'package:algeria_geo_core/algeria_geo_core.dart';

void searchExamples() {
  final geo = AlgeriaGeo.instance;

  // Accepts unpadded or padded codes ("6" -> "06")
  final bejaia = geo.wilayaByCode('6');

  // Normalized AR/FR/EN + Algerian aliases ("BBA" -> 34, "Wargla" -> 30)
  final matches = geo.searchWilayas('BBA');

  // Filter by administrative reform wave
  final newWilayas = geo.wilayasByEra(WilayaEra.reformed69); // 59..69

  // Commune & postal code lookups
  final communes = geo.searchCommunes('Bab El Oued', wilayaCode: '16');
  final byPostal = geo.communesByPostalCode('28030');

  // Note: Algiers ('16') uses circonscriptions administratives -> dairasOf('16') is empty
  final dairas = geo.dairasOf('68');

  print('${bejaia?.nameFr}, ${matches.first.code}, ${newWilayas.length}, '
      '${communes.length}, ${byPostal.length}, ${dairas.length}');
}
```

> **Tree-shaking tip for servers:** Importing `package:algeria_geo_core/algeria_geo_core.dart` excludes SVG polygon vertex tables from compiled backend/CLI binaries. Import `geometry.dart` only where point-in-polygon geofencing is needed.

---

### 2. Migrating Legacy `48 / 58` Customer Databases to `69` Wilayas (Backend / CLI)

**Problem:** Existing orders, ERPs, and CSV exports still store `wilaya_code: "28"` for Bou Saâda or `"03"` for Aflou. Silently overwriting `"28"` loses history; you need deterministic promotion with an audit trail.

```dart
import 'package:algeria_geo_core/algeria_geo_core.dart';

class NormalizedOrderAddress {
  NormalizedOrderAddress({
    required this.wilayaCode69,
    required this.wasPromoted,
    required this.auditNote,
    this.communeCode,
  });

  final String wilayaCode69;
  final bool wasPromoted;
  final String auditNote;
  final String? communeCode;
}

NormalizedOrderAddress migrateCustomerRecord({
  required String legacyWilayaCode,
  String? communeName,
  String? dairaName,
  String? postCode,
  int fromEra = 58,
}) {
  final geo = AlgeriaGeo.instance;

  final result = geo.migrateLegacyAddress(
    legacyWilayaCode: legacyWilayaCode,
    communeQuery: communeName,
    dairaQuery: dairaName,
    postCode: postCode,
    fromEra: fromEra,
  );

  if (result == null) {
    throw ArgumentError('Unknown legacy wilaya code: $legacyWilayaCode');
  }

  return NormalizedOrderAddress(
    wilayaCode69: result.resolvedWilaya.code, // e.g. '68' for Bou Saada
    wasPromoted: result.wasPromoted,          // true when code != legacy
    auditNote: result.reason,                 // human-readable audit log
    communeCode: result.commune?.code,
  );
}
```

If you already store official ONS commune codes, use the `O(1)` lookup:

```dart
final direct = AlgeriaGeo.instance.migrateCommuneCodeTo69('2812', fromEra: 58);
```

---

### 3. Offline Driver GPS Geofencing (Backend & Mobile)

**Problem:** Verify whether a courier's proof-of-delivery GPS coordinate lies inside the expected wilaya without calling Google Maps, Nominatim, or any external API.

```dart
import 'package:algeria_geo_core/geometry.dart';

void verifyCourierDropoff(double lat, double lon, String expectedWilayaCode) {
  final geom = AlgeriaGeometry.instance;

  // Reverse-geocode WGS84 coordinate to a Wilaya (null if outside Algeria)
  final detected = geom.wilayaAtCoordinate(lat, lon);
  if (detected == null) {
    print('Coordinate ($lat, $lon) is outside Algerian territory.');
    return;
  }

  // Direct single-wilaya geofence check
  final insideExpected = geom.isInsideWilaya(expectedWilayaCode, lat, lon);
  print('Detected: ${detected.code} ${detected.nameFr} | Expected match: $insideExpected');
}
```

> **Border tolerance note:** Bundled polygons are simplified for compact offline size. Coordinates within roughly **1–2 km** of an inter-wilaya border may resolve to the adjacent wilaya.

---

### 4. Regional Hub Dispatch, SLA Hop Rings & Zone Contiguity (Topology Graph)

**Problem:**
- Validate that a regional carrier's coverage zone has no disconnected island wilayas.
- Estimate border crossings (`shortestWilayaPath`) and straight-line hub distances (`distanceBetweenWilayasKm`).
- Expand fallback delivery coverage to 1-hop or 2-hop neighboring wilayas (`neighborsOf`, `wilayasWithinHops`).

```dart
import 'package:algeria_geo_core/algeria_geo_core.dart';

void planHubDispatch() {
  final geo = AlgeriaGeo.instance;

  // 1. Direct land neighbors of Bou Saâda (68)
  final directNeighbors = geo.neighborsOf('68');

  // 2. Multi-hop SLA rings (1 hop = neighboring, 2 hops = extended region)
  final slaRings = geo.wilayasWithinHops('68', maxHops: 2);
  final hop1Codes = slaRings.entries
      .where((e) => e.value == 1)
      .map((e) => e.key.code)
      .toList();

  // 3. Validate that a carrier delivery zone is geographically connected
  final validZone = geo.isContiguousSubset(const ['16', '09', '35', '42']); // true
  final splitZone = geo.isContiguousSubset(const ['16', '37']); // false (island)

  // 4. Shortest border-crossing chain and great-circle Polylabel distance
  final linehaulChain = geo.shortestWilayaPath('16', '11');
  final distanceKm = geo.distanceBetweenWilayasKm('16', '31');

  print('Neighbors=${directNeighbors.length} | Hop1=$hop1Codes | '
      'Valid=$validZone | Split=$splitZone | '
      'Chain=${linehaulChain.map((w) => w.code).join('->')} | '
      'Algiers-Oran=${distanceKm?.toStringAsFixed(0)} km');
}
```

---

### 5. Nearest Stop-Desk / Relay Point Search (Haversine Proximity)

**Problem:** Given a customer's GPS location, find the closest commune or list all communes within a `30 km` delivery radius.

```dart
import 'package:algeria_geo_core/algeria_geo_core.dart';

void findNearbyStopDesks(double customerLat, double customerLon) {
  final geo = AlgeriaGeo.instance;

  final nearest = geo.findNearestCommune(customerLat, customerLon);
  print(
    'Closest commune: ${nearest.commune.nameFr} (${nearest.wilaya.code}) '
    '— ${nearest.distanceKm.toStringAsFixed(1)} km away',
  );

  final within30Km = geo.communesWithinRadius(
    customerLat,
    customerLon,
    radiusKm: 30.0,
    limit: 5,
  );
  for (final match in within30Km) {
    print('  • ${match.commune.nameFr} (${match.commune.postCode}): '
        '${match.distanceKm.toStringAsFixed(1)} km');
  }
}
```

---

### 6. Operations Heatmap, Live Pins, Camera Focus & PNG Report Export (Flutter UI)

**Problem:** Build an executive operations map displaying order density or SLA deltas using perceptually uniform OKLab color scales, pulsing fleet pins, camera focus onto a wilaya cluster, and high-DPI PNG export for PDF reports.

```dart
import 'dart:typed_data';
import 'package:algeria_geo/algeria_geo.dart';
import 'package:flutter/material.dart';

class OperationsMapPanel extends StatefulWidget {
  const OperationsMapPanel({super.key});

  @override
  State<OperationsMapPanel> createState() => _OperationsMapPanelState();
}

class _OperationsMapPanelState extends State<OperationsMapPanel>
    with SingleTickerProviderStateMixin {
  final _controller = AlgeriaMapController();
  late final AnimationController _pulse;
  String _selectedCode = '68';

  // Example order volume per wilaya
  static const _ordersByWilaya = <String, num>{
    '16': 1420,
    '31': 980,
    '19': 740,
    '25': 690,
    '68': 320,
    '30': 430,
    '11': 140,
  };

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _exportReportImage() async {
    final Uint8List? pngBytes = await _controller.capturePngBytes(pixelRatio: 2.0);
    if (pngBytes == null || !mounted) return;
    // Attach pngBytes to a PDF report or share sheet
    debugPrint('Exported map PNG: ${pngBytes.length} bytes');
  }

  @override
  Widget build(BuildContext context) {
    final cluster = <String>{
      _selectedCode,
      ...AlgeriaGeo.instance.neighborsOf(_selectedCode).map((w) => w.code),
    };

    return Column(
      children: [
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
              onPressed: () => _controller.zoomToWilayas(cluster),
              child: const Text('Focus Neighbor Cluster'),
            ),
            OutlinedButton(
              onPressed: _controller.resetView,
              child: const Text('Reset View'),
            ),
            OutlinedButton(
              onPressed: _exportReportImage,
              child: const Text('Export PNG'),
            ),
          ],
        ),
        Expanded(
          child: AlgeriaMap.choropleth(
            controller: _controller,
            values: _ordersByWilaya,
            scale: const AlgeriaColorScale.sequential(
              Color(0xFF16324F),
              Color(0xFF10B981),
            ),
            selectedWilayaCode: _selectedCode,
            highlightedCodes: cluster,
            pins: const [
              AlgeriaMapPin(
                id: 'hub-68',
                latitude: 35.2140,
                longitude: 4.1790,
                color: Color(0xFFFBBF24),
                pulse: true,
              ),
            ],
            pulseAnimation: _pulse,
            onWilayaTap: (w) => setState(() => _selectedCode = w.code),
          ),
        ),
      ],
    );
  }
}
```

#### Choosing the Right `AlgeriaColorScale`

| Scale | When to Use |
| :--- | :--- |
| `AlgeriaColorScale.sequential(min, max)` | Counts, order volume, revenue, population density |
| `AlgeriaColorScale.diverging(low, mid, high, midpoint: 0)` | Profit/loss, YoY growth, SLA performance vs target |
| `AlgeriaColorScale.threshold(stops: [...], colors: [...])` | Discrete shipping zones, SLA bands, risk tiers (`colors.length == stops.length + 1`) |
| `AlgeriaColorScale.categorical(colorsByValue: {...})` | Region clusters, assigned carrier IDs, categorical status codes |
