import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/rail_graph.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

import 'city_test.dart' show collision, world;

/// A quiet world (no traffic, no timetable) with the player at [at].
Sim quiet(Vec2 at) => Sim(world: world, collision: collision, spawn: at, populate: false)..dayNight = false;

void run(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
  for (var i = 0; i < (seconds * Balance.ticksPerSecond).round(); i++) {
    sim.step([intent]);
  }
}

/// For reading the lines.
final Sim ref = quiet(Vec2.zero);

int lineOf(Sim sim, RailKind kind) => sim.rail.lines.indexWhere((l) => l.kind == kind && l.stops.length >= 2);

void main() {
  test('tram and train lines run both ways', () {
    final sim = quiet(world.places['spawn']!);
    final lines = sim.rail.lines;
    expect(lines.where((l) => l.kind == RailKind.tram).length, 2 * Balance.tramLines);
    expect(lines.where((l) => l.kind == RailKind.train).length, 2 * Balance.trainLines);
    final a = lines[0], b = lines[1];
    expect(a.path.length, closeTo(b.path.length, 0.01));
    expect((a.path.at(0) - b.path.at(b.path.length)).length, lessThan(0.01));
  });

  test('a tram stops at its next stop, rings, waits and goes on', () {
    final li = lineOf(ref, RailKind.tram);
    final line = ref.rail.lines[li];
    final stop = line.stops[1];
    final sim = quiet(line.path.at(stop) + const Vec2(30, 0));
    final t = sim.rail.addTrain(sim, li, stop - 80);
    var rang = false, stood = 0.0;
    for (var i = 0; i < 60 * 40; i++) {
      sim.step(const [PlayerIntent.idle]);
      if (sim.events.any((e) => e.kind == SimEventKind.tramBell)) rang = true;
      sim.events.clear();
      if (t.speed == 0 && (t.s - stop).abs() < 1) stood += Balance.tickDt;
    }
    expect(rang, isTrue);
    expect(stood, closeTo(Balance.tramDwell, 0.3));
    expect(t.s, greaterThan(stop + 50));
  });

  test('a tram brakes for a car parked on the track in time, or hits it when too close', () {
    final li = lineOf(ref, RailKind.tram);
    final line = ref.rail.lines[li];
    // Between stops, on a long stretch.
    var s0 = 200.0;
    for (var i = 0; i < line.stops.length - 1; i++) {
      if (line.stops[i + 1] - line.stops[i] > 160) {
        s0 = line.stops[i] + 20;
        break;
      }
    }
    for (final (gap, hit) in [(70.0, false), (12.0, true)]) {
      final sim = quiet(line.path.at(s0) + const Vec2(40, 0));
      final t = sim.rail.addTrain(sim, li, s0);
      t.speed = Balance.tramCruise;
      final p = line.path.at(s0 + gap), d = line.path.dirAt(s0 + gap);
      final car = sim.addVehicle(VehicleKind.sedan, p, Sim.headingOf(d));
      final hp = car.hp;
      run(sim, 12);
      if (hit) {
        expect(car.hp, lessThan(hp), reason: 'too close to stop');
      } else {
        expect(car.hp, hp, reason: 'stopped in time');
        expect(t.s, lessThan(s0 + gap));
      }
    }
  });

  test('ride a tram: board while it stands, no getting off on the move, off at the next stop', () {
    final li = lineOf(ref, RailKind.tram);
    final line = ref.rail.lines[li];
    final stop = line.stops[1];
    final side = Vec2(-line.path.dirAt(stop).y, line.path.dirAt(stop).x);
    final sim = quiet(line.path.at(stop - 6) + side * 2.6);
    final t = sim.rail.addTrain(sim, li, stop - 60);
    final p = sim.players.first;
    // Wait for it to stand at the stop, then board.
    for (var i = 0; i < 60 * 20 && t.dwell <= 1; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    expect(t.speed, 0);
    p.pos = t.cars.first.local(0, t.cars.first.spec.width / 2 + 0.8);
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(sim.rail.trainOf(p.vehicleId), same(t));
    // It leaves; asking to get off on the way is refused.
    for (var i = 0; i < 60 * 15 && t.speed < 5; i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    sim.events.clear();
    sim.step(const [PlayerIntent(vehicle: true)]);
    sim.step(const [PlayerIntent.idle]);
    expect(p.vehicleId, isNotNull);
    expect(sim.events.any((e) => e.kind == SimEventKind.railWait), isTrue);
    // The player moves with it; at the next stop off.
    for (var i = 0; i < 60 * 120 && !(t.speed == 0 && t.dwell > 1); i++) {
      sim.step(const [PlayerIntent.idle]);
    }
    expect((p.pos - t.cars.first.pos).length, lessThan(t.cars.first.spec.length));
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, isNull);
    // A saved game keeps no trams; the player is on foot.
    final again = Sim.fromJson(sim.toJson(), collision: collision, world: world);
    expect(again.vehicles.where((v) => v.spec.rail), isEmpty);
  });

  test('a train closes the level crossing as it comes and opens it behind', () {
    final sim0 = ref;
    final li = sim0.rail.lines.indexWhere((l) => l.kind == RailKind.train && l.gates.isNotEmpty);
    expect(li, isNot(-1));
    final line = sim0.rail.lines[li];
    final (gs, gid) = line.gates.first;
    final sim = quiet(line.path.at(gs - 120) + const Vec2(30, 0));
    final t = sim.rail.addTrain(sim, li, gs - Balance.gateWarn - 60);
    t.speed = Balance.trainCruise;
    var closed = false;
    for (var i = 0; i < 60 * 30; i++) {
      sim.step(const [PlayerIntent.idle]);
      if (sim.gateClosed(gid)) {
        closed = true;
        expect(t.s, greaterThan(gs - Balance.gateWarn - 1));
      }
    }
    expect(closed, isTrue);
    expect(t.s - t.length, greaterThan(gs + 5));
    expect(sim.gateClosed(gid), isFalse);
  });

  test('the timetable brings trams to a player by a line, never out of thin air in view', () {
    final li = lineOf(ref, RailKind.tram);
    final line = ref.rail.lines[li];
    final at = line.path.at(line.path.length / 2);
    final sim = Sim(world: world, collision: collision, spawn: at + const Vec2(0, 10))..dayNight = false;
    final seen = <int>{};
    for (var i = 0; i < 60 * 600; i++) {
      sim.step(const [PlayerIntent.idle]);
      for (final t in sim.rail.trains) {
        if (seen.add(t.cars.first.id)) {
          final d = (t.cars.first.pos - sim.players.first.pos).length;
          expect(d > Balance.railSpawnMin - 15 || t.s < 30 + t.length, isTrue, reason: 'appeared $d m away');
        }
      }
    }
    expect(seen, isNotEmpty);
  });

  test('trams and trains are deterministic', () {
    int once() {
      final li = lineOf(ref, RailKind.tram);
      final at = ref.rail.lines[li].path.at(1000);
      final sim = Sim(world: world, collision: collision, spawn: at)..dayNight = false;
      run(sim, 120);
      return sim.fingerprint();
    }

    expect(once(), once());
  });
}
