import 'dart:math' as math;

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

/// 60 s of scripted input, the same for every run.
PlayerIntent scripted(int tick) {
  final t = tick * Balance.tickDt;
  if ((tick ~/ 90).isEven) return PlayerIntent(move: Vec2(math.cos(t), math.sin(t * 0.7)));
  return PlayerIntent.idle;
}

int run(int seed) {
  final sim = Sim(seed: seed);
  for (var i = 0; i < Balance.ticksPerSecond * 60; i++) {
    sim.step([scripted(i)]);
  }
  return sim.fingerprint();
}

void main() {
  test('same seed and intents give the same fingerprint', () {
    expect(run(7), run(7));
  });

  test('different seeds give different fingerprints', () {
    expect(run(7), isNot(run(8)));
  });

  test('empty simulation is deterministic and advances time', () {
    final a = Sim(seed: 1);
    final b = Sim(seed: 1);
    for (var i = 0; i < 600; i++) {
      a.step(const [PlayerIntent.idle]);
      b.step(const [PlayerIntent.idle]);
    }
    expect(a.fingerprint(), b.fingerprint());
    expect(a.time, closeTo(10, 1e-9));
    expect(a.players.first.pos, Vec2.zero);
  });

  test('save round trip keeps the fingerprint and continues identically', () {
    final a = Sim(seed: 3);
    for (var i = 0; i < 300; i++) {
      a.step([scripted(i)]);
    }
    final b = Sim.fromJson(a.toJson());
    expect(b.fingerprint(), a.fingerprint());
    for (var i = 300; i < 600; i++) {
      a.step([scripted(i)]);
      b.step([scripted(i)]);
    }
    expect(b.fingerprint(), a.fingerprint());
  });

  test('walking one second covers walkSpeed metres, less the build-up', () {
    final sim = Sim();
    for (var i = 0; i < Balance.ticksPerSecond; i++) {
      sim.step(const [PlayerIntent(move: Vec2(1, 0))]);
    }
    // Full pace comes after walkAccelTime: on average half of it is lost (plan Z2a).
    expect(sim.players.first.pos.x, closeTo(Balance.walkSpeed * (1 - Balance.walkAccelTime / 2), 0.06));
    expect(sim.players.first.heading, closeTo(math.pi / 2, 1e-9));
  });
}
