import 'dart:math' as math;
import 'dart:ui';

/// Perceptually uniform OKLab color scale definitions for `AlgeriaMap.choropleth`.
///
/// Supports sequential, diverging, threshold (stepped), and categorical scales
/// without external dependencies.
sealed class AlgeriaColorScale {
  /// Base constructor.
  const AlgeriaColorScale();

  /// Smooth sequential gradient between [minColor] and [maxColor] in OKLab space.
  const factory AlgeriaColorScale.sequential(
    Color minColor,
    Color maxColor,
  ) = SequentialColorScale;

  /// Diverging gradient from [lowColor] through [midColor] at [midpoint] to [highColor].
  const factory AlgeriaColorScale.diverging({
    required Color lowColor,
    required Color midColor,
    required Color highColor,
    double midpoint,
  }) = DivergingColorScale;

  /// Stepped threshold scale mapping values into discrete buckets.
  ///
  /// [colors] must contain exactly `stops.length + 1` entries:
  /// - `value < stops[0]` -> `colors[0]`
  /// - `stops[i] <= value < stops[i + 1]` -> `colors[i + 1]`
  /// - `value >= stops.last` -> `colors.last`
  const factory AlgeriaColorScale.threshold({
    required List<double> stops,
    required List<Color> colors,
  }) = ThresholdColorScale;

  /// Discrete categorical mapping keyed by integer category IDs or numeric values.
  const factory AlgeriaColorScale.categorical({
    required Map<num, Color> colorsByValue,
    Color fallbackColor,
  }) = CategoricalColorScale;

  /// Resolves a numeric [value] within `[minValue, maxValue]` to a [Color].
  Color resolve(double value, double minValue, double maxValue);

  /// Legend start color (used by `AlgeriaMap.choropleth`).
  Color get legendStartColor;

  /// Legend end color (used by `AlgeriaMap.choropleth`).
  Color get legendEndColor;

  /// Interpolates between [a] and [b] at fraction [t] (`0..1`) in OKLab space.
  static Color lerpOklab(Color a, Color b, double t) {
    if (t <= 0.0) return a;
    if (t >= 1.0) return b;
    final la = _srgbToOklab(a);
    final lb = _srgbToOklab(b);
    final l = la.$1 + (lb.$1 - la.$1) * t;
    final ca = la.$2 + (lb.$2 - la.$2) * t;
    final cb = la.$3 + (lb.$3 - la.$3) * t;
    final alpha = a.a + (b.a - a.a) * t;
    return _oklabToSrgb(l, ca, cb, alpha);
  }

  static double _srgbToLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double _linearToSrgb(double c) {
    final v = c.clamp(0.0, 1.0);
    return v <= 0.0031308
        ? 12.92 * v
        : (1.055 * math.pow(v, 1.0 / 2.4) - 0.055).clamp(0.0, 1.0);
  }

  static double _cbrt(double x) => x < 0
      ? -math.pow(-x, 1.0 / 3.0).toDouble()
      : math.pow(x, 1.0 / 3.0).toDouble();

  static (double, double, double) _srgbToOklab(Color c) {
    final r = _srgbToLinear(c.r);
    final g = _srgbToLinear(c.g);
    final b = _srgbToLinear(c.b);

    final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);

    return (
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    );
  }

  static Color _oklabToSrgb(double l, double a, double b, double alpha) {
    final l_ = l + 0.3963377774 * a + 0.2158037573 * b;
    final m_ = l - 0.1055613458 * a - 0.0638541728 * b;
    final s_ = l - 0.0894841775 * a - 1.2914855480 * b;

    final l3 = l_ * l_ * l_;
    final m3 = m_ * m_ * m_;
    final s3 = s_ * s_ * s_;

    final r = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3;
    final g = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3;
    final bl = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3;

    return Color.from(
      alpha: alpha.clamp(0.0, 1.0),
      red: _linearToSrgb(r),
      green: _linearToSrgb(g),
      blue: _linearToSrgb(bl),
    );
  }
}

/// Smooth sequential OKLab gradient scale.
final class SequentialColorScale extends AlgeriaColorScale {
  /// Creates a sequential scale between [minColor] and [maxColor].
  const SequentialColorScale(this.minColor, this.maxColor);

  /// Color assigned to minimum values.
  final Color minColor;

  /// Color assigned to maximum values.
  final Color maxColor;

  @override
  Color get legendStartColor => minColor;

  @override
  Color get legendEndColor => maxColor;

  @override
  Color resolve(double value, double minValue, double maxValue) {
    final span = maxValue - minValue;
    final t = span == 0 ? 0.5 : (value - minValue) / span;
    return AlgeriaColorScale.lerpOklab(minColor, maxColor, t);
  }
}

/// Diverging OKLab gradient centered around [midpoint].
final class DivergingColorScale extends AlgeriaColorScale {
  /// Creates a diverging scale.
  const DivergingColorScale({
    required this.lowColor,
    required this.midColor,
    required this.highColor,
    this.midpoint = 0.0,
  });

  /// Color for values below [midpoint].
  final Color lowColor;

  /// Neutral color at [midpoint].
  final Color midColor;

  /// Color for values above [midpoint].
  final Color highColor;

  /// Pivot value between negative/low and positive/high wings.
  final double midpoint;

  @override
  Color get legendStartColor => lowColor;

  @override
  Color get legendEndColor => highColor;

  @override
  Color resolve(double value, double minValue, double maxValue) {
    if (value >= midpoint) {
      final span = math.max(1e-9, maxValue - midpoint);
      final t = (value - midpoint) / span;
      return AlgeriaColorScale.lerpOklab(midColor, highColor, t);
    } else {
      final span = math.max(1e-9, midpoint - minValue);
      final t = (midpoint - value) / span;
      return AlgeriaColorScale.lerpOklab(midColor, lowColor, t);
    }
  }
}

/// Stepped bucket scale defined by ascending [stops] and [colors].
final class ThresholdColorScale extends AlgeriaColorScale {
  /// Creates a stepped threshold scale.
  ///
  /// [colors] must contain `stops.length + 1` entries.
  const ThresholdColorScale({
    required this.stops,
    required this.colors,
  });

  /// Ascending numeric thresholds separating color buckets.
  final List<double> stops;

  /// Bucket colors (`stops.length + 1` entries).
  final List<Color> colors;

  @override
  Color get legendStartColor {
    assert(
      colors.length == stops.length + 1,
      'colors.length (${colors.length}) must equal stops.length + 1 (${stops.length + 1})',
    );
    return colors.first;
  }

  @override
  Color get legendEndColor {
    assert(
      colors.length == stops.length + 1,
      'colors.length (${colors.length}) must equal stops.length + 1 (${stops.length + 1})',
    );
    return colors.last;
  }

  @override
  Color resolve(double value, double minValue, double maxValue) {
    assert(
      colors.length == stops.length + 1,
      'colors.length (${colors.length}) must equal stops.length + 1 (${stops.length + 1})',
    );
    for (var i = 0; i < stops.length; i++) {
      if (value < stops[i]) return colors[i];
    }
    return colors.last;
  }
}

/// Discrete lookup color scale for categorical region labels.
final class CategoricalColorScale extends AlgeriaColorScale {
  /// Creates a categorical color scale.
  const CategoricalColorScale({
    required this.colorsByValue,
    this.fallbackColor = const Color(0xFF1E293B),
  });

  /// Exact category value to color map.
  final Map<num, Color> colorsByValue;

  /// Color used when a value has no entry in [colorsByValue].
  final Color fallbackColor;

  @override
  Color get legendStartColor =>
      colorsByValue.isEmpty ? fallbackColor : colorsByValue.values.first;

  @override
  Color get legendEndColor =>
      colorsByValue.isEmpty ? fallbackColor : colorsByValue.values.last;

  @override
  Color resolve(double value, double minValue, double maxValue) {
    return colorsByValue[value] ??
        colorsByValue[value.toInt()] ??
        fallbackColor;
  }
}
