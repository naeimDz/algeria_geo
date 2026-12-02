import 'package:algeria_geo_core/algeria_geo_core.dart';
// Retained for Flutter >=3.27 compatibility prior to the 3.47 material_ui split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Combined administrative selection emitted by [AlgeriaLocationPicker].
class AlgeriaLocationSelection {
  /// Creates a selection value.
  const AlgeriaLocationSelection({
    required this.wilaya,
    this.commune,
  });

  /// Selected wilaya in the 69-wilaya system.
  final Wilaya wilaya;

  /// Selected commune belonging to [wilaya], if chosen.
  final Commune? commune;
}

/// Synchronous cascading bilingual (AR/FR) 69-wilaya and commune picker.
///
/// Uses [AlgeriaGeo.instance] by default with zero async loading and supports
/// tolerant search across Arabic, French, postal codes, and Algerian aliases
/// (`BBA`, `SBA`, `OEB`, `Wargla`, `Boussaada`, etc.).
class AlgeriaLocationPicker extends StatefulWidget {
  /// Creates a cascading wilaya + commune selector.
  const AlgeriaLocationPicker({
    super.key,
    this.geo,
    this.initialWilayaCode,
    this.initialCommuneCode,
    this.arabicPrimary = true,
    required this.onChanged,
  });

  /// Optional [AlgeriaGeo] instance; defaults to [AlgeriaGeo.instance].
  final AlgeriaGeo? geo;

  /// Optional initial wilaya code (`"01"`..`"69"`).
  final String? initialWilayaCode;

  /// Optional initial ONS commune code.
  final String? initialCommuneCode;

  /// Displays Arabic labels first when true, French labels first when false.
  final bool arabicPrimary;

  /// Called whenever the selected wilaya or commune changes.
  final ValueChanged<AlgeriaLocationSelection> onChanged;

  @override
  State<AlgeriaLocationPicker> createState() => _AlgeriaLocationPickerState();
}

class _AlgeriaLocationPickerState extends State<AlgeriaLocationPicker> {
  late Wilaya _selectedWilaya;
  Commune? _selectedCommune;
  String _filterQuery = '';

  AlgeriaGeo get _geo => widget.geo ?? AlgeriaGeo.instance;

  @override
  void initState() {
    super.initState();
    _syncSelectionFromWidget();
  }

  @override
  void didUpdateWidget(covariant AlgeriaLocationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialWilayaCode != widget.initialWilayaCode ||
        oldWidget.initialCommuneCode != widget.initialCommuneCode ||
        oldWidget.geo != widget.geo) {
      _syncSelectionFromWidget();
    }
  }

  void _syncSelectionFromWidget() {
    _selectedWilaya = (widget.initialWilayaCode == null
            ? null
            : _geo.wilayaByCode(widget.initialWilayaCode!)) ??
        _geo.wilayas.first;
    final communes = _geo.communesOf(_selectedWilaya.code);
    Commune? matched;
    if (widget.initialCommuneCode != null) {
      matched = communes
          .where((c) => c.code == widget.initialCommuneCode)
          .firstOrNull;
    }
    _selectedCommune = matched ?? (communes.isNotEmpty ? communes.first : null);
  }

  void _selectWilaya(Wilaya wilaya) {
    final communes = _geo.communesOf(wilaya.code);
    final firstCommune = communes.isNotEmpty ? communes.first : null;
    setState(() {
      _selectedWilaya = wilaya;
      _selectedCommune = firstCommune;
    });
    widget.onChanged(
      AlgeriaLocationSelection(wilaya: wilaya, commune: firstCommune),
    );
  }

  void _selectCommune(Commune? commune) {
    setState(() => _selectedCommune = commune);
    widget.onChanged(
      AlgeriaLocationSelection(wilaya: _selectedWilaya, commune: commune),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredWilayas = _geo.searchWilayas(_filterQuery);
    final dropdownWilayas = filteredWilayas.contains(_selectedWilaya)
        ? filteredWilayas
        : [_selectedWilaya, ...filteredWilayas];
    final communes = _geo.communesOf(_selectedWilaya.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          onChanged: (v) => setState(() => _filterQuery = v),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search, size: 18),
            hintText: widget.arabicPrimary
                ? 'ابحث عن ولاية (68، بوسعادة، BBA، Aflou...)'
                : 'Search wilaya (68, Bou Saada, BBA, Aflou...)',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _selectedWilaya.code,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.arabicPrimary ? 'الولاية (69)' : 'Wilaya (69)',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: dropdownWilayas
              .map(
                (w) => DropdownMenuItem(
                  value: w.code,
                  child: Text(
                    widget.arabicPrimary
                        ? '${w.code} — ${w.nameAr} (${w.nameFr})'
                        : '${w.code} — ${w.nameFr} (${w.nameAr})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (code) {
            if (code == null) return;
            final w = _geo.wilayaByCode(code);
            if (w != null) _selectWilaya(w);
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey(_selectedWilaya.code),
          initialValue: _selectedCommune?.code,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.arabicPrimary
                ? 'البلدية (${communes.length})'
                : 'Commune (${communes.length})',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: communes
              .map(
                (c) => DropdownMenuItem(
                  value: c.code,
                  child: Text(
                    widget.arabicPrimary
                        ? '${c.nameAr} — ${c.nameFr} (${c.postCode})'
                        : '${c.nameFr} — ${c.nameAr} (${c.postCode})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (code) {
            if (code == null) return;
            final c = communes.where((x) => x.code == code).firstOrNull;
            _selectCommune(c);
          },
        ),
      ],
    );
  }
}
