import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/law/law.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/jobs.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';

import '../places/shops_test.dart' show world, siteOf, order, kinds;

/// The law (plan Z3): witnesses, the wanted level and the police, getting caught and the
/// three answers, the player's own district and the one that hates them.
final CollisionMap walls = CollisionMap.fromBarriers(world.barriers);

Sim lawful() {
  return Sim(world: world, collision: walls, populate: false, spawn: world.places['spawn']!)..dayNight = false;
}

void run(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
  for (var i = 0; i < (seconds * Balance.ticksPerSecond).round(); i++) {
    sim.step([intent]);
  }
}

/// A free point [d] metres from [from] in clear view of it.
Vec2 inView(Sim sim, Vec2 from, double d) {
  for (var a = 0; a < 64; a++) {
    final ang = a / 64 * 2 * math.pi;
    final q = from + Vec2(math.sin(ang), -math.cos(ang)) * d;
    if (sim.collision.isFree(q, 0.4) && sim.combat.lineOfSight(from, q)) return q;
  }
  throw StateError('no clear view from $from');
}

/// A free point within [d] metres of [from] behind something.
Vec2 hidden(Sim sim, Vec2 from, double d) {
  for (var r = 8.0; r <= d; r += 2) {
    for (var a = 0; a < 64; a++) {
      final ang = a / 64 * 2 * math.pi;
      final q = from + Vec2(math.sin(ang), -math.cos(ang)) * r;
      if (sim.collision.isFree(q, 0.4) && !sim.combat.lineOfSight(from, q)) return q;
    }
  }
  throw StateError('no hidden spot near $from');
}

void main() {
  test('a deed counts only when somebody sees it; gunfire is heard further', () {
    final sim = lawful();
    final law = sim.law;
    // Among the university buildings.
    final at = world.places['cvut_a']!;
    expect(law.crime(Crime.walkerKilled, at), isFalse, reason: 'nobody about');
    // Somebody far off, or behind a wall, does not see it.
    final far = sim.pedestrians.addRunner(inView(sim, at, 70), at, sim.collision);
    expect(law.crime(Crime.walkerKilled, at), isFalse);
    far.dead = true;
    final behind = sim.pedestrians.addRunner(hidden(sim, at, 38), at, sim.collision);
    expect(law.crime(Crime.walkerKilled, at), isFalse);
    expect(law.wanted, 0);
    // ...but hears a shot.
    expect(law.crime(Crime.gunfire, at), isTrue);
    expect(law.heat, Balance.crimeHeat[Crime.gunfire.index]);
    behind.dead = true;
    // A walker in clear view sees a killing: wanted at once.
    sim.pedestrians.addRunner(inView(sim, at, 25), at, sim.collision);
    expect(law.crime(Crime.walkerKilled, at), isTrue);
    expect(law.wanted, Law.levelFor(Balance.crimeHeat[Crime.walkerKilled.index] + 0.6));
    expect(kinds(sim), contains(SimEventKind.wantedUp));
  });

  test('shooting a walker in the street: the police comes, and a standing player is caught', () {
    final sim = lawful();
    final p = sim.players.first;
    final at = sim.spawnPoint;
    sim.pedestrians.addRunner(inView(sim, at, 20), at, sim.collision);
    sim.law.crime(Crime.walkerKilled, at);
    expect(sim.law.wanted, 2);
    // Cars come along the roads, officers get out and take the player who stands still.
    var cars = 0;
    for (var t = 0; t < 90 * Balance.ticksPerSecond && sim.law.arrest == null; t++) {
      sim.step(const [PlayerIntent.idle]);
      cars = math.max(cars, sim.vehicles.where((v) => v.kind == VehicleKind.police).length);
    }
    expect(cars, greaterThanOrEqualTo(1));
    expect(sim.law.arrest, isNotNull, reason: 'caught within 90 s');
    expect(sim.law.arrest!.level, 2);
    expect(kinds(sim), contains(SimEventKind.arrested));
    expect(p.hp, Balance.playerMaxHp, reason: 'below level 4 the police does not shoot');
  });

  test('from level 3 roadblocks stand at the district exits', () {
    final sim = lawful();
    sim.law.heat = Balance.wantedHeat[2];
    // Not hurting an officer: that makes them shoot, and a dead player wakes up elsewhere.
    sim.law.crime(Crime.walkerKilled, sim.spawnPoint, seen: true);
    expect(sim.law.wanted, greaterThanOrEqualTo(3));
    // A while, so the blocks are kept, not only placed.
    run(sim, 12);
    expect(sim.law.blocks, isNotEmpty);
    final d = sim.influence.at(sim.spawnPoint);
    for (final b in sim.law.blocks) {
      final e = sim.law.exits[b.exit];
      expect(e.a == d || e.b == d, isTrue);
      expect(sim.vehicleById(b.vehicleId)?.kind, VehicleKind.police);
    }
    expect(sim.law.posters, contains(d));
    // Back to zero: the police goes home, the poster comes down.
    sim.law.clear();
    expect(sim.law.blocks, isEmpty);
    expect(sim.law.cops, isEmpty);
    expect(sim.law.posters, isEmpty);
  });

  Sim caught(int level) {
    final sim = lawful();
    final p = sim.players.first..money = 2000;
    sim.law.heat = Balance.wantedHeat[level - 1];
    sim.law.crime(Crime.carjack, p.pos, seen: true);
    sim.law.heat = Balance.wantedHeat[level - 1];
    sim.law.wanted = level;
    sim.combat.spawnActor(ActorKind.cop, p.pos + const Vec2(1, 0), hp: Balance.copHp);
    run(sim, 1);
    expect(sim.law.arrest, isNotNull);
    return sim;
  }

  test('giving up: the fine, the ammunition and a walk out of the police station', () {
    final sim = caught(2);
    final p = sim.players.first;
    final money = p.money;
    p.ammo[WeaponKind.smg] = 80;
    sim.step(const [PlayerIntent(arrest: ArrestChoice.surrender)]);
    expect(sim.law.arrest, isNull);
    expect(sim.law.wanted, 0);
    expect(p.money, money - Balance.arrestFine[1]);
    expect(p.ammo[WeaponKind.smg], 0);
    expect(p.ammo[WeaponKind.pistol], lessThanOrEqualTo(Balance.arrestPistolLeft));
    final station = world.sites.where((s) => s.role == SiteRole.police).map((s) => (s.door - p.pos).length);
    expect(station.reduce(math.min), lessThan(12));
    expect(kinds(sim), contains(SimEventKind.surrendered));
  });

  test('level 1 is only a fine on the spot', () {
    final sim = caught(1);
    final p = sim.players.first;
    final pos = p.pos, ammo = Map.of(p.ammo);
    sim.step(const [PlayerIntent(arrest: ArrestChoice.surrender)]);
    expect(sim.law.wanted, 0);
    expect((p.pos - pos).length, lessThan(1));
    expect(p.ammo, ammo);
  });

  test('running off: one level up and a head start in which nobody catches the player', () {
    final sim = caught(2);
    sim.step(const [PlayerIntent(arrest: ArrestChoice.flee)]);
    expect(sim.law.wanted, 3);
    expect(sim.law.arrest, isNull);
    run(sim, Balance.fleeGrace - 0.5);
    expect(sim.law.arrest, isNull, reason: 'the head start');
    expect(kinds(sim), contains(SimEventKind.fled));
  });

  test('a bribe either works and costs money, or fails and the level goes up', () {
    var worked = 0, failed = 0;
    for (var k = 0; k < 12; k++) {
      final sim = caught(3);
      sim.law.rng.state = 1234567 + k * 7919;
      final p = sim.players.first;
      final money = p.money, price = sim.law.arrest!.bribe;
      expect(price, Balance.bribeBase[2] * (1 - Balance.bribeInfluence * Balance.influenceRest / 100));
      sim.step(const [PlayerIntent(arrest: ArrestChoice.bribe)]);
      if (sim.law.wanted == 0) {
        worked++;
        expect(p.money, money - price);
        expect(kinds(sim), contains(SimEventKind.bribed));
      } else {
        failed++;
        expect(sim.law.wanted, 4);
        expect(p.money, money);
        expect(kinds(sim), contains(SimEventKind.bribeFailed));
      }
    }
    expect(worked, greaterThan(0));
    expect(failed, greaterThan(0));
    // Not enough money: the offer stays open.
    final sim = caught(3);
    sim.players.first.money = 1;
    sim.step(const [PlayerIntent(arrest: ArrestChoice.bribe)]);
    expect(sim.law.arrest, isNotNull);
  });

  test('in the player own district small deeds pass and the bribe is cheaper', () {
    final sim = lawful();
    final at = sim.spawnPoint;
    sim.influence.add(at, Balance.influenceOwned + 5 - Balance.influenceRest);
    expect(sim.influence.ownedAt(at), isTrue);
    sim.pedestrians.addRunner(inView(sim, at, 15), at, sim.collision);
    expect(sim.law.crime(Crime.carjack, at), isFalse);
    expect(sim.law.wanted, 0);
    // A killing still counts.
    expect(sim.law.crime(Crime.walkerKilled, at), isTrue);
    final own = sim.law.bribePrice(at);
    final elsewhere =
        Balance.bribeBase[sim.law.wanted - 1] * (1 - Balance.bribeInfluence * Balance.influenceRest / 100);
    expect(own, lessThan(elsewhere * (1 - Balance.ownedBribeDiscount) + 1));
  });

  test('killing walkers makes a district hate the player; a job of amends puts it right', () {
    final sim = lawful();
    final p = sim.players.first..money = 1000;
    final inf = sim.influence;
    // The nearest dispatch and its district.
    final dispatch = world.sites.indexWhere((s) => s.role == SiteRole.dispatch);
    final door = world.sites[dispatch].door;
    final i = inf.at(door);
    while (!inf.hated(i)) {
      final w = sim.pedestrians.addRunner(door, door, sim.collision);
      sim.combat.blast(w.pos, 1, 500, by: Team.player);
    }
    expect(kinds(sim), containsAll([SimEventKind.districtHated, SimEventKind.compensation]));
    expect(p.money, lessThan(1000));
    // Dearer shops, deeds weigh more, and no drift back.
    expect(inf.priceFactor(door), 1 + Balance.hatedMarkup);
    final v = inf.values[i];
    run(sim, 2);
    expect(inf.values[i], v);
    // The dispatch offers amends in that district.
    sim.law.clear();
    p
      ..pos = door
      ..hp = Balance.playerMaxHp;
    final offers = sim.jobs.offers(dispatch);
    final k = offers.indexWhere((o) => o.kind == JobKind.amends);
    expect(k, greaterThanOrEqualTo(0));
    final o = offers[k];
    expect((inf.at(o.a), inf.at(o.b)), (i, i));
    sim.step([PlayerIntent(job: JobCommand.take(k))]);
    p.pos = o.a;
    run(sim, 0.1);
    p.pos = o.b;
    run(sim, 0.1);
    expect(kinds(sim), contains(SimEventKind.jobDone));
    expect(inf.hated(i), isFalse);
    expect(inf.values[i], greaterThanOrEqualTo(Balance.influenceRest));
  });

  test('speeding past a police car: a fine at level 0', () {
    final sim = lawful();
    final p = sim.players.first..money = 500;
    final lane = sim.net.lanes.firstWhere((l) => l.rank == 3 && l.length > 60);
    final at = lane.path.at(10);
    final car = sim.addVehicle(VehicleKind.sedan, at, Sim.headingOf(lane.path.dirAt(10)));
    p
      ..vehicleId = car.id
      ..atHelm = true
      ..pos = at;
    sim.addVehicle(VehicleKind.police, inView(sim, at, 20), 0);
    car.speed = 25;
    sim.step(const [PlayerIntent(throttle: 1)]);
    for (var t = 0; t < 20 && !kinds(sim).contains(SimEventKind.speedFine); t++) {
      car.speed = 25;
      sim.step(const [PlayerIntent(throttle: 1)]);
    }
    expect(kinds(sim), contains(SimEventKind.speedFine));
    expect(p.money, lessThan(500));
    expect(sim.law.wanted, 0);
  });

  test('new plates at the workshop and paying up at the police station clear the slate', () {
    final sim = lawful();
    final p = sim.players.first..money = 2000;
    sim.law.crime(Crime.copHit, p.pos, seen: true);
    expect(sim.law.wanted, greaterThan(0));
    p.pos = siteOf(SiteRole.police).door;
    expect(sim.shops.price(p, const ShopOrder(ShopItem.payFine)), sim.law.fine());
    order(sim, const ShopOrder(ShopItem.payFine));
    expect(sim.law.wanted, 0);
    expect(kinds(sim), contains(SimEventKind.wantedCleared));

    sim.law.crime(Crime.copHit, p.pos, seen: true);
    final shop = siteOf(SiteRole.workshop);
    final car = sim.addVehicle(VehicleKind.sedan, shop.door, 0);
    p
      ..vehicleId = car.id
      ..atHelm = true
      ..pos = shop.door;
    order(sim, const ShopOrder(ShopItem.newPlates));
    expect(sim.law.wanted, 0);
    expect(sim.shops.price(p, const ShopOrder(ShopItem.newPlates)), isNull, reason: 'nothing to hide');
  });

  test('the wanted level is saved', () {
    final sim = lawful();
    sim.law.crime(Crime.copHit, sim.spawnPoint, seen: true);
    final copy = Sim.fromJson(sim.toJson(), collision: sim.collision, world: world);
    expect(sim.toJson()['v'], Sim.saveVersion);
    expect((copy.law.wanted, copy.law.heat, copy.law.armed), (sim.law.wanted, sim.law.heat, true));
  });

  group('several players share one level', () {
    /// Two players [apart] metres from each other, free to roam as over the network.
    (Sim, PlayerState, PlayerState) two({double apart = 40}) {
      final sim = lawful()..leashed = false;
      final a = sim.players.first..money = 2000;
      final b = sim.join()!
        ..money = 2000
        ..pos = inView(sim, a.pos, apart);
      sim.events.clear();
      return (sim, a, b);
    }

    void step(Sim sim, double seconds, {PlayerIntent a = PlayerIntent.idle, PlayerIntent b = PlayerIntent.idle}) {
      for (var i = 0; i < (seconds * Balance.ticksPerSecond).round(); i++) {
        sim.step([a, b]);
      }
    }

    /// An officer beside the second player at [level].
    (Sim, PlayerState, PlayerState) secondCaught(int level) {
      final (sim, a, b) = two();
      sim.law.crime(Crime.carjack, a.pos, seen: true);
      sim.law
        ..wanted = level
        ..heat = Balance.wantedHeat[level - 1];
      sim.combat.spawnActor(ActorKind.cop, b.pos + const Vec2(1, 0), hp: Balance.copHp);
      step(sim, 1);
      expect(sim.law.arrest?.player, same(b));
      return (sim, a, b);
    }

    test('an officer goes for whoever is nearest, not for the first player', () {
      final (sim, _, b) = two();
      sim.law.crime(Crime.walkerKilled, sim.players.first.pos, seen: true);
      final cop = sim.combat.spawnActor(ActorKind.cop, inView(sim, b.pos, 8), hp: Balance.copHp);
      final before = (cop.pos - b.pos).length;
      step(sim, 0.5);
      expect((cop.pos - b.pos).length, lessThan(before));
      // Everybody hears of the level, whoever did it.
      expect(sim.events.of(0).map((e) => e.kind), contains(SimEventKind.wantedUp));
      expect(sim.events.of(1).map((e) => e.kind), contains(SimEventKind.wantedUp));
    });

    test('only the caught one is told and can answer; giving up clears the level for all', () {
      final (sim, a, b) = secondCaught(2);
      expect(sim.events.of(1).map((e) => e.kind), contains(SimEventKind.arrested));
      expect(sim.events.of(0).map((e) => e.kind), isNot(contains(SimEventKind.arrested)));
      final at = a.pos;
      step(sim, 1 / 60, a: const PlayerIntent(arrest: ArrestChoice.surrender));
      expect(sim.law.arrest, isNotNull, reason: "not the first player's to answer");
      step(sim, 1 / 60, b: const PlayerIntent(arrest: ArrestChoice.surrender));
      expect(sim.law.arrest, isNull);
      expect(sim.law.wanted, 0);
      expect((a.money, b.money), (2000, 2000 - Balance.arrestFine[1]));
      expect((a.pos - at).length, lessThan(1), reason: 'only the caught one goes to the station');
      final doors = world.sites.where((s) => s.role == SiteRole.police).map((s) => (s.door - b.pos).length);
      expect(doors.reduce(math.min), lessThan(12));
    });

    test('while one is held the police still goes after the other', () {
      final (sim, a, b) = secondCaught(2);
      final cop = sim.combat.spawnActor(ActorKind.cop, inView(sim, a.pos, 10), hp: Balance.copHp);
      final before = (cop.pos - a.pos).length;
      step(sim, 0.5);
      expect((cop.pos - a.pos).length, lessThan(before));
      expect(sim.law.arrest?.player, same(b));
    });

    test('no answer in time is giving up; leaving the game ends the arrest', () {
      final (sim, _, b) = secondCaught(1);
      step(sim, Balance.arrestAnswer + 0.1);
      expect(sim.law.arrest, isNull);
      expect(sim.law.wanted, 0);
      expect(b.money, 2000 - Balance.arrestFine[0]);
      final (other, _, _) = secondCaught(1);
      other.leave(1);
      other.step(const [PlayerIntent.idle]);
      expect(other.law.arrest, isNull);
    });

    test('the level drops only when nobody is seen', () {
      final (sim, a, b) = two();
      sim.law.crime(Crime.walkerKilled, a.pos, seen: true);
      final level = sim.law.wanted;
      // A car that stands and sees only the second player.
      b.pos = inView(sim, a.pos, 70);
      sim.addVehicle(VehicleKind.police, inView(sim, b.pos, 6), 0);
      a.pos = hidden(sim, a.pos, 38);
      sim.law.grace = 600;
      step(sim, Balance.loseTime[level - 1] + 2);
      expect(sim.law.wanted, greaterThanOrEqualTo(level));
    });
  });
}
