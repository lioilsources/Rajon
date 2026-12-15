import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/save_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/map/map_assets_test.dart' show loadWorld;

void main() {
  final WorldData world = loadWorld();
  final map = CollisionMap.fromBarriers(world.barriers);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a saved game survives a restart and carries its version', () async {
    final sim = Sim(world: world, collision: map, spawn: world.places['spawn']!);
    for (var i = 0; i < 120; i++) {
      sim.step([const PlayerIntent(move: Vec2(0.3, -1))]);
    }
    final p = sim.players.first
      ..money = 777
      ..armor = 40
      ..hp = 63
      ..weaponSlot = 3;
    p.ammo[WeaponKind.rocket] = 5;
    final car = sim.addVehicle(VehicleKind.van, p.pos + const Vec2(4, 0), 1.0, fuel: 42)
      ..armored = true
      ..paint = 2
      ..dirt = 0.3;
    sim.combat.damageVehicle(car, 50, DamageKind.bullet, car.local(2, 1));
    sim.combat.addCrew(0).hp = 31;
    sim.shops.states[2].owner = 1;
    sim.jobs.generation[0] = 4;
    await SaveStore.save(sim);

    // A new app run: only what is in the preferences.
    final raw = (await SharedPreferences.getInstance()).getString(SaveStore.key)!;
    expect((jsonDecode(raw) as Map)['v'], Sim.saveVersion);
    final back = (await SaveStore.load(world, map))!;
    final q = back.players.first;
    expect(q.pos, p.pos);
    expect(q.money, 777);
    expect(q.armor, 40);
    expect(q.hp, 63);
    expect(q.weaponSlot, 3);
    expect(q.ammo[WeaponKind.rocket], 5);
    final v = back.vehicleById(car.id)!;
    expect(v.kind, VehicleKind.van);
    expect(v.fuel, 42);
    expect(v.hp, car.hp);
    expect(v.armored, isTrue);
    expect(v.paint, 2);
    expect(v.wear, car.wear);
    expect(back.combat.crew.single.hp, 31);
    expect(back.shops.states[2].owner, 1);
    expect(back.jobs.generation[0], 4);
    expect(back.combat.activePickups, sim.combat.activePickups);
    expect(back.spawnPoint, sim.spawnPoint);
    // The restored world goes on living.
    for (var i = 0; i < 60; i++) {
      back.step([PlayerIntent.idle]);
    }
    expect(back.traffic.cars, isNotEmpty);
  });

  test('a save of another version is not loaded', () async {
    SharedPreferences.setMockInitialValues({SaveStore.key: jsonEncode({'v': Sim.saveVersion - 1, 'seed': 1})});
    expect(await SaveStore.load(world, map), isNull);
    expect(await SaveStore.exists(), isTrue);
    await SaveStore.clear();
    expect(await SaveStore.exists(), isFalse);
  });
}
