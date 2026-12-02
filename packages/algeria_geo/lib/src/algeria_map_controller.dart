part of 'widgets/algeria_map.dart';

/// Imperative controller for [AlgeriaMap].
///
/// Enables programmatic camera focus (`zoomToWilaya`, `zoomToWilayas`,
/// `resetView`) and high-DPI PNG image export (`capturePngBytes`) for reports
/// and PDFs without leaking internal widget state. Notifies listeners when
/// programmatic camera commands (`zoomToWilaya`, `zoomToWilayas`, `resetView`)
/// are invoked.
class AlgeriaMapController extends ChangeNotifier {
  VoidCallback? _onReset;
  void Function(String code)? _onZoomToWilaya;
  void Function(Set<String> codes)? _onZoomToWilayas;
  Future<Uint8List?> Function(double pixelRatio)? _onCapturePng;

  /// Whether this controller is currently attached to a mounted [AlgeriaMap].
  bool get isAttached => _onReset != null;

  /// Resets pan and zoom to fit all 69 wilayas.
  void resetView() {
    _onReset?.call();
    notifyListeners();
  }

  /// Frames a single wilaya by its 69-system [wilayaCode] (`"01"`..`"69"`).
  void zoomToWilaya(String wilayaCode) {
    _onZoomToWilaya?.call(wilayaCode);
    notifyListeners();
  }

  /// Frames the combined bounding box of multiple [wilayaCodes].
  void zoomToWilayas(Set<String> wilayaCodes) {
    _onZoomToWilayas?.call(wilayaCodes);
    notifyListeners();
  }

  /// Captures the current map viewport (including OSM attribution when enabled)
  /// as PNG bytes at [pixelRatio].
  ///
  /// Returns `null` if the map is not mounted or has not painted a frame yet.
  Future<Uint8List?> capturePngBytes({double pixelRatio = 2.0}) {
    final handler = _onCapturePng;
    if (handler == null) return Future<Uint8List?>.value(null);
    return handler(pixelRatio);
  }

  void _attach({
    required VoidCallback onReset,
    required void Function(String code) onZoomToWilaya,
    required void Function(Set<String> codes) onZoomToWilayas,
    required Future<Uint8List?> Function(double pixelRatio) onCapturePng,
  }) {
    _onReset = onReset;
    _onZoomToWilaya = onZoomToWilaya;
    _onZoomToWilayas = onZoomToWilayas;
    _onCapturePng = onCapturePng;
  }

  void _detach() {
    _onReset = null;
    _onZoomToWilaya = null;
    _onZoomToWilayas = null;
    _onCapturePng = null;
  }
}

Future<Uint8List?> _captureBoundaryPng(
  GlobalKey boundaryKey, {
  double pixelRatio = 2.0,
}) async {
  final renderObject = boundaryKey.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) return null;
  final image = await renderObject.toImage(pixelRatio: pixelRatio);
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
