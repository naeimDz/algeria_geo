## 0.1.0

* Initial release of the `algeria_geo` Flutter SDK built on top of `algeria_geo_core`.
* Synchronous `AlgeriaMap` with two-layer `RepaintBoundary` architecture, Polylabel-centered codes, and pulsing WGS84 `AlgeriaMapPin` overlays.
* Added `AlgeriaMap.choropleth(...)` with perceptually uniform OKLab `AlgeriaColorScale` (`sequential`, `diverging`, `threshold`, `categorical`) and automatic legend.
* Added `AlgeriaMapController` supporting `zoomToWilaya`, `zoomToWilayas`, `resetView`, and `capturePngBytes()` PNG export.
* Added synchronous bilingual `AlgeriaLocationPicker` with Algerian alias support.
