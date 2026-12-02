import 'package:algeria_geo_core/geometry.dart';
import 'package:test/test.dart';

void main() {
  final geo = AlgeriaGeo.instance;
  final geom = AlgeriaGeometry.instance;

  group('Dataset integrity', () {
    test('loads all 69 wilayas, 538 dairas, and 1,541 communes synchronously',
        () {
      expect(geo.wilayas.length, 69);
      expect(geo.dairas.length, 538);
      expect(geo.communes.length, 1541);
      expect(geo.wilayasByEra(WilayaEra.historic48).length, 48);
      expect(geo.wilayasByEra(WilayaEra.expanded58).length, 10);
      expect(geo.wilayasByEra(WilayaEra.reformed69).length, 11);
      expect(geom.polygonsByCode.length, 69);
    });

    test('handles Algiers (16) zero-daira edge case cleanly', () {
      final alger = geo.wilayaByCode('16');
      expect(alger, isNotNull);
      expect(alger!.dairaCount, 0);
      expect(geo.dairasOf('16'), isEmpty);
      expect(geo.communesOf('16').length, 57);
    });
  });

  group('Polylabel visual centers', () {
    test('every wilaya Polylabel center lies strictly inside its own polygon',
        () {
      for (final w in geo.wilayas) {
        final poly = geom.polygonFor(w.code);
        expect(poly, isNotNull, reason: 'Missing polygon for ${w.code}');
        expect(
          poly!.containsSvgPoint(w.labelCenter.x, w.labelCenter.y),
          isTrue,
          reason:
              'Polylabel (${w.labelCenter.x}, ${w.labelCenter.y}) not inside wilaya ${w.code}',
        );
      }
    });
  });

  group('Wilaya Adjacency Graph', () {
    test('graph is strictly symmetric and forms one connected component of 69',
        () {
      for (final w in geo.wilayas) {
        expect(w.neighborCodes, isNotEmpty, reason: '${w.code} isolated');
        for (final neighbor in w.neighborCodes) {
          expect(
            geo.areAdjacent(neighbor, w.code),
            isTrue,
            reason: 'Asymmetric edge ${w.code} <-> $neighbor',
          );
        }
      }

      final reachable = geo.wilayasWithinHops(
        '16',
        maxHops: 20,
        includeOrigin: true,
      );
      expect(reachable.length, 69);
    });

    test('matches known real borders for Algiers, Oran, Tindouf, and Bou Saada',
        () {
      expect(
        geo.neighborsOf('16').map((w) => w.code),
        unorderedEquals(['09', '35', '42']),
      );
      expect(
        geo.neighborsOf('31').map((w) => w.code),
        unorderedEquals(['22', '27', '29', '46']),
      );
      expect(
        geo.neighborsOf('37').map((w) => w.code),
        unorderedEquals(['01', '52']),
      );
      expect(
        geo.neighborsOf('68').map((w) => w.code),
        containsAll(['07', '17', '28', '60', '65', '66']),
      );
    });

    test('computes BFS hop rings and shortest wilaya paths', () {
      final hops1 = geo.wilayasWithinHops('16', maxHops: 1);
      expect(hops1.length, 3);
      expect(hops1.values.every((h) => h == 1), isTrue);

      final path = geo.shortestWilayaPath('16', '11');
      expect(path.first.code, '16');
      expect(path.last.code, '11');
      for (var i = 0; i < path.length - 1; i++) {
        expect(geo.areAdjacent(path[i].code, path[i + 1].code), isTrue);
      }

      final distKm = geo.distanceBetweenWilayasKm('16', '31');
      expect(distKm, isNotNull);
      expect(distKm!, inInclusiveRange(300, 420));

      expect(geo.isContiguousSubset(const ['16', '09', '35', '42']), isTrue);
      expect(geo.isContiguousSubset(const ['16', '37']), isFalse);
    });
  });

  group('Bilingual search & Algerian aliases', () {
    test('resolves Arabic, French, and Darja/shorthand aliases', () {
      expect(geo.searchWilayas('BBA').map((w) => w.code), contains('34'));
      expect(geo.searchWilayas('SBA').map((w) => w.code), contains('22'));
      expect(geo.searchWilayas('Wargla').map((w) => w.code), contains('30'));
      expect(geo.searchWilayas('boussaada').map((w) => w.code), contains('68'));
      expect(geo.searchWilayas('أفلو').map((w) => w.code), contains('59'));
      expect(geo.searchWilayas('Bejaia').map((w) => w.code), contains('06'));
    });
  });

  group('Legacy 48/58 -> 69 migration', () {
    test('migrates promoted communes from 58 and 48 eras accurately', () {
      final bouSaada = geo.migrateLegacyAddress(
        legacyWilayaCode: '28',
        communeQuery: 'بوسعادة',
        fromEra: 58,
      );
      expect(bouSaada, isNotNull);
      expect(bouSaada!.resolvedWilaya.code, '68');
      expect(bouSaada.wasPromoted, isTrue);

      final aflou = geo.migrateLegacyAddress(
        legacyWilayaCode: '03',
        communeQuery: 'Aflou',
        fromEra: 48,
      );
      expect(aflou, isNotNull);
      expect(aflou!.resolvedWilaya.code, '59');
      expect(aflou.wasPromoted, isTrue);

      final unchanged = geo.migrateLegacyAddress(
        legacyWilayaCode: '16',
        communeQuery: 'Bab El Oued',
        fromEra: 58,
      );
      expect(unchanged, isNotNull);
      expect(unchanged!.resolvedWilaya.code, '16');
      expect(unchanged.wasPromoted, isFalse);
    });
  });

  group('Offline Point-in-Polygon & Haversine proximity', () {
    test('Web Mercator project/unproject round-trips accurately', () {
      const lat = 35.2140;
      const lon = 4.1790;
      final svgPt = geo.bbox.project(lat, lon);
      final back = geo.bbox.unproject(svgPt.x, svgPt.y);
      expect(back.latitude, closeTo(lat, 1e-4));
      expect(back.longitude, closeTo(lon, 1e-4));
    });

    test('wilayaAtCoordinate performs true offline polygon geofencing', () {
      final bouSaada = geom.wilayaAtCoordinate(35.2140, 4.1790);
      expect(bouSaada?.code, '68');
      expect(geom.isInsideWilaya('68', 35.2140, 4.1790), isTrue);
      expect(geom.isInsideWilaya('28', 35.2140, 4.1790), isFalse);

      // Mediterranean Sea north of Algiers must return null (outside borders).
      final sea = geom.wilayaAtCoordinate(38.5, 3.0);
      expect(sea, isNull);
    });

    test('findNearestCommune and communesWithinRadius work offline', () {
      final nearest = geo.findNearestCommune(35.2140, 4.1790);
      expect(nearest.wilaya.code, '68');
      expect(nearest.distanceKm, lessThan(15.0));

      final nearby = geo.communesWithinRadius(
        36.7538,
        3.0588,
        radiusKm: 10.0,
        limit: 5,
      );
      expect(nearby, isNotEmpty);
      expect(nearby.length, lessThanOrEqualTo(5));
      for (var i = 0; i < nearby.length - 1; i++) {
        expect(
            nearby[i].distanceKm, lessThanOrEqualTo(nearby[i + 1].distanceKm));
      }
    });
  });
}
