import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/ui/map_marks.dart';

void main() {
  test('the maps show the people around by kind, a rider at their vehicle', () {
    final sim = Sim(populate: false);
    final c = sim.combat;
    c.spawnActor(ActorKind.hostile, const Vec2(10, 0));
    c.spawnActor(ActorKind.fare, const Vec2(-10, 0));
    c.spawnActor(ActorKind.hostile, const Vec2(500, 0));
    c.spawnActor(ActorKind.hostile, const Vec2(0, 20)).dead = true;
    final van = sim.addVehicle(VehicleKind.van, const Vec2(0, -30), 0);
    c.spawnActor(ActorKind.hostile, const Vec2(40, 40)).vehicleId = van.id;

    final marks = MapMarks.of(sim, Vec2.zero, 100);
    expect(marks.map((m) => m.kind), unorderedEquals([MarkKind.hostile, MarkKind.fare, MarkKind.hostile]));
    expect(marks.any((m) => m.pos == van.pos), isTrue, reason: 'a rider shows where the car is');
    expect(marks.any((m) => m.pos.x == 500), isFalse, reason: 'too far');
  });

  test('the player arrow follows the vehicle they drive', () {
    final sim = Sim(populate: false);
    final p = sim.players.first..heading = 1;
    expect(MapMarks.self(sim).heading, 1);
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(5, 5), 2);
    p.vehicleId = car.id;
    expect(MapMarks.self(sim), (pos: car.pos, heading: 2.0));
  });

  test('in "Na špiona" the maps show other players as walkers until they are found out', () {
    final sim = Sim(populate: false);
    sim
      ..join()
      ..startSpy('');
    sim.players[1].pos = const Vec2(3, 0);
    MarkKind other() => MapMarks.of(sim, Vec2.zero, 100).single.kind;
    expect(other(), MarkKind.walker);
    sim.spy!.agents[1].revealed = 1;
    expect(other(), MarkKind.mate);
    expect(MapMarks.area(sim), (sim.spy!.centre, sim.spy!.radius));
  });
}
