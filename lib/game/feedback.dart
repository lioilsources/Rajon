import 'dart:math' as math;

import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/combat/weapons.dart';
import '../core/map/world_data.dart';
import '../core/sim.dart';
import '../core/traffic/pedestrians.dart';
import '../core/traffic/rail.dart';
import '../core/vec2.dart';
import '../core/vehicle.dart';
import '../core/vehicle_kind.dart';
import '../core/weather.dart';

/// A sound effect. Files are in assets/audio: `<stem>.wav` with one variant, else
/// `<stem>_1.wav` … `<stem>_<variants>.wav` (made by tool/audio/gen_spark.py).
enum Cue {
  pistol(3),
  smg(3),
  mg(3),
  cannon(2),
  rocket(2),
  throwing(2, 'throw'),
  flame(2),
  reload(3),
  empty(2),
  casing(3),
  explosion(3),
  hit(3),
  hurt(3),
  metal(3),
  crash(3),
  glass(2),
  doorCar(3, 'door_car'),
  carStart(2, 'car_start'),
  horn(2),
  hornHeavy(1, 'horn_heavy'),
  bell(2),
  trainHorn(2, 'train_horn'),
  stepAsphalt(4, 'step_asphalt'),
  stepGrass(4, 'step_grass'),
  scream(4),
  shout(4),
  shopBell(2, 'shop_bell'),
  door(2),
  dog(3),
  plane(1),
  church(1),
  splash(2),
  thunder(2),
  // Interface tones, synthesised by tool/audio/make_sounds.py.
  pickup(1),
  cash(1),
  refuse(1),
  done(1),
  fail(1),
  beep(1),
  // Fists and the roll (plan Z2a).
  punch(1),
  whoosh(1);

  const Cue(this.variants, [this._stem]);

  final int variants;
  final String? _stem;

  String get stem => _stem ?? name;

  /// The file of variant [k] (0-based).
  String file([int k = 0]) => variants == 1 ? '$stem.wav' : '${stem}_${k % variants + 1}.wav';

  Iterable<String> get files => [for (var k = 0; k < variants; k++) file(k)];
}

/// Looping sounds; their volume is set every frame (0 = silent).
enum Loop {
  engine('engine.wav'),
  engineHeavy('engine_heavy.wav'),
  engineTank('engine_tank.wav'),
  engineBoat('engine_boat.wav'),
  tyres('tyres.wav'),
  tram('tram.wav'),
  train('train.wav'),
  crossing('crossing.wav'),
  fire('fire.wav'),
  rain('rain.wav'),
  wind('wind.wav'),
  birds('birds.wav'),
  crickets('crickets.wav'),

  /// A police car's two-tone horn while the police is after the player (plan Z3).
  siren('siren.wav');

  const Loop(this.file);
  final String file;

  bool get isEngine => this == engine || this == engineHeavy || this == engineTank || this == engineBoat;
}

/// The player's quips (sound plan Z2): an ARB key `quip<Name><n>` and a voice file
/// `voice/<lang>/quip<Name><n>.wav` each; [variants] says how many there are.
enum QuipKind {
  carjack(3),
  noAmmo(3),
  died(3),
  jobDone(3),
  jobFailed(3),
  rain(3),
  splash(2),
  districtWon(2),
  districtLost(2),
  raid(2),
  crash(3),
  paid(3),
  tram(2),
  idle(3);

  const QuipKind(this.variants);
  final int variants;

  /// The ARB key of variant [k] (0-based), e.g. quipCarjack1.
  String key(int k) => 'quip${name[0].toUpperCase()}${name.substring(1)}${k % variants + 1}';

  Iterable<String> get keys => [for (var k = 0; k < variants; k++) key(k)];
}

enum Haptic { light, medium, heavy }

/// What one frame should sound and feel like.
class FeedbackFrame {
  final List<(Cue, double)> sounds = [];
  final Map<Loop, double> loops = {};
  Haptic? haptic;

  /// Playback rate of the engine loops.
  double engineRate = 1;

  /// A quip to say now (its ARB key), if any.
  String? quip;

  /// A hostile's shout to play now: its ARB key and volume (plan Z5c).
  (String, double)? shout;

  void play(Cue c, double volume) {
    if (volume < 0.05 || sounds.any((s) => s.$1 == c)) return;
    sounds.add((c, math.min(1, volume)));
  }

  /// Sets a loop's volume; the loudest source wins.
  void loop(Loop l, double volume) {
    if (volume <= 0.01) return;
    loops[l] = math.max(loops[l] ?? 0, math.min(1, volume));
  }

  void feel(Haptic h) {
    if (haptic == null || h.index > haptic!.index) haptic = h;
  }
}

/// Reads the simulation after each frame and turns what happened into sounds,
/// vibration and quips (plans M6 and Prompts/08-PLAN-zvuk.md). It only reads: the
/// game state never depends on it, so its own randomness does not touch the core.
class FeedbackWatcher {
  FeedbackWatcher({math.Random? random}) : _rng = random ?? math.Random();

  final math.Random _rng;
  final Set<Shot> _shots = Set.identity();
  final Set<Blast> _blasts = Set.identity();
  final Set<RailTrain> _trainsNear = Set.identity();
  final Set<int> _fleeing = {};
  final Map<int, double> _honkAt = {};
  final Map<Cue, double> _cool = {};
  double? _hp;
  int? _vehicle;
  double _vehicleHp = 0;
  bool _atHelm = false;
  Vec2? _lastPos;
  double _walked = 0;
  double _dogIn = Balance.dogEvery, _planeIn = Balance.planeEvery;
  int? _hour, _slot;
  bool _wet = false;

  /// Quips: seconds until one may be said again, seconds since anything happened.
  double _quipCool = 10, _idle = 0, _shoutCool = 0;

  /// Short sounds that may repeat fast are throttled to this many seconds.
  static const double _repeat = 0.07;

  static Cue weaponCue(WeaponKind w) => switch (w) {
    WeaponKind.fists => Cue.whoosh,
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
    SimEventKind.mineLimit ||
    SimEventKind.noSeat ||
    SimEventKind.noVehicle ||
    SimEventKind.lowFuel ||
    SimEventKind.emptyTank => Cue.refuse,
    SimEventKind.stall => Cue.refuse,
    SimEventKind.jerrycan => Cue.pickup,
    SimEventKind.noAmmo => Cue.empty,
    SimEventKind.boarded || SimEventKind.leftVehicle || SimEventKind.carjacked || SimEventKind.fareIn => Cue.doorCar,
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
    SimEventKind.horn => Cue.horn,
    SimEventKind.surrendered || SimEventKind.bribed || SimEventKind.speedFine || SimEventKind.compensation => Cue.cash,
    SimEventKind.arrested || SimEventKind.districtHated => Cue.fail,
    SimEventKind.wantedUp || SimEventKind.bribeFailed || SimEventKind.fled => Cue.refuse,
    SimEventKind.wantedCleared => Cue.done,
    SimEventKind.punch || SimEventKind.takedown => Cue.punch,
    SimEventKind.swing || SimEventKind.roll => Cue.whoosh,
    SimEventKind.reload => Cue.reload,
    _ => null,
  };

  /// The quip an event may bring, if any.
  static QuipKind? eventQuip(SimEventKind k) => switch (k) {
    SimEventKind.carjacked => QuipKind.carjack,
    SimEventKind.noAmmo => QuipKind.noAmmo,
    SimEventKind.died => QuipKind.died,
    SimEventKind.jobDone => QuipKind.jobDone,
    SimEventKind.jobFailed => QuipKind.jobFailed,
    SimEventKind.splash => QuipKind.splash,
    SimEventKind.districtWon => QuipKind.districtWon,
    SimEventKind.districtLost => QuipKind.districtLost,
    SimEventKind.raidWarning => QuipKind.raid,
    SimEventKind.paid => QuipKind.paid,
    SimEventKind.tramBell => QuipKind.tram,
    _ => null,
  };

  /// Engine pitch of a road car at [speed] (share of top speed): it climbs through each gear
  /// and drops at the shift, like a gearbox heard from outside (plan Z5b). The gearbox itself
  /// stays automatic.
  static double gearRate(double speed, VehicleKind k) {
    final heavy = engineLoop(k) == Loop.engineHeavy;
    final gears = heavy ? 4 : 5;
    final f = speed.clamp(0.0, 0.999) * gears;
    final gear = f.floor();
    final base = switch (k) {
      VehicleKind.sports => 0.9,
      VehicleKind.rattler => 0.72,
      _ => 0.8,
    };
    return base + 0.1 * gear + 0.7 * (f - gear);
  }

  /// The engine loop of a vehicle kind.
  static Loop engineLoop(VehicleKind k) => switch (k) {
    VehicleKind.tankSmall || VehicleKind.tankLarge => Loop.engineTank,
    VehicleKind.boat || VehicleKind.ferry => Loop.engineBoat,
    VehicleKind.van || VehicleKind.bus || VehicleKind.truck || VehicleKind.lorry => Loop.engineHeavy,
    _ => Loop.engine,
  };

  static bool heavy(VehicleKind? k) =>
      k == VehicleKind.bus || k == VehicleKind.truck || k == VehicleKind.lorry || k == VehicleKind.tankLarge;

  /// Volume for a sound at [at] heard from [ear].
  static double loudness(Vec2 at, Vec2 ear, [double range = Balance.hearingRange]) =>
      (1 - (at - ear).length / range).clamp(0.0, 1.0).toDouble();

  void _say(FeedbackFrame out, QuipKind q, {bool sure = false}) {
    if (_quipCool > 0 || (!sure && _rng.nextDouble() > Balance.quipChance)) return;
    out.quip = q.key(_rng.nextInt(q.variants));
    _quipCool = Balance.quipCooldown;
  }

  /// A hostile's shout, heard from where it stands; one at a time, the nearest gets through.
  void _shout(FeedbackFrame out, Shout s, double volume) {
    if (_shoutCool > 0 || volume < 0.15) return;
    out.shout = (shoutKey(s, _rng.nextInt(shoutVariants)), volume);
    _shoutCool = Balance.shoutGap;
  }

  /// Lines per shout (ARB keys shout<Kind><1..n>).
  static const int shoutVariants = 3;

  /// The ARB key of variant [k] (0-based) of [s], e.g. shoutSpotAngry2.
  static String shoutKey(Shout s, int k) =>
      'shout${s.name[0].toUpperCase()}${s.name.substring(1)}${k % shoutVariants + 1}';

  /// Plays [c] unless it played less than [gap] seconds ago.
  void _once(FeedbackFrame out, Cue c, double volume, [double gap = _repeat]) {
    if ((_cool[c] ?? 0) > 0 || volume < 0.05) return;
    out.play(c, volume);
    _cool[c] = gap;
  }

  /// [me] is the index of the player who listens.
  FeedbackFrame frame(Sim sim, Iterable<SimEvent> events, double dt, {int me = 0}) {
    final out = FeedbackFrame();
    for (final k in _cool.keys.toList()) {
      _cool[k] = _cool[k]! - dt;
    }
    _quipCool -= dt;
    _shoutCool -= dt;
    _idle += dt;
    final p = sim.players[me];
    final ear = p.pos;

    _weapons(sim, out, ear);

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
      var cue = eventCue(e.kind);
      if (e.kind == SimEventKind.horn && heavy(e.vehicle)) cue = Cue.hornHeavy;
      final at = e.at;
      if (cue != null) out.play(cue, at == null ? 1 : math.max(loudness(at, ear), 0.3));
      if (e.kind == SimEventKind.carjacked) out.play(Cue.shout, 0.8);
      if (e.kind == SimEventKind.died) out.feel(Haptic.heavy);
      if (e.kind == SimEventKind.roofFall || e.kind == SimEventKind.takedown) out.feel(Haptic.medium);
      if (e.kind == SimEventKind.punch) out.feel(Haptic.light);
      final q = eventQuip(e.kind);
      if (q != null) _say(out, q, sure: e.kind == SimEventKind.died);
      if ((e.shout, at) case (final s?, final where?)) _shout(out, s, loudness(where, ear, Balance.shoutHearing));
      if (e.kind != SimEventKind.thunder && e.kind != SimEventKind.tramBell) _idle = 0;
    }

    final hp = _hp;
    if (hp != null && p.hp < hp - 0.5) {
      out
        ..play(Cue.hurt, 0.9)
        ..feel(Haptic.medium);
      _idle = 0;
    }
    _hp = p.hp;
    // A weapon change: the new one is loaded.
    if (_slot != null && p.weaponSlot != _slot) out.play(Cue.reload, 0.6);
    _slot = p.weaponSlot;

    final v = sim.vehicleById(p.vehicleId);
    _vehicleSounds(out, v, p.atHelm);
    if (v == null && !p.jumping && p.roof == null) {
      _steps(sim, out, p.pos);
    } else {
      _lastPos = null;
    }
    _traffic(sim, out, ear, dt);
    _rail(sim, out, ear);
    _ambience(sim, out, dt, inCar: v != null && p.atHelm && !v.spec.boat);

    if (sim.weatherOn) {
      final w = sim.weather;
      out
        ..loop(Loop.rain, w.wet * Balance.rainVolume)
        ..loop(Loop.wind, math.max(w.snowing, w.sky == Sky.storm ? w.amount : 0) * Balance.windVolume);
      final wet = w.wet > 0.4;
      if (wet && !_wet) _say(out, QuipKind.rain);
      _wet = wet;
    }
    if (_idle > Balance.quipIdle) {
      _say(out, QuipKind.idle, sure: true);
      _idle = 0;
    }
    return out;
  }

  void _weapons(Sim sim, FeedbackFrame out, Vec2 ear) {
    final shots = sim.combat.shots;
    for (final s in shots) {
      if (_shots.contains(s)) continue;
      final cue = weaponCue(s.weapon);
      final mine = s.team == Team.player;
      if ((_cool[cue] ?? 0) <= 0) {
        out.play(cue, loudness(s.pos, ear) * (mine ? 1 : 0.8));
        _cool[cue] = _repeat;
      }
      if (mine) {
        _idle = 0;
        if (cue == Cue.cannon || cue == Cue.rocket) out.feel(Haptic.light);
        if (cue == Cue.pistol || cue == Cue.smg || cue == Cue.mg) _once(out, Cue.casing, 0.35, 0.25);
      }
    }
    _shots
      ..clear()
      ..addAll(shots);
  }

  void _vehicleSounds(FeedbackFrame out, VehicleState? v, bool atHelm) {
    if (v != null) {
      if (_vehicle == v.id) {
        final lost = _vehicleHp - v.hp;
        if (lost > 0.5) {
          if (v.hitAt != null) {
            out.play(Cue.metal, 0.9);
          } else if (lost >= Balance.crashHp) {
            out.play(Cue.crash, math.min(1, 0.5 + lost / 30));
            if (lost >= Balance.glassHp) {
              out.play(Cue.glass, 0.8);
              _say(out, QuipKind.crash);
            }
          } else {
            out.play(Cue.hit, 0.8);
          }
          out.feel(lost >= Balance.crashHp ? Haptic.medium : Haptic.light);
          _idle = 0;
        }
      }
      // Taking the controls of a road vehicle starts it.
      final road = !v.spec.rail && !v.spec.boat;
      if (atHelm && road && (_vehicle != v.id || !_atHelm)) out.play(Cue.carStart, 0.7);
      _vehicleHp = v.hp;
      if (atHelm && !v.spec.rail) {
        final speed = v.speed.abs() / v.spec.maxSpeed;
        if (!v.wreck && v.fuel > 0 && v.stall == 0) out.loop(engineLoop(v.kind), 0.3 + 0.4 * speed);
        out.engineRate = road && !v.spec.tank ? gearRate(speed, v.kind) : 0.8 + 1.0 * speed;
        final slide = v.slide.abs();
        if (road && !v.spec.tank && slide > Balance.squealSlide && v.speed.abs() > Balance.squealSpeed) {
          final k = (slide - Balance.squealSlide) / (Balance.squealFull - Balance.squealSlide);
          out.loop(Loop.tyres, k.clamp(0.3, 1.0).toDouble());
        }
      }
    }
    _vehicle = v?.id;
    _atHelm = v != null && atHelm;
  }

  void _steps(Sim sim, FeedbackFrame out, Vec2 pos) {
    final last = _lastPos;
    _lastPos = pos;
    if (last == null) return;
    final d = (pos - last).length;
    if (d > 2) return; // a teleport (respawn, stepping off)
    _walked += d;
    if (_walked < Balance.stepLength) return;
    _walked = 0;
    final surface = sim.world?.surface;
    final paved = surface == null || surface.has(pos.x, pos.y, Surface.road | Surface.foot);
    out.play(paved ? Cue.stepAsphalt : Cue.stepGrass, Balance.stepVolume);
  }

  void _traffic(Sim sim, FeedbackFrame out, Vec2 ear, double dt) {
    // Walkers who start running from something scream.
    final now = <int>{};
    for (final w in sim.pedestrians.walkers) {
      if (w.dead || w.mode != WalkerMode.flee) continue;
      now.add(w.id);
      if (!_fleeing.contains(w.id)) _once(out, Cue.scream, loudness(w.pos, ear, 50) * 0.8, 0.6);
    }
    _fleeing
      ..clear()
      ..addAll(now);
    // Stuck cars honk now and then; a driver right next to the player yells too.
    final honking = <int>{};
    for (final c in sim.traffic.cars) {
      if (!c.honking) continue;
      honking.add(c.id);
      final t = (_honkAt[c.id] ?? 0) - dt;
      if (t <= 0) {
        final pos = c.vehicle.pos;
        _once(out, heavy(c.vehicle.kind) ? Cue.hornHeavy : Cue.horn, loudness(pos, ear, 70) * 0.7, 0.4);
        if ((pos - ear).length < 12) _once(out, Cue.shout, 0.5, 3);
        _honkAt[c.id] = 2.5 + _rng.nextDouble() * 3;
      } else {
        _honkAt[c.id] = t;
      }
    }
    _honkAt.removeWhere((id, _) => !honking.contains(id));
    // Burning vehicles crackle; police cars wail while the player is wanted.
    final siren = sim.law.wanted > 0;
    for (final v in sim.vehicles) {
      if (v.burning) out.loop(Loop.fire, loudness(v.pos, ear, Balance.fireHearing) * 0.8);
      if (siren && v.kind == VehicleKind.police && !v.wreck) {
        out.loop(Loop.siren, loudness(v.pos, ear, Balance.sirenHearing) * 0.6);
      }
    }
  }

  void _rail(Sim sim, FeedbackFrame out, Vec2 ear) {
    final near = <RailTrain>{};
    for (final t in sim.rail.trains) {
      if (t.cars.isEmpty) continue;
      var closest = double.infinity;
      for (final c in t.cars) {
        closest = math.min(closest, (c.pos - ear).length);
      }
      final tram = t.cars.first.kind == VehicleKind.tram;
      final moving = math.min(1.0, t.speed.abs() / 12);
      final v = (1 - closest / Balance.railHearing).clamp(0.0, 1.0) * (0.25 + 0.75 * moving);
      out.loop(tram ? Loop.tram : Loop.train, v);
      if (!tram && closest < 70) {
        near.add(t);
        if (!_trainsNear.contains(t)) out.play(Cue.trainHorn, 0.4 + 0.5 * (1 - closest / 70));
      }
    }
    _trainsNear
      ..clear()
      ..addAll(near);
    for (final g in sim.rail.gates) {
      if (g.closed) out.loop(Loop.crossing, loudness(g.pos, ear, 60) * 0.7);
    }
  }

  void _ambience(Sim sim, FeedbackFrame out, double dt, {required bool inCar}) {
    final night = sim.night;
    final wet = sim.weatherOn ? sim.weather.wet : 0.0;
    final quiet = (inCar ? 0.35 : 1.0) * (1 - wet);
    final cold = sim.calendar.winterness > 0.6;
    out
      ..loop(Loop.birds, (1 - night) * 0.5 * quiet * (cold ? 0.3 : 1))
      ..loop(Loop.crickets, cold ? 0 : night * 0.5 * quiet);
    _dogIn -= dt;
    if (_dogIn <= 0) {
      out.play(Cue.dog, (0.2 + 0.3 * _rng.nextDouble()) * quiet);
      _dogIn = Balance.dogEvery * (0.5 + _rng.nextDouble());
    }
    _planeIn -= dt;
    if (_planeIn <= 0) {
      out.play(Cue.plane, 0.35 * quiet);
      _planeIn = Balance.planeEvery * (0.5 + _rng.nextDouble());
    }
    final hour = sim.hour.floor();
    if (_hour != null && hour != _hour && Balance.churchHours.contains(hour)) out.play(Cue.church, 0.45);
    _hour = hour;
  }
}
