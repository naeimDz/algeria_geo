# algeria_geo

[![CI](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml/badge.svg)](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml)
[![pub](https://img.shields.io/pub/v/algeria_geo.svg)](https://pub.dev/packages/algeria_geo)
[![Live Demo](https://img.shields.io/badge/demo-live%20web-10B981)](https://naeimdz.github.io/algeria_geo/)

Offline interactive Flutter vector map, OKLab choropleth scales, and cascading bilingual location picker for Algeria's **69 wilayas** and **1,541 communes**, built on [`algeria_geo_core`](https://pub.dev/packages/algeria_geo_core).

Renders directly with `CustomPainter` and `dart:ui.Path` — no `flutter_svg`, no async asset loading, and no network map tiles.

![algeria_geo OKLab Choropleth & Location Picker](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_preview.png)

![48 / 58 / 69 Administrative Waves & Adjacency Focus](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_eras.png)

## Features

- **`AlgeriaMap`:** Interactive pan/zoom 69-wilaya vector map with `RepaintBoundary` separation between static polygons and pulsing WGS84 GPS pins (`AlgeriaMapPin`), plus built-in OSM attribution (`showAttribution: true`).
- **`AlgeriaMap.choropleth` & `AlgeriaColorScale`:** Data-driven choropleth maps with perceptually uniform OKLab color scales (`sequential`, `diverging`, `threshold`, `categorical`) and optional legend.
- **`AlgeriaMapController`:** Imperative camera control (`zoomToWilaya`, `zoomToWilayas`, `resetView`) and high-DPI PNG export (`capturePngBytes`).
- **`AlgeriaLocationPicker`:** Synchronous cascading AR/FR wilaya and commune selector with normalized search and Algerian aliases (`BBA`, `SBA`, `OEB`, `Wargla`, `Boussaada`).
- **Full core re-export:** Re-exports `package:algeria_geo_core/geometry.dart` (adjacency graph, geofencing, Haversine proximity, and `48/58 -> 69` migration).

## Installation

```yaml
dependencies:
  algeria_geo: ^0.1.0
```

## Usage

```dart
import 'package:algeria_geo/algeria_geo.dart';
import 'package:flutter/material.dart';

class AlgeriaChoroplethView extends StatelessWidget {
  const AlgeriaChoroplethView({super.key, required this.controller});

  final AlgeriaMapController controller;

  @override
  Widget build(BuildContext context) {
    return AlgeriaMap.choropleth(
      controller: controller,
      values: const {'16': 1400, '31': 920, '68': 310, '59': 180},
      scale: const AlgeriaColorScale.sequential(
        Color(0xFF1E293B),
        Color(0xFF10B981),
      ),
      selectedWilayaCode: '68',
      highlightedCodes: {
        '68',
        ...AlgeriaGeo.instance.neighborsOf('68').map((w) => w.code),
      },
      pins: const [
        AlgeriaMapPin(
          id: 'hub-68',
          latitude: 35.2140,
          longitude: 4.1790,
          color: Colors.amber,
          pulse: true,
        ),
      ],
      onWilayaTap: (w) => debugPrint('${w.code} ${w.nameAr}'),
    );
  }
}
```

## API Overview

| Widget / Class | Description |
| :--- | :--- |
| `AlgeriaMap` | Interactive pan/zoom 69-wilaya vector map |
| `AlgeriaMap.choropleth(...)` | Data-driven choropleth map with OKLab color scales and optional legend |
| `AlgeriaMapController` | Programmatic `zoomToWilaya`, `zoomToWilayas`, `resetView`, and `capturePngBytes` |
| `AlgeriaColorScale` | `sequential`, `diverging`, `threshold`, and `categorical` OKLab scales |
| `AlgeriaMapPin` | Projected WGS84 GPS marker with optional pulse ring |
| `AlgeriaLocationPicker` | Synchronous bilingual AR/FR cascading wilaya and commune picker |
| `FlutterWilayaPathCache` | Cached `dart:ui.Path` geometry decoded from `algeria_geo_core` |

## Live Demo & Use-Case Guide

- **[Interactive Web Sandbox](https://naeimdz.github.io/algeria_geo/)** — Test all map modes, neighbor clustering, legacy migration, and offline GPS geofencing live.
- **[Real-World Use Cases & Cookbook](https://github.com/naeimDz/algeria_geo/blob/main/doc/USE_CASES.md)** — End-to-end production examples for checkout pickers, heatmaps, hub routing, and PNG report exports.

## Data Precision & Licensing

- **Geometry precision:** Bundled boundaries are simplified for offline visualization and approximate geofencing; they are not a legal cadastre (~1–2 km tolerance near borders).
- **Code license:** MIT License ([LICENSE](LICENSE)).
- **Data attribution:** Geographic data from `algeria_geo_core` derives from OpenStreetMap (`© OpenStreetMap contributors`, **ODbL 1.0**) and upstream MIT datasets. `AlgeriaMap` renders attribution on-map by default. See [NOTICE](NOTICE).
