## 0.1.0

* Initial Pure Dart release of `algeria_geo_core` (zero external dependencies, zero Flutter coupling).
* Synchronous `AlgeriaGeo.instance` covering all 69 wilayas, 538 indexed daïras (Algiers `16` uses circonscriptions administratives), and 1,541 communes.
* Precomputed Mapbox Polylabel visual centers for all 69 wilayas.
* Verified 176-edge Wilaya Adjacency Graph with `neighborsOf`, `areAdjacent`, `wilayasWithinHops`, `shortestWilayaPath`, `isContiguousSubset`, and `distanceBetweenWilayasKm`.
* Tree-shakeable `geometry.dart` entrypoint with Pure Dart ray-casting `wilayaAtCoordinate` and `isInsideWilaya`.
* Deterministic `48/58 -> 69` legacy address migration, Haversine proximity search, and bilingual search with Algerian aliases.
