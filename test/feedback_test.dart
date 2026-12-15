import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/feedback.dart';

import 'core/map/map_assets_test.dart' show loadWorld;

void main() {
  final world = loadWorld();
  final map = CollisionMap.fromBarriers(world.barriers);

  Sim fresh() {
    final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn'] ?? Vec2.zero);
    sim.vehicles.removeWhere((v) => !v.spec.boat);
    return sim;
  }

  test('a shot sounds once, a grenade blast booms and shakes', () {
    final sim = fresh();
    final p = sim.players.first;
    final w = FeedbackWatcher()..frame(sim, sim.events, 1 / 60);
    sim.step([PlayerIntent(fire: true, aimPoint: p.pos + const Vec2(10, 0))]);
    var f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), contains(Cue.pistol));
    sim.step([PlayerIntent.idle]);
    f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), isNot(contains(Cue.pistol)), reason: 'the same shot only once');

    // Let the pistol cool down, then throw.
    for (var i = 0; i < 60; i++) {
      sim.step([PlayerIntent.idle]);
    }
    w.frame(sim, sim.events, 1);
    sim.events.clear();
    p.weaponSlot = handWeapons.indexOf(WeaponKind.grenade);
    sim.step([PlayerIntent(fire: true, aimPoint: p.pos + const Vec2(6, 0))]);
    var boom = false, heavy = false;
    for (var i = 0; i < 240; i++) {
      final f = w.frame(sim, sim.events, 1 / 60);
      sim.events.clear();
      boom |= f.sounds.any((s) => s.$1 == Cue.explosion);
      heavy |= f.haptic == Haptic.heavy;
      sim.step([PlayerIntent.idle]);
    }
    expect(boom, isTrue);
    expect(heavy, isTrue);
  });

  test('getting hurt sounds and vibrates; far sounds are quiet', () {
    final sim = fresh();
    final p = sim.players.first;
    final w = FeedbackWatcher()..frame(sim, sim.events, 1 / 60);
    p.hp -= 10;
    final f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), contains(Cue.hurt));
    expect(f.haptic, Haptic.medium);
    expect(FeedbackWatcher.loudness(const Vec2(0, 0), const Vec2(500, 0)), 0);
    expect(FeedbackWatcher.loudness(const Vec2(0, 0), const Vec2(0, 0)), 1);
  });

  test('every sound has a file', () {
    for (final c in Cue.values) {
      expect(File('assets/audio/${c.file}').existsSync(), isTrue, reason: c.file);
    }
    expect(File('assets/audio/engine.wav').existsSync(), isTrue);
  });
}
