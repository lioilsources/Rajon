import 'dart:math' as math;

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

import 'traffic/city_test.dart' show citySim;

void run(Sim sim, double seconds) {
  for (var i = 0; i < (seconds * Balance.ticksPerSecond).round(); i++) {
    sim.step(const [PlayerIntent.idle]);
  }
}

/// Sets the clock to [hour] of the first day.
void at(Sim sim, double hour) => sim.clock = hour / 24 * Balance.dayLength;

void main() {
  test('a new game starts at 18:00 and the clock runs a day in dayLength seconds', () {
    final sim = Sim(populate: false);
    expect(sim.hour, closeTo(Balance.newGameHour, 1e-9));
    run(sim, Balance.dayLength / 24);
    expect(sim.hour, closeTo(Balance.newGameHour + 1, 1e-6));
    at(sim, 23.5);
    run(sim, Balance.dayLength / 24);
    expect(sim.hour, closeTo(0.5, 1e-6));
  });

  test('darkness: day at noon, dusk in the evening, night at midnight, dawn in between', () {
    expect(Sim.darknessAt(12), 0);
    expect(Sim.darknessAt(19), 0.5);
    expect(Sim.darknessAt(0), 1);
    expect(Sim.darknessAt(23.9), 1);
    expect(Sim.darknessAt(6), 0.5);
    expect(Sim.darknessAt(7), closeTo(0.25, 1e-9));
  });

  test('off: endless dusk, nothing changes at night', () {
    final sim = Sim(populate: false)..dayNight = false;
    at(sim, 2);
    expect(sim.darkness, Balance.duskDarkness);
    expect(sim.night, 0);
    expect(sim.sightScale, 1);
    expect(sim.trafficScale, 1);
  });

  test('deep night shortens sight and thins traffic and walkers', () {
    final sim = Sim(populate: false);
    at(sim, 1);
    expect(sim.night, 1);
    expect(sim.sightScale, closeTo(Balance.nightSight, 1e-9));
    expect(sim.trafficScale, closeTo(Balance.nightTraffic, 1e-9));
    expect(sim.walkerScale, closeTo(Balance.nightWalkers, 1e-9));
    at(sim, 12);
    expect(sim.night, 0);
    expect(sim.sightScale, 1);
  });

  test('a hostile who sees the player by day does not at night', () {
    // By day the hostile walks up and shoots; at night it strolls about, the player unseen.
    double longer(double hour) {
      final sim = Sim(populate: false);
      at(sim, hour);
      final d = Balance.hostileSight * (1 + Balance.nightSight) / 2;
      final foe = Actor(999, ActorKind.hostile, Vec2(0, -d), Balance.hostileHp, WeaponKind.smg)..heading = math.pi;
      sim.combat.actors.add(foe);
      run(sim, 4);
      return (foe.pos - sim.players.first.pos).length;
    }

    expect(longer(12), lessThan(longer(1)));
  });

  test('fewer cars and walkers in the bubble at night', () {
    final sim = citySim('spawn');
    at(sim, 12);
    final day = (sim.traffic.target(sim), sim.pedestrians.target(sim));
    at(sim, 1);
    final night = (sim.traffic.target(sim), sim.pedestrians.target(sim));
    expect(night.$1, lessThan(day.$1 * 0.6));
    expect(night.$2, lessThan(day.$2 * 0.5));
  });

  test('the clock is saved; a save without it starts at the new-game hour', () {
    final sim = Sim(populate: false);
    at(sim, 3.25);
    final json = sim.toJson();
    expect(Sim.fromJson(json).hour, closeTo(3.25, 1e-9));
    final old = Map<String, Object?>.of(json)..remove('clock');
    expect(Sim.fromJson(old).hour, closeTo(Balance.newGameHour, 1e-9));
  });

  test('day and night stay deterministic', () {
    int once() {
      final sim = citySim('spawn');
      at(sim, 20);
      run(sim, 20);
      return sim.fingerprint();
    }

    expect(once(), once());
  });
}
