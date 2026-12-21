import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

import '../map/map_assets_test.dart' show loadWorld;

void main() {
  // Regression (M6 soak): drivers who ran from gunfire left their cars for
  // good while the traffic sent new ones, so the vehicle list kept growing.
  test('shooting while walking around does not pile up abandoned cars', () {
    final world = loadWorld();
    final map = CollisionMap.fromBarriers(world.barriers);
    final sim = Sim(world: world, collision: map, spawn: world.places['spawn'] ?? Vec2.zero);
    final p = sim.players.first;
    const dirs = [Vec2(1, 0), Vec2(0, 1), Vec2(-1, 0), Vec2(0, -1)];
    final counts = <int>[];
    for (var m = 0; m < 4; m++) {
      for (var i = 0; i < 3600; i++) {
        final second = m * 60 + i ~/ 60;
        final fire = i % 60 < 2 && second % 3 == 0;
        sim.step([PlayerIntent(move: dirs[(second ~/ 15) % 4], fire: fire, aimPoint: p.pos + const Vec2(8, 0))]);
        p.ammo.updateAll((_, n) => n < 5 ? 50 : n);
        p.hp = Balance.playerMaxHp;
      }
      counts.add(sim.vehicles.length);
    }
    // Roadblocks and chase cars are kept on purpose while the law is on.
    bool lawCar(v) => sim.law.blocks.any((b) => b.vehicleId == v.id) || sim.law.chases.any((c) => c.vehicleId == v.id);
    bool abandoned(v) => v.fromTraffic && !v.wreck && sim.traffic.carOf(v.id) == null && !lawCar(v);
    final left = sim.vehicles.where(abandoned).map((v) => v.id).toSet();
    expect(left, isNotEmpty, reason: 'gunfire should make some drivers run');
    // Walk away (put the player far off) and let a few seconds pass.
    final start = p.pos;
    p.pos = world.places.values.reduce((a, b) => (a - start).length > (b - start).length ? a : b);
    expect((p.pos - start).length, greaterThan(Balance.bubbleRadius + Balance.abandonedMargin + 100));
    for (var i = 0; i < 180; i++) {
      sim.step([PlayerIntent.idle]);
    }
    expect(sim.vehicles.where((v) => left.contains(v.id)), isEmpty, reason: 'vehicles per minute: $counts');
  });
}
