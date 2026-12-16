import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/base.dart';
import 'package:rajon/core/places/jobs.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import '../map/map_assets_test.dart' show loadWorld;

final WorldData world = loadWorld();
final CollisionMap map = CollisionMap.fromBarriers(world.barriers);

Sim newSim() => Sim(world: world, collision: map, populate: false, spawn: world.places['spawn']!)..dayNight = false;

int baseSite() => world.sites.indexWhere((s) => s.role == SiteRole.base);

/// Runs until an event of [kind] or [seconds] pass; returns it or null.
SimEvent? runUntil(Sim sim, SimEventKind kind, double seconds) {
  for (var t = 0; t < seconds * Balance.ticksPerSecond; t++) {
    sim.step([PlayerIntent.idle]);
    for (final e in sim.events) {
      if (e.kind == kind) return e;
    }
    sim.events.clear();
  }
  return null;
}

/// Day 1 just past the latest raid hour, so the raid plans at once.
void lateOnDayOne(Sim sim) => sim.clock = (1 + Balance.raidHourMax / 24) * Balance.dayLength + 1;

void main() {
  test('the gang sits by a road in the district farthest from the start', () {
    final sim = newSim();
    final g = sim.gang;
    expect(g.hq, isNotNull);
    final d = world.districts.districts;
    final far = d.map((x) => (x.center - sim.spawnPoint).length).reduce((a, b) => a > b ? a : b);
    expect((d[g.hqDistrict].center - sim.spawnPoint).length, far);
    expect(world.roads.nodes.any((n) => (n.pos - g.hq!).length < 0.01), isTrue);
  });

  test('no base and no district: no raid', () {
    final sim = newSim();
    lateOnDayOne(sim);
    expect(runUntil(sim, SimEventKind.raidWarning, 5), isNull);
    expect(sim.gang.raid, isNull);
  });

  test('a raid on the base while the player is away: the defence decides, once a day', () {
    final sim = newSim();
    sim.base.buy(baseSite());
    sim.base.built.addAll(BaseUpgrade.values);
    for (var i = 0; i < Balance.guardMax; i++) {
      sim.combat.addCrew(i).guard = true;
    }
    sim.players.first.pos = world.places['juliska']!;
    lateOnDayOne(sim);
    final warn = runUntil(sim, SimEventKind.raidWarning, 5)!;
    expect(warn.atBase, isTrue);
    expect(sim.gang.target, world.sites[baseSite()].door);
    // A minute later it is decided without a fight.
    SimEvent? end;
    for (var t = 0; t < (Balance.raidWarning + 2) * 60 && end == null; t++) {
      sim.step([PlayerIntent.idle]);
      end = sim.events.where((e) => e.kind == SimEventKind.raidRepelled || e.kind == SimEventKind.raidLost).firstOrNull;
      sim.events.clear();
    }
    expect(end, isNotNull);
    expect(sim.gang.raid, isNull);
    // Not again the same day.
    expect(runUntil(sim, SimEventKind.raidWarning, 60), isNull);
  });

  test('a raid fought at the base: down every raider and it pays', () {
    final sim = newSim();
    sim.base.buy(baseSite());
    final door = world.sites[baseSite()].door;
    final p = sim.players.first..pos = door;
    lateOnDayOne(sim);
    runUntil(sim, SimEventKind.raidWarning, 5);
    expect(runUntil(sim, SimEventKind.raidStart, Balance.raidWarning + 2), isNotNull);
    final raid = sim.gang.raid!;
    // They come by car: the riders and those on foot make up the raid.
    expect(raid.cars, isNotEmpty);
    expect(raid.raiders.length + raid.cars.fold(0, (n, c) => n + c.riders), raid.size);
    p.hp = 1e9;
    for (var t = 0; t < (Balance.raidCarDrive + 2) * 60 && raid.cars.isNotEmpty; t++) {
      sim.step([PlayerIntent.idle]);
      sim.events.clear();
    }
    expect(raid.cars, isEmpty);
    expect(raid.raiders.length, raid.size);
    for (final a in raid.raiders) {
      a.hp = 0.01;
    }
    final money = p.money;
    // Any hit downs them; the turret is not built, so fake the shots by blast.
    for (final a in raid.raiders) {
      sim.combat.blast(a.pos, 2, 10);
    }
    final won = runUntil(sim, SimEventKind.raidRepelled, 2)!;
    expect(won.amount, Balance.raidReward);
    expect(p.money, closeTo(money + Balance.raidReward, 50));
  });

  test('raiders left standing take half the base store', () {
    final sim = newSim();
    sim.base.buy(baseSite());
    sim.base.stash[WeaponKind.smg] = 100;
    final p = sim.players.first..pos = world.sites[baseSite()].door;
    lateOnDayOne(sim);
    runUntil(sim, SimEventKind.raidStart, Balance.raidWarning + 5);
    // Walk away and let them hold it.
    p
      ..pos = world.places['juliska']!
      ..hp = 1e9;
    expect(runUntil(sim, SimEventKind.raidLost, Balance.raidDuration + 2)!.atBase, isTrue);
    expect(sim.base.stash[WeaponKind.smg], 50);
    expect(sim.combat.actors.where((a) => sim.gang.raid?.raiders.contains(a) ?? false), isEmpty);
  });

  test('taking the seat: defenders wake, and when they fall the gang lies low', () {
    final sim = newSim();
    final g = sim.gang;
    final p = sim.players.first
      ..pos = g.hq! + const Vec2(100, 0)
      ..hp = 1e9;
    for (var t = 0; t < 30; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(g.defenders.length, Balance.hqDefenders);
    expect(g.defenders.first.maxHp, Balance.hqHp);
    for (final a in g.defenders) {
      a.dead = true;
    }
    final money = p.money;
    final e = runUntil(sim, SimEventKind.gangBeaten, 1)!;
    expect(e.amount, Balance.hqReward);
    expect(p.money, money + Balance.hqReward);
    expect(sim.influence.values[g.hqDistrict], Balance.influenceMax);
    expect(g.beaten, 1);
    // Lying low: no defenders and no raids for a while.
    for (var t = 0; t < 60; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(g.defenders, isEmpty);
    expect(g.raidDay, greaterThanOrEqualTo(g.restUntil));
  });

  test('the gang is saved', () {
    final sim = newSim();
    sim.gang
      ..raidDay = 4
      ..restUntil = 3
      ..beaten = 2;
    final back = Sim.fromJson(sim.toJson(), collision: map, world: world);
    expect(back.gang.raidDay, 4);
    expect(back.gang.restUntil, 3);
    expect(back.gang.beaten, 2);
    expect(back.fingerprint(), sim.fingerprint());
  });

  test('gang cars drive the road network to the target and let the raiders out there', () {
    final sim = newSim();
    sim.base.buy(baseSite());
    final door = world.sites[baseSite()].door;
    sim.players.first
      ..pos = door
      ..hp = 1e9;
    lateOnDayOne(sim);
    runUntil(sim, SimEventKind.raidStart, Balance.raidWarning + 5);
    final raid = sim.gang.raid!;
    final ids = [for (final c in raid.cars) c.vehicleId];
    final start = {for (final id in ids) id: (sim.vehicleById(id)!.pos - door).length};
    for (final d in start.values) {
      expect(d, inInclusiveRange(Balance.raidCarFrom - 1, Balance.raidCarTo + 1));
    }
    for (var t = 0; t < (Balance.raidCarDrive + 2) * 60 && raid.cars.isNotEmpty; t++) {
      sim.step([PlayerIntent.idle]);
      sim.events.clear();
    }
    // At least one car got well closer before its raiders got out.
    final closer = ids.where((id) {
      final v = sim.vehicleById(id);
      return v != null && (v.pos - door).length < start[id]! - 30;
    });
    expect(closer, isNotEmpty);
    expect(raid.raiders, hasLength(raid.size));
  });

  test('"drive the gang out": a group in the gang district; downing it pays and adds influence', () {
    final sim = newSim();
    final site = world.sites.indexWhere((s) => s.role == SiteRole.dispatch);
    final p = sim.players.first..pos = world.sites[site].door;
    final offers = sim.jobs.offers(site);
    final i = offers.indexWhere((o) => o.kind == JobKind.clear);
    sim.step([PlayerIntent(job: JobCommand.take(i))]);
    final job = sim.jobs.active!;
    expect(job.group, hasLength(Balance.clearGroup));
    final before = sim.influence.values[sim.gang.hqDistrict];
    for (final a in sim.combat.actors.where((a) => job.group.contains(a.id))) {
      a.dead = true;
    }
    final money = p.money;
    sim.step([PlayerIntent.idle]);
    expect(sim.jobs.active, isNull);
    expect(p.money, money + offers[i].reward);
    expect(sim.influence.values[sim.gang.hqDistrict], greaterThanOrEqualTo(before + Balance.clearInfluence));
    // Not while the gang lies low.
    sim.gang.restUntil = 99;
    expect(sim.jobs.offers(site).where((o) => o.kind == JobKind.clear), isEmpty);
  });
}
