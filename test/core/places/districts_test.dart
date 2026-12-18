import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import '../map/map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();
final CollisionMap map = CollisionMap.fromBarriers(world.barriers);

void main() {
  test('the map has ten districts covering it, each owning its seed', () {
    final d = world.districts;
    expect(d.districts.map((x) => x.id), containsAll(['dejvice', 'hanspaulka', 'baba', 'podbaba', 'sarka']));
    expect(d.districts.length, 10);
    final cells = List.filled(d.districts.length, 0);
    for (final c in d.cells) {
      expect(c, inInclusiveRange(1, d.districts.length));
      cells[c - 1]++;
    }
    for (var i = 0; i < d.districts.length; i++) {
      expect(d.at(d.districts[i].center.x, d.districts[i].center.y), i, reason: d.districts[i].id);
      // At least a third of a square kilometre each.
      expect(cells[i] * d.cell * d.cell, greaterThan(3e5), reason: d.districts[i].id);
    }
    // Known places land where they should.
    String at(String place) => d.districts[d.at(world.places[place]!.x, world.places[place]!.y)].id;
    expect(at('cvut_a'), 'dejvice');
    expect(at('baba_ruin'), anyOf('baba', 'podbaba'));
    expect(d.at(world.minX - 50, world.minY), -1);
  });

  test('influence: winning a district, drifting back and losing it', () {
    final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn']!);
    final inf = sim.influence;
    expect(inf.values, everyElement(Balance.influenceRest));
    final here = world.places['cvut_a']!;
    final i = inf.at(here);
    inf.add(here, Balance.influenceOwned - Balance.influenceRest - 1);
    expect(inf.owned(i), isFalse);
    inf.add(here, 2);
    expect(inf.owned(i), isTrue);
    expect(sim.events.last.kind, SimEventKind.districtWon);
    expect(sim.events.last.district, 'dejvice');
    // Left alone it slips back by the drift per game day.
    sim.dayNight = false;
    final day = (Balance.dayLength * Balance.ticksPerSecond).round();
    final v = inf.values[i];
    for (var t = 0; t < day; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(inf.values[i], closeTo(v - Balance.influenceDrift, 0.05));
    expect(inf.owned(i), isFalse);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.districtLost));
    // Never above the maximum, never below zero.
    inf.add(here, 1000);
    expect(inf.values[i], Balance.influenceMax);
    inf.add(here, -1000);
    expect(inf.values[i], 0);
  });

  test('owned districts pay a tribute each new game day', () {
    final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn']!);
    final inf = sim.influence;
    inf.values[0] = Balance.influenceMax;
    inf.values[1] = Balance.influenceMax;
    final p = sim.players.first;
    final money = p.money;
    // Just before midnight of the first day.
    sim.clock = Balance.dayLength - 0.5;
    for (var t = 0; t < 120; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(p.money, closeTo(money + 2 * Balance.tributePerDay, 0.01));
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.tribute));
    // Only once a day.
    for (var t = 0; t < 600; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(p.money, closeTo(money + 2 * Balance.tributePerDay, 0.01));
  });

  test('shops in an owned district are cheaper', () {
    final site = world.sites.firstWhere((s) => s.role == SiteRole.bistro);
    final sim = Sim(world: world, collision: map, populate: false, spawn: site.door);
    final p = sim.players.first..hp = 10;
    const food = ShopOrder(ShopItem.food);
    expect(sim.shops.price(p, food), Balance.priceFood);
    sim.influence.add(site.door, Balance.influenceMax);
    expect(sim.shops.price(p, food), (Balance.priceFood * (1 - Balance.ownedDiscount)).ceilToDouble());
    // Ammunition is not the bistro's: no discount.
    expect(sim.shops.price(p, const ShopOrder(ShopItem.ammo)), Balance.priceAmmo);
  });

  test('patrols in an owned district come alone', () {
    int biggest(bool owned) {
      final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn']!);
      if (owned) {
        for (var i = 0; i < sim.influence.values.length; i++) {
          sim.influence.values[i] = Balance.influenceMax;
        }
      }
      var most = 0;
      final p = sim.players.first;
      // Stand 100 m from each of the first patrol areas so its group wakes.
      for (final c in sim.combat.patrolCentres.take(6).toList()) {
        p.pos = c + const Vec2(100, 0);
        for (var t = 0; t < 120; t++) {
          sim.step([PlayerIntent.idle]);
          final groups = <int, int>{};
          for (final a in sim.combat.actors) {
            if (!a.dead && a.kind.name == 'hostile') groups[a.area] = (groups[a.area] ?? 0) + 1;
          }
          for (final n in groups.values) {
            if (n > most) most = n;
          }
        }
      }
      return most;
    }

    expect(biggest(false), greaterThanOrEqualTo(Balance.patrolGroupMin));
    expect(biggest(true), Balance.ownedPatrolGroup);
  });

  test('influence is saved and an older save starts every district at rest', () {
    final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn']!);
    sim.influence.add(world.places['cvut_a']!, 33);
    final json = sim.toJson();
    expect(json['v'], Sim.saveVersion);
    final back = Sim.fromJson(json, collision: map, world: world);
    expect(back.influence.values, sim.influence.values);
    expect(back.fingerprint(), sim.fingerprint());
    final old = Map<String, Object?>.of(json)
      ..['v'] = 4
      ..remove('districts');
    final older = Sim.fromJson(old, collision: map, world: world);
    expect(older.influence.values, everyElement(Balance.influenceRest));
  });
}
