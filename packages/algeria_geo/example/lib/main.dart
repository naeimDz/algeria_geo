import 'package:algeria_geo/algeria_geo.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

void main() => runApp(const AlgeriaGeoExampleApp());

class AlgeriaGeoExampleApp extends StatelessWidget {
  const AlgeriaGeoExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'algeria_geo Showcase',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF090F1C),
      ),
      home: const _ShowcasePage(),
    );
  }
}

class _ShowcasePage extends StatefulWidget {
  const _ShowcasePage();

  @override
  State<_ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<_ShowcasePage>
    with SingleTickerProviderStateMixin {
  final AlgeriaGeo _geo = AlgeriaGeo.instance;
  final AlgeriaGeometry _geom = AlgeriaGeometry.instance;
  final AlgeriaMapController _mapController = AlgeriaMapController();
  late final AnimationController _pulse;

  String _selectedCode = '68';
  bool _highlightNeighbors = true;
  bool _choroplethMode = false;
  String? _exportStatus;

  static const _sampleValues = <String, int>{
    '16': 1400,
    '31': 920,
    '19': 680,
    '25': 610,
    '09': 540,
    '06': 470,
    '68': 310,
    '59': 180,
    '30': 420,
    '11': 120,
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
    _mapController.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _exportPng() async {
    final bytes = await _mapController.capturePngBytes(pixelRatio: 2.0);
    if (!mounted) return;
    setState(() {
      _exportStatus = bytes == null
          ? 'Export unavailable'
          : 'Captured PNG (${(bytes.length / 1024).toStringAsFixed(1)} KB)';
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _geo.wilayaByCode(_selectedCode)!;
    final neighbors = _geo.neighborsOf(_selectedCode);
    final neighborCluster = <String>{
      _selectedCode,
      ...neighbors.map((w) => w.code),
    };
    final highlighted =
        _highlightNeighbors ? neighborCluster : const <String>{};

    final migration = _geo.migrateLegacyAddress(
      legacyWilayaCode: '28',
      communeQuery: 'بوسعادة',
      fromEra: 58,
    );
    final geofenceHit = _geom.wilayaAtCoordinate(35.2140, 4.1790);

    const pins = [
      AlgeriaMapPin(
        id: 'bou-saada',
        latitude: 35.2140,
        longitude: 4.1790,
        color: Color(0xFFF59E0B),
        pulse: true,
      ),
      AlgeriaMapPin(
        id: 'algiers',
        latitude: 36.7538,
        longitude: 3.0588,
        color: Color(0xFF10B981),
        pulse: true,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Algeria Geo Example'),
        actions: [
          FilterChip(
            label: const Text('Neighbors'),
            selected: _highlightNeighbors,
            onSelected: (v) => setState(() => _highlightNeighbors = v),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('OKLab Choropleth'),
            selected: _choroplethMode,
            onSelected: (v) => setState(() => _choroplethMode = v),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Zoom to selected + neighbors',
            icon: const Icon(Icons.zoom_in_map),
            onPressed: () => _mapController.zoomToWilayas(neighborCluster),
          ),
          IconButton(
            tooltip: 'Export PNG',
            icon: const Icon(Icons.camera_alt_outlined),
            onPressed: _exportPng,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            flex: 3,
            child: _choroplethMode
                ? AlgeriaMap.choropleth(
                    controller: _mapController,
                    values: _sampleValues,
                    scale: const AlgeriaColorScale.sequential(
                      Color(0xFF1E293B),
                      Color(0xFF10B981),
                    ),
                    selectedWilayaCode: _selectedCode,
                    highlightedCodes: highlighted,
                    pins: pins,
                    pulseAnimation: _pulse,
                    onWilayaTap: (w) => setState(() => _selectedCode = w.code),
                  )
                : AlgeriaMap(
                    controller: _mapController,
                    selectedWilayaCode: _selectedCode,
                    highlightedCodes: highlighted,
                    pins: pins,
                    pulseAnimation: _pulse,
                    onWilayaTap: (w) => setState(() => _selectedCode = w.code),
                  ),
          ),
          SizedBox(
            width: 340,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${selected.code} · ${selected.nameAr} (${selected.nameFr})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Neighbors (${neighbors.length}): '
                  '${neighbors.map((n) => '${n.code} ${n.nameFr}').join(', ')}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  'Contiguous cluster: ${_geo.isContiguousSubset(neighborCluster)}',
                  style:
                      const TextStyle(fontSize: 11, color: Colors.tealAccent),
                ),
                const Divider(height: 24),
                AlgeriaLocationPicker(
                  initialWilayaCode: _selectedCode,
                  onChanged: (sel) =>
                      setState(() => _selectedCode = sel.wilaya.code),
                ),
                const Divider(height: 24),
                Text(
                  'Offline Geofence (35.214, 4.179): '
                  '${geofenceHit?.code} ${geofenceHit?.nameAr}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  '58 -> 69 Migration: ${migration?.reason ?? ''}',
                  style: const TextStyle(fontSize: 12, color: Colors.amber),
                ),
                if (_exportStatus != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _exportStatus!,
                    style: const TextStyle(fontSize: 12, color: Colors.green),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
