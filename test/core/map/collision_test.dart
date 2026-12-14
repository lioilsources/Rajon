import 'dart:typed_data';

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/rng.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

Barrier line(List<double> pts, [int kind = BarrierKind.wall]) => Barrier(kind, Float64List.fromList(pts));

/// A 10 × 10 m house with its south-west corner at the origin.
final house = line([0, 0, 10, 0, 10, 10, 0, 10, 0, 0], BarrierKind.building);

void main() {
  test('walking into a wall stops at the wall', () {
    final map = CollisionMap.fromBarriers([line([5, -50, 5, 50])]);
    final sim = Sim(collision: map, spawn: const Vec2(0, 0));
    for (var i = 0; i < 120; i++) {
      sim.step(const [PlayerIntent(move: Vec2(1, 0))]);
    }
    expect(sim.players.first.pos.x, closeTo(5 - Balance.personRadius, 1e-3));
  });

  test('walking diagonally slides along the wall', () {
    final map = CollisionMap.fromBarriers([line([5, -50, 5, 50])]);
    final sim = Sim(collision: map, spawn: const Vec2(0, 0));
    for (var i = 0; i < 120; i++) {
      sim.step(const [PlayerIntent(move: Vec2(0.7071, -0.7071))]);
    }
    final p = sim.players.first.pos;
    expect(p.x, closeTo(5 - Balance.personRadius, 1e-3));
    expect(p.y, lessThan(-7));
  });

  test('random walks around a house never end up inside it', () {
    final map = CollisionMap.fromBarriers([house, line([-20, -20, 30, -20, 30, 30, -20, 30, -20, -20])]);
    final rng = Rng(5);
    final sim = Sim(collision: map, spawn: const Vec2(-5, -5));
    var move = Vec2.zero;
    for (var i = 0; i < 60 * 120; i++) {
      if (i % 20 == 0) move = Vec2(rng.nextDouble() * 2 - 1, rng.nextDouble() * 2 - 1);
      sim.step([PlayerIntent(move: move)]);
      final p = sim.players.first.pos;
      final inside = p.x > 0 && p.x < 10 && p.y > 0 && p.y < 10;
      expect(inside, isFalse, reason: 'tick $i at $p');
      expect(map.isFree(p, Balance.personRadius * 0.95), isTrue, reason: 'tick $i at $p');
      expect(p.x > -20 && p.x < 30 && p.y > -20 && p.y < 30, isTrue);
    }
  });

  test('a person fits through a 1 m gate but not a 0.8 m gap', () {
    CollisionMap fenceWithGap(double gap) =>
        CollisionMap.fromBarriers([line([-20, 0, 0, 0]), line([gap, 0, 20, 0])]);
    bool passes(double gap) {
      final sim = Sim(collision: fenceWithGap(gap), spawn: Vec2(gap / 2, 3));
      for (var i = 0; i < 180; i++) {
        sim.step(const [PlayerIntent(move: Vec2(0, -1))]);
      }
      return sim.players.first.pos.y < -1;
    }

    expect(passes(1.0), isTrue);
    expect(passes(0.8), isFalse);
  });

  test('nearestFree moves a point out of a wall', () {
    final map = CollisionMap.fromBarriers([house]);
    final p = nearestFree(map, const Vec2(0, 5), Balance.personRadius);
    expect(map.isFree(p, Balance.personRadius), isTrue);
    expect((p - const Vec2(0, 5)).length, lessThan(1));
  });
}
