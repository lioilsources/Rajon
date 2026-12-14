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

void main() {
  test('every vehicle kind has a spec', () {
    for (final k in VehicleKind.values) {
      expect(Balance.vehicles[k], isNotNull, reason: k.name);
    }
  });

  test('enter, drive north, exit beside the car', () {
    final sim = Sim(spawn: const Vec2(3, 0));
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(sim.players.first.vehicleId, car.id);
    for (var i = 0; i < 120; i++) {
      sim.step([const PlayerIntent(move: Vec2(0, -1))]);
    }
    expect(car.pos.y, lessThan(-10));
    expect(car.pos.x.abs(), lessThan(0.1));
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(sim.players.first.vehicleId, isNull);
    expect(car.hullDistance(sim.players.first.pos), greaterThan(0));
  });

  test('scheme A: the stick to the left turns the car left', () {
    final sim = Sim(spawn: const Vec2(2, 0));
    final car = sim.addVehicle(VehicleKind.compact, Vec2.zero, 0);
    sim.step([const PlayerIntent(vehicle: true)]);
    sim.step([const PlayerIntent()]);
    for (var i = 0; i < 60; i++) {
      sim.step([const PlayerIntent(move: Vec2(-1, -0.3))]);
    }
    expect(car.heading, lessThan(-0.3), reason: 'heading ${car.heading}');
    expect(car.pos.x, lessThan(0));
  });

  test('keyboard throttle and steer', () {
    final sim = Sim(spawn: const Vec2(2, 0));
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    sim.step([const PlayerIntent(vehicle: true)]);
    sim.step([const PlayerIntent()]);
    for (var i = 0; i < 60; i++) {
      sim.step([const PlayerIntent(throttle: 1, steer: 1)]);
    }
    expect(car.heading, greaterThan(0.3));
    expect(car.speed, greaterThan(5));
  });

  test('a car stops at a wall and stays outside it', () {
    final wall = CollisionMap.fromBarriers([
      Barrier(BarrierKind.wall, Float64List.fromList([-20, -15, 20, -15])),
    ]);
    final sim = Sim(collision: wall, spawn: const Vec2(2, 0));
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    sim.step([const PlayerIntent(vehicle: true)]);
    for (var i = 0; i < 240; i++) {
      sim.step([const PlayerIntent(throttle: 1)]);
    }
    expect(car.pos.y, greaterThan(-15 + car.spec.length / 2 - 0.3));
  });

  test('jump clears a fence but not a wall', () {
    for (final (kind, clears) in [(BarrierKind.fence, true), (BarrierKind.wall, false)]) {
      final map = CollisionMap.fromBarriers([
        Barrier(kind, Float64List.fromList([-5, -1, 5, -1])),
      ]);
      final sim = Sim(collision: map);
      sim.step([const PlayerIntent(move: Vec2(0, -1), jump: true)]);
      for (var i = 0; i < 40; i++) {
        sim.step([const PlayerIntent(move: Vec2(0, -1))]);
      }
      expect(sim.players.first.pos.y < -1, clears, reason: '$kind ${sim.players.first.pos}');
    }
  });

  test('jump cooldown', () {
    final sim = Sim();
    sim.step([const PlayerIntent(jump: true)]);
    for (var i = 0; i < (Balance.jumpTime * 60).ceil() + 1; i++) {
      sim.step([const PlayerIntent()]);
    }
    expect(sim.players.first.jumping, isFalse);
    sim.step([const PlayerIntent(jump: true)]);
    expect(sim.players.first.jumping, isFalse, reason: 'still cooling down');
  });

  test('save and restore with a vehicle', () {
    final a = Sim(spawn: const Vec2(2, 0));
    a.addVehicle(VehicleKind.van, Vec2.zero, 1);
    a.step([const PlayerIntent(vehicle: true)]);
    for (var i = 0; i < 30; i++) {
      a.step([const PlayerIntent(throttle: 1, steer: -0.5)]);
    }
    final b = Sim.fromJson(a.toJson());
    expect(b.fingerprint(), a.fingerprint());
    for (var i = 0; i < 60; i++) {
      a.step([const PlayerIntent(throttle: 1)]);
      b.step([const PlayerIntent(throttle: 1)]);
    }
    expect(b.fingerprint(), a.fingerprint());
  });

  test('stickDrive reverses when pulled back', () {
    final sim = Sim();
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    final (t, _) = stickDrive(car, const Vec2(0, 1));
    expect(t, lessThan(0));
    expect(math.pi, greaterThan(0));
  });
}
