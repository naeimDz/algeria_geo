import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:algeria_geo_core/geometry.dart';
// Retained for Flutter >=3.27 compatibility prior to the 3.47 material_ui split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../color_scale.dart';
import '../flutter_path_cache.dart';

part '../algeria_map_controller.dart';

/// A geographic GPS marker rendered over [AlgeriaMap].
class AlgeriaMapPin {
  /// Creates a map pin positioned by WGS84 [latitude] and [longitude].
  const AlgeriaMapPin({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.color,
    this.label,
    this.radius = 5.0,
    this.pulse = false,
  });

  /// Stable pin identifier.
  final String id;

  /// WGS84 latitude in decimal degrees.
  final double latitude;

  /// WGS84 longitude in decimal degrees.
  final double longitude;

  /// Pin fill and pulse ring color.
  final Color color;

  /// Optional short label associated with the pin.
  final String? label;

  /// Logical pixel radius at 1x zoom.
  final double radius;

  /// Whether to animate an expanding radar ring around this pin.
  final bool pulse;
}

/// Interactive pan/zoom vector map of all 69 Algerian wilayas.
///
/// Uses a two-layer rendering architecture:
/// - **Static layer (`RepaintBoundary`)**: draws the 69 polygons, borders, and
///   Polylabel-centered numeric codes, repainting only on selection/filter changes.
/// - **Dynamic overlay layer**: draws pulsing GPS [pins] independently at 60fps
///   without redrawing the underlying map geometry.
class AlgeriaMap extends StatefulWidget {
  /// Creates an interactive 69-wilaya map.
  ///
  /// Uses [AlgeriaGeo.instance] synchronously by default — no `FutureBuilder`
  /// or asset loading boilerplate required.
  const AlgeriaMap({
    super.key,
    this.geo,
    this.controller,
    this.selectedWilayaCode,
    this.highlightedCodes = const {},
    this.colorForWilaya,
    this.pins = const [],
    this.onWilayaTap,
    this.onWilayaHover,
    this.showWilayaCodes = true,
    this.showZoomControls = true,
    this.showHoverTooltip = true,
    this.showAttribution = true,
    this.borderColor = const Color(0xFF0F172A),
    this.selectedBorderColor = const Color(0xFFFBBF24),
    this.pulseAnimation,
    this.legendMinLabel,
    this.legendMaxLabel,
    this.legendMinColor,
    this.legendMaxColor,
  });

  /// Creates a data-driven Choropleth map coloring each wilaya from numeric [values].
  ///
  /// Uses perceptually uniform OKLab interpolation via [AlgeriaColorScale]
  /// (`sequential`, `diverging`, `threshold`, or `categorical`).
  factory AlgeriaMap.choropleth({
    Key? key,
    AlgeriaGeo? geo,
    AlgeriaMapController? controller,
    required Map<String, num> values,
    AlgeriaColorScale? scale,
    Color minColor = const Color(0xFF1E293B),
    Color maxColor = const Color(0xFF10B981),
    Color emptyColor = const Color(0xFF0F172A),
    String? selectedWilayaCode,
    Set<String> highlightedCodes = const {},
    List<AlgeriaMapPin> pins = const [],
    ValueChanged<Wilaya>? onWilayaTap,
    ValueChanged<Wilaya?>? onWilayaHover,
    bool showWilayaCodes = true,
    bool showZoomControls = true,
    bool showHoverTooltip = true,
    bool showAttribution = true,
    bool showLegend = true,
    String Function(double value)? legendFormatter,
    Color borderColor = const Color(0xFF0F172A),
    Color selectedBorderColor = const Color(0xFFFBBF24),
    Animation<double>? pulseAnimation,
  }) {
    final resolvedScale =
        scale ?? AlgeriaColorScale.sequential(minColor, maxColor);
    final normalized = <String, double>{
      for (final e in values.entries) padWilayaCode(e.key): e.value.toDouble(),
    };
    double minVal = 0;
    double maxVal = 1;
    if (normalized.isNotEmpty) {
      minVal = normalized.values.reduce(math.min);
      maxVal = normalized.values.reduce(math.max);
      if (maxVal == minVal) maxVal = minVal + 1;
    }

    String fmt(double v) =>
        legendFormatter != null ? legendFormatter(v) : v.toStringAsFixed(0);

    return AlgeriaMap(
      key: key,
      geo: geo,
      controller: controller,
      selectedWilayaCode: selectedWilayaCode,
      highlightedCodes: highlightedCodes,
      pins: pins,
      onWilayaTap: onWilayaTap,
      onWilayaHover: onWilayaHover,
      showWilayaCodes: showWilayaCodes,
      showZoomControls: showZoomControls,
      showHoverTooltip: showHoverTooltip,
      showAttribution: showAttribution,
      borderColor: borderColor,
      selectedBorderColor: selectedBorderColor,
      pulseAnimation: pulseAnimation,
      legendMinLabel: showLegend && normalized.isNotEmpty ? fmt(minVal) : null,
      legendMaxLabel: showLegend && normalized.isNotEmpty ? fmt(maxVal) : null,
      legendMinColor: showLegend && normalized.isNotEmpty
          ? resolvedScale.legendStartColor
          : null,
      legendMaxColor: showLegend && normalized.isNotEmpty
          ? resolvedScale.legendEndColor
          : null,
      colorForWilaya: (w) {
        final v = normalized[w.code];
        if (v == null) return emptyColor;
        return resolvedScale.resolve(v, minVal, maxVal);
      },
    );
  }

  /// Optional [AlgeriaGeo] instance; defaults to [AlgeriaGeo.instance].
  final AlgeriaGeo? geo;

  /// Optional imperative controller for camera focus and PNG export.
  final AlgeriaMapController? controller;

  /// Currently selected wilaya code (`"01"`..`"69"`).
  final String? selectedWilayaCode;

  /// Optional subset of wilaya codes to emphasize while dimming others.
  final Set<String> highlightedCodes;

  /// Custom choropleth color resolver; defaults to coloring by [WilayaEra].
  final Color Function(Wilaya wilaya)? colorForWilaya;

  /// Optional WGS84 GPS markers projected onto the map.
  final List<AlgeriaMapPin> pins;

  /// Invoked when the user taps inside a wilaya polygon.
  final ValueChanged<Wilaya>? onWilayaTap;

  /// Invoked when pointer hover enters or leaves a wilaya polygon.
  final ValueChanged<Wilaya?>? onWilayaHover;

  /// Draws numeric wilaya codes at precomputed Polylabel visual centers.
  final bool showWilayaCodes;

  /// Displays zoom-to-selected and reset-view floating buttons.
  final bool showZoomControls;

  /// Displays a floating bilingual hover badge at the bottom-left.
  final bool showHoverTooltip;

  /// Displays `© OpenStreetMap contributors` attribution on the map and inside
  /// exported PNG images to satisfy ODbL 1.0 attribution requirements.
  final bool showAttribution;

  /// Stroke color between adjacent wilayas.
  final Color borderColor;

  /// Highlight border color for [selectedWilayaCode].
  final Color selectedBorderColor;

  /// Optional 0..1 repeating animation driving pulsing [pins].
  final Animation<double>? pulseAnimation;

  /// Optional choropleth legend minimum label.
  final String? legendMinLabel;

  /// Optional choropleth legend maximum label.
  final String? legendMaxLabel;

  /// Optional choropleth legend start color.
  final Color? legendMinColor;

  /// Optional choropleth legend end color.
  final Color? legendMaxColor;

  @override
  State<AlgeriaMap> createState() => _AlgeriaMapState();
}

class _AlgeriaMapState extends State<AlgeriaMap> {
  final TransformationController _transformController =
      TransformationController();
  final GlobalKey _captureKey = GlobalKey();
  String? _hoveredCode;

  AlgeriaGeo get _geo => widget.geo ?? AlgeriaGeo.instance;

  @override
  void initState() {
    super.initState();
    _attachController(widget.controller);
  }

  @override
  void didUpdateWidget(covariant AlgeriaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach();
      _attachController(widget.controller);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _transformController.dispose();
    super.dispose();
  }

  void _attachController(AlgeriaMapController? controller) {
    controller?._attach(
      onReset: _resetZoom,
      onZoomToWilaya: _zoomToWilayaCode,
      onZoomToWilayas: _zoomToWilayaCodes,
      onCapturePng: (pixelRatio) =>
          _captureBoundaryPng(_captureKey, pixelRatio: pixelRatio),
    );
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
  }

  void _zoomToWilayaCode(String code) {
    final wilaya = _geo.wilayaByCode(code);
    if (wilaya == null) return;
    _zoomToBounds(wilaya.bounds, focusCenter: wilaya.labelCenter);
  }

  void _zoomToWilayaCodes(Set<String> codes) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    var found = false;
    for (final raw in codes) {
      final w = _geo.wilayaByCode(raw);
      if (w == null) continue;
      found = true;
      if (w.bounds.minX < minX) minX = w.bounds.minX;
      if (w.bounds.minY < minY) minY = w.bounds.minY;
      if (w.bounds.maxX > maxX) maxX = w.bounds.maxX;
      if (w.bounds.maxY > maxY) maxY = w.bounds.maxY;
    }
    if (!found) return;
    final union = GeoRect(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
    _zoomToBounds(union, focusCenter: union.center);
  }

  void _zoomToBounds(GeoRect bounds, {required GeoPoint focusCenter}) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;
    final fit = _MapFitTransform.forSize(size, _geo.viewBox);
    final centerInWidget = fit.svgToWidget(
      Offset(focusCenter.x, focusCenter.y),
    );
    final spanX = math.max(bounds.width, 550.0);
    final spanY = math.max(bounds.height, 550.0);
    final scale = math
        .min(fit.viewBox.width / spanX, fit.viewBox.height / spanY)
        .clamp(1.4, 7.5);
    final tx = (size.width / 2) - centerInWidget.dx * scale;
    final ty = (size.height / 2) - centerInWidget.dy * scale;
    final m = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
    _transformController.value = m;
  }

  void _zoomToSelected() {
    final code = widget.selectedWilayaCode;
    if (code != null) _zoomToWilayaCode(code);
  }

  Wilaya? _hitTest(Offset localPosition, Size size) {
    final fit = _MapFitTransform.forSize(size, _geo.viewBox);
    final svgPt = fit.widgetToSvg(localPosition);
    return AlgeriaGeometry.instance.wilayaAtSvgPoint(svgPt.dx, svgPt.dy);
  }

  Color _defaultColor(Wilaya w) {
    return switch (w.era) {
      WilayaEra.historic48 => const Color(0xFF1E3A5F),
      WilayaEra.expanded58 => const Color(0xFF0F766E),
      WilayaEra.reformed69 => const Color(0xFFD97706),
    };
  }

  @override
  Widget build(BuildContext context) {
    final geo = _geo;
    final pathCache = FlutterWilayaPathCache.instance;
    final pulseAnim =
        widget.pulseAnimation ?? const AlwaysStoppedAnimation<double>(0.45);
    final defaultFontFamily = DefaultTextStyle.of(context).style.fontFamily;
    final hoveredWilaya =
        _hoveredCode == null ? null : geo.wilayaByCode(_hoveredCode!);
    final paddedSelected = widget.selectedWilayaCode == null
        ? null
        : padWilayaCode(widget.selectedWilayaCode!);
    final selectedWilaya =
        paddedSelected == null ? null : geo.wilayaByCode(paddedSelected);

    return Semantics(
      label: selectedWilaya == null
          ? 'Interactive map of Algeria 69 wilayas'
          : 'Map of Algeria 69 wilayas, selected ${selectedWilaya.code} '
              '${selectedWilaya.nameFr} (${selectedWilaya.nameAr})',
      child: Stack(
        children: [
          RepaintBoundary(
            key: _captureKey,
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final size =
                        Size(constraints.maxWidth, constraints.maxHeight);
                    return InteractiveViewer(
                      transformationController: _transformController,
                      minScale: 0.9,
                      maxScale: 14.0,
                      boundaryMargin: const EdgeInsets.all(100),
                      child: MouseRegion(
                        cursor: _hoveredCode != null
                            ? SystemMouseCursors.click
                            : SystemMouseCursors.grab,
                        onHover: (event) {
                          final hit = _hitTest(event.localPosition, size);
                          if (hit?.code != _hoveredCode) {
                            setState(() => _hoveredCode = hit?.code);
                            widget.onWilayaHover?.call(hit);
                          }
                        },
                        onExit: (_) {
                          if (_hoveredCode != null) {
                            setState(() => _hoveredCode = null);
                            widget.onWilayaHover?.call(null);
                          }
                        },
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) {
                            final hit = _hitTest(details.localPosition, size);
                            if (hit != null) {
                              widget.onWilayaTap?.call(hit);
                            }
                          },
                          child: SizedBox(
                            width: size.width,
                            height: size.height,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                // Vector polygon & border layer (isolated from 60fps pin pulses).
                                AnimatedBuilder(
                                  animation: _transformController,
                                  builder: (context, _) {
                                    return CustomPaint(
                                      size: size,
                                      isComplex: true,
                                      painter: _StaticWilayaMapPainter(
                                        geo: geo,
                                        pathCache: pathCache,
                                        colorForWilaya: widget.colorForWilaya ??
                                            _defaultColor,
                                        selectedCode: paddedSelected,
                                        hoveredCode: _hoveredCode,
                                        highlightedCodes:
                                            widget.highlightedCodes,
                                        borderColor: widget.borderColor,
                                        selectedBorderColor:
                                            widget.selectedBorderColor,
                                        zoomScale: _transformController.value
                                            .getMaxScaleOnAxis(),
                                      ),
                                    );
                                  },
                                ),
                                // Zoom-aware LOD labels + 60fps pulsing GPS pins layer.
                                if (widget.showWilayaCodes ||
                                    widget.pins.isNotEmpty)
                                  RepaintBoundary(
                                    child: AnimatedBuilder(
                                      animation: Listenable.merge([
                                        pulseAnim,
                                        _transformController,
                                      ]),
                                      builder: (context, _) {
                                        return CustomPaint(
                                          size: size,
                                          painter: _DynamicMapOverlayPainter(
                                            geo: geo,
                                            showWilayaCodes:
                                                widget.showWilayaCodes,
                                            selectedCode: paddedSelected,
                                            hoveredCode: _hoveredCode,
                                            highlightedCodes:
                                                widget.highlightedCodes,
                                            fontFamily: defaultFontFamily,
                                            pins: widget.pins,
                                            pulsePhase: pulseAnim.value,
                                            zoomScale: _transformController
                                                .value
                                                .getMaxScaleOnAxis(),
                                            borderColor: widget.borderColor,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (widget.showAttribution)
                  const Positioned(
                    right: 8,
                    top: 8,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0x990F172A),
                          borderRadius: BorderRadius.all(
                            Radius.circular(4),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: Color(0xCCCBD5E1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.legendMinLabel != null &&
              widget.legendMaxLabel != null &&
              widget.legendMinColor != null &&
              widget.legendMaxColor != null)
            Positioned(
              left: 12,
              top: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.legendMinLabel!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 64,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: LinearGradient(
                            colors: [
                              widget.legendMinColor!,
                              widget.legendMaxColor!,
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.legendMaxLabel!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (widget.showZoomControls)
            Positioned(
              right: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ZoomIconButton(
                    icon: Icons.center_focus_strong,
                    tooltip: 'Focus selected wilaya',
                    onPressed: widget.selectedWilayaCode == null
                        ? null
                        : _zoomToSelected,
                  ),
                  const SizedBox(height: 6),
                  _ZoomIconButton(
                    icon: Icons.fit_screen,
                    tooltip: 'Reset zoom',
                    onPressed: _resetZoom,
                  ),
                ],
              ),
            ),
          if (widget.showHoverTooltip && hoveredWilaya != null)
            Positioned(
              left: 12,
              bottom: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE60F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Text(
                    '${hoveredWilaya.code} · ${hoveredWilaya.nameAr} · ${hoveredWilaya.nameFr}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF8FAFC),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ZoomIconButton extends StatelessWidget {
  const _ZoomIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xCC0F172A),
      borderRadius: BorderRadius.circular(8),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: const Color(0xFFE2E8F0)),
      ),
    );
  }
}

class _MapFitTransform {
  const _MapFitTransform({
    required this.scale,
    required this.dx,
    required this.dy,
    required this.viewBox,
  });

  final double scale;
  final double dx;
  final double dy;
  final GeoRect viewBox;

  static _MapFitTransform forSize(Size size, GeoRect viewBox) {
    const padding = 16.0;
    final availW = math.max(1.0, size.width - padding * 2);
    final availH = math.max(1.0, size.height - padding * 2);
    final scale = math.min(availW / viewBox.width, availH / viewBox.height);
    final dx = (size.width - viewBox.width * scale) / 2 - viewBox.minX * scale;
    final dy =
        (size.height - viewBox.height * scale) / 2 - viewBox.minY * scale;
    return _MapFitTransform(scale: scale, dx: dx, dy: dy, viewBox: viewBox);
  }

  Offset svgToWidget(Offset svgPoint) =>
      Offset(svgPoint.dx * scale + dx, svgPoint.dy * scale + dy);

  Offset widgetToSvg(Offset widgetPoint) =>
      Offset((widgetPoint.dx - dx) / scale, (widgetPoint.dy - dy) / scale);
}

class _StaticWilayaMapPainter extends CustomPainter {
  _StaticWilayaMapPainter({
    required this.geo,
    required this.pathCache,
    required this.colorForWilaya,
    required this.selectedCode,
    required this.hoveredCode,
    required this.highlightedCodes,
    required this.borderColor,
    required this.selectedBorderColor,
    required this.zoomScale,
  });

  final AlgeriaGeo geo;
  final FlutterWilayaPathCache pathCache;
  final Color Function(Wilaya) colorForWilaya;
  final String? selectedCode;
  final String? hoveredCode;
  final Set<String> highlightedCodes;
  final Color borderColor;
  final Color selectedBorderColor;
  final double zoomScale;

  @override
  void paint(Canvas canvas, Size size) {
    final fit = _MapFitTransform.forSize(size, geo.viewBox);
    final strokeScale =
        fit.scale * math.pow(math.max(1.0, zoomScale), 0.90).toDouble();

    canvas.save();
    canvas.translate(fit.dx, fit.dy);
    canvas.scale(fit.scale, fit.scale);

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = borderColor
      ..strokeWidth = 0.95 / strokeScale
      ..strokeJoin = StrokeJoin.round;

    final selectedStroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = selectedBorderColor
      ..strokeWidth = 2.1 / strokeScale
      ..strokeJoin = StrokeJoin.round;

    final hasFilter = highlightedCodes.isNotEmpty;

    for (final w in geo.wilayas) {
      final path = pathCache.pathsByCode[w.code];
      if (path == null) continue;
      final isSelected = w.code == selectedCode;
      final isHovered = w.code == hoveredCode;
      final isDimmed = hasFilter && !highlightedCodes.contains(w.code);

      var fill = colorForWilaya(w);
      if (isDimmed) {
        fill = fill.withValues(alpha: 0.22);
      } else if (isSelected) {
        fill = Color.lerp(fill, selectedBorderColor, 0.35)!;
      } else if (isHovered) {
        fill = Color.lerp(fill, Colors.white, 0.2)!;
      }

      fillPaint.color = fill;
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }

    if (selectedCode != null) {
      final selectedPath = pathCache.pathsByCode[selectedCode];
      if (selectedPath != null) {
        canvas.drawPath(selectedPath, selectedStroke);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StaticWilayaMapPainter oldDelegate) =>
      oldDelegate.colorForWilaya != colorForWilaya ||
      oldDelegate.selectedCode != selectedCode ||
      oldDelegate.hoveredCode != hoveredCode ||
      oldDelegate.highlightedCodes != highlightedCodes ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.selectedBorderColor != selectedBorderColor ||
      oldDelegate.zoomScale != zoomScale ||
      oldDelegate.geo != geo;
}

class _DynamicMapOverlayPainter extends CustomPainter {
  _DynamicMapOverlayPainter({
    required this.geo,
    required this.showWilayaCodes,
    required this.selectedCode,
    required this.hoveredCode,
    required this.highlightedCodes,
    required this.fontFamily,
    required this.pins,
    required this.pulsePhase,
    required this.zoomScale,
    required this.borderColor,
  });

  final AlgeriaGeo geo;
  final bool showWilayaCodes;
  final String? selectedCode;
  final String? hoveredCode;
  final Set<String> highlightedCodes;
  final String? fontFamily;
  final List<AlgeriaMapPin> pins;
  final double pulsePhase;
  final double zoomScale;
  final Color borderColor;

  int _priorityScore(Wilaya w) {
    if (w.code == selectedCode) return 3;
    if (w.code == hoveredCode) return 2;
    if (highlightedCodes.contains(w.code)) return 1;
    return 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fit = _MapFitTransform.forSize(size, geo.viewBox);
    final effectiveScale = fit.scale * math.max(1.0, zoomScale);

    canvas.save();
    canvas.translate(fit.dx, fit.dy);
    canvas.scale(fit.scale, fit.scale);

    if (showWilayaCodes) {
      final hasFilter = highlightedCodes.isNotEmpty;
      final ordered = geo.wilayas.toList(growable: false)
        ..sort((a, b) {
          final p = _priorityScore(b).compareTo(_priorityScore(a));
          if (p != 0) return p;
          return b.svgArea.compareTo(a.svgArea);
        });

      final placedRects = <Rect>[];
      final pad = 4.0 / effectiveScale;

      for (final w in ordered) {
        final isFocus = w.code == selectedCode || w.code == hoveredCode;
        final isDimmed = hasFilter && !highlightedCodes.contains(w.code);
        final apparentW = w.bounds.width * effectiveScale;
        final apparentH = w.bounds.height * effectiveScale;
        final apparentArea = w.svgArea * effectiveScale * effectiveScale;

        if (!isFocus) {
          if (apparentW < 34 || apparentH < 22 || apparentArea < 680) {
            continue;
          }
          if (isDimmed && apparentArea < 1600) {
            continue;
          }
        }

        // Offset slightly downward if a pin sits near the Polylabel center.
        var center = Offset(w.labelCenter.x, w.labelCenter.y);
        for (final pin in pins) {
          final pPt = geo.bbox.project(pin.latitude, pin.longitude);
          final dx = (pPt.x - center.dx) * effectiveScale;
          final dy = (pPt.y - center.dy) * effectiveScale;
          if (dx * dx + dy * dy < 196.0) {
            center = Offset(center.dx, center.dy + (13.0 / effectiveScale));
            break;
          }
        }

        final alpha = isFocus ? 0.98 : (isDimmed ? 0.32 : 0.82);
        final tp = TextPainter(
          text: TextSpan(
            text: w.code,
            style: TextStyle(
              fontFamily: fontFamily,
              color: Colors.white.withValues(alpha: alpha),
              fontSize: (isFocus ? 11.0 : 9.5) / effectiveScale,
              fontWeight: isFocus ? FontWeight.w800 : FontWeight.w700,
              shadows: [
                Shadow(
                  color: const Color(0xDD070D19),
                  blurRadius: 3.0 / effectiveScale,
                ),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final topLeft = center - Offset(tp.width / 2, tp.height / 2);
        final rect = Rect.fromLTWH(
          topLeft.dx - pad,
          topLeft.dy - pad,
          tp.width + pad * 2,
          tp.height + pad * 2,
        );

        if (!isFocus && placedRects.any((r) => r.overlaps(rect))) {
          continue;
        }
        placedRects.add(rect);
        tp.paint(canvas, topLeft);
      }
    }

    for (final pin in pins) {
      final projected = geo.bbox.project(pin.latitude, pin.longitude);
      final pt = Offset(projected.x, projected.y);
      final r = pin.radius / effectiveScale;
      if (pin.pulse) {
        final ringPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 / effectiveScale
          ..color = pin.color.withValues(alpha: (1.0 - pulsePhase) * 0.85);
        canvas.drawCircle(pt, r * (1.2 + 2.2 * pulsePhase), ringPaint);
      }
      canvas.drawCircle(pt, r, Paint()..color = pin.color);
      canvas.drawCircle(
        pt,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / effectiveScale
          ..color = borderColor,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DynamicMapOverlayPainter oldDelegate) =>
      oldDelegate.showWilayaCodes != showWilayaCodes ||
      oldDelegate.selectedCode != selectedCode ||
      oldDelegate.hoveredCode != hoveredCode ||
      oldDelegate.highlightedCodes != highlightedCodes ||
      oldDelegate.fontFamily != fontFamily ||
      oldDelegate.pins != pins ||
      oldDelegate.pulsePhase != pulsePhase ||
      oldDelegate.zoomScale != zoomScale ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.geo != geo;
}
