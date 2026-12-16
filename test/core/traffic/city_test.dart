import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/traffic/pedestrians.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

import '../map/map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();
final CollisionMap collision = CollisionMap.fromBarriers(world.barriers);

Sim citySim(String place) => Sim(world: world, collision: collision, spawn: world.places[place]!);

void main() {
  test('Vítězné náměstí: at least 25 cars drive and 40 people walk (plan M3)', () {
    final sim = citySim('spawn');
    var moving = 0, walkers = 0;
    const steps = Balance.ticksPerSecond * 60;
    for (var i = 0; i < steps; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    moving = sim.traffic.cars.where((c) => c.speed > 1).length;
    walkers = sim.pedestrians.walkers.length;
    expect(sim.traffic.cars.length, greaterThanOrEqualTo(25));
    expect(moving, greaterThanOrEqualTo(12));
    expect(walkers, greaterThanOrEqualTo(40));
  });

  for (final place in ['spawn', 'cvut_a', 'podbaba_station']) {
    test('(7) ten minutes around $place without a lasting jam', () {
      // Endless dusk: ten minutes of play would run into the thinner night traffic.
      final sim = citySim(place)
        ..dayNight = false
        ..weatherOn = false;
      final lastMove = <int, double>{};
      final lastPos = <int, Vec2>{};
      var worst = 0.0;
      for (var i = 0; i < Balance.ticksPerSecond * 600; i++) {
        sim.step(const [PlayerIntent.idle]);
        if (i % 60 != 0) continue;
        final live = <int>{};
        for (final c in sim.traffic.cars) {
          live.add(c.id);
          final p = lastPos[c.id];
          if (p == null || (p - c.vehicle.pos).length > 3) {
            lastPos[c.id] = c.vehicle.pos;
            lastMove[c.id] = sim.time;
          }
          // Waiting at a red light is fine; standing longer than a cycle and a half is a jam.
          final stood = sim.time - lastMove[c.id]!;
          if (stood > worst) worst = stood;
        }
        lastPos.removeWhere((k, _) => !live.contains(k));
        lastMove.removeWhere((k, _) => !live.contains(k));
      }
      // ignore: avoid_print
      print(
        '$place: worst standstill ${worst.toStringAsFixed(0)} s, removed stuck ${sim.traffic.stuckRemoved}, '
        'cars ${sim.traffic.cars.length}, walkers ${sim.pedestrians.walkers.length}',
      );
      // Two signal cycles is the longest anyone may stand; the safety valve (plan §8.4)
      // may take away the odd car out of view, not a stream of them.
      expect(worst, lessThan(60));
      expect(sim.traffic.stuckRemoved, lessThanOrEqualTo(15));
      expect(sim.traffic.cars.length, greaterThan(5));
    });
  }

  test('walkers stay off the roadway except on crossings (and when running)', () {
    final sim = citySim('spawn');
    var samples = 0, offside = 0;
    for (var i = 0; i < Balance.ticksPerSecond * 120; i++) {
      sim.step(const [PlayerIntent.idle]);
      if (i % 30 != 0) continue;
      for (final w in sim.pedestrians.walkers) {
        if (w.mode == WalkerMode.flee || w.crossing >= 0) continue;
        samples++;
        final f = world.surface.at(w.pos.x, w.pos.y);
        if (f & Surface.road != 0 && f & Surface.foot == 0) offside++;
      }
    }
    // ignore: avoid_print
    print('walker samples $samples, on the roadway $offside');
    expect(samples, greaterThan(1000));
    expect(offside / samples, lessThan(0.01));
  });

  test('the living city is deterministic', () {
    int run() {
      final sim = citySim('spawn');
      for (var i = 0; i < Balance.ticksPerSecond * 30; i++) {
        sim.step(const [PlayerIntent(move: Vec2(0.3, 0.2))]);
      }
      return sim.fingerprint();
    }

    expect(run(), run());
  });

  test('taking a car from its driver: the driver runs, the car is ours', () {
    final sim = citySim('spawn');
    for (var i = 0; i < Balance.ticksPerSecond * 5; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    // A car with nothing else within reach of its driver's door, so it is the one the player takes.
    final car = sim.traffic.cars.firstWhere((c) {
      final door = c.vehicle.local(0, -(c.width / 2 + 0.8));
      return sim.vehicles.every((v) => v.id == c.id || v.hullDistance(door) > Balance.boardReach + 1);
    });
    final p = sim.players.first..pos = car.vehicle.local(0, -(car.width / 2 + 0.8));
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, car.id);
    expect(sim.traffic.carOf(car.id), isNull);
    final runner = sim.pedestrians.walkers.last;
    expect(runner.mode, WalkerMode.flee);
    expect((runner.pos - car.vehicle.pos).length, lessThan(4));
  });

  test('gunfire: walkers run, some drivers drive off, others get out', () {
    final sim = citySim('spawn');
    for (var i = 0; i < Balance.ticksPerSecond * 20; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    final at = sim.players.first.pos;
    final cars = sim.traffic.cars.length;
    sim.alarm(at, 150);
    expect(sim.pedestrians.walkers.where((w) => w.mode == WalkerMode.flee), isNotEmpty);
    expect(sim.traffic.cars.where((c) => c.fleeing), isNotEmpty);
    expect(sim.traffic.cars.length, lessThan(cars));
    for (var i = 0; i < Balance.ticksPerSecond * 20; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    // They calm down and walk the sidewalks again.
    expect(sim.pedestrians.walkers.where((w) => w.mode == WalkerMode.walk), isNotEmpty);
  });
}
