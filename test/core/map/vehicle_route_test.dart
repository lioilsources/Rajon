import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';
import 'package:test/test.dart';

import 'route_planner.dart';

/// Acceptance for M2 on the real map: boats, the ferry and a drive by road.
void main() {
  final world = WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));
  final map = CollisionMap.fromBarriers(world.barriers);
  final spawn = nearestFree(map, world.places['spawn']!, Balance.personRadius + 0.1);

  test('the world has berths, a ferry and parked cars', () {
    final sim = Sim(collision: map, spawn: spawn, world: world);
    expect(world.berths.where((b) => !b.isFerry), isNotEmpty);
    expect(world.ferries, isNotEmpty);
    final parked = sim.vehicles.where((v) => !v.spec.boat).length;
    expect(parked, greaterThan(500));
    for (final k in Balance.showcase) {
      final v = sim.vehicles.firstWhere((v) => v.kind == k);
      expect((v.pos - spawn).length, lessThan(250), reason: '${k.name} far from the start');
    }
    // Same seed, same cars.
    expect(Sim(collision: map, spawn: spawn, world: world).fingerprint(), sim.fingerprint());
  });

  test('from every boat you can step onto land', () {
    final sim = Sim(collision: map, spawn: spawn, world: world);
    for (final boat in sim.vehicles.where((v) => v.kind == VehicleKind.boat).toList()) {
      final p = sim.players.first
        ..vehicleId = boat.id
        ..atHelm = true
        ..pos = boat.pos;
      sim.step([const PlayerIntent()]);
      sim.step([const PlayerIntent(vehicle: true)]);
      expect(p.vehicleId, isNull, reason: 'stuck on the boat at ${boat.pos}');
      expect(map.isFree(p.pos, Balance.personRadius * 0.95), isTrue);
      expect(boat.hullDistance(p.pos), lessThanOrEqualTo(3.0 + Balance.personRadius));
      sim.step([const PlayerIntent()]);
    }
  });

  test('ferry from Podbaba to Podhoří', () {
    final (ai, bi) = world.ferries.firstWhere((f) {
      final a = world.berths[f.$1].pos;
      return (a - world.places['ferry_podbaba']!).length < 60 ||
          (world.berths[f.$2].pos - world.places['ferry_podbaba']!).length < 60;
    });
    var a = world.berths[ai], b = world.berths[bi];
    if ((b.pos - world.places['ferry_podbaba']!).length < (a.pos - world.places['ferry_podbaba']!).length) {
      (a, b) = (b, a);
    }
    final sim = Sim(collision: map, spawn: spawn, world: world);
    final ferry = sim.vehicles.firstWhere((v) => v.kind == VehicleKind.ferry && (v.pos - world.berths[ai].pos).length < 1);
    final p = sim.players.first;
    // Wait until the ferry is at the Podbaba bank.
    var guard = 0;
    while ((ferry.pos - a.pos).length > 0.1 || ferry.speed != 0) {
      sim.step([const PlayerIntent()]);
      expect(++guard, lessThan(60 * 600));
    }
    // Stand on the bank next to it and board.
    Vec2? bank;
    for (var y = -15.0; y <= 15 && bank == null; y += 0.5) {
      for (var x = -15.0; x <= 15; x += 0.5) {
        final q = ferry.pos + Vec2(x, y);
        if (ferry.hullDistance(q) <= 2 &&
            ferry.hullDistance(q) > 0.3 &&
            map.isFree(q, Balance.personRadius) &&
            world.surface.at(q.x, q.y) & (Surface.foot | Surface.road) != 0) {
          bank = q;
          break;
        }
      }
    }
    expect(bank, isNotNull, reason: 'no walkable bank next to the ferry at ${ferry.pos}');
    p.pos = bank!;
    sim.step([const PlayerIntent()]);
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, ferry.id, reason: 'could not board from ${p.pos}');
    // Ride until it rests at Podhoří.
    guard = 0;
    sim.step([const PlayerIntent()]);
    while ((ferry.pos - b.pos).length > 0.1 || ferry.speed != 0) {
      sim.step([const PlayerIntent()]);
      expect(++guard, lessThan(60 * 600));
    }
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, isNull);
    expect((p.pos - b.pos).length, lessThan(12));
    expect((p.pos - a.pos).length, greaterThan((p.pos - b.pos).length));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('drives from Vítězné náměstí to the Kamýcká roundabout by road', () {
    final surface = world.surface;
    final goal = world.places['kamycka_roundabout']!;
    bool road(Vec2 q) => surface.has(q.x, q.y, Surface.road) && map.isFree(q, 1.2);
    final from = _nearestRoad(spawn, road);
    final to = _nearestRoad(goal, road);
    final path = planGrid(from, to, 1, road, maxExpanded: 6000000);
    expect(path, isNotNull, reason: 'no road route');
    final sim = Sim(collision: map, spawn: from);
    final car = sim.addVehicle(VehicleKind.sedan, from, Sim.headingOf(path![5] - path[0]));
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(sim.players.first.vehicleId, car.id);
    var i = 0;
    var offRoad = 0, ticks = 0;
    while (ticks < 60 * 600) {
      ticks++;
      while (i < path.length - 1 && (path[i] - car.pos).length < 6) {
        i++;
      }
      if ((car.pos - to).length < 8) break;
      final d = path[i] - car.pos;
      final want = d * (1 / d.length);
      // Slow for bends: ease off when the target is off the nose.
      final (t, s) = stickDrive(car, want);
      final bend = (wrapAngle(Sim.headingOf(d) - car.heading)).abs();
      final throttle = car.speed > (bend > 0.4 ? 6 : 12) ? 0.0 : t;
      sim.step([PlayerIntent(throttle: throttle, steer: s)]);
      if (!surface.has(car.pos.x, car.pos.y, Surface.road | Surface.foot)) offRoad++;
    }
    expect((car.pos - to).length, lessThan(8), reason: 'ended at ${car.pos}, path point $i/${path.length}');
    expect(offRoad / ticks, lessThan(0.05));
  }, timeout: const Timeout(Duration(minutes: 3)));
}

Vec2 _nearestRoad(Vec2 p, bool Function(Vec2) road) {
  for (var r = 0.0; r < 80; r += 1) {
    for (var a = 0; a < 32; a++) {
      final q = Vec2(p.x + r * _cos(a), p.y + r * _sin(a));
      if (road(q)) return Vec2(q.x.roundToDouble(), q.y.roundToDouble());
    }
  }
  throw StateError('no road near $p');
}

double _cos(int a) => math.cos(a / 32 * 2 * math.pi);
double _sin(int a) => math.sin(a / 32 * 2 * math.pi);
