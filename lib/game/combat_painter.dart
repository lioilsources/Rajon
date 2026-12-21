import 'dart:math' as math;
import 'dart:ui';

import '../core/balance.dart';
import '../core/combat/weapons.dart';
import '../core/combat/combat.dart';
import '../core/map/world_data.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import 'view_projection.dart';

/// Draws what combat adds to the scene: pickups, mines, bodies, flames,
/// shots, blasts and the safe-distance circle around a burning car.
class CombatPainter {
  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;

  static const Color hostile = Color(0xFFC8372D);
  static const Color crew = Color(0xFF4FA3D9);
  static const Color fare = Color(0xFFF0C36A);
  static const Color vip = Color(0xFFF4EFE4);
  static const Color cop = Color(0xFF2F57C8);
  static const Color body = Color(0xFF4A2420);
  static const Color pickupAmmo = Color(0xFFF0C36A);
  static const Color pickupVest = Color(0xFF7FC4E8);
  static const Color mine = Color(0xFF8A8F3A);
  static const Color bullet = Color(0xFFFFF1C2);
  static const Color flame = Color(0xFFFF8A2A);
  static const Color fireCore = Color(0xFFFFD25A);
  static const Color blastOuter = Color(0xFFFF6A1F);
  static const Color warning = Color(0xFFE8412C);
  static const Color smoke = Color(0xFF3E3B38);

  bool _in(Vec2 p, double x0, double y0, double x1, double y1, [double m = 2]) =>
      p.x > x0 - m && p.x < x1 + m && p.y > y0 - m && p.y < y1 + m;

  Offset _at(ViewProjection v, Vec2 p, double z) => Offset(v.sx(p.x, z), v.sy(p.y, z));

  /// Ground layer: pickups, mines and bodies, under vehicles.
  void ground(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    final c = sim.combat;
    final spots = sim.world?.pickupSpots ?? const <PickupSpot>[];
    final pulse = 0.75 + 0.25 * math.sin(sim.time * 5);
    for (final i in c.activePickups) {
      final s = spots[i];
      if (!_in(s.pos, x0, y0, x1, y1)) continue;
      final colour = c.pickupContent(i) == null ? pickupVest : pickupAmmo;
      final o = _at(v, s.pos, 0.3);
      final r = 0.45 * v.scale;
      canvas
        ..drawCircle(o, r * 1.6 * pulse, _fill..color = colour.withValues(alpha: 0.25))
        ..drawRect(Rect.fromCenter(center: o, width: r * 1.4, height: r), _fill..color = colour);
    }
    for (final m in c.mines) {
      if (!_in(m.pos, x0, y0, x1, y1)) continue;
      final o = _at(v, m.pos, 0.05);
      final r = 0.35 * v.scale;
      canvas.drawCircle(o, r, _fill..color = mine);
      if (m.arm <= 0 && (sim.time * 2).floor().isEven) canvas.drawCircle(o, r * 0.35, _fill..color = warning);
    }
    for (final w in sim.pedestrians.walkers) {
      if (w.dead && _in(w.pos, x0, y0, x1, y1)) _body(canvas, v, w.pos);
    }
    for (final a in c.actors) {
      if (a.dead && _in(a.pos, x0, y0, x1, y1)) _body(canvas, v, a.pos);
    }
  }

  void _body(Canvas canvas, ViewProjection v, Vec2 p) {
    final o = _at(v, p, 0);
    canvas.drawOval(Rect.fromCenter(center: o, width: 0.9 * v.scale, height: 0.55 * v.scale), _fill..color = body);
  }

  /// Hostiles and crew on foot (people are drawn by the caller's [person]).
  void actors(
    Sim sim,
    double x0,
    double y0,
    double x1,
    double y1,
    void Function(Actor a, Color colour, WeaponKind? held) person,
  ) {
    for (final a in sim.combat.actors) {
      if (a.dead || a.vehicleId != null || !_in(a.pos, x0, y0, x1, y1)) continue;
      final armed = a.kind == ActorKind.hostile || a.kind == ActorKind.crew || a.kind == ActorKind.cop;
      person(a, switch (a.kind) {
        ActorKind.hostile => hostile,
        ActorKind.crew => crew,
        ActorKind.fare => fare,
        ActorKind.vip => vip,
        ActorKind.cop => cop,
      }, armed ? a.weapon : null);
    }
  }

  /// Top layer: flames on burning cars, shots, blasts, the safe circle.
  void air(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    final c = sim.combat;
    final flicker = (sim.time * 12).floor();
    for (final car in sim.vehicles) {
      if (!car.burning || !_in(car.pos, x0, y0, x1, y1, 10)) continue;
      final z = car.spec.height;
      for (var k = 0; k < 4; k++) {
        final along = ((k * 37 + flicker * 13) % 10 / 10 - 0.5) * car.spec.length * 0.7;
        final across = ((k * 53 + flicker * 7) % 10 / 10 - 0.5) * car.spec.width * 0.6;
        final o = _at(v, car.local(along, across), z);
        final r = (0.5 + 0.15 * ((flicker + k) % 3)) * v.scale * v.k(z);
        canvas
          ..drawCircle(o, r, _fill..color = flame.withValues(alpha: 0.8))
          ..drawCircle(o, r * 0.5, _fill..color = fireCore);
      }
    }
    // A worn engine smokes from the bonnet; the puffs drift back and fade (plan Z5b).
    for (final car in sim.vehicles) {
      if (!car.engineWeak || car.burning || !_in(car.pos, x0, y0, x1, y1, 10)) continue;
      final z = car.spec.height;
      final thick = 1 - car.engineFactor;
      for (var k = 0; k < 4; k++) {
        final age = (sim.time * 0.9 + k / 4) % 1;
        final o = _at(
          v,
          car.local(car.spec.length * (0.35 - age * 0.9), (k.isEven ? 0.15 : -0.15) * car.spec.width),
          z + age,
        );
        final r = (0.6 + 1.1 * age) * v.scale * v.k(z);
        canvas.drawCircle(o, r, _fill..color = smoke.withValues(alpha: (0.5 + thick).clamp(0.0, 0.9) * (1 - age)));
      }
    }
    // Stand clear: a circle around a burning car near a player on foot.
    for (final car in sim.vehicles) {
      if (!car.burning) continue;
      final near = sim.players.any(
        (p) => p.vehicleId == null && (p.pos - car.pos).length < Balance.wreckBlastRadius * 2.5,
      );
      if (!near) continue;
      _stroke
        ..color = warning.withValues(alpha: (sim.time * 3).floor().isEven ? 0.9 : 0.4)
        ..strokeWidth = 0.18 * v.scale;
      canvas.drawCircle(_at(v, car.pos, 0), Balance.wreckBlastRadius * v.scale, _stroke);
    }
    for (final s in c.shots) {
      if (!_in(s.pos, x0, y0, x1, y1)) continue;
      final z = s.z;
      final o = _at(v, s.pos, z);
      switch (s.kind) {
        case ShotKind.bullet:
          final tail = s.pos - s.vel * 0.012;
          _stroke
            ..color = bullet
            ..strokeWidth = math.max(1.5, 0.08 * v.scale);
          canvas.drawLine(_at(v, tail, z), o, _stroke);
        case ShotKind.flame:
          final r = (0.35 + 0.5 * (1 - s.left / Balance.weapons[s.weapon]!.range)) * v.scale;
          canvas.drawCircle(o, r, _fill..color = flame.withValues(alpha: 0.55));
        case ShotKind.grenade:
          canvas.drawCircle(o, 0.22 * v.scale * v.k(z), _fill..color = const Color(0xFF3E4A2E));
        case ShotKind.rocket || ShotKind.shell:
          canvas
            ..drawCircle(o, 0.25 * v.scale, _fill..color = const Color(0xFFDDDDDD))
            ..drawCircle(_at(v, s.pos - s.vel * 0.02, z), 0.2 * v.scale, _fill..color = flame);
      }
    }
    for (final b in c.blasts) {
      if (!_in(b.pos, x0, y0, x1, y1, b.radius)) continue;
      final t = b.age / 0.7;
      final o = _at(v, b.pos, 0.5);
      final r = b.radius * (0.4 + 0.6 * t) * v.scale;
      canvas
        ..drawCircle(o, r, _fill..color = blastOuter.withValues(alpha: 0.55 * (1 - t)))
        ..drawCircle(o, r * 0.5, _fill..color = fireCore.withValues(alpha: 0.8 * (1 - t)));
    }
  }
}
