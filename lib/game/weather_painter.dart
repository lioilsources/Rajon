import 'dart:math' as math;
import 'dart:ui';

import '../core/map/tile_data.dart';
import '../core/weather.dart';
import 'map_style.dart';

/// How the season and the snow on the ground look (M8): colours of the ground,
/// the tree crowns and the roofs. Tiles are re-recorded when [key] changes.
class SeasonLook {
  const SeasonLook(this.season, this.snow);

  /// A look for [season] with [snow] rounded to fifths, so tiles redraw rarely.
  factory SeasonLook.of(Season season, double snow) => SeasonLook(season, (snow * 5).round() / 5);

  static const SeasonLook summer = SeasonLook(Season.summer, 0);

  final Season season;
  final double snow;

  int get key => season.index * 10 + (snow * 5).round();

  static const Color _snow = Color(0xFFD6DAE0);
  static const Set<int> _plants = {
    GroundKind.garden,
    GroundKind.cemetery,
    GroundKind.grass,
    GroundKind.forest,
    GroundKind.pitch,
    GroundKind.hedge,
  };

  /// Kinds the traffic and walkers keep clear: less snow lies there.
  static const Set<int> _driven = {GroundKind.road, GroundKind.marking, GroundKind.zebra, GroundKind.rail};

  Color ground(int kind) {
    var c = MapStyle.groundColour(kind);
    if (kind == GroundKind.water) return c;
    if (_plants.contains(kind)) {
      c = switch (season) {
        Season.spring => Color.lerp(c, const Color(0xFF2E3E20), 0.5)!,
        Season.summer => c,
        Season.autumn => Color.lerp(c, const Color(0xFF3A3320), 0.45)!,
        Season.winter => Color.lerp(c, const Color(0xFF2C2D29), 0.55)!,
      };
    }
    if (snow > 0) {
      final k = _driven.contains(kind) ? 0.3 : (_plants.contains(kind) ? 0.85 : 0.6);
      c = Color.lerp(c, _snow, snow * k)!;
    }
    return c;
  }

  /// Crown and its lit half for a tree at [x], [y] (varied by place in autumn and spring).
  (Color, Color) tree(double x, double y) {
    final h = ((x * 12.9898 + y * 78.233).abs() * 43758.5453) % 1;
    final (crown, lit) = switch (season) {
      Season.spring => (const Color(0xCC2A4424), h < 0.35 ? const Color(0x88D9A7B4) : const Color(0x553C6434)),
      Season.summer => (MapStyle.treeCrown, MapStyle.treeCrownLight),
      Season.autumn => (
        h < 0.33
            ? const Color(0xCC5E4A1C)
            : h < 0.66
            ? const Color(0xCC623E20)
            : const Color(0xCC4A4A22),
        const Color(0x55A07A30),
      ),
      Season.winter => (const Color(0x663A3029), const Color(0x22504438)),
    };
    if (snow <= 0) return (crown, lit);
    return (crown, Color.lerp(lit, const Color(0xCCE4E8EC), snow)!);
  }

  Color roof(Color c) => snow > 0 ? Color.lerp(c, _snow, snow * 0.85)! : c;
}

/// Rain, snowfall, fog and lightning over the scene, in screen space (M8).
/// Moves with game [time], so a paused game holds still.
class WeatherPainter {
  final Paint _paint = Paint()..strokeCap = StrokeCap.round;

  /// Counts for tests: drops and flakes drawn in the last frame.
  int drops = 0, flakes = 0;

  static double _hash(int i, int salt) {
    final x = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  void paint(Canvas canvas, Size size, Weather w, double time) {
    drops = 0;
    flakes = 0;
    final rain = w.wet, snow = w.snowing, fog = w.fog;
    final scale = size.width / 400;
    if (rain > 0.02) {
      final n = (220 * rain).round();
      _paint
        ..color = Color.fromARGB((90 + 60 * rain).round(), 190, 205, 225)
        ..strokeWidth = math.max(1, scale * 1.1);
      final len = size.height * 0.035;
      for (var i = 0; i < n; i++) {
        final speed = size.height * (1.6 + _hash(i, 1) * 0.6);
        final y = (_hash(i, 2) * size.height + time * speed) % (size.height + len) - len;
        final x = (_hash(i, 3) * (size.width + len) - y * 0.18) % (size.width + len);
        canvas.drawLine(Offset(x, y), Offset(x - len * 0.18, y + len), _paint);
      }
      drops = n;
    }
    if (snow > 0.02) {
      final n = (260 * snow).round();
      _paint.color = Color.fromARGB((170 + 60 * snow).round(), 236, 240, 245);
      for (var i = 0; i < n; i++) {
        final r = scale * (1.0 + _hash(i, 4) * 1.8);
        final speed = size.height * (0.08 + _hash(i, 5) * 0.08);
        final y = (_hash(i, 6) * size.height + time * speed) % (size.height + 4) - 2;
        final x = (_hash(i, 7) * size.width + math.sin(time * (0.6 + _hash(i, 8)) + i) * 14 * scale) % size.width;
        canvas.drawCircle(Offset(x, y), r, _paint);
      }
      flakes = n;
    }
    if (fog > 0.02) {
      final c = Offset(size.width / 2, size.height * 0.6);
      final shader = Gradient.radial(
        c,
        size.longestSide * 0.7,
        [Color.fromARGB((70 * fog).round(), 150, 152, 155), Color.fromARGB((215 * fog).round(), 150, 152, 155)],
        const [0.15, 1],
      );
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
    }
    if (w.flash > 0.01) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Color.fromARGB((150 * w.flash).round(), 230, 235, 255));
    }
  }
}
