import 'dart:typed_data';

import 'package:algeria_geo/algeria_geo.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

void main() => runApp(const AlgeriaGeoExampleApp());

enum _MapMode {
  eras('48 / 58 / 69 Eras'),
  sequential('Choropleth: Volume'),
  diverging('Choropleth: SLA Delta'),
  threshold('Choropleth: Pricing Tiers');

  const _MapMode(this.label);
  final String label;
}

class AlgeriaGeoExampleApp extends StatelessWidget {
  const AlgeriaGeoExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'algeria_geo — Interactive Showcase',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF090F1C),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          secondary: Color(0xFFFBBF24),
          surface: Color(0xFF0F172A),
        ),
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
  String? _hoveredCode;
  bool _highlightNeighbors = true;
  bool _showWilayaCodes = true;
  bool _arabicPrimary = true;
  _MapMode _mapMode = _MapMode.sequential;

  // Tab 2: 48/58 -> 69 Migration state
  int _migrationEra = 58;
  late final TextEditingController _legacyCodeCtrl;
  late final TextEditingController _communeQueryCtrl;

  // Tab 3: Offline Geofence & Haversine proximity state
  double _probeLat = 35.2140;
  double _probeLon = 4.1790;
  String _probeLabel = 'Bou Saâda Hub';
  late final TextEditingController _latCtrl;
  late final TextEditingController _lonCtrl;

  static const _volumeValues = <String, int>{
    '16': 1420,
    '31': 1080,
    '19': 860,
    '25': 790,
    '09': 710,
    '06': 640,
    '35': 590,
    '15': 540,
    '23': 620,
    '34': 460,
    '30': 580,
    '28': 420,
    '68': 380,
    '17': 350,
    '07': 440,
    '39': 410,
    '57': 290,
    '59': 240,
    '65': 260,
    '66': 210,
    '08': 310,
    '01': 270,
    '11': 250,
    '33': 190,
    '49': 220,
    '58': 230,
    '37': 140,
  };

  static const _slaDeltaValues = <String, double>{
    '16': 18,
    '31': 14,
    '25': 9,
    '19': 11,
    '09': 6,
    '06': 8,
    '68': 5,
    '30': -4,
    '28': 3,
    '17': -7,
    '59': -11,
    '01': -14,
    '11': -18,
    '37': -22,
    '33': -16,
  };

  static const _gpsPresets = <(String, double, double)>[
    ('Algiers Port', 36.7538, 3.0588),
    ('Bou Saâda Hub', 35.2140, 4.1790),
    ('Aflou', 34.1128, 2.1023),
    ('Oran', 35.6971, -0.6308),
    ('Tamanrasset', 22.7850, 5.5228),
    ('Sea (Outside)', 38.2000, 3.0000),
  ];

  static const _legacyPresets = <(int, String, String)>[
    (58, '28', 'بوسعادة'),
    (48, '03', 'Aflou'),
    (58, '17', 'Ain Oussera'),
    (58, '05', 'Barika'),
    (48, '07', 'Ouled Djellal'),
    (58, '16', 'Bab El Oued'),
  ];

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    _legacyCodeCtrl = TextEditingController(text: '28');
    _communeQueryCtrl = TextEditingController(text: 'بوسعادة');
    _latCtrl = TextEditingController(text: _probeLat.toStringAsFixed(4));
    _lonCtrl = TextEditingController(text: _probeLon.toStringAsFixed(4));
  }

  @override
  void dispose() {
    _mapController.dispose();
    _pulse.dispose();
    _legacyCodeCtrl.dispose();
    _communeQueryCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportPng() async {
    final Uint8List? bytes = await _mapController.capturePngBytes(
      pixelRatio: 2.0,
    );
    if (!mounted) return;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PNG export unavailable right now.')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        title: Text(
          'Exported High-DPI PNG (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
          style: const TextStyle(fontSize: 16),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 440),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _setProbe(String label, double lat, double lon) {
    setState(() {
      _probeLabel = label;
      _probeLat = lat;
      _probeLon = lon;
      _latCtrl.text = lat.toStringAsFixed(4);
      _lonCtrl.text = lon.toStringAsFixed(4);
      final hit = _geom.wilayaAtCoordinate(lat, lon);
      if (hit != null) {
        _selectedCode = hit.code;
      }
    });
  }

  Widget _buildMap(Set<String> highlighted, List<AlgeriaMapPin> pins) {
    return switch (_mapMode) {
      _MapMode.eras => AlgeriaMap(
          controller: _mapController,
          selectedWilayaCode: _selectedCode,
          highlightedCodes: highlighted,
          showWilayaCodes: _showWilayaCodes,
          pins: pins,
          pulseAnimation: _pulse,
          onWilayaTap: (w) => setState(() => _selectedCode = w.code),
          onWilayaHover: (w) => setState(() => _hoveredCode = w?.code),
        ),
      _MapMode.sequential => AlgeriaMap.choropleth(
          controller: _mapController,
          values: _volumeValues,
          scale: const AlgeriaColorScale.sequential(
            Color(0xFF16324F),
            Color(0xFF10B981),
          ),
          emptyColor: const Color(0xFF111E33),
          borderColor: const Color(0xFF2B3F63),
          selectedWilayaCode: _selectedCode,
          highlightedCodes: highlighted,
          showWilayaCodes: _showWilayaCodes,
          pins: pins,
          pulseAnimation: _pulse,
          legendFormatter: (v) => '${v.toInt()} pkg',
          onWilayaTap: (w) => setState(() => _selectedCode = w.code),
          onWilayaHover: (w) => setState(() => _hoveredCode = w?.code),
        ),
      _MapMode.diverging => AlgeriaMap.choropleth(
          controller: _mapController,
          values: _slaDeltaValues,
          scale: const AlgeriaColorScale.diverging(
            lowColor: Color(0xFFEF4444),
            midColor: Color(0xFF334155),
            highColor: Color(0xFF10B981),
            midpoint: 0,
          ),
          emptyColor: const Color(0xFF111E33),
          borderColor: const Color(0xFF2B3F63),
          selectedWilayaCode: _selectedCode,
          highlightedCodes: highlighted,
          showWilayaCodes: _showWilayaCodes,
          pins: pins,
          pulseAnimation: _pulse,
          legendFormatter: (v) => '${v >= 0 ? '+' : ''}${v.toInt()}%',
          onWilayaTap: (w) => setState(() => _selectedCode = w.code),
          onWilayaHover: (w) => setState(() => _hoveredCode = w?.code),
        ),
      _MapMode.threshold => AlgeriaMap.choropleth(
          controller: _mapController,
          values: _volumeValues,
          scale: const AlgeriaColorScale.threshold(
            stops: [350, 700],
            colors: [Color(0xFF1E3A5F), Color(0xFF0F766E), Color(0xFFF59E0B)],
          ),
          emptyColor: const Color(0xFF111E33),
          borderColor: const Color(0xFF2B3F63),
          selectedWilayaCode: _selectedCode,
          highlightedCodes: highlighted,
          showWilayaCodes: _showWilayaCodes,
          pins: pins,
          pulseAnimation: _pulse,
          onWilayaTap: (w) => setState(() => _selectedCode = w.code),
          onWilayaHover: (w) => setState(() => _hoveredCode = w?.code),
        ),
    };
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

    final pins = <AlgeriaMapPin>[
      const AlgeriaMapPin(
        id: 'algiers',
        latitude: 36.7538,
        longitude: 3.0588,
        color: Color(0xFF34D399),
        radius: 5.5,
        pulse: true,
      ),
      AlgeriaMapPin(
        id: 'probe',
        latitude: _probeLat,
        longitude: _probeLon,
        color: const Color(0xFFFBBF24),
        radius: 6.0,
        pulse: true,
      ),
    ];

    final isWide = MediaQuery.sizeOf(context).width >= 920;

    final mapSection = Container(
      color: const Color(0xFF070D19),
      child: Stack(
        children: [
          _buildMap(highlighted, pins),
          Positioned(
            left: 12,
            top: 56,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xCC0F172A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF1E293B)),
                ),
                child: Text(
                  _hoveredCode == null
                      ? 'Selected: ${selected.code} ${selected.nameFr}'
                      : 'Hovering: $_hoveredCode · Selected: ${selected.code}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final inspectorSection = DefaultTabController(
      length: 3,
      child: Container(
        color: const Color(0xFF0F172A),
        child: Column(
          children: [
            Container(
              color: const Color(0xFF0B1324),
              child: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: 'Picker & Network'),
                  Tab(text: '48/58 → 69 Migration'),
                  Tab(text: 'Geofence & Proximity'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _PickerAndNetworkTab(
                    geo: _geo,
                    selected: selected,
                    neighbors: neighbors,
                    neighborCluster: neighborCluster,
                    arabicPrimary: _arabicPrimary,
                    onArabicPrimaryChanged: (v) =>
                        setState(() => _arabicPrimary = v),
                    onSelectionChanged: (sel) =>
                        setState(() => _selectedCode = sel.wilaya.code),
                    onFocusWilaya: (code) {
                      setState(() => _selectedCode = code);
                      _mapController.zoomToWilaya(code);
                    },
                  ),
                  _MigrationTab(
                    geo: _geo,
                    era: _migrationEra,
                    legacyCodeCtrl: _legacyCodeCtrl,
                    communeQueryCtrl: _communeQueryCtrl,
                    presets: _legacyPresets,
                    onEraChanged: (e) => setState(() => _migrationEra = e),
                    onPresetSelected: (era, code, query) {
                      setState(() {
                        _migrationEra = era;
                        _legacyCodeCtrl.text = code;
                        _communeQueryCtrl.text = query;
                      });
                    },
                    onChanged: () => setState(() {}),
                    onFocusResolved: (code) {
                      setState(() => _selectedCode = code);
                      _mapController.zoomToWilaya(code);
                    },
                  ),
                  _GeofenceAndProximityTab(
                    geo: _geo,
                    geom: _geom,
                    selectedWilayaCode: _selectedCode,
                    probeLabel: _probeLabel,
                    probeLat: _probeLat,
                    probeLon: _probeLon,
                    latCtrl: _latCtrl,
                    lonCtrl: _lonCtrl,
                    presets: _gpsPresets,
                    onSelectPreset: _setProbe,
                    onApplyCoordinates: () {
                      final lat = double.tryParse(_latCtrl.text.trim());
                      final lon = double.tryParse(_lonCtrl.text.trim());
                      if (lat != null && lon != null) {
                        _setProbe('Custom GPS', lat, lon);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1324),
        title: const Text(
          'algeria_geo — Live Sandbox',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          DropdownButton<_MapMode>(
            value: _mapMode,
            underline: const SizedBox.shrink(),
            dropdownColor: const Color(0xFF0F172A),
            items: _MapMode.values
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: Text(m.label, style: const TextStyle(fontSize: 13)),
                  ),
                )
                .toList(),
            onChanged: (m) {
              if (m != null) setState(() => _mapMode = m);
            },
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Neighbors'),
            selected: _highlightNeighbors,
            onSelected: (v) => setState(() => _highlightNeighbors = v),
          ),
          const SizedBox(width: 6),
          FilterChip(
            label: const Text('Codes'),
            selected: _showWilayaCodes,
            onSelected: (v) => setState(() => _showWilayaCodes = v),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Zoom to selected + neighbors',
            icon: const Icon(Icons.zoom_in_map),
            onPressed: () => _mapController.zoomToWilayas(neighborCluster),
          ),
          IconButton(
            tooltip: 'Reset camera',
            icon: const Icon(Icons.fit_screen),
            onPressed: _mapController.resetView,
          ),
          IconButton(
            tooltip: 'Export PNG preview',
            icon: const Icon(Icons.camera_alt_outlined),
            onPressed: _exportPng,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 3, child: mapSection),
                SizedBox(width: 410, child: inspectorSection),
              ],
            )
          : Column(
              children: [
                Expanded(flex: 5, child: mapSection),
                Expanded(flex: 6, child: inspectorSection),
              ],
            ),
    );
  }
}

class _PickerAndNetworkTab extends StatelessWidget {
  const _PickerAndNetworkTab({
    required this.geo,
    required this.selected,
    required this.neighbors,
    required this.neighborCluster,
    required this.arabicPrimary,
    required this.onArabicPrimaryChanged,
    required this.onSelectionChanged,
    required this.onFocusWilaya,
  });

  final AlgeriaGeo geo;
  final Wilaya selected;
  final List<Wilaya> neighbors;
  final Set<String> neighborCluster;
  final bool arabicPrimary;
  final ValueChanged<bool> onArabicPrimaryChanged;
  final ValueChanged<AlgeriaLocationSelection> onSelectionChanged;
  final ValueChanged<String> onFocusWilaya;

  @override
  Widget build(BuildContext context) {
    final hop2 = geo
        .wilayasWithinHops(selected.code, maxHops: 2)
        .entries
        .where((e) => e.value == 2)
        .map((e) => e.key.code)
        .toList();
    final pathFromAlgiers = geo.shortestWilayaPath('16', selected.code);
    final kmFromAlgiers = geo.distanceBetweenWilayasKm('16', selected.code);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${selected.code} · ${selected.nameAr} (${selected.nameFr})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => onArabicPrimaryChanged(!arabicPrimary),
              child: Text(arabicPrimary ? 'AR First' : 'FR First'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Era: ${selected.era.labelFr} · Phone: ${selected.phoneCode} · '
          'Daïras: ${selected.dairaCount} · Communes: ${selected.communeCount}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        ),
        const Divider(height: 22),
        AlgeriaLocationPicker(
          key: ValueKey('picker-${selected.code}-$arabicPrimary'),
          initialWilayaCode: selected.code,
          arabicPrimary: arabicPrimary,
          onChanged: onSelectionChanged,
        ),
        const Divider(height: 24),
        Text(
          '1-Hop Neighbors (${neighbors.length}) — tap to focus:',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: neighbors
              .map(
                (n) => ActionChip(
                  label: Text('${n.code} ${n.nameFr}'),
                  onPressed: () => onFocusWilaya(n.code),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        _InfoCard(
          label: 'Contiguous cluster check (selected + neighbors)',
          value: '${geo.isContiguousSubset(neighborCluster)} '
              '| Split [16, 37]: ${geo.isContiguousSubset(const ['16', '37'])}',
          accent: const Color(0xFF34D399),
        ),
        const SizedBox(height: 8),
        _InfoCard(
          label: 'Shortest BFS path from Algiers (16 → ${selected.code})',
          value: '${pathFromAlgiers.map((w) => w.code).join(' → ')} '
              '(${kmFromAlgiers?.toStringAsFixed(0)} km)',
          accent: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 8),
        _InfoCard(
          label: '2-Hop Extended SLA Ring (${hop2.length} wilayas)',
          value: hop2.isEmpty ? 'None' : hop2.join(', '),
          accent: const Color(0xFFFBBF24),
        ),
      ],
    );
  }
}

class _MigrationTab extends StatelessWidget {
  const _MigrationTab({
    required this.geo,
    required this.era,
    required this.legacyCodeCtrl,
    required this.communeQueryCtrl,
    required this.presets,
    required this.onEraChanged,
    required this.onPresetSelected,
    required this.onChanged,
    required this.onFocusResolved,
  });

  final AlgeriaGeo geo;
  final int era;
  final TextEditingController legacyCodeCtrl;
  final TextEditingController communeQueryCtrl;
  final List<(int, String, String)> presets;
  final ValueChanged<int> onEraChanged;
  final void Function(int era, String code, String query) onPresetSelected;
  final VoidCallback onChanged;
  final ValueChanged<String> onFocusResolved;

  @override
  Widget build(BuildContext context) {
    final result = geo.migrateLegacyAddress(
      legacyWilayaCode: legacyCodeCtrl.text,
      communeQuery: communeQueryCtrl.text,
      fromEra: era,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Simulate deterministic migration of legacy 48- or 58-wilaya orders '
          'into the 69-wilaya system.',
          style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: presets
              .map(
                (p) => ActionChip(
                  label: Text('${p.$1}-era: ${p.$2} · ${p.$3}'),
                  onPressed: () => onPresetSelected(p.$1, p.$2, p.$3),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 48, label: Text('48-Wilaya Era')),
            ButtonSegment(value: 58, label: Text('58-Wilaya Era')),
          ],
          selected: {era},
          onSelectionChanged: (s) => onEraChanged(s.first),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              width: 110,
              child: TextField(
                controller: legacyCodeCtrl,
                onChanged: (_) => onChanged(),
                decoration: const InputDecoration(
                  labelText: 'Legacy Code',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: communeQueryCtrl,
                onChanged: (_) => onChanged(),
                decoration: const InputDecoration(
                  labelText: 'Commune (AR / FR / ONS)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (result == null)
          const _InfoCard(
            label: 'Migration Result',
            value: 'Unknown legacy wilaya code.',
            accent: Color(0xFFEF4444),
          )
        else ...[
          _InfoCard(
            label: 'Resolved 69-System Wilaya',
            value: '${result.resolvedWilaya.code} · '
                '${result.resolvedWilaya.nameAr} (${result.resolvedWilaya.nameFr})',
            accent: result.wasPromoted
                ? const Color(0xFFFBBF24)
                : const Color(0xFF34D399),
          ),
          const SizedBox(height: 8),
          _InfoCard(
            label: 'Promotion Status & Audit Reason',
            value: 'wasPromoted=${result.wasPromoted}\n${result.reason}',
            accent: const Color(0xFFCBD5E1),
          ),
          if (result.commune != null) ...[
            const SizedBox(height: 8),
            _InfoCard(
              label: 'Matched Commune',
              value: '${result.commune!.nameFr} (${result.commune!.nameAr}) · '
                  'Postal ${result.commune!.postCode}',
              accent: const Color(0xFF38BDF8),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => onFocusResolved(result.resolvedWilaya.code),
            icon: const Icon(Icons.my_location, size: 18),
            label: Text('Focus Wilaya ${result.resolvedWilaya.code} on Map'),
          ),
        ],
      ],
    );
  }
}

class _GeofenceAndProximityTab extends StatelessWidget {
  const _GeofenceAndProximityTab({
    required this.geo,
    required this.geom,
    required this.selectedWilayaCode,
    required this.probeLabel,
    required this.probeLat,
    required this.probeLon,
    required this.latCtrl,
    required this.lonCtrl,
    required this.presets,
    required this.onSelectPreset,
    required this.onApplyCoordinates,
  });

  final AlgeriaGeo geo;
  final AlgeriaGeometry geom;
  final String selectedWilayaCode;
  final String probeLabel;
  final double probeLat;
  final double probeLon;
  final TextEditingController latCtrl;
  final TextEditingController lonCtrl;
  final List<(String, double, double)> presets;
  final void Function(String label, double lat, double lon) onSelectPreset;
  final VoidCallback onApplyCoordinates;

  @override
  Widget build(BuildContext context) {
    final hit = geom.wilayaAtCoordinate(probeLat, probeLon);
    final insideSelected = geom.isInsideWilaya(
      selectedWilayaCode,
      probeLat,
      probeLon,
    );
    final nearest = geo.findNearestCommune(probeLat, probeLon);
    final within30 = geo.communesWithinRadius(
      probeLat,
      probeLon,
      radiusKm: 30.0,
      limit: 5,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Test offline point-in-polygon geofencing and Haversine nearest-commune '
          'queries with zero network calls.',
          style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: presets
              .map(
                (p) => ActionChip(
                  label: Text(p.$1),
                  onPressed: () => onSelectPreset(p.$1, p.$2, p.$3),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: latCtrl,
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: lonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onApplyCoordinates,
              child: const Text('Probe'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _InfoCard(
          label: 'Offline Geofence ($probeLabel)',
          value: hit == null
              ? 'Outside Algeria borders (returned null)'
              : '${hit.code} · ${hit.nameAr} (${hit.nameFr})',
          accent:
              hit == null ? const Color(0xFFEF4444) : const Color(0xFF34D399),
        ),
        const SizedBox(height: 8),
        _InfoCard(
          label: 'isInsideWilaya("$selectedWilayaCode", lat, lon)',
          value: insideSelected ? 'TRUE (Inside selected wilaya)' : 'FALSE',
          accent: insideSelected
              ? const Color(0xFF34D399)
              : const Color(0xFFFBBF24),
        ),
        const SizedBox(height: 8),
        _InfoCard(
          label: 'Nearest Commune (1,541 Haversine)',
          value: '${nearest.commune.nameFr} (${nearest.wilaya.code}) · '
              '${nearest.distanceKm.toStringAsFixed(2)} km · '
              'Postal ${nearest.commune.postCode}',
          accent: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 8),
        _InfoCard(
          label: 'Communes within 30 km (${within30.length} shown)',
          value: within30.isEmpty
              ? 'None within 30 km'
              : within30
                  .map(
                    (m) =>
                        '• ${m.commune.nameFr} (${m.distanceKm.toStringAsFixed(1)} km)',
                  )
                  .join('\n'),
          accent: const Color(0xFFCBD5E1),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF090F1C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
