import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/game/feedback.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/game/radio.dart';

import 'core/map/map_assets_test.dart' show loadWorld;

void main() {
  final world = loadWorld();
  final map = CollisionMap.fromBarriers(world.barriers);

  Sim fresh() {
    final sim = Sim(world: world, collision: map, populate: false, spawn: world.places['spawn'] ?? Vec2.zero);
    sim.vehicles.removeWhere((v) => !v.spec.boat);
    return sim;
  }

  test('the engine climbs through each gear and drops at the shift (plan Z5b)', () {
    double r(double s) => FeedbackWatcher.gearRate(s, VehicleKind.sedan);
    expect(r(0.19), greaterThan(r(0.05)), reason: 'climbs in first');
    expect(r(0.21), lessThan(r(0.19)), reason: 'drops into second');
    expect(r(0.21), greaterThan(r(0.01)), reason: 'each gear starts a bit higher');
    expect(FeedbackWatcher.gearRate(0.5, VehicleKind.sports), greaterThan(r(0.5)));
    expect(FeedbackWatcher.gearRate(0.5, VehicleKind.rattler), lessThan(r(0.5)));
  });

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
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.grenade);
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

  test('every sound, loop, voice line and radio track has a file', () {
    final missing = <String>[
      for (final c in Cue.values) ...c.files.where((f) => !File('assets/audio/$f').existsSync()),
      for (final l in Loop.values)
        if (!File('assets/audio/${l.file}').existsSync()) l.file,
      for (final lang in ['cs', 'en'])
        for (final key in [
          for (final q in QuipKind.values) ...q.keys,
          for (var s = 1; s <= Settings.radioStations; s++) ...['radioHost${s}1', 'radioHost${s}2'],
        ])
          if (!File('assets/audio/voice/$lang/$key.wav').existsSync()) 'voice/$lang/$key.wav',
      for (var s = 1; s <= Settings.radioStations; s++)
        for (var i = 1; i <= CarRadio.tracks; i++)
          if (!File('assets/audio/music/st${s}_$i.mp3').existsSync()) 'music/st${s}_$i.mp3',
      if (!File('assets/audio/music/title.mp3').existsSync()) 'music/title.mp3',
    ];
    expect(missing, isEmpty);
  });

  test('every quip has its text in both languages', () {
    for (final lang in ['cs', 'en']) {
      final arb = File('lib/l10n/app_$lang.arb').readAsStringSync();
      for (final q in QuipKind.values) {
        for (final key in q.keys) {
          expect(arb, contains('"$key"'), reason: '$lang $key');
        }
      }
    }
  });

  test('a skid squeals, a crash crunches, the engine follows the vehicle', () {
    final sim = fresh();
    final p = sim.players.first;
    final car = sim.addVehicle(VehicleKind.sedan, p.pos + const Vec2(0, -20), 0);
    p
      ..vehicleId = car.id
      ..atHelm = true;
    final w = FeedbackWatcher(random: math.Random(1));
    var f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), contains(Cue.carStart));
    expect(f.loops.keys, contains(Loop.engine));
    expect(f.loops.keys, isNot(contains(Loop.tyres)));

    car
      ..speed = 15
      ..slide = 0.5;
    f = w.frame(sim, sim.events, 1 / 60);
    expect(f.loops[Loop.tyres], greaterThan(0.3));

    car.hp -= 20;
    f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), containsAll([Cue.crash, Cue.glass]));

    expect(FeedbackWatcher.engineLoop(VehicleKind.bus), Loop.engineHeavy);
    expect(FeedbackWatcher.engineLoop(VehicleKind.tankSmall), Loop.engineTank);
    expect(FeedbackWatcher.engineLoop(VehicleKind.boat), Loop.engineBoat);
  });

  test('the horn sounds and sends walkers in front away', () {
    final sim = fresh();
    final p = sim.players.first;
    final car = sim.addVehicle(VehicleKind.sedan, p.pos, 0);
    p
      ..vehicleId = car.id
      ..atHelm = true;
    final ahead = car.pos + car.forward * Balance.hornAhead;
    // A runner almost done running: the horn scares it off again.
    final walker = sim.pedestrians.addRunner(ahead, ahead + const Vec2(50, 0), sim.collision)..timer = 0.05;
    final w = FeedbackWatcher()..frame(sim, sim.events, 1 / 60);
    sim.step([const PlayerIntent(horn: true)]);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.horn));
    expect(walker.timer, greaterThan(1));
    final f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), contains(Cue.horn));
    sim.events.clear();
    sim.step([const PlayerIntent(horn: true)]);
    expect(sim.events.map((e) => e.kind), isNot(contains(SimEventKind.horn)), reason: 'held, not pressed again');
  });

  test('walking makes footsteps; a fleeing walker screams', () {
    final sim = fresh();
    final p = sim.players.first;
    final w = FeedbackWatcher()..frame(sim, sim.events, 1 / 60);
    var steps = 0;
    for (var i = 0; i < 120; i++) {
      sim.step([const PlayerIntent(move: Vec2(1, 0))]);
      final f = w.frame(sim, sim.events, 1 / 60);
      sim.events.clear();
      steps += f.sounds.where((s) => s.$1 == Cue.stepAsphalt || s.$1 == Cue.stepGrass).length;
    }
    expect(steps, greaterThan(2));

    sim.pedestrians.addRunner(p.pos + const Vec2(5, 0), p.pos, sim.collision);
    final f = w.frame(sim, sim.events, 1 / 60);
    expect(f.sounds.map((s) => s.$1), contains(Cue.scream));
  });

  test('quips keep their distance and death always gets one', () {
    final sim = fresh();
    final w = FeedbackWatcher(random: math.Random(3));
    // The first quip waits out the start.
    for (var i = 0; i < 11; i++) {
      w.frame(sim, const [], 1);
    }
    var f = w.frame(sim, const [SimEvent(SimEventKind.died)], 1 / 60);
    expect(f.quip, startsWith('quipDied'));
    f = w.frame(sim, const [SimEvent(SimEventKind.died)], 1 / 60);
    expect(f.quip, isNull, reason: 'cooldown');
    for (var i = 0; i < Balance.quipCooldown; i++) {
      w.frame(sim, const [SimEvent(SimEventKind.jobTaken)], 1);
    }
    f = w.frame(sim, const [SimEvent(SimEventKind.died)], 1 / 60);
    expect(f.quip, startsWith('quipDied'));
  });

  test('the radio broadcasts on: tuning in lands inside a track', () {
    final (a, at) = CarRadio.trackAt(1, 30);
    expect(a, 'audio/music/st1_2.mp3');
    expect(at, const Duration(seconds: 30));
    final (b, bt) = CarRadio.trackAt(1, Balance.radioTrack + 5);
    expect(b, 'audio/music/st1_3.mp3');
    expect(bt, const Duration(seconds: 5));
    expect(CarRadio.trackAt(2, 0).$1, 'audio/music/st2_3.mp3');
  });
}
