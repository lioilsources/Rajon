import 'dart:math' as math;

import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/combat/weapons.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import '../core/weather.dart';

/// A sound effect; the name is the file in assets/audio.
enum Cue {
  pistol,
  smg,
  mg,
  cannon,
  rocket,
  throwing,
  flame,
  explosion,
  hit,
  hurt,
  metal,
  pickup,
  cash,
  refuse,
  done,
  fail,
  door,
  splash,
  beep,
  bell,
  thunder,
}

extension CueFile on Cue {
  String get file => '${this == Cue.throwing ? 'throw' : name}.wav';
}

enum Haptic { light, medium, heavy }

/// What one frame should sound and feel like.
class FeedbackFrame {
  final List<(Cue, double)> sounds = [];
  Haptic? haptic;

  /// Engine loop: volume 0 when on foot, and its playback rate.
  double engineVolume = 0, engineRate = 1;

  /// Weather loops (M8): rain and wind, volume 0 when silent.
  double rainVolume = 0, windVolume = 0;

  void play(Cue c, double volume) {
    if (volume < 0.05 || sounds.any((s) => s.$1 == c)) return;
    sounds.add((c, math.min(1, volume)));
  }

  void feel(Haptic h) {
    if (haptic == null || h.index > haptic!.index) haptic = h;
  }
}

/// Reads the simulation after each frame and turns what happened into sounds
/// and vibration (plan M6). It only reads: the game state never depends on it.
class FeedbackWatcher {
  final Set<Shot> _shots = Set.identity();
  final Set<Blast> _blasts = Set.identity();
  final Map<Cue, double> _cool = {};
  double? _hp;
  int? _vehicle;
  double _vehicleHp = 0;

  /// Short sounds that may repeat fast are throttled to this many seconds.
  static const double _repeat = 0.07;

  static Cue _weaponCue(WeaponKind w) => switch (w) {
    WeaponKind.pistol => Cue.pistol,
    WeaponKind.smg => Cue.smg,
    WeaponKind.mg => Cue.mg,
    WeaponKind.cannon => Cue.cannon,
    WeaponKind.rocket => Cue.rocket,
    WeaponKind.grenade => Cue.throwing,
    WeaponKind.flamer => Cue.flame,
  };

  static Cue? eventCue(SimEventKind k) => switch (k) {
    SimEventKind.pickedUp => Cue.pickup,
    SimEventKind.paid || SimEventKind.tribute => Cue.cash,
    SimEventKind.jobDone ||
    SimEventKind.crewLevelUp ||
    SimEventKind.districtWon ||
    SimEventKind.raidRepelled ||
    SimEventKind.gangBeaten => Cue.done,
    SimEventKind.jobFailed ||
    SimEventKind.died ||
    SimEventKind.crewDown ||
    SimEventKind.districtLost ||
    SimEventKind.raidLost => Cue.fail,
    SimEventKind.refused ||
    SimEventKind.noAmmo ||
    SimEventKind.mineLimit ||
    SimEventKind.noSeat ||
    SimEventKind.noVehicle ||
    SimEventKind.emptyTank => Cue.refuse,
    SimEventKind.boarded || SimEventKind.leftVehicle || SimEventKind.carjacked || SimEventKind.fareIn => Cue.door,
    SimEventKind.splash => Cue.splash,
    SimEventKind.bombSet ||
    SimEventKind.guardStart ||
    SimEventKind.jobTaken ||
    SimEventKind.parcelIn ||
    SimEventKind.raidWarning ||
    SimEventKind.raidStart => Cue.beep,
    SimEventKind.roofFall => Cue.hurt,
    SimEventKind.tramBell => Cue.bell,
    SimEventKind.railWait => Cue.refuse,
    SimEventKind.thunder => Cue.thunder,
    _ => null,
  };

  /// Volume for a sound at [at] heard from [ear].
  static double loudness(Vec2 at, Vec2 ear) =>
      (1 - (at - ear).length / Balance.hearingRange).clamp(0.0, 1.0).toDouble();

  FeedbackFrame frame(Sim sim, Iterable<SimEvent> events, double dt) {
    final out = FeedbackFrame();
    for (final k in _cool.keys.toList()) {
      _cool[k] = _cool[k]! - dt;
    }
    final p = sim.players.first;
    final ear = p.pos;

    final shots = sim.combat.shots;
    for (final s in shots) {
      if (_shots.contains(s)) continue;
      final cue = _weaponCue(s.weapon);
      if ((_cool[cue] ?? 0) > 0) continue;
      out.play(cue, loudness(s.pos, ear) * (s.team == Team.player ? 1 : 0.8));
      _cool[cue] = _repeat;
      if (s.team == Team.player && (cue == Cue.cannon || cue == Cue.rocket)) out.feel(Haptic.light);
    }
    _shots
      ..clear()
      ..addAll(shots);

    for (final b in sim.combat.blasts) {
      if (_blasts.contains(b)) continue;
      final v = loudness(b.pos, ear);
      out.play(Cue.explosion, v);
      if (v > 0.5) out.feel(Haptic.heavy);
    }
    _blasts
      ..clear()
      ..addAll(sim.combat.blasts);

    for (final e in events) {
      final cue = eventCue(e.kind);
      if (cue != null) out.play(cue, 1);
      if (e.kind == SimEventKind.died) out.feel(Haptic.heavy);
      if (e.kind == SimEventKind.roofFall) out.feel(Haptic.medium);
    }

    final hp = _hp;
    if (hp != null && p.hp < hp - 0.5) {
      out
        ..play(Cue.hurt, 0.9)
        ..feel(Haptic.medium);
    }
    _hp = p.hp;

    final v = sim.vehicleById(p.vehicleId);
    if (v != null) {
      if (_vehicle == v.id && v.hp < _vehicleHp - 0.5) {
        out
          ..play(v.hitAt != null ? Cue.metal : Cue.hit, 0.9)
          ..feel(Haptic.light);
      }
      _vehicleHp = v.hp;
      if (!v.spec.boat || p.atHelm) {
        final speed = v.speed.abs() / v.spec.maxSpeed;
        out
          ..engineVolume = v.wreck || v.fuel <= 0 ? 0 : 0.25 + 0.35 * speed
          ..engineRate = 0.8 + 1.2 * speed;
      }
    }
    _vehicle = v?.id;
    if (sim.weatherOn) {
      final w = sim.weather;
      out
        ..rainVolume = w.wet * Balance.rainVolume
        ..windVolume = math.max(w.snowing, w.sky == Sky.storm ? w.amount : 0) * Balance.windVolume;
    }
    return out;
  }
}
