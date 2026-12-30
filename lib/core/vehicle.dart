import 'dart:math' as math;

import 'balance.dart';
import 'combat/weapons.dart';
import 'map/collision_map.dart';
import 'map/world_data.dart';
import 'vec2.dart';
import 'dmath.dart';

/// One vehicle in the world: parked, driven, or a ferry on its own.
class VehicleState {
  VehicleState({
    required this.id,
    required this.kind,
    required this.pos,
    required this.heading,
    double? hp,
    this.fuel = 80,
  }) : hp = hp ?? Balance.vehicles[kind]!.hp;

  final int id;
  final VehicleKind kind;
  Vec2 pos;

  /// Radians, 0 = north, clockwise.
  double heading;

  /// Signed speed along [heading], m/s.
  double speed = 0;

  /// Angle of travel off the heading while sliding on a wet or snowy road (M8).
  double slide = 0;
  double hp;

  /// 0..100.
  double fuel;

  /// Whether the last step ended against a wall or another vehicle.
  bool blocked = false;

  /// The last step's hardest contact: world point and the speed going in.
  Vec2? hitAt;
  double hitSpeed = 0;
  VehicleState? hitOther;

  // ---------------------------------------------------------------- damage (plan §8.2)

  /// Armour plating from the workshop (not for tanks).
  bool armored = false;

  /// Dirt 0..1 (grows off the road; the workshop washes it off) and a repaint, if any.
  double dirt = 0;
  int? paint;

  /// Wear per zone, in HP: see [VehicleZone].
  final List<double> wear = List.filled(VehicleZone.values.length, 0);

  bool burning = false;

  /// Seconds left of a dead engine (a rattler, plan Z5b) and the cough clock of a worn one.
  double stall = 0, cough = 0;

  /// Seconds to the blast once HP is gone (negative: no fuse running).
  double fuse = -1;

  /// Continuous flame on it, seconds, and time since the last flame.
  double scorch = 0, sinceFlame = 99;

  /// Burnt out: a still obstacle for [Balance.wreckTime].
  bool wreck = false;

  /// Came with the traffic: once its driver has left it, it may be cleared away far from the player.
  bool fromTraffic = false;
  double wreckAge = 0;

  Toughness get toughness => spec.tank ? Toughness.tank : (armored ? Toughness.armored : Toughness.normal);

  ZoneState zone(VehicleZone z) {
    final w = wear[z.index] / spec.hp;
    if (w >= Balance.zoneBreak) return ZoneState.broken;
    if (w >= Balance.zoneDent) return ZoneState.dented;
    return ZoneState.whole;
  }

  /// A corner light goes out with the first hit on that corner (plan §8.2).
  bool lightOut(VehicleZone z) => wear[z.index] > 0;

  /// The zone a world point falls in.
  VehicleZone zoneAt(Vec2 p) {
    final d = p - pos;
    final a = d.x * forward.x + d.y * forward.y, c = d.x * right.x + d.y * right.y;
    final edge = spec.length / 2 * 0.4;
    if (a > edge) return c < 0 ? VehicleZone.frontLeft : VehicleZone.frontRight;
    if (a < -edge) return c < 0 ? VehicleZone.rearLeft : VehicleZone.rearRight;
    return c < 0 ? VehicleZone.left : VehicleZone.right;
  }

  /// Top speed and acceleration factors from damage and plating.
  double get speedFactor =>
      (zone(VehicleZone.frontLeft) == ZoneState.broken && zone(VehicleZone.frontRight) == ZoneState.broken
          ? Balance.brokenFrontSpeed
          : 1) *
      engineFactor;

  /// A worn engine (plan Z5b): under [Balance.engineWeakHp] of HP, not for boats, trains or tanks.
  bool get engineWeak => !spec.boat && !spec.rail && !spec.tank && !wreck && hp < spec.hp * Balance.engineWeakHp;

  /// Top speed left by the engine: 1 when sound, down to [Balance.engineWeakSpeed] at no HP.
  double get engineFactor {
    if (!engineWeak) return 1;
    final r = (hp / (spec.hp * Balance.engineWeakHp)).clamp(0.0, 1.0);
    return Balance.engineWeakSpeed + (1 - Balance.engineWeakSpeed) * r;
  }

  double get accelFactor => armored ? Balance.armoredAccel : 1;

  /// Workshop repair: HP, zones, the engine and fire.
  void repair() {
    hp = spec.hp;
    stall = 0;
    wear.fillRange(0, wear.length, 0);
    burning = false;
    fuse = -1;
    scorch = 0;
  }

  VehicleSpec get spec => Balance.vehicles[kind]!;
  Vec2 get forward => Vec2(DMath.sin(heading), -DMath.cos(heading));
  Vec2 get right => Vec2(DMath.cos(heading), DMath.sin(heading));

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

/// Where on a vehicle a hit lands: four corners and two sides (plan §8.2).
enum VehicleZone { frontLeft, frontRight, rearLeft, rearRight, left, right }

enum ZoneState { whole, dented, broken }

/// Converts a world-space stick direction into throttle and steering (scheme A):
/// the vehicle turns towards the stick; pulling against the way it faces
/// brakes and then reverses.
(double throttle, double steer) stickDrive(VehicleState v, Vec2 stick) {
  final m = math.min(1.0, stick.length);
  if (m == 0) return (0, 0);
  final want = DMath.atan2(stick.x, -stick.y);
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

  /// Tyre grip, 1 on a dry road (set by the weather, M8).
  double grip = 1;

  /// Barrier kinds a boat ignores: it is kept on the water by the surface grid.
  static final int boatIgnore =
      (1 << BarrierKind.water) |
      (1 << BarrierKind.building) |
      (1 << BarrierKind.fence) |
      (1 << BarrierKind.wall) |
      (1 << BarrierKind.hedge) |
      (1 << BarrierKind.cliff) |
      (1 << BarrierKind.rail);

  /// Drives [v] one step with [throttle] and [steer]; [others] are vehicles to bump into.
  /// [handbrake] slows the car, loosens the rear and swings it into a slide (not boats or tanks).
  void drive(
    VehicleState v,
    double throttle,
    double steer,
    Iterable<VehicleState> others,
    double dt, {
    bool handbrake = false,
  }) {
    final s = v.spec;
    if (v.fuel <= 0 && throttle > 0) throttle = 0;
    final paved = s.boat || surface.cells.isEmpty || surface.at(v.pos.x, v.pos.y) & (Surface.road | Surface.foot) != 0;
    if (v.stall > 0) {
      v.stall = math.max(0, v.stall - dt);
      if (throttle > 0) throttle = 0;
    }
    if (v.engineWeak && throttle != 0) {
      // A worn engine coughs: the throttle cuts out for a moment, again and again.
      v.cough += dt;
      if (v.cough % Balance.engineCoughEvery < Balance.engineCoughCut) throttle *= 0.1;
    }
    final g = s.boat ? 1.0 : math.max(0.05, 1 - (1 - grip) * s.wetSlip);
    final hb = handbrake && !s.boat && !s.tank && !s.rail;
    final accel = s.accel * (paved || s.tank ? 1 : Balance.offRoadAccel) * v.accelFactor * g;
    final max = s.maxSpeed * (paved ? 1 : (s.tank ? Balance.offRoadMaxTank : Balance.offRoadMax)) * v.speedFactor;
    v.speed += throttle * accel * dt;
    v.speed -= v.speed * Balance.vehicleDrag * dt;
    v.speed = v.speed.clamp(-max * Balance.reverseFraction, max);
    if (hb) {
      final cut = Balance.handbrakeDecel * dt;
      v.speed = v.speed.abs() <= cut ? 0 : v.speed - cut * v.speed.sign;
    }
    final sf = (v.speed.abs() / Balance.steerFullSpeed).clamp(Balance.steerMinFactor, 1.0);
    final reverse = v.speed >= -0.8 ? 1 : -1;
    final before = v.heading;
    if (v.speed.abs() > 0.05 || s.tank) v.heading = wrapAngle(v.heading + steer * s.turn * sf * reverse * dt);
    if (hb && v.speed.abs() > Balance.handbrakeMin) {
      // The rear swings out: an extra turn with the steering.
      final k = math.min(v.speed.abs() / Balance.handbrakeYawRef, 1.0);
      v.heading = wrapAngle(v.heading + steer * s.turn * Balance.handbrakeYaw * k * reverse * dt);
    }
    final gs = hb ? g * Balance.handbrakeGrip : g;
    if (gs >= 1) {
      // Dry road: a slide left by the handbrake straightens quickly.
      v.slide *= DMath.exp(-Balance.slideRecoverDry * dt);
      if (v.slide.abs() < 1e-3) v.slide = 0;
    } else {
      // The car turns, its travel lags behind and catches up with the grip there is.
      v.slide = wrapAngle(v.slide - wrapAngle(v.heading - before));
      v.slide *= DMath.exp(-Balance.slideRecover * gs / (1 - gs) * dt);
    }
    if (throttle.abs() > 0.2 && v.speed.abs() > 3) {
      v.fuel = math.max(0, v.fuel - s.fuelUse * Balance.fuelUseFactor * dt * throttle.abs());
      if (!paved) v.dirt = math.min(1, v.dirt + v.speed.abs() * dt * Balance.dirtPerMetre);
    }
    advance(v, others, dt);
  }

  /// Moves [v] along its heading by its speed, resolving collisions.
  void advance(VehicleState v, Iterable<VehicleState> others, double dt) {
    final s = v.spec;
    final dist = v.speed * dt;
    final r = v.circleRadius;
    final steps = math.max(1, (dist.abs() / (r * 0.6)).ceil());
    final dir = v.slide == 0 ? v.forward : Vec2(DMath.sin(v.heading + v.slide), -DMath.cos(v.heading + v.slide));
    v.blocked = false;
    v.hitAt = null;
    v.hitOther = null;
    v.hitSpeed = 0;
    for (var k = 0; k < steps; k++) {
      final before = v.pos;
      v.pos = v.pos + dir * (dist / steps);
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
    if (v.blocked) v.slide = 0;
    if (v.blocked && !s.boat) {
      v.speed *= v.speed.abs() > Balance.crashSpeed ? Balance.crashKeep : 0.8;
    }
  }

  bool _afloat(VehicleState v) {
    if (surface.cells.isEmpty) return true;
    final hl = v.spec.length / 2, hw = v.spec.width / 2;
    for (final (a, c) in [
      (hl, 0.0),
      (-hl, 0.0),
      (hl * 0.6, hw),
      (hl * 0.6, -hw),
      (-hl * 0.6, hw),
      (-hl * 0.6, -hw),
      (0.0, hw),
      (0.0, -hw),
    ]) {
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
          _hit(v, c - d * (r / math.max(d.length, 1e-9)), null);
        }
      }
      if (!moved) return;
    }
  }

  void _hit(VehicleState v, Vec2 at, VehicleState? other) {
    if (v.hitAt != null) return;
    v.hitAt = at;
    v.hitOther = other;
    v.hitSpeed = v.speed.abs();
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
          _hit(v, q + d * (o.circleRadius / len), o);
        }
      }
    }
  }
}
