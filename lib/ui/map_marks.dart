import 'dart:math' as math;
import 'dart:ui';

import '../core/combat/combat.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import '../game/combat_painter.dart';
import '../game/map_style.dart';
import '../game/palette.dart';

/// Who a dot on the map stands for.
enum MarkKind { walker, hostile, crew, fare, vip, mate, cop }

/// A dot on the minimap or the big map.
typedef MapMark = ({Vec2 pos, MarkKind kind});

/// Where the player is and where they face (heading 0 = north, clockwise).
typedef MapSelf = ({Vec2 pos, double heading});

/// Reads the dots for the maps from the simulation (rendering only reads state).
class MapMarks {
  MapMarks._();

  /// Player [me], in a vehicle with the vehicle's heading.
  static MapSelf self(Sim sim, [int me = 0]) {
    final p = sim.players[me];
    final v = sim.vehicleById(p.vehicleId);
    return v == null ? (pos: p.pos, heading: p.heading) : (pos: v.pos, heading: v.heading);
  }

  /// The area of "Na špiona" (plan Z6c), if it is played.
  static (Vec2, double)? area(Sim sim) => switch (sim.spy) {
    final s? => (s.centre, s.radius),
    null => null,
  };

  static void paintArea(Canvas canvas, Offset c, double r) => canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Palette.warm,
  );

  /// People within [reach] of [centre], walkers first so the rest draws on top.
  static List<MapMark> of(Sim sim, Vec2 centre, double reach, {int me = 0}) {
    final out = <MapMark>[];
    bool near(Vec2 p) => (p - centre).length <= reach;
    for (final w in sim.pedestrians.walkers) {
      if (!w.dead && near(w.pos)) out.add((pos: w.pos, kind: MarkKind.walker));
    }
    for (final a in sim.combat.actors) {
      if (a.dead) continue;
      final pos = sim.vehicleById(a.vehicleId)?.pos ?? a.pos;
      if (!near(pos)) continue;
      out.add((
        pos: pos,
        kind: switch (a.kind) {
          ActorKind.hostile => MarkKind.hostile,
          ActorKind.crew => MarkKind.crew,
          ActorKind.fare => MarkKind.fare,
          ActorKind.vip => MarkKind.vip,
          ActorKind.cop => MarkKind.cop,
        },
      ));
    }
    for (final (i, p) in sim.players.indexed) {
      if (i == me) continue;
      final pos = sim.vehicleById(p.vehicleId)?.pos ?? p.pos;
      // In "Na špiona" the map does not tell players from walkers.
      final kind = sim.spy?.shown(i) ?? true ? MarkKind.mate : MarkKind.walker;
      if (near(pos)) out.add((pos: pos, kind: kind));
    }
    return out;
  }

  static Color colour(MarkKind k) => switch (k) {
    MarkKind.walker => MapStyle.walkers.first,
    MarkKind.hostile => CombatPainter.hostile,
    MarkKind.crew => CombatPainter.crew,
    MarkKind.fare => CombatPainter.fare,
    MarkKind.vip => CombatPainter.vip,
    MarkKind.mate => Palette.accent,
    MarkKind.cop => CombatPainter.cop,
  };

  /// Dot radius in logical pixels; walkers are faint and small.
  static double radius(MarkKind k) => k == MarkKind.walker ? 1.4 : 2.8;

  /// Paints [marks] with [toScreen] mapping world to canvas points.
  static void paint(Canvas canvas, List<MapMark> marks, Offset Function(Vec2) toScreen, {double scale = 1}) {
    final edge = Paint()..color = const Color(0xCC000000);
    final fill = Paint();
    for (final m in marks) {
      final o = toScreen(m.pos);
      final r = radius(m.kind) * scale;
      if (m.kind == MarkKind.walker) {
        canvas.drawCircle(o, r, fill..color = const Color(0x99E6E0D2));
        continue;
      }
      canvas
        ..drawCircle(o, r + 1, edge)
        ..drawCircle(o, r, fill..color = colour(m.kind));
    }
  }

  /// The player as an arrow pointing where they face.
  static void paintSelf(Canvas canvas, Offset c, double heading, {double size = 7}) {
    final f = Offset(math.sin(heading), -math.cos(heading));
    final s = Offset(-f.dy, f.dx);
    final path = Path()
      ..moveTo(c.dx + f.dx * size, c.dy + f.dy * size)
      ..lineTo(c.dx - f.dx * size * 0.7 + s.dx * size * 0.7, c.dy - f.dy * size * 0.7 + s.dy * size * 0.7)
      ..lineTo(c.dx - f.dx * size * 0.3, c.dy - f.dy * size * 0.3)
      ..lineTo(c.dx - f.dx * size * 0.7 - s.dx * size * 0.7, c.dy - f.dy * size * 0.7 - s.dy * size * 0.7)
      ..close();
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = Palette.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(path, Paint()..color = Palette.accent);
  }
}
