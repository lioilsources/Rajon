import 'dart:math' as math;

import 'balance.dart';
import 'map/collision_map.dart';
import 'map/world_data.dart';
import 'vec2.dart';

/// One vehicle in the world: parked, driven, or a ferry on its own.
class VehicleState {
  VehicleState({required this.id, required this.kind, required this.pos, required this.heading, double? hp, this.fuel = 80})
    : hp = hp ?? Balance.vehicles[kind]!.hp;

  final int id;
  final VehicleKind kind;
  Vec2 pos;

  /// Radians, 0 = north, clockwise.
  double heading;

  /// Signed speed along [heading], m/s.
  double speed = 0;
  double hp;

  /// 0..100.
  double fuel;

  /// Whether the last step ended against a wall or another vehicle.
  bool blocked = false;

  VehicleSpec get spec => Balance.vehicles[kind]!;
  Vec2 get forward => Vec2(math.sin(heading), -math.cos(heading));
  Vec2 get right => Vec2(math.cos(heading), math.sin(heading));

  /// Collision circles along the length: radius and offsets from the centre.
  double get circleRadius => spec.width / 2;

  List<double> get circleOffsets {
    final r = circleRadius;
    final n = math.max(1, (spec.length / spec.width).round());
    if (n == 1) return const [0];
    final span = spec.length / 2 - r;
    return [for (var i = 0; i < n; i++) -span + 2 * span * i / (n - 1)];
  }

  /// A world point in the vehicle's frame: [along] forward, [across] to the right.
  Vec2 local(double along, double across) => pos + forward * along + right * across;

  /// Whether a world point lies within the hull rectangle grown by [margin].
  bool hullContains(Vec2 p, [double margin = 0]) {
    final d = p - pos;
    final f = forward, r = right;
    final a = d.x * f.x + d.y * f.y, c = d.x * r.x + d.y * r.y;
    return a.abs() <= spec.length / 2 + margin && c.abs() <= spec.width / 2 + margin;
  }

  /// Distance from a point to the hull rectangle (0 inside).
  double hullDistance(Vec2 p) {
    final d = p - pos;
    final f = forward, r = right;
    final a = (d.x * f.x + d.y * f.y).abs() - spec.length / 2;
    final c = (d.x * r.x + d.y * r.y).abs() - spec.width / 2;
    final ax = math.max(a, 0.0), cx = math.max(c, 0.0);
    return math.sqrt(ax * ax + cx * cx);
  }
}

/// Converts a world-space stick direction into throttle and steering (scheme A):
/// the vehicle turns towards the stick; pulling against the way it faces
/// brakes and then reverses.
(double throttle, double steer) stickDrive(VehicleState v, Vec2 stick) {
  final m = math.min(1.0, stick.length);
  if (m == 0) return (0, 0);
  final want = math.atan2(stick.x, -stick.y);
  final diff = wrapAngle(want - v.heading);
  if (diff.abs() <= Balance.stickReverseAngle) {
    return (m, (diff / Balance.stickSteerAngle).clamp(-1.0, 1.0));
  }
  // Against the heading: brake, then back up with the rear towards the stick.
  final rear = wrapAngle(diff - math.pi);
  return (-m, (-rear / Balance.stickSteerAngle).clamp(-1.0, 1.0));
}

double wrapAngle(double a) {
  var x = a % (2 * math.pi);
  if (x > math.pi) x -= 2 * math.pi;
  return x;
}

/// Land and water vehicle physics for one step.
class VehiclePhysics {
  VehiclePhysics(this.collision, this.surface);

  final CollisionMap collision;
  final SurfaceGrid surface;

  /// Barrier kinds a boat ignores: it is kept on the water by the surface grid.
  static final int boatIgnore = (1 << BarrierKind.water) | (1 << BarrierKind.building) | (1 << BarrierKind.fence) |
      (1 << BarrierKind.wall) | (1 << BarrierKind.hedge) | (1 << BarrierKind.cliff) | (1 << BarrierKind.rail);

  /// Drives [v] one step with [throttle] and [steer]; [others] are vehicles to bump into.
  void drive(VehicleState v, double throttle, double steer, Iterable<VehicleState> others, double dt) {
    final s = v.spec;
    if (v.fuel <= 0 && throttle > 0) throttle = 0;
    final paved = s.boat || surface.cells.isEmpty || surface.at(v.pos.x, v.pos.y) & (Surface.road | Surface.foot) != 0;
    final accel = s.accel * (paved || s.tank ? 1 : Balance.offRoadAccel);
    final max = s.maxSpeed * (paved ? 1 : (s.tank ? Balance.offRoadMaxTank : Balance.offRoadMax));
    v.speed += throttle * accel * dt;
    v.speed -= v.speed * Balance.vehicleDrag * dt;
    v.speed = v.speed.clamp(-max * Balance.reverseFraction, max);
    final sf = (v.speed.abs() / Balance.steerFullSpeed).clamp(Balance.steerMinFactor, 1.0);
    final reverse = v.speed >= -0.8 ? 1 : -1;
    if (v.speed.abs() > 0.05 || s.tank) v.heading = wrapAngle(v.heading + steer * s.turn * sf * reverse * dt);
    if (throttle.abs() > 0.2 && v.speed.abs() > 3) {
      v.fuel = math.max(0, v.fuel - s.fuelUse * dt * throttle.abs());
    }
    advance(v, others, dt);
  }

  /// Moves [v] along its heading by its speed, resolving collisions.
  void advance(VehicleState v, Iterable<VehicleState> others, double dt) {
    final s = v.spec;
    final dist = v.speed * dt;
    final r = v.circleRadius;
    final steps = math.max(1, (dist.abs() / (r * 0.6)).ceil());
    v.blocked = false;
    for (var k = 0; k < steps; k++) {
      final before = v.pos;
      v.pos = v.pos + v.forward * (dist / steps);
      if (s.boat) {
        if (!_afloat(v)) {
          v.pos = before;
          v.speed *= 0.2;
          v.blocked = true;
          return;
        }
      } else {
        _resolveWalls(v, before);
      }
      _resolveVehicles(v, others);
    }
    if (v.blocked && !s.boat) {
      v.speed *= v.speed.abs() > Balance.crashSpeed ? Balance.crashKeep : 0.8;
    }
  }

  bool _afloat(VehicleState v) {
    if (surface.cells.isEmpty) return true;
    final hl = v.spec.length / 2, hw = v.spec.width / 2;
    for (final (a, c) in [(hl, 0.0), (-hl, 0.0), (hl * 0.6, hw), (hl * 0.6, -hw), (-hl * 0.6, hw), (-hl * 0.6, -hw), (0.0, hw), (0.0, -hw)]) {
      final p = v.local(a, c);
      if (!surface.has(p.x, p.y, Surface.water)) return false;
    }
    return true;
  }

  void _resolveWalls(VehicleState v, Vec2 before) {
    final r = v.circleRadius;
    final offs = v.circleOffsets;
    for (var iter = 0; iter < 3; iter++) {
      var moved = false;
      for (final o in offs) {
        final c = v.pos + v.forward * o;
        final prev = before + v.forward * o;
        final res = collision.move(prev, c, r);
        final d = res - c;
        if (d.x != 0 || d.y != 0) {
          v.pos = v.pos + d;
          moved = true;
          v.blocked = true;
        }
      }
      if (!moved) return;
    }
  }

  void _resolveVehicles(VehicleState v, Iterable<VehicleState> others) {
    final r = v.circleRadius;
    final reach = v.spec.length;
    for (final o in others) {
      if (identical(o, v)) continue;
      final dx = o.pos.x - v.pos.x, dy = o.pos.y - v.pos.y;
      final lim = reach / 2 + o.spec.length / 2 + 1;
      if (dx.abs() > lim || dy.abs() > lim) continue;
      if (o.spec.boat != v.spec.boat) continue;
      for (final a in v.circleOffsets) {
        for (final b in o.circleOffsets) {
          final p = v.pos + v.forward * a, q = o.pos + o.forward * b;
          final d = p - q;
          final min = r + o.circleRadius;
          final len = d.length;
          if (len >= min || len == 0) continue;
          v.pos = v.pos + d * ((min - len) / len);
          v.blocked = true;
        }
      }
    }
  }
}
