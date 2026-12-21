import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import '../places/shops_test.dart' show quiet, siteOf, order;

const _fire = PlayerIntent(fire: true, aimDir: Vec2(0, -1));

void main() {
  int steps(double seconds) => (seconds / Balance.tickDt).ceil();

  test('shots come from the magazine; an empty one reloads by itself', () {
    final sim = quiet();
    final p = sim.players.first;
    const pistol = WeaponKind.pistol;
    final mag = Balance.weapons[pistol]!.magazine;
    final start = p.ammo[pistol]!;
    sim.step(const [_fire]);
    expect(p.roundsOf(pistol), (mag - 1, start - mag));
    // Fire the rest of the magazine.
    for (var i = 0; i < steps(mag / Balance.weapons[pistol]!.rate + 1) && p.reloading == null; i++) {
      sim.step(const [_fire]);
    }
    expect(p.loaded[pistol], 0);
    expect(p.reloading, pistol);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.reload));
    // No shots while reloading; then a full magazine.
    final shots = sim.combat.shots.length;
    sim.step(const [_fire]);
    expect(sim.combat.shots.length, lessThanOrEqualTo(shots));
    for (var i = 0; i < steps(p.reloadTimeOf(pistol)) + 1; i++) {
      sim.step(const [PlayerIntent()]);
    }
    expect(p.reloading, isNull);
    expect(p.roundsOf(pistol), (mag, start - 2 * mag));
  });

  test('a reload on demand tops the magazine up; another weapon cancels it', () {
    final sim = quiet();
    final p = sim.players.first;
    const smg = WeaponKind.smg;
    p.weaponSlot = weaponSlots.indexOf(smg);
    for (var i = 0; i < 10; i++) {
      sim.step(const [_fire]);
    }
    final (left, reserve) = p.roundsOf(smg);
    expect(left, lessThan(Balance.weapons[smg]!.magazine));
    sim.step(const [PlayerIntent(reload: true)]);
    expect(p.reloading, smg);
    sim.step(const [PlayerIntent(weaponSlot: 1)]);
    expect(p.reloading, isNull);
    expect(p.roundsOf(smg), (left, reserve));
    sim.step(PlayerIntent(weaponSlot: weaponSlots.indexOf(smg)).asList);
    sim.step(const [PlayerIntent(reload: true)]);
    for (var i = 0; i < steps(p.reloadTimeOf(smg)) + 1; i++) {
      sim.step(const [PlayerIntent()]);
    }
    final mag = Balance.weapons[smg]!.magazine;
    expect(p.roundsOf(smg), (mag, reserve - (mag - left)));
  });

  test('with no reserve an empty magazine says so', () {
    final sim = quiet();
    final p = sim.players.first;
    const pistol = WeaponKind.pistol;
    p
      ..ammo[pistol] = 0
      ..loaded[pistol] = 0;
    final heard = <SimEventKind>[];
    for (var i = 0; i < 100; i++) {
      sim.step(const [_fire]);
      heard.addAll(sim.events.map((e) => e.kind));
    }
    expect(p.reloading, isNull);
    expect(heard, contains(SimEventKind.noAmmo));
  });

  test('the grenade has no magazine and throws from the reserve', () {
    final sim = quiet();
    final p = sim.players.first..weaponSlot = weaponSlots.indexOf(WeaponKind.grenade);
    final n = p.ammo[WeaponKind.grenade]!;
    sim.step(const [_fire]);
    expect(p.ammo[WeaponKind.grenade], n - 1);
    expect(p.magazineOf(WeaponKind.grenade), 0);
  });

  test('the armory sells bigger magazines and faster reloads', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 5000
      ..pos = siteOf(SiteRole.armory).door;
    final pistol = handWeapons.indexOf(WeaponKind.pistol);
    final grenade = handWeapons.indexOf(WeaponKind.grenade);
    final mag = p.magazineOf(WeaponKind.pistol), time = p.reloadTimeOf(WeaponKind.pistol);
    order(sim, ShopOrder(ShopItem.magazine, pistol));
    order(sim, ShopOrder(ShopItem.fastReload, pistol));
    expect(p.magazineOf(WeaponKind.pistol), greaterThan(mag));
    expect(p.reloadTimeOf(WeaponKind.pistol), lessThan(time));
    expect(p.money, 5000 - Balance.priceMagazine[pistol] - Balance.priceReload[pistol]);
    expect(sim.shops.price(p, ShopOrder(ShopItem.magazine, grenade)), isNull);
    expect(sim.shops.reputationNeeded(p, ShopOrder(ShopItem.magazine, pistol)), Balance.repTopTier);
  });

  test('magazines and a reload under way go into the save', () {
    final sim = quiet();
    final p = sim.players.first;
    for (var i = 0; i < 3; i++) {
      sim.step(const [_fire]);
    }
    sim.step(const [PlayerIntent(reload: true)]);
    p.magTier[WeaponKind.smg] = 1;
    final back = Sim.fromJson(sim.toJson()).players.first;
    expect(back.loaded, p.loaded);
    expect(back.reloading, WeaponKind.pistol);
    expect(back.reloadLeft, closeTo(p.reloadLeft, 1e-9));
    expect(back.magTier[WeaponKind.smg], 1);
  });
}

extension on PlayerIntent {
  List<PlayerIntent> get asList => [this];
}
