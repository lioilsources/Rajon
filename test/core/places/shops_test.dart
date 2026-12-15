import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';

import '../map/map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();

Site siteOf(SiteRole r) => world.sites.firstWhere((s) => s.role == r);

Sim quiet() => Sim(world: world, populate: false, spawn: world.places['spawn']!);

void order(Sim sim, ShopOrder o) {
  sim.step([PlayerIntent(order: o)]);
}

List<SimEventKind> kinds(Sim sim) => [for (final e in sim.events) e.kind];

void main() {
  test('food at a bistro heals for its price; elsewhere it is refused', () {
    final sim = quiet();
    final p = sim.players.first..hp = 50;
    final money = p.money;
    p.pos = siteOf(SiteRole.fuel).door;
    order(sim, const ShopOrder(ShopItem.food));
    expect(sim.events.last.refusal, ShopRefusal.notHere);
    expect(p.hp, 50);
    p.pos = siteOf(SiteRole.bistro).door;
    expect(sim.shops.siteAt(p)?.role, SiteRole.bistro);
    order(sim, const ShopOrder(ShopItem.food));
    expect(sim.events.last.kind, SimEventKind.paid);
    expect(p.hp, 50 + Balance.foodHp);
    expect(p.money, money - Balance.priceFood);
  });

  test('without money nothing is sold', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 10
      ..pos = siteOf(SiteRole.armory).door;
    order(sim, const ShopOrder(ShopItem.vest));
    expect(sim.events.last.refusal, ShopRefusal.noMoney);
    expect(sim.events.last.amount, Balance.priceVest - 10);
    expect(p.armor, 0);
  });

  test('ammunition and a vest at the armoury', () {
    final sim = quiet();
    final p = sim.players.first..pos = siteOf(SiteRole.armory).door;
    final before = p.ammo[WeaponKind.rocket]!;
    order(sim, ShopOrder(ShopItem.ammo, handWeapons.indexOf(WeaponKind.rocket)));
    order(sim, const ShopOrder(ShopItem.vest));
    expect(p.ammo[WeaponKind.rocket], before + Balance.weapons[WeaponKind.rocket]!.pack);
    expect(p.armor, Balance.pickupVest);
  });

  test('fuel, repair, plating, wash and paint need a stopped vehicle at the right place', () {
    final sim = quiet();
    final p = sim.players.first..money = 2000;
    final fuel = siteOf(SiteRole.fuel);
    p.pos = fuel.door;
    order(sim, const ShopOrder(ShopItem.refuel));
    expect(sim.events.last.refusal, ShopRefusal.needVehicle);
    final car = sim.addVehicle(VehicleKind.sedan, fuel.door, 0, fuel: 20);
    p
      ..vehicleId = car.id
      ..atHelm = true;
    order(sim, const ShopOrder(ShopItem.refuel));
    expect(car.fuel, Balance.fuelTank);
    expect(sim.events.last.amount, (80 * Balance.priceFuel).ceilToDouble());

    final shop = siteOf(SiteRole.workshop);
    car
      ..pos = shop.door
      ..dirt = 0.5;
    sim.combat.damageVehicle(car, 100, DamageKind.bullet, car.local(2, -0.8));
    order(sim, const ShopOrder(ShopItem.repair));
    expect(car.hp, car.spec.hp);
    expect(car.lightOut(VehicleZone.frontLeft), isFalse);
    order(sim, const ShopOrder(ShopItem.plate));
    expect(car.armored, isTrue);
    order(sim, const ShopOrder(ShopItem.plate));
    expect(sim.events.last.refusal, ShopRefusal.notNeeded);
    order(sim, const ShopOrder(ShopItem.wash));
    expect(car.dirt, 0);
    order(sim, const ShopOrder(ShopItem.paint, 2));
    expect(car.paint, 2);
  });

  test('a crew member joins at the bar', () {
    final sim = quiet();
    final p = sim.players.first..pos = siteOf(SiteRole.bar).door;
    order(sim, const ShopOrder(ShopItem.recruit));
    expect(sim.combat.crew, hasLength(1));
    expect(p.money, Balance.startMoney - Balance.priceRecruit);
  });

  test('after dying the player wakes at the nearest bistro and pays a fine', () {
    final sim = quiet();
    final p = sim.players.first;
    final bistros = world.sites.where((s) => s.role == SiteRole.bistro).toList();
    final far = bistros.last;
    p.pos = far.door + const Vec2(20, 0);
    p.hp = 0;
    sim.step([PlayerIntent.idle]);
    expect(kinds(sim), contains(SimEventKind.died));
    expect((p.pos - far.door).length, lessThan(13));
    expect(p.hp, Balance.playerMaxHp);
    expect(p.money, Balance.startMoney - Balance.deathFineMin);
    expect(sim.events.firstWhere((e) => e.kind == SimEventKind.died).amount, Balance.deathFineMin);
  });

  test('site owners survive a save', () {
    final sim = quiet();
    sim.shops.states[3].owner = 1;
    final back = Sim.fromJson(sim.toJson(), world: world);
    expect(back.shops.states[3].owner, 1);
  });
}
