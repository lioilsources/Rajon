import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

/// Movement and fists (plan Z2a).
Sim bare() => Sim(populate: false);

void run(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
  final n = (seconds / Balance.tickDt).round();
  for (var i = 0; i < n; i++) {
    sim.step([intent]);
  }
}

void fists(Sim sim) => sim.players.first.weaponSlot = weaponSlots.indexOf(WeaponKind.fists);

/// A hostile [d] m north of the player, facing [heading] (0 = north, away from the player).
Actor hostileAhead(Sim sim, {double d = 1, double heading = 0, bool alert = true}) =>
    sim.combat.spawnActor(ActorKind.hostile, Vec2(0, -d))
      ..heading = heading
      ..alert = alert ? Balance.alertTime : 0;

const punch = PlayerIntent(fire: true, aimDir: Vec2(0, -1));

void main() {
  test('full pace after 0.12 s, standing after 0.08 s', () {
    final sim = bare();
    final p = sim.players.first;
    run(sim, 0.05, const PlayerIntent(move: Vec2(0, -1)));
    expect(p.vel.length, lessThan(Balance.walkSpeed * 0.6), reason: 'still building up');
    run(sim, Balance.walkAccelTime - 0.05 + 0.02, const PlayerIntent(move: Vec2(0, -1)));
    expect(p.vel.length, closeTo(Balance.walkSpeed, 1e-9));
    run(sim, Balance.walkStopTime + 0.02);
    expect(p.vel.length, 0);
  });

  test('a sprint is faster, runs dry and then waits for breath', () {
    final sim = bare();
    final p = sim.players.first;
    const go = PlayerIntent(move: Vec2(1, 0), sprint: true);
    run(sim, 0.5, go);
    expect(p.vel.length, closeTo(Balance.walkSpeed * Balance.sprintFactor, 1e-9));
    run(sim, Balance.sprintTime, go);
    expect(p.tired, isTrue);
    run(sim, 0.3, go);
    expect(p.vel.length, closeTo(Balance.walkSpeed, 1e-9), reason: 'out of breath');
    run(sim, Balance.sprintRestart / Balance.sprintRecover + 0.1, const PlayerIntent(move: Vec2(1, 0)));
    run(sim, 0.3, go);
    expect(p.sprinting, isTrue);
  });

  test('a roll covers 4 m, nothing hits early in it, then a pause', () {
    final sim = bare();
    final p = sim.players.first;
    sim.step([const PlayerIntent(move: Vec2(1, 0), jump: true)]);
    expect(p.rolling, isTrue);
    expect(p.untouchable, isTrue);
    sim.combat.hurtPlayer(p, 50);
    sim.combat.blast(p.pos, 4, 80);
    expect(p.hp, Balance.playerMaxHp, reason: 'untouchable at the start of a roll');
    run(sim, Balance.rollTime);
    expect(p.rolling, isFalse);
    expect(p.pos.x, closeTo(Balance.rollDistance, 0.15));
    sim.step([const PlayerIntent(jump: true)]);
    expect(p.rolling, isFalse, reason: 'the pause after a roll');
    run(sim, Balance.rollPause);
    sim.step([const PlayerIntent(jump: true)]);
    expect(p.rolling, isTrue);
  });

  test('by a fence the same button jumps over it', () {
    final map = CollisionMap.fromBarriers([
      Barrier(BarrierKind.fence, Float64List.fromList([-5, -1.5, 5, -1.5])),
    ]);
    final sim = Sim(collision: map);
    sim.step([const PlayerIntent(move: Vec2(0, -1), jump: true)]);
    expect(sim.players.first.jumping, isTrue);
    expect(sim.players.first.rolling, isFalse);
  });

  test('left, right, kick: 12, 12, 22, and the kick knocks down', () {
    final sim = bare();
    fists(sim);
    final a = hostileAhead(sim, heading: math.pi);
    final dealt = <double>[];
    var hp = a.hp;
    var downed = false;
    for (var i = 0; i < 60 && dealt.length < 3; i++) {
      sim.step([punch]);
      if (a.hp < hp) {
        dealt.add(hp - a.hp);
        hp = a.hp;
        downed = a.down;
      }
    }
    expect(dealt, [12, 12, 22]);
    expect(downed, isTrue);
    expect(a.stunLeft, greaterThan(Balance.stunTime));
    expect(sim.players.first.ammo.values.every((n) => n > 0), isTrue);
  });

  test('a stunned hostile slides back and does not fight', () {
    final sim = bare();
    fists(sim);
    final a = hostileAhead(sim, heading: math.pi);
    sim.step([punch]);
    expect(a.stunned, isTrue);
    final y = a.pos.y;
    final shots = sim.combat.shots.length;
    run(sim, Balance.stunTime * 0.8);
    expect(a.pos.y, lessThan(y), reason: 'thrown back');
    expect(sim.combat.shots.length, shots);
    expect(sim.players.first.hp, Balance.playerMaxHp);
  });

  test('a blow from behind on an unaware hostile is a silent takedown', () {
    final sim = bare();
    fists(sim);
    final a = hostileAhead(sim, alert: false);
    final w = sim.pedestrians.addRunner(const Vec2(30, 0), const Vec2(30, 0), sim.collision)..timer = 0;
    sim.step([punch]);
    expect(a.dead, isTrue);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.takedown));
    expect(sim.law.wanted, 0);
    expect(w.fleeFrom, const Vec2(30, 0), reason: 'nobody alarmed');
  });

  test('facing the player, one blow does not drop it', () {
    final sim = bare();
    fists(sim);
    final a = hostileAhead(sim, heading: math.pi, alert: false);
    sim.step([punch]);
    expect(a.dead, isFalse);
    expect(a.hp, Balance.hostileHp - Balance.comboDamage[0]);
  });

  test('with a gun in hand a foe up close gets the butt, no ammunition spent', () {
    final sim = bare();
    final p = sim.players.first;
    expect(p.weapon, WeaponKind.pistol);
    final a = hostileAhead(sim, heading: math.pi);
    final ammo = p.ammo[WeaponKind.pistol];
    sim.step([punch]);
    expect(a.hp, Balance.hostileHp - Balance.buttDamage);
    expect(p.ammo[WeaponKind.pistol], ammo);
    expect(p.strike, Strike.butt);
  });

  test('a hostile in reach fights with fists and stuns the player', () {
    final sim = bare();
    final p = sim.players.first;
    hostileAhead(sim, d: 1.2, heading: math.pi);
    run(sim, 0.5);
    expect(p.hp, lessThan(Balance.playerMaxHp));
    expect(sim.combat.shots, isEmpty, reason: 'fists, not the gun');
  });

  test('an unaware hostile does not see the player behind it', () {
    final sim = bare();
    final a = hostileAhead(sim, d: 8, alert: false);
    run(sim, 1);
    expect(a.alert, 0);
    expect(sim.combat.shots, isEmpty);
    a.heading = math.pi;
    run(sim, 1);
    expect(a.alert, greaterThan(0));
  });

  test('a blast throws people back', () {
    final sim = bare();
    final a = sim.combat.spawnActor(ActorKind.hostile, const Vec2(3, 0), hp: 1000);
    sim.combat.blast(Vec2.zero, 6, 10);
    expect(a.stunned, isTrue);
    run(sim, 0.3);
    expect(a.pos.x, greaterThan(3.2));
  });

  test('walking into a walker shoves them aside', () {
    final sim = bare();
    // It runs towards the player, from something far north.
    final w = sim.pedestrians.addRunner(const Vec2(0, -3), const Vec2(0, -40), sim.collision);
    run(sim, 0.4, const PlayerIntent(move: Vec2(0, -1)));
    expect(w.fleeFrom.y, greaterThan(-3), reason: 'it now runs from the player');
  });

  test('rolls and blows are deterministic', () {
    int play() {
      final sim = bare();
      fists(sim);
      hostileAhead(sim, d: 3, heading: math.pi);
      for (var i = 0; i < 240; i++) {
        final t = i % 60;
        sim.step([
          PlayerIntent(move: const Vec2(0.3, -1), jump: t == 5, fire: t > 20 && t < 50, aimDir: const Vec2(0, -1)),
        ]);
      }
      return sim.fingerprint();
    }

    expect(play(), play());
  });

  test('a save from before the fists keeps the same weapon', () {
    final sim = bare();
    sim.players.first.weaponSlot = weaponSlots.indexOf(WeaponKind.smg);
    final json = sim.toJson();
    final old = Map<String, Object?>.of(json)
      ..['v'] = 7
      ..['players'] = [
        {...(json['players']! as List).first as Map<String, Object?>, 'slot': handWeapons.indexOf(WeaponKind.smg)},
      ];
    expect(Sim.fromJson(old).players.first.weapon, WeaponKind.smg);
    expect(Sim.fromJson(json).players.first.weapon, WeaponKind.smg);
  });
}
