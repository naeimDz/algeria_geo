# algeria_geo

**English** | **[العربية](README.ar.md)**

[![CI](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml/badge.svg)](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml)
[![pub core](https://img.shields.io/pub/v/algeria_geo_core.svg?label=algeria_geo_core)](https://pub.dev/packages/algeria_geo_core)
[![pub flutter](https://img.shields.io/pub/v/algeria_geo.svg?label=algeria_geo)](https://pub.dev/packages/algeria_geo)
[![Live Demo](https://img.shields.io/badge/demo-live%20web-10B981)](https://naeimdz.github.io/algeria_geo/)

Offline Dart and Flutter packages for Algeria's administrative divisions (**69 wilayas**, **538 indexed daïras**, **1,541 communes**), vector map rendering, and geospatial queries.

![algeria_geo OKLab Choropleth & Location Picker](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_preview.png)

![48 / 58 / 69 Administrative Waves & Adjacency Focus](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_eras.png)

## Packages

| Package | Description |
| :--- | :--- |
| [`algeria_geo_core`](packages/algeria_geo_core) | Pure Dart, zero-dependency geospatial core: administrative tables, bilingual search & aliases, `48/58 -> 69` migration, wilaya adjacency graph, Haversine proximity, and offline point-in-polygon geofencing. |
| [`algeria_geo`](packages/algeria_geo) | Flutter widgets built on `algeria_geo_core`: interactive `AlgeriaMap`, OKLab choropleth scales (`AlgeriaColorScale`), imperative `AlgeriaMapController` with PNG export, and `AlgeriaLocationPicker`. |

## Installation

For Flutter apps (includes core exports):

```yaml
dependencies:
  algeria_geo: ^0.1.0
```

For Pure Dart backends, CLIs, or Web/Wasm:

```yaml
dependencies:
  algeria_geo_core: ^0.1.0
```

## Documentation & Live Demo

- **[Live Interactive Sandbox](https://naeimdz.github.io/algeria_geo/)** — Try the 69-wilaya map, OKLab choropleth scales (`sequential`, `diverging`, `threshold`), `48/58 -> 69` migration simulator, and offline geofencing directly in your browser.
- **[Real-World Use Cases & Scenarios](doc/USE_CASES.md)** — End-to-end production guide covering checkout pickers, database migration, driver GPS geofencing, hub routing topology, nearest relay search, and PNG report exports.

## Notes on Data & Precision

- **Simplified geometry:** Bundled wilaya polygons are simplified for compact offline use and fast rendering. They are not a legal cadastre; coordinates within ~1–2 km of an inter-wilaya border may resolve to a neighboring wilaya.
- **Algiers (`16`) daïras:** Algiers uses *circonscriptions administratives* rather than standard daïras, so `dairasOf('16')` returns an empty list while the remaining 68 wilayas account for 538 indexed daïras.

## Development

```bash
flutter pub get
dart run tool/build_geo_data.dart
dart test packages/algeria_geo_core
cd packages/algeria_geo && flutter test
```

## License & Attribution

- Source code is licensed under the [MIT License](LICENSE).
- Bundled geographic data in `packages/algeria_geo_core/lib/src/generated/` derives from OpenStreetMap (`© OpenStreetMap contributors`, **ODbL 1.0**) and upstream MIT datasets. See [NOTICE](NOTICE) for full attribution.
