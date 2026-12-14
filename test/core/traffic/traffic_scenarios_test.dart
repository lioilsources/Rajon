import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/map/road_graph.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/traffic/road_net.dart';
import 'package:rajon/core/traffic/traffic.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Runs until one of the cars enters the junction; returns which.
TrafficCar firstIn(Sim sim, List<TrafficCar> cars, {double limit = 30}) {
  TrafficCar? first;
  run(sim, limit, () {
    if (first != null) return;
    for (final c in cars) {
      if (c.onConnector) {
        first = c;
        return;
      }
    }
  });
  expect(first, isNotNull, reason: 'nobody entered the junction');
  return first!;
}

/// Cars in the order they first enter the junction within [seconds].
List<TrafficCar> entered(Sim sim, List<TrafficCar> cars, double seconds) {
  final out = <TrafficCar>[];
  run(sim, seconds, () {
    for (final c in cars) {
      if (c.onConnector && !out.contains(c)) out.add(c);
    }
  });
  return out;
}

void main() {
  test('(1) unmarked junction: give way to the right', () {
    final sim = quietSim(crossroads());
    final fromSouth = carTo(sim, Arm.south, Arm.north, 20);
    final fromEast = carTo(sim, Arm.east, Arm.west, 20);
    expect(firstIn(sim, [fromSouth, fromEast]), same(fromEast));
    // The other one goes after, nobody is stuck.
    expect(entered(sim, [fromSouth], 15), [fromSouth]);
  });

  test('(1b) four cars from four sides at once do not lock up', () {
    final sim = quietSim(crossroads());
    final cars = [
      carTo(sim, Arm.north, Arm.south, 15),
      carTo(sim, Arm.east, Arm.west, 15),
      carTo(sim, Arm.south, Arm.north, 15),
      carTo(sim, Arm.west, Arm.east, 15),
    ];
    expect(entered(sim, cars, 30).toSet(), cars.toSet());
  });

  test('(2) the side road gives way to the main road', () {
    final net = crossroads(rank: {Arm.east: 4, Arm.west: 4}, yieldArms: {Arm.north, Arm.south});
    final sim = quietSim(net);
    // Without the sign the car from the south would have the main-road car on its left and go first.
    final side = carTo(sim, Arm.south, Arm.north, 15);
    final main = carTo(sim, Arm.west, Arm.east, 20);
    expect(firstIn(sim, [side, main]), same(main));
  });

  test('(3) red means stop; the car goes on green', () {
    final net = crossroads(signal: true);
    final sim = quietSim(net);
    final car = carTo(sim, Arm.south, Arm.north, 60, speed: 10);
    var enteredOnRed = false, entered = false;
    var wasOn = false, lastLane = car.lane;
    run(sim, 60, () {
      if (car.onConnector && !wasOn) {
        entered = true;
        final j = net.junctions[net.lanes[lastLane].to];
        if (j.signal && RoadNet.phaseState(j, j.phase[lastLane]!, sim.time) == SignalState.red) enteredOnRed = true;
      }
      wasOn = car.onConnector;
      if (!car.onConnector) lastLane = car.lane;
    });
    expect(entered, isTrue);
    expect(enteredOnRed, isFalse);
  });

  test('(3b) a car at the line during red waits the whole red', () {
    final net = crossroads(signal: true);
    final j = net.junctions[0];
    final sim = quietSim(net);
    final lane = laneIn(net, Arm.south);
    // Wait for the start of red for this approach, then put a car right at the line.
    run(sim, 0.1);
    while (RoadNet.phaseState(j, j.phase[lane]!, sim.time) != SignalState.red) {
      run(sim, 1 / 60);
    }
    final car = carTo(sim, Arm.south, Arm.north, 3, speed: 0);
    while (RoadNet.phaseState(j, j.phase[lane]!, sim.time) == SignalState.red) {
      run(sim, 1 / 60);
      expect(car.onConnector, isFalse);
    }
    run(sim, 6);
    expect(car.onConnector || sim.net.lanes[car.lane].edge == Arm.north.index, isTrue);
  });

  group('(4) a queue behind a standing car', () {
    test('honks after 3 s and overtakes after 7 s when the other lane is clear', () {
      final net = straightRoad();
      final sim = quietSim(net, player: const Vec2(40, 100));
      final lane = net.lanes.firstWhere((l) => l.forward);
      final obstacle = sim.addVehicle(VehicleKind.van, lane.path.at(120), 0);
      final first = sim.traffic.addCar(sim, VehicleKind.sedan, lane.id, 60, speed: 8);
      final second = sim.traffic.addCar(sim, VehicleKind.compact, lane.id, 40, speed: 8);
      double? stopAt, honkAt, shiftAt;
      var secondPassed = false;
      final (so, _) = lane.path.project(obstacle.pos);
      run(sim, 45, () {
        if (second.lane == lane.id && second.s > so + 5) secondPassed = true;
        if (stopAt == null && first.speed < 0.3 && first.s > 80) stopAt = sim.time;
        if (honkAt == null && first.honking) honkAt = sim.time;
        if (shiftAt == null && first.lateral.abs() > 0.1) shiftAt = sim.time;
      });
      expect(stopAt, isNotNull);
      expect(honkAt! - stopAt!, closeTo(Balance.honkAfter, 0.2));
      expect(shiftAt! - stopAt!, closeTo(Balance.overtakeAfter, 0.2));
      // Both got past and back into their lane.
      expect(first.onConnector || first.s > so + 5 || first.lane != lane.id, isTrue);
      expect(first.lateral.abs(), lessThan(0.05));
      expect(secondPassed, isTrue);
    });

    test('does not overtake while cars come the other way', () {
      final net = straightRoad(len: 300);
      final sim = quietSim(net, player: const Vec2(40, 150));
      final lane = net.lanes.firstWhere((l) => l.forward);
      final opp = net.lanes[lane.opposite];
      sim.addVehicle(VehicleKind.van, lane.path.at(170), 0);
      final first = sim.traffic.addCar(sim, VehicleKind.sedan, lane.id, 120, speed: 8);
      // A steady stream the other way.
      var shifted = false;
      var t = 0;
      run(sim, 25, () {
        if (t++ % 150 == 0) sim.traffic.addCar(sim, VehicleKind.sedan, opp.id, 2, speed: 8);
        if (first.lateral.abs() > 0.1) shifted = true;
      });
      expect(first.honking, isTrue);
      expect(shifted, isFalse);
    });
  });

  test('(5) turning left gives way to oncoming traffic', () {
    final sim = quietSim(crossroads());
    final left = carTo(sim, Arm.south, Arm.west, 15);
    final oncoming = carTo(sim, Arm.north, Arm.south, 18);
    expect(firstIn(sim, [left, oncoming]), same(oncoming));
  });

  test('(6) a car stops for a walker at a crossing', () {
    final net = straightRoad(crossings: const [Crossing(100, false)], sidewalk: 3);
    final sim = quietSim(net, player: const Vec2(40, 100));
    final lane = net.lanes.firstWhere((l) => l.forward);
    final crossS = lane.crossings.single.$1;
    final w = sim.pedestrians.addWaiting(0, 0);
    final car = sim.traffic.addCar(sim, VehicleKind.sedan, lane.id, crossS - 45, speed: 8.5);
    var crossed = false, carOverWhileWalker = false;
    var passed = false;
    run(sim, 30, () {
      if (car.lane == lane.id && car.s > crossS + 5) passed = true;
      if (sim.pedestrians.crossingBlocked(0) && (car.s + car.length / 2 > crossS - 1.5) && car.s - car.length / 2 < crossS + 1.5) {
        carOverWhileWalker = true;
      }
      if (w.walk == net.otherSide(0)) crossed = true;
    });
    expect(crossed, isTrue);
    expect(carOverWhileWalker, isFalse);
    expect(passed, isTrue);
  });
}
