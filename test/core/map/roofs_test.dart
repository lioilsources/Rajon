import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import 'map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();
final CollisionMap map = CollisionMap.fromBarriers(world.barriers);

void run(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    sim.step([intent]);
  }
}

/// A sim with the player at the foot of [roof]'s stairs; parked cars cleared.
(Sim, Roof) atStairs([int index = 0]) {
  final r = world.roofs[index];
  final sim = Sim(world: world, collision: map, populate: false, spawn: r.foot);
  sim.vehicles.removeWhere((v) => !v.spec.boat);
  return (sim, r);
}

void main() {
  test('the map has roofs with stairs: every Baba villa and some flat roofs', () {
    expect(world.roofs.length, greaterThanOrEqualTo(15));
    for (final r in world.roofs) {
      expect(r.contains(r.top), isTrue);
      expect(r.contains(r.foot), isFalse);
      expect(map.isFree(r.foot, Balance.personRadius * 0.5), isTrue, reason: 'stairs foot at ${r.foot}');
    }
  });

  test('up the stairs with Act, walking stays on the roof, down the stairs again', () {
    final (sim, r) = atStairs();
    final p = sim.players.first;
    run(sim, 0.1, const PlayerIntent(interact: true));
    expect(p.roof, 0);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.roofUp));
    // Walk hard in every direction: never off the roof.
    for (final d in [const Vec2(1, 0), const Vec2(0, 1), const Vec2(-1, 0), const Vec2(0, -1)]) {
      run(sim, 4, PlayerIntent(move: d));
      expect(r.contains(p.pos), isTrue);
      expect(p.roof, 0);
    }
    p.pos = r.top;
    run(sim, 0.05);
    run(sim, 0.1, const PlayerIntent(interact: true));
    expect(p.roof, isNull);
    expect(p.pos, r.foot);
  });

  test('from a roof a grenade goes down onto the street', () {
    final (sim, r) = atStairs();
    final p = sim.players.first;
    run(sim, 0.1, const PlayerIntent(interact: true));
    expect(p.roof, 0);
    // A car on the ground just outside, beyond the stairs.
    final out = r.foot + (r.foot - r.top) * (4 / (r.foot - r.top).length);
    final car = sim.addVehicle(VehicleKind.sedan, out, 0);
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.grenade);
    run(sim, 0.1, PlayerIntent(fire: true, aimPoint: car.pos));
    run(sim, 3);
    expect(car.hp, lessThan(car.spec.hp));
    expect(p.roof, 0);
  });

  test('jumping off the edge hurts', () {
    final (sim, r) = atStairs();
    final p = sim.players.first;
    run(sim, 0.1, const PlayerIntent(interact: true));
    // Jump outwards over the stairs' wall.
    final out = r.foot - r.top;
    run(sim, 0.1, PlayerIntent(jump: true, move: out * (1 / out.length)));
    expect(p.roof, isNull);
    expect(p.hp, Balance.playerMaxHp - Balance.roofFallDamage);
    expect(r.contains(p.pos), isFalse);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.roofFall));
  });
}
