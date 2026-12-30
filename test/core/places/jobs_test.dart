import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/jobs.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';

import '../map/map_assets_test.dart' show loadWorld;
import '../map/route_planner.dart';

final WorldData world = loadWorld();
final CollisionMap map = CollisionMap.fromBarriers(world.barriers);

int dispatchIndex() => world.sites.indexWhere((s) => s.role == SiteRole.dispatch);

/// A sim with the player in a taxi at the first dispatch, no traffic.
(Sim, VehicleState) atDispatch() {
  final site = world.sites[dispatchIndex()];
  final sim = Sim(world: world, collision: map, populate: false, spawn: site.door);
  // Parked cars are not in the route planner's grid; keep the streets clear.
  sim.vehicles.removeWhere((v) => !v.spec.boat);
  final car = sim.addVehicle(VehicleKind.taxi, site.door, 0);
  sim.players.first
    ..vehicleId = car.id
    ..atHelm = true;
  return (sim, car);
}

/// Drives [car] by road to [to] with plain throttle and steering, then stops.
void driveTo(Sim sim, VehicleState car, Vec2 to) {
  final surface = world.surface;
  bool road(Vec2 q) => surface.has(q.x, q.y, Surface.road) && map.isFree(q, 1.2);
  final path = planGrid(car.pos, to, 1, road, maxExpanded: 6000000);
  expect(path, isNotNull, reason: 'no road from ${car.pos} to $to');
  var i = 0;
  for (var t = 0; t < 60 * 400; t++) {
    while (i < path!.length - 1 && (path[i] - car.pos).length < 6) {
      i++;
    }
    final left = (to - car.pos).length;
    if (left < 5) break;
    final d = path[i] - car.pos;
    final (th, st) = stickDrive(car, d * (1 / d.length));
    final bend = wrapAngle(Sim.headingOf(d) - car.heading).abs();
    final limit = left < 25 ? 4.0 : (bend > 0.4 ? 6.0 : 12.0);
    sim.step([PlayerIntent(throttle: car.speed > limit ? 0.0 : th, steer: st)]);
  }
  // Brake to a stop.
  for (var t = 0; t < 600 && car.speed.abs() > 0.2; t++) {
    sim.step([PlayerIntent(throttle: car.speed > 0 ? -1 : 1, steer: 0)]);
  }
}

JobOffer take(Sim sim, JobKind kind) {
  final offers = sim.jobs.offers(dispatchIndex());
  final i = offers.indexWhere((o) => o.kind == kind);
  expect(i, isNot(-1), reason: 'no $kind offered');
  sim.step([PlayerIntent(job: JobCommand.take(i))]);
  expect(sim.jobs.active?.offer.kind, kind);
  return offers[i];
}

/// A dispatch's offers, regenerated until one is of [kind] (as after finished jobs).
void offerUntil(Sim sim, JobKind kind) {
  final d = dispatchIndex();
  for (var g = 0; g < 50; g++) {
    if (sim.jobs.offers(d).any((o) => o.kind == kind)) return;
    sim.jobs.generation[d] = g + 1;
  }
}

void main() {
  test('every dispatch offers three jobs fixed by the seed, in the distance band', () {
    final (sim, _) = atDispatch();
    final (other, _) = atDispatch();
    for (final (i, s) in world.sites.indexed) {
      if (s.role != SiteRole.dispatch) continue;
      final all = sim.jobs.offers(i);
      // The fourth, "drive the gang out", lies in the gang's district (M9c).
      final clear = all.where((o) => o.kind == JobKind.clear).toList();
      expect(clear, hasLength(1));
      expect(sim.influence.at(clear.single.a), sim.gang.hqDistrict);
      final offers = all.where((o) => o.kind != JobKind.clear).toList();
      expect(offers, hasLength(Balance.jobOffers));
      expect([for (final o in all) o.a], [for (final o in other.jobs.offers(i)) o.a]);
      for (final o in offers) {
        expect((o.a - s.door).length, inInclusiveRange(Balance.jobNear, Balance.jobFar));
        expect(o.reward, greaterThan(0));
      }
    }
  });

  test('a taxi job: pick the fare up and drive them there', () {
    final (sim, car) = atDispatch();
    offerUntil(sim, JobKind.taxi);
    final p = sim.players.first;
    final offer = take(sim, JobKind.taxi);
    final money = p.money;
    driveTo(sim, car, offer.a);
    for (var t = 0; t < 30; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(sim.jobs.active?.stage, 1, reason: 'fare not in');
    driveTo(sim, car, offer.b);
    for (var t = 0; t < 30; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(sim.jobs.active, isNull);
    expect(p.money, money + offer.reward);
    expect(sim.combat.actors.where((a) => a.kind == ActorKind.fare), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a delivery: collect the parcel and drop it off', () {
    final (sim, car) = atDispatch();
    offerUntil(sim, JobKind.deliver);
    final p = sim.players.first;
    final offer = take(sim, JobKind.deliver);
    final money = p.money;
    driveTo(sim, car, offer.a);
    sim.step([PlayerIntent.idle]);
    expect(sim.jobs.active?.stage, 1);
    driveTo(sim, car, offer.b);
    sim.step([PlayerIntent.idle]);
    expect(sim.jobs.active, isNull);
    expect(p.money, money + offer.reward);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a hit pays once the target is down; cancelling drops a job', () {
    final (sim, _) = atDispatch();
    offerUntil(sim, JobKind.hit);
    final p = sim.players.first;
    final offer = take(sim, JobKind.hit);
    final target = sim.combat.actors.firstWhere((a) => a.kind == ActorKind.hostile);
    expect(target.hp, Balance.jobHitHp);
    target.dead = true;
    final money = p.money;
    final district = sim.influence.at(p.pos);
    final before = sim.influence.values[district];
    sim.step([PlayerIntent.idle]);
    expect(p.money, money + offer.reward);
    // A job done raises the player's influence where it ends (M9a).
    expect(sim.influence.values[district], closeTo(before + Balance.influenceJob, 0.01));
    sim.jobs.generation.clear();
    offerUntil(sim, JobKind.protect);
    take(sim, JobKind.protect);
    sim.step([const PlayerIntent(job: JobCommand.cancel())]);
    expect(sim.jobs.active, isNull);
    expect(sim.combat.actors.where((a) => a.kind == ActorKind.vip), isEmpty);
  });

  test('a bomb: hold Act to plant, run, get paid only from a safe distance', () {
    final (sim, car) = atDispatch();
    offerUntil(sim, JobKind.bomb);
    final p = sim.players.first;
    final offer = take(sim, JobKind.bomb);
    p
      ..vehicleId = null
      ..pos = offer.a;
    car.pos = offer.a + const Vec2(0, 40);
    for (var t = 0; t < (Balance.jobPlantTime * 60).ceil() + 2; t++) {
      sim.step([const PlayerIntent(interact: true)]);
    }
    expect(sim.jobs.active?.stage, 1);
    p.pos = offer.a + const Vec2(30, 0);
    final money = p.money;
    for (var t = 0; t < (Balance.jobFuse * 60).ceil() + 2; t++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(sim.jobs.active, isNull);
    expect(p.money, money + offer.reward);
  });

  test('the players share a job: another one finishes it and everybody is paid', () {
    final (sim, car) = atDispatch();
    sim.leashed = false;
    offerUntil(sim, JobKind.deliver);
    final a = sim.players.first;
    final offer = take(sim, JobKind.deliver);
    final b = sim.join()!;
    final money = (a.money, b.money);
    sim.events.clear();
    b.pos = offer.a;
    sim.step(const [PlayerIntent.idle, PlayerIntent.idle]);
    expect(sim.jobs.active?.stage, 1);
    b.pos = offer.b;
    sim.step(const [PlayerIntent.idle, PlayerIntent.idle]);
    expect(sim.jobs.active, isNull);
    expect(a.vehicleId, car.id, reason: 'the first player never moved');
    expect((a.money, b.money), (money.$1 + offer.reward, money.$2 + offer.reward));
    expect((a.reputation, b.reputation), (Balance.repJob, Balance.repJob));
    for (final i in [0, 1]) {
      expect(sim.events.of(i).map((e) => e.kind), contains(SimEventKind.jobDone));
    }
  });

  test('the second player plants the bomb, and it counts when one of them got away', () {
    final (sim, _) = atDispatch();
    sim.leashed = false;
    offerUntil(sim, JobKind.bomb);
    final offer = take(sim, JobKind.bomb);
    final b = sim.join()!..pos = offer.a;
    for (var t = 0; t < (Balance.jobPlantTime * 60).ceil() + 2; t++) {
      sim.step(const [PlayerIntent.idle, PlayerIntent(interact: true)]);
    }
    expect(sim.jobs.active?.stage, 1);
    final money = b.money;
    b.pos = offer.a + const Vec2(30, 0);
    for (var t = 0; t < (Balance.jobFuse * 60).ceil() + 2; t++) {
      sim.step(const [PlayerIntent.idle, PlayerIntent.idle]);
    }
    expect(sim.jobs.active, isNull);
    expect(b.money, money + offer.reward);
  });
}
