import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/base.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/ui/place_panel.dart';

import '../map/map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();
final CollisionMap map = CollisionMap.fromBarriers(world.barriers);

List<int> baseSites() => [
  for (var i = 0; i < world.sites.length; i++)
    if (world.sites[i].role == SiteRole.base) i,
];

/// A sim with the player at base site [k]'s door, with money.
Sim atBase([int k = 0]) {
  final site = world.sites[baseSites()[k]];
  final sim = Sim(world: world, collision: map, populate: false, spawn: site.door);
  sim.players.first.money = 10000;
  return sim;
}

void order(Sim sim, ShopItem item, [int arg = 0]) => sim.step([PlayerIntent(order: ShopOrder(item, arg))]);

void main() {
  test('the map has three or four base buildings, each by a road', () {
    expect(baseSites().length, inInclusiveRange(3, 4));
  });

  test('buying a base: once, only there, and the other bases turn the player away', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    expect(sim.base.site, baseSites()[0]);
    expect(p.money, 10000 - Balance.basePrice);
    expect(sim.shops.price(p, const ShopOrder(ShopItem.buyBase)), isNull);
    // The panel at another base has nothing to offer.
    expect(baseOrders(sim, baseSites()[1]), isEmpty);
    expect(baseOrders(sim, baseSites()[0]).map((o) => o.item), contains(ShopItem.stash));
    p.pos = world.sites[baseSites()[1]].door;
    order(sim, ShopItem.stash);
    expect(sim.events.last.kind, SimEventKind.refused);
  });

  test('the store keeps ammunition through death; what is carried is halved', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    p.ammo[WeaponKind.smg] = 120;
    order(sim, ShopItem.stash);
    expect(p.ammo[WeaponKind.smg], 0);
    expect(sim.base.stash[WeaponKind.smg], 120);
    p.ammo[WeaponKind.rocket] = 6;
    p.pos = world.places['juliska']!;
    sim.combat.hurtPlayer(p, 1000);
    sim.step([PlayerIntent.idle]);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.died));
    expect(p.ammo[WeaponKind.rocket], 3);
    // Waking up at the base, not a bistro.
    expect((p.pos - world.sites[baseSites()[0]].door).length, lessThan(13));
    order(sim, ShopItem.unstash);
    expect(p.ammo[WeaponKind.smg], 120);
    expect(sim.base.stash, isEmpty);
  });

  test('the garage keeps a car as it was and gives it back with a full tank', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    final door = world.sites[baseSites()[0]].door;
    final car = sim.addVehicle(VehicleKind.van, door, 0, fuel: 20)
      ..paint = 3
      ..armored = true
      ..hp = Balance.vehicles[VehicleKind.van]!.hp / 2;
    p
      ..vehicleId = car.id
      ..atHelm = true;
    order(sim, ShopItem.park);
    expect(sim.vehicleById(car.id), isNull);
    expect(p.vehicleId, isNull);
    expect(sim.base.garage.single.kind, VehicleKind.van);
    // Two stalls; the upgrade adds a third.
    expect(sim.base.stalls, Balance.garageStalls);
    order(sim, ShopItem.build, BaseUpgrade.garage.index);
    expect(sim.base.stalls, Balance.garageStalls + 1);
    order(sim, ShopItem.fetch, 0);
    final back = sim.vehicles.lastWhere((v) => v.kind == VehicleKind.van);
    expect(back.paint, 3);
    expect(back.armored, isTrue);
    expect(back.fuel, Balance.fuelTank);
    expect(back.hp, closeTo(Balance.vehicles[VehicleKind.van]!.hp / 2, 0.01));
    expect(sim.base.garage, isEmpty);
  });

  test('the turret shoots hostiles near the base; the medic heals at the door', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    order(sim, ShopItem.build, BaseUpgrade.turret.index);
    order(sim, ShopItem.build, BaseUpgrade.medic.index);
    final door = world.sites[baseSites()[0]].door;
    p.pos = door + const Vec2(0, 2);
    p.hp = 30;
    final foe = sim.combat.spawnActor(ActorKind.hostile, door + const Vec2(10, 0), hp: 1e6);
    for (var t = 0; t < 120; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(foe.hp, lessThan(1e6));
    expect(p.hp, greaterThan(30));
  });

  test('a guard stays at the base and does not follow; recalled, they come along again', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    final a = sim.combat.addCrew(0);
    order(sim, ShopItem.guard, 0);
    expect(a.guard, isTrue);
    p.pos = world.places['juliska']!;
    for (var t = 0; t < 600; t++) {
      sim.step([PlayerIntent.idle]);
    }
    final door = world.sites[baseSites()[0]].door;
    expect((a.pos - door).length, lessThan(Balance.guardSpread + 2));
    p.pos = door;
    order(sim, ShopItem.recall, 0);
    expect(a.guard, isFalse);
  });

  test('the base is saved; an older save has none', () {
    final sim = atBase();
    final p = sim.players.first;
    order(sim, ShopItem.buyBase);
    order(sim, ShopItem.build, BaseUpgrade.medic.index);
    p.ammo[WeaponKind.grenade] = 4;
    order(sim, ShopItem.stash);
    sim.base.garage.add(GarageCar(VehicleKind.sedan, paint: 1));
    sim.combat.addCrew(2).guard = true;
    final json = sim.toJson();
    final back = Sim.fromJson(json, collision: map, world: world);
    expect(back.base.site, sim.base.site);
    expect(back.base.built, {BaseUpgrade.medic});
    expect(back.base.stash[WeaponKind.grenade], 4);
    expect(back.base.garage.single.paint, 1);
    expect(back.combat.crew.single.guard, isTrue);
    expect(back.fingerprint(), sim.fingerprint());
    final old = Map<String, Object?>.of(json)..remove('base');
    expect(Sim.fromJson(old, collision: map, world: world).base.site, isNull);
  });
}
