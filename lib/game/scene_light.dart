import 'dart:math' as math;
import 'dart:ui';

import '../core/balance.dart';

/// Colour of the scene by time of day (M7a.2): a colour matrix blended between
/// day, dusk (the original palette, unchanged) and night, with a pink tint at dawn.
class SceneLight {
  /// Red, green and blue scale and a common lift (0..1) per key darkness.
  static const List<(double, List<double>)> _keys = [
    (0.0, [1.7, 1.66, 1.55, 0.05]),
    (0.5, [1.0, 1.0, 1.0, 0.0]),
    (1.0, [0.36, 0.42, 0.62, 0.0]),
  ];

  /// Extra scale of red, green and blue at dawn, at its strongest at dusk darkness.
  static const List<double> _dawn = [1.06, 0.95, 1.0];

  double _r = 1, _g = 1, _b = 1, _lift = 0;
  double darkness = Balance.duskDarkness;
  ColorFilter? _filter;

  /// The matrix as a filter for a layer; null when the palette is unchanged.
  ColorFilter? get filter => _filter;

  /// How strongly lamps and headlights shine, 0 to 1.
  double get glow => ((darkness - Balance.lightsOn) / (1 - Balance.lightsOn)).clamp(0, 1).toDouble();

  /// [overcast] dims the day under clouds; [wet] darkens the ground in rain (M8).
  void update(double darkness, double hour, {double overcast = 0, double wet = 0}) {
    this.darkness = darkness;
    darkness = math.min(1, darkness + overcast * 0.12);
    var k = 1;
    while (k < _keys.length - 1 && darkness > _keys[k].$1) {
      k++;
    }
    final (d0, a) = _keys[k - 1];
    final (d1, b) = _keys[k];
    final t = ((darkness - d0) / (d1 - d0)).clamp(0.0, 1.0);
    double mix(int i) => a[i] + (b[i] - a[i]) * t;
    _r = mix(0);
    _g = mix(1);
    _b = mix(2);
    _lift = mix(3);
    if (hour < 12) {
      // Dawn: strongest half way between night and day.
      final w = 1 - ((darkness - Balance.duskDarkness).abs() / Balance.duskDarkness).clamp(0.0, 1.0);
      _r *= 1 + (_dawn[0] - 1) * w;
      _g *= 1 + (_dawn[1] - 1) * w;
      _b *= 1 + (_dawn[2] - 1) * w;
    }
    if (wet > 0) {
      _r *= 1 - 0.14 * wet;
      _g *= 1 - 0.12 * wet;
      _b *= 1 - 0.06 * wet;
    }
    final same = (_r - 1).abs() < 1e-3 && (_g - 1).abs() < 1e-3 && (_b - 1).abs() < 1e-3 && _lift < 1e-3;
    _filter = same
        ? null
        : ColorFilter.matrix([
            _r, 0, 0, 0, _lift * 255, //
            0, _g, 0, 0, _lift * 255,
            0, 0, _b, 0, _lift * 255,
            0, 0, 0, 1, 0,
          ]);
  }

  /// [c] as the matrix shows it, for colours drawn outside the filtered layer.
  Color apply(Color c) {
    if (_filter == null) return c;
    return Color.from(
      alpha: c.a,
      red: (c.r * _r + _lift).clamp(0, 1),
      green: (c.g * _g + _lift).clamp(0, 1),
      blue: (c.b * _b + _lift).clamp(0, 1),
    );
  }
}
