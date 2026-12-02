## 0.1.2

* Fixed wilaya border and selection highlight stroke widths in `AlgeriaMap` so outlines stay crisp and proportional at high zoom levels (e.g., Algiers `16` and Blida `09`) instead of thickening with zoom.
* Fixed `_StaticWilayaMapPainter.shouldRepaint` to detect `colorForWilaya` changes so toggling or updating `AlgeriaMap.choropleth` immediately repaints wilaya colors.
* Added `didUpdateWidget` syncing to `AlgeriaLocationPicker` so external `initialWilayaCode` / `initialCommuneCode` changes (such as tapping a wilaya on `AlgeriaMap`) update the dropdown selection.

## 0.1.1

* Added zoom-aware level-of-detail (LOD) filtering and rectangle collision culling for wilaya code labels in `AlgeriaMap` (`_DynamicMapOverlayPainter`), eliminating label crowding in northern wilayas at default zoom while revealing smaller wilayas progressively on zoom, selection, or hover.
* Kept GPS pin radii, pulse rings, and wilaya labels visually proportional across zoom levels, and automatically offset labels when a pin sits on a Polylabel center.
* Inherited `DefaultTextStyle` `fontFamily` for canvas wilaya code labels.
* Added Flutter 3.47+ `material_ui` deprecation analyzer compatibility (`ignore: deprecated_member_use`).
* Added high-DPI map preview screenshots and live web demo badge to `README.md`.

## 0.1.0

* Initial release of the `algeria_geo` Flutter SDK built on top of `algeria_geo_core`.
* Synchronous `AlgeriaMap` with two-layer `RepaintBoundary` architecture, Polylabel-centered codes, and pulsing WGS84 `AlgeriaMapPin` overlays.
* Added `AlgeriaMap.choropleth(...)` with perceptually uniform OKLab `AlgeriaColorScale` (`sequential`, `diverging`, `threshold`, `categorical`) and automatic legend.
* Added `AlgeriaMapController` supporting `zoomToWilaya`, `zoomToWilayas`, `resetView`, and `capturePngBytes()` PNG export.
* Added synchronous bilingual `AlgeriaLocationPicker` with Algerian alias support.
