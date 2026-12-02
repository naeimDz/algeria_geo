import 'package:algeria_geo/algeria_geo.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FlutterWilayaPathCache builds native Path for all 69 wilayas', () {
    final cache = FlutterWilayaPathCache.instance;
    expect(cache.pathsByCode.length, 69);
    for (final w in AlgeriaGeo.instance.wilayas) {
      final path = cache.pathFor(w.code);
      expect(path, isNotNull);
      expect(
        path!.contains(Offset(w.labelCenter.x, w.labelCenter.y)),
        isTrue,
        reason: 'Polylabel center not inside Flutter Path for ${w.code}',
      );
    }
  });

  test(
      'AlgeriaColorScale resolves sequential, diverging, threshold, and categorical',
      () {
    const seq = AlgeriaColorScale.sequential(
      Color(0xFF000000),
      Color(0xFFFFFFFF),
    );
    expect(seq.resolve(0, 0, 100), equals(const Color(0xFF000000)));
    expect(seq.resolve(100, 0, 100), equals(const Color(0xFFFFFFFF)));
    final mid = seq.resolve(50, 0, 100);
    expect(mid.r, inInclusiveRange(0.2, 0.8));

    const div = AlgeriaColorScale.diverging(
      lowColor: Color(0xFFEF4444),
      midColor: Color(0xFFFFFFFF),
      highColor: Color(0xFF10B981),
      midpoint: 0,
    );
    expect(div.resolve(0, -10, 10), equals(const Color(0xFFFFFFFF)));
    expect(div.resolve(-10, -10, 10), equals(const Color(0xFFEF4444)));
    expect(div.resolve(10, -10, 10), equals(const Color(0xFF10B981)));

    const thr = AlgeriaColorScale.threshold(
      stops: [400, 800],
      colors: [Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFFEF4444)],
    );
    expect(thr.resolve(300, 0, 1200), equals(const Color(0xFF10B981)));
    expect(thr.resolve(400, 0, 1200), equals(const Color(0xFFF59E0B)));
    expect(thr.resolve(800, 0, 1200), equals(const Color(0xFFEF4444)));

    const cat = AlgeriaColorScale.categorical(
      colorsByValue: {1: Color(0xFF3B82F6), 2: Color(0xFFF59E0B)},
    );
    expect(cat.resolve(2, 1, 2), equals(const Color(0xFFF59E0B)));
  });

  test('detached AlgeriaMapController reports isAttached=false and null PNG',
      () async {
    final controller = AlgeriaMapController();
    addTearDown(controller.dispose);
    expect(controller.isAttached, isFalse);
    expect(await controller.capturePngBytes(), isNull);
  });

  testWidgets(
    'AlgeriaMap, AlgeriaMapController lifecycle, PNG export, and AlgeriaLocationPicker',
    (tester) async {
      final controller = AlgeriaMapController();
      var notifications = 0;
      controller.addListener(() => notifications++);
      addTearDown(controller.dispose);
      AlgeriaLocationSelection? latest;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    height: 260,
                    child: AlgeriaMap(
                      controller: controller,
                      selectedWilayaCode: '68',
                      highlightedCodes: {
                        '68',
                        ...AlgeriaGeo.instance
                            .neighborsOf('68')
                            .map((w) => w.code),
                      },
                      pins: const [
                        AlgeriaMapPin(
                          id: 'p1',
                          latitude: 35.2140,
                          longitude: 4.1790,
                          color: Colors.amber,
                          pulse: true,
                        ),
                      ],
                    ),
                  ),
                  AlgeriaLocationPicker(
                    initialWilayaCode: '68',
                    onChanged: (sel) => latest = sel,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.isAttached, isTrue);
      controller.zoomToWilaya('68');
      controller.zoomToWilayas(const {'16', '09', '35', '42'});
      controller.resetView();
      expect(notifications, equals(3));

      final png = await tester.runAsync(
        () => controller.capturePngBytes(pixelRatio: 1.0),
      );
      expect(png, isNotNull);
      expect(png!.sublist(0, 4), equals(const [0x89, 0x50, 0x4E, 0x47]));

      expect(find.byType(AlgeriaMap), findsOneWidget);
      expect(find.byType(AlgeriaLocationPicker), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(latest, isNull);

      // Verify clean detach notification on unmount.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(controller.isAttached, isFalse);
    },
  );

  testWidgets('AlgeriaMap.choropleth renders OKLab scale with legend', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: AlgeriaMap.choropleth(
              values: const {'16': 1000, '68': 250, '11': 50},
              scale: const AlgeriaColorScale.threshold(
                stops: [200, 600],
                colors: [
                  Color(0xFF1E293B),
                  Color(0xFF0F766E),
                  Color(0xFF10B981),
                ],
              ),
              selectedWilayaCode: '16',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('50'), findsOneWidget);
    expect(find.text('1000'), findsOneWidget);
  });

  testWidgets(
    'switching to AlgeriaMap.choropleth repaints and picker syncs initialWilayaCode',
    (tester) async {
      final controller = AlgeriaMapController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 220,
                  child: AlgeriaMap(
                    controller: controller,
                    selectedWilayaCode: '09',
                  ),
                ),
                AlgeriaLocationPicker(
                  initialWilayaCode: '68',
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final defaultPng = await tester.runAsync(
        () => controller.capturePngBytes(pixelRatio: 1.0),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 220,
                  child: AlgeriaMap.choropleth(
                    controller: controller,
                    values: const {'16': 1400, '09': 540, '11': 120},
                    selectedWilayaCode: '09',
                  ),
                ),
                AlgeriaLocationPicker(
                  initialWilayaCode: '09',
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final choroplethPng = await tester.runAsync(
        () => controller.capturePngBytes(pixelRatio: 1.0),
      );
      expect(defaultPng, isNotNull);
      expect(choroplethPng, isNotNull);
      expect(choroplethPng, isNot(equals(defaultPng)));
      expect(find.textContaining('09 —'), findsOneWidget);
    },
  );
}
