import 'dart:io';
import 'dart:typed_data';

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/modes/spy.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/traffic/pedestrians.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

final WorldData world = WorldData.parse(
  Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())),
);
final CollisionMap collision = CollisionMap.fromBarriers(world.barriers);

Sim game({int players = 2, String district = 'hanspaulka', int seed = 5}) {
  final sim = Sim(seed: seed, world: world, collision: collision, spawn: world.places['spawn']!);
  for (var i = 1; i < players; i++) {
    sim.join(limit: Balance.maxNetPlayers);
  }
  sim
    ..leashed = false
    ..startSpy(district);
  return sim;
}

void run(Sim sim, double seconds, [List<PlayerIntent>? its]) {
  for (var i = 0; i < seconds * Balance.ticksPerSecond; i++) {
    sim.step(its ?? [for (final _ in sim.players) PlayerIntent.idle]);
  }
}

/// Puts player [a] right behind player [b], both off their disguise.
void behind(Sim sim, int a, int b, {bool front = false}) {
  sim
    ..dropGuise(sim.players[a])
    ..dropGuise(sim.players[b]);
  sim.pedestrians.walkers.clear();
  sim.players[b].heading = 0;
  sim.players[a]
    ..pos = sim.players[b].pos + Vec2(0, front ? -1 : 1)
    ..heading = front ? 3.14159 : 0;
}

void main() {
  test('players start apart as walkers in the chosen district', () {
    for (final district in Balance.spyDistricts) {
      final sim = game(players: 8, district: district);
      final spy = sim.spy!;
      final at = sim.influence.map.at(spy.centre.x, spy.centre.y);
      expect(sim.influence.map.districts[at].id, district);
      run(sim, 1);
      expect(sim.pedestrians.led, hasLength(8), reason: district);
      expect(sim.pedestrians.walkers.length, greaterThan(100), reason: district);
      for (final p in sim.players) {
        expect(p.guise, isNotNull);
        expect((p.pos - spy.centre).length, lessThan(spy.radius));
      }
    }
  });

  test(
    'an unknown district still gives an area',
    () => expect(game(district: 'nowhere').spy!.centre, isNot(Vec2.zero)),
  );

  test('blended in, a player goes like the walkers do and never stops for themselves', () {
    final sim = game();
    final p = sim.players[0];
    var walked = 0.0, fastest = 0.0;
    for (var i = 0; i < 60 * 60; i++) {
      final from = p.pos;
      run(sim, 1 / 60);
      final d = (p.pos - from).length;
      walked += d;
      if (d > fastest) fastest = d;
    }
    expect(walked, greaterThan(35));
    expect(fastest * 60, lessThan(Balance.pedSpeedMax + 1.3));
    expect((p.pos - sim.spy!.centre).length, lessThan(sim.spy!.radius + 25));
  });

  test('a dense crowd does not get stuck', () {
    for (final (seed, district) in [(5, 'hanspaulka'), (6, 'baba'), (7, 'sarka'), (8, 'dejvice')]) {
      final sim = game(seed: seed, district: district, players: 8);
      run(sim, 20);
      final from = {for (final w in sim.pedestrians.walkers) w: w.pos};
      run(sim, 15);
      final moved = [for (final MapEntry(key: w, value: p) in from.entries) (w.pos - p).length]..sort();
      expect(moved[moved.length ~/ 2], greaterThan(5), reason: district);
    }
  });

  test('the stick takes over only after it was let go', () {
    final sim = game();
    final p = sim.players[0];
    const east = PlayerIntent(move: Vec2(1, 0));
    run(sim, 0.2, [east, PlayerIntent.idle]);
    expect(p.guise, isNotNull);
    run(sim, 0.1);
    run(sim, 0.1, [east, PlayerIntent.idle]);
    expect(p.guise, isNull);
    expect(sim.pedestrians.led, hasLength(1));
    // And the button blends in again.
    run(sim, 0.1);
    run(sim, 0.1, [const PlayerIntent(interact: true), PlayerIntent.idle]);
    expect(p.guise, isNotNull);
    expect(p.guise!.mode, isIn([WalkerMode.route, WalkerMode.walk]));
  });

  test('from behind it takes one blow and two points; a body stays and the victim is somebody else', () {
    final sim = game();
    run(sim, 0.1);
    behind(sim, 0, 1);
    final spy = sim.spy!, was = spy.agents[1].look, at = sim.players[1].pos;
    sim.events.clear();
    run(sim, 0.1, [const PlayerIntent(fire: true), PlayerIntent.idle]);
    expect([for (final a in spy.agents) a.score], [Balance.spySilent, 0]);
    final kill = sim.events.singleWhere((e) => e.kind == SimEventKind.spyKill);
    expect((kill.player, kill.other, kill.amount), (0, 1, Balance.spySilent));
    expect(sim.pedestrians.walkers.where((w) => w.dead && w.id == was), hasLength(1));
    expect(spy.agents[1].look, isNot(was));
    expect((sim.players[1].pos - at).length, greaterThan(20));
    expect(sim.players[1].hp, Balance.playerMaxHp);
    expect(sim.players[1].guise, isNotNull);
  });

  test('from the front it takes a fight and one point, and throws the victim out of the crowd', () {
    final sim = game();
    run(sim, 0.1);
    behind(sim, 0, 1, front: true);
    final victim = sim.players[1];
    run(sim, 0.05, [const PlayerIntent(fire: true), PlayerIntent.idle]);
    expect(victim.hp, lessThan(Balance.playerMaxHp));
    expect(sim.spy!.agents[0].score, 0);
    victim.hp = 1;
    behind(sim, 0, 1, front: true);
    run(sim, 1, [const PlayerIntent(fire: true), PlayerIntent.idle]);
    expect(sim.spy!.agents[0].score, Balance.spyLoud);
  });

  test('the pistol hits players and holds few rounds', () {
    final sim = game();
    run(sim, 0.1);
    behind(sim, 0, 1);
    sim.players[0].pos = sim.players[1].pos + const Vec2(0, 4);
    sim.players[1].hp = 10;
    run(sim, 1, [const PlayerIntent(fire: true, weaponSlot: 1, aimDir: Vec2(0, -1)), PlayerIntent.idle]);
    expect(sim.spy!.agents[0].score, Balance.spyLoud);
    expect(sim.players[0].roundsOf(sim.players[0].weapon).$2, 0);
    expect(sim.players[0].loaded.values.single, lessThan(Balance.spyRounds));
    // Other weapons are out of reach.
    run(sim, 0.1, [const PlayerIntent(weaponSlot: 4), PlayerIntent.idle]);
    expect(sim.players[0].weaponSlot, 1);
  });

  test('a walker killed costs a point and shows the player for a while', () {
    final sim = game();
    run(sim, 0.1);
    behind(sim, 0, 1);
    sim.players[1].pos = sim.players[1].pos + const Vec2(40, 0);
    final p = sim.players[0];
    final w = sim.pedestrians.add(0, 1)
      ..pos = p.pos + const Vec2(0, -1)
      ..heading = 0;
    sim.combat.step([const PlayerIntent(fire: true), PlayerIntent.idle]);
    expect(w.dead, isTrue);
    expect(sim.spy!.agents[0].score, -Balance.spyWrong);
    expect(sim.spy!.shown(0), isTrue);
    expect(sim.law.wanted, 0);
    run(sim, Balance.spyReveal + 0.1);
    expect(sim.spy!.shown(0), isFalse);
  });

  test('out of the area everybody sees the player', () {
    final sim = game();
    sim.dropGuise(sim.players[0]);
    sim.players[0].pos = nearestFree(collision, sim.spy!.centre + Vec2(sim.spy!.radius + 30, 0), 0.5);
    run(sim, Balance.spyOutside - 1);
    expect(sim.spy!.shown(0), isFalse);
    run(sim, 1.2);
    expect(sim.spy!.shown(0), isTrue);
  });

  test('a round ends, the best one wins it, and the next begins elsewhere from zero', () {
    final sim = game();
    final spy = sim.spy!;
    spy.agents[1].score = 3;
    spy.left = 0.05;
    run(sim, 0.1);
    expect(spy.paused, isTrue);
    expect([for (final a in spy.agents) a.wins], [0, 1]);
    // Nobody acts in the break.
    final its = [const PlayerIntent(fire: true, move: Vec2(1, 0)), PlayerIntent.idle];
    run(sim, 1, its);
    expect(sim.players[0].guise, isNotNull);
    run(sim, Balance.spyBreak);
    expect((spy.round, spy.paused, spy.agents[1].score, spy.agents[1].wins), (2, false, 0, 1));
  });

  test('cars, police, jobs and gangs rest', () {
    final sim = game();
    run(sim, 0.1);
    sim.dropGuise(sim.players[0]);
    final car = sim.addVehicle(VehicleKind.compact, sim.players[0].pos + const Vec2(1.5, 0), 0);
    run(sim, 0.1, [const PlayerIntent(vehicle: true), PlayerIntent.idle]);
    expect(sim.players[0].vehicleId, isNull);
    sim.removeVehicle(car.id);
    run(sim, 20);
    expect(sim.combat.actors, isEmpty);
    expect(sim.combat.activePickups, isEmpty);
  });

  test('a player leaving takes their walker and score along', () {
    final sim = game(players: 3);
    run(sim, 0.1);
    sim.spy!.agents[2].score = 7;
    sim.leave(1);
    run(sim, 1);
    expect(sim.pedestrians.led, hasLength(2));
    expect([for (final a in sim.spy!.agents) a.score], [0, 7]);
  });

  test('two worlds with the same input stay the same through fights and a new round', () {
    List<int> play() {
      final sim = game(players: 4, seed: 11);
      sim.spy!.left = 40;
      final out = <int>[];
      for (var t = 0; t < 60 * 70; t++) {
        PlayerIntent of(int i) {
          final k = (t ~/ 40 + i * 7) % 16;
          final d = const [Vec2(1, 0), Vec2(0, 1), Vec2(-1, 0), Vec2(0, -1)][k % 4];
          return PlayerIntent(
            move: k < 9 ? d : Vec2.zero,
            fire: k == 5 || k == 8,
            interact: k == 9,
            nextWeapon: k == 3,
            sprint: k.isEven,
          );
        }

        sim.step([for (var i = 0; i < 4; i++) of(i)]);
        if (t % 60 == 0) out.add(sim.fingerprint());
      }
      expect(sim.spy!.round, 2);
      return out;
    }

    expect(play(), play());
  });

  test('over the network a player may leave in the middle', () {
    final sim = Sim(seed: 3, world: world, collision: collision, spawn: world.places['spawn']!);
    final net = Lockstep(sim: sim, slots: [0, 1], me: 0, delay: 3, send: (_) {}, sendHash: (_, _) {});
    sim.startSpy('dejvice');
    net.playerLeft(1, 0);
    for (var i = 0; i < 30; i++) {
      net.step(PlayerIntent.idle);
    }
    expect(sim.spy!.agents, hasLength(1));
    expect(sim.players, hasLength(1));
  });

  test('the ordinary game has no such mode', () {
    final Spy? none = Sim(seed: 1).spy;
    expect(none, isNull);
  });
}
