import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/jobs.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import 'shops_test.dart' show quiet, siteOf, order;

/// Plan M7 §2: crew levels, weapon tiers, reputation, save v4.
void main() {
  test('experience levels a crew member up: more HP, an event', () {
    final sim = quiet();
    final a = sim.combat.addCrew(0);
    expect((a.level, a.maxHp), (1, Balance.crewHp));
    sim.combat.gainXp(a, Balance.crewXpLevels[0]);
    expect(a.level, 2);
    expect(a.maxHp, Balance.crewHp + Balance.crewHpPerLevel);
    expect(sim.events.last.kind, SimEventKind.crewLevelUp);
    sim.combat.gainXp(a, 100000);
    expect(a.level, Balance.crewLevelMax);
  });

  test('the bar trains, arms and lets a member go', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 2000
      ..pos = siteOf(SiteRole.bar).door;
    order(sim, const ShopOrder(ShopItem.recruit));
    final a = sim.combat.crew.single;
    order(sim, const ShopOrder(ShopItem.train, 0));
    expect(a.level, 2);
    expect(p.money, 2000 - Balance.priceRecruit - Balance.priceTrain);
    order(sim, const ShopOrder(ShopItem.arm, 0));
    expect(a.weapon, WeaponKind.smg);
    expect(sim.shops.price(p, const ShopOrder(ShopItem.arm, 0)), isNull);
    order(sim, const ShopOrder(ShopItem.dismiss, 0));
    expect(sim.combat.crew, isEmpty);
  });

  test('crew slots past three need reputation', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 5000
      ..pos = siteOf(SiteRole.bar).door;
    for (var i = 0; i < 5; i++) {
      order(sim, const ShopOrder(ShopItem.recruit));
    }
    expect(sim.combat.crew, hasLength(3));
    expect(sim.shops.reputationNeeded(p, const ShopOrder(ShopItem.recruit)), Balance.repCrewSlot[3]);
    p.reputation = Balance.repMax;
    order(sim, const ShopOrder(ShopItem.recruit));
    order(sim, const ShopOrder(ShopItem.recruit));
    expect(sim.combat.crew, hasLength(5));
    expect({for (final a in sim.combat.crew) a.name}, hasLength(5), reason: 'names are not reused');
  });

  test('a fallen member comes back to the bar after a job, one level down', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 2000
      ..pos = siteOf(SiteRole.bar).door;
    final a = sim.combat.addCrew(3);
    sim.combat.setLevel(a, 3);
    sim.combat.blast(a.pos, 3, 10000);
    expect(a.dead, isTrue);
    // The blast took the player down too; they are back at the bar unhurt.
    p
      ..hp = Balance.playerMaxHp
      ..pos = siteOf(SiteRole.bar).door;
    final r = sim.combat.records.single;
    expect((r.name, r.level, r.back), (3, 2, false));
    expect(sim.shops.price(p, const ShopOrder(ShopItem.rejoin, 0)), isNull);
    sim.combat.jobEnded(done: false);
    expect(r.back, isTrue);
    order(sim, const ShopOrder(ShopItem.rejoin, 0));
    final back = sim.combat.crew.single;
    expect((back.name, back.level), (3, 2));
    expect(sim.combat.records, isEmpty);
  });

  test('weapon tiers: bought at the armoury, the last one needs reputation, shots hit harder', () {
    final sim = quiet();
    final p = sim.players.first
      ..money = 5000
      ..pos = siteOf(SiteRole.armory).door;
    final pistol = handWeapons.indexOf(WeaponKind.pistol);
    order(sim, ShopOrder(ShopItem.upgrade, pistol));
    expect(p.tierOf(WeaponKind.pistol), 1);
    expect(p.money, 5000 - Balance.priceUpgrade[pistol]);
    expect(sim.shops.price(p, ShopOrder(ShopItem.upgrade, pistol)), isNull, reason: 'needs reputation');
    expect(sim.shops.reputationNeeded(p, ShopOrder(ShopItem.upgrade, pistol)), Balance.repTopTier);
    p.reputation = Balance.repTopTier;
    order(sim, ShopOrder(ShopItem.upgrade, pistol));
    expect(p.tierOf(WeaponKind.pistol), Balance.weaponTierMax);
    expect(sim.shops.price(p, ShopOrder(ShopItem.upgrade, pistol)), isNull, reason: 'top tier');

    // A shot from the upgraded pistol does more damage.
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.pistol);
    final target = sim.combat.spawnActor(ActorKind.hostile, p.pos + const Vec2(0, -4), hp: 1000);
    final hp = target.hp;
    for (var i = 0; i < 30 && target.hp == hp; i++) {
      sim.step([PlayerIntent(fire: i == 0, aimPoint: target.pos)]);
    }
    final dealt = hp - target.hp;
    expect(dealt, closeTo(Balance.weapons[WeaponKind.pistol]!.damage * (1 + 2 * Balance.tierDamage), 1e-6));
  });

  test('jobs raise reputation and pay more with it; failing costs some', () {
    final sim = quiet();
    final p = sim.players.first..pos = siteOf(SiteRole.dispatch).door;
    final index = sim.world!.sites.indexOf(siteOf(SiteRole.dispatch));
    final plain = sim.jobs.offers(index).first.reward;
    p.reputation = Balance.repMax;
    final more = sim.jobs.offers(index).first.reward;
    expect(more, closeTo(plain * (1 + Balance.repRewardBonus), 1.5));
    p.reputation = 10;
    sim.step([const PlayerIntent(job: JobCommand.take(0))]);
    expect(sim.jobs.active, isNotNull);
    sim.step([const PlayerIntent(job: JobCommand.cancel())]);
    expect(p.reputation, 10 - Balance.repFail);
  });

  test('progress survives a save; a version 3 save still loads', () {
    final sim = quiet();
    sim.players.first
      ..reputation = 33
      ..tier[WeaponKind.smg] = 2;
    final a = sim.combat.addCrew(4, level: 3, weapon: WeaponKind.smg)..xp = 99;
    sim.combat.records.add(CrewRecord(7, 2, WeaponKind.pistol)..back = true);
    final back = Sim.fromJson(sim.toJson(), world: sim.world);
    final q = back.players.first;
    expect((q.reputation, q.tierOf(WeaponKind.smg)), (33, 2));
    final b = back.combat.crew.single;
    expect((b.name, b.level, b.xp, b.weapon, b.maxHp), (4, 3, 99, WeaponKind.smg, a.maxHp));
    final r = back.combat.records.single;
    expect((r.name, r.level, r.back), (7, 2, true));

    final old = sim.toJson()..['v'] = 3;
    final players = (old['players']! as List).cast<Map<String, Object?>>();
    players.first
      ..remove('tier')
      ..remove('rep');
    final v3 = Sim.fromJson(old, world: sim.world);
    expect((v3.players.first.reputation, v3.players.first.tierOf(WeaponKind.smg)), (0, 0));
  });
}
