# algeria_geo_core

[![CI](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml/badge.svg)](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml)
[![pub](https://img.shields.io/pub/v/algeria_geo_core.svg)](https://pub.dev/packages/algeria_geo_core)

Pure Dart, zero-dependency, offline geospatial dataset and query engine for Algeria's **69 wilayas**, **538 indexed daïras**, and **1,541 communes**.

Runs across Flutter, Dart VM servers, CLIs, and Web/Wasm with synchronous initialization (`AlgeriaGeo.instance`) and no `AssetBundle` or `dart:io` dependencies.

## Features

- **Administrative indexes:** Synchronous `O(1)` lookup for all 69 wilayas (`01`..`69`), 538 indexed daïras (*Algiers `16` uses circonscriptions administratives and has `0` entries*), and 1,541 communes with Algérie Poste postal codes and WGS84 coordinates.
- **Visual label centers:** Precomputed Polylabel centers (`labelCenter`) guaranteed to lie inside each wilaya polygon.
- **Wilaya adjacency graph:** 176 undirected border edges supporting `neighborsOf`, `areAdjacent`, `wilayasWithinHops`, `shortestWilayaPath`, `isContiguousSubset`, and `distanceBetweenWilayasKm`.
- **Legacy `48 / 58 -> 69` migration:** Resolves legacy records via postal code, commune name/ONS code, or daïra with structured `WilayaMigrationResult` details.
- **Bilingual search & aliases:** Normalizes Arabic/French diacritics and recognizes common aliases (`BBA`, `SBA`, `OEB`, `Wargla`, `Boussaada`, `Dzayer`).
- **Tree-shakeable polygon geofencing (`geometry.dart`):** Import `package:algeria_geo_core/geometry.dart` for `wilayaAtCoordinate(lat, lon)` and `isInsideWilaya(code, lat, lon)`. Projects importing only `algeria_geo_core.dart` exclude polygon vertex data at compile time.

## Installation

```yaml
dependencies:
  algeria_geo_core: ^0.1.0
```

## Usage

```dart
import 'package:algeria_geo_core/geometry.dart';

void main() {
  final geo = AlgeriaGeo.instance;
  final geom = AlgeriaGeometry.instance;

  // Migrate a legacy 58-wilaya address to the 69-wilaya system
  final migrated = geo.migrateLegacyAddress(
    legacyWilayaCode: '28',
    communeQuery: 'بوسعادة',
    fromEra: 58,
  );
  print(migrated?.resolvedWilaya.code); // 68

  // Query border adjacency and shortest wilaya path
  final neighbors = geo.neighborsOf('68').map((w) => w.code).toList();
  final chain = geo.shortestWilayaPath('16', '11').map((w) => w.code).toList();
  final contiguous = geo.isContiguousSubset(const ['16', '09', '35', '42']);

  // Offline point-in-polygon reverse geocoding
  final hit = geom.wilayaAtCoordinate(35.2140, 4.1790);
  print('Neighbors=$neighbors | Chain=$chain | Contiguous=$contiguous | GPS=${hit?.code}');
}
```

## API Overview

| Symbol | Entrypoint | Description |
| :--- | :--- | :--- |
| `AlgeriaGeo.instance` | `algeria_geo_core.dart` | Synchronous singleton for administrative data and graph queries |
| `wilayaByCode` / `communesOf` | `algeria_geo_core.dart` | `O(1)` lookups accepting padded or unpadded codes (`"6"` / `"06"`) |
| `searchWilayas` / `searchCommunes` | `algeria_geo_core.dart` | Normalized AR/FR/EN and alias search |
| `neighborsOf` / `areAdjacent` | `algeria_geo_core.dart` | Direct bordering wilayas |
| `wilayasWithinHops` | `algeria_geo_core.dart` | BFS border-crossing rings (`0..maxHops`) |
| `shortestWilayaPath` | `algeria_geo_core.dart` | Minimum border-crossing chain between two wilayas |
| `isContiguousSubset` | `algeria_geo_core.dart` | Checks whether a set of wilayas is geographically connected |
| `migrateLegacyAddress` | `algeria_geo_core.dart` | Resolves `48 / 58` legacy references into the 69-wilaya system |
| `findNearestCommune` / `communesWithinRadius` | `algeria_geo_core.dart` | Offline Haversine proximity queries across 1,541 communes |
| `AlgeriaGeometry.instance.wilayaAtCoordinate` | `geometry.dart` | Offline point-in-polygon lookup from WGS84 coordinates |
| `AlgeriaGeometry.instance.isInsideWilaya` | `geometry.dart` | Single-wilaya polygon containment check |

## Use Cases & Live Demo

- **[Real-World Use Cases & Scenarios](https://github.com/naeimDz/algeria_geo/blob/main/doc/USE_CASES.md)** — End-to-end production examples for `48/58 -> 69` database migration, offline courier geofencing, hub topology checks, and nearest-commune lookup.
- **[Interactive Web Sandbox](https://naeimdz.github.io/algeria_geo/)** — Try all core queries visually alongside the Flutter map SDK.

## Data Precision & Licensing

- **Geometry precision:** Vector polygons are simplified for compact offline distribution and are not a legal cadastre (~1–2 km tolerance near inter-wilaya borders).
- **Code license:** MIT License ([LICENSE](LICENSE)).
- **Data attribution:** Compiled data files (`lib/src/generated/geo_data.g.dart`, `geometry_data.g.dart`) derive from OpenStreetMap (`© OpenStreetMap contributors`, **ODbL 1.0**) and upstream MIT datasets. See [NOTICE](NOTICE).
