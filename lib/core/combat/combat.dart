import 'dart:math' as math;

import '../balance.dart';
import '../intent.dart';
import '../knock.dart';
import '../law/law.dart';
import '../map/collision_map.dart';
import '../map/world_data.dart';
import '../rng.dart';
import '../sim.dart';
import '../traffic/pedestrians.dart';
import '../vec2.dart';
import '../vehicle.dart';
import 'weapons.dart';
import '../dmath.dart';

part 'melee.dart';

/// The player's side, the gang's, and the police (plan Z3).
enum Team { player, enemy, law }

enum ShotKind { bullet, shell, rocket, grenade, flame }

/// Hostiles fight the player; crew fight for them; a fare rides along; a VIP waits to be guarded;
/// a police officer runs after a wanted player (plan Z3).
enum ActorKind { hostile, crew, fare, vip, cop }

/// What a hostile shouts (plan Z5c): on seeing the player, while shooting, when it runs.
/// An angry hostile (hit [Balance.shoutAngryHits] times) has sharper lines.
enum Shout { spot, spotAngry, fire, fireAngry, flee }

/// A blow (plan Z2a): the fists' combo, and the butt of a gun.
enum Strike { left, right, kick, butt }

/// A hostile or a crew member (plan §8.7).
class Actor with Knock {
  Actor(this.id, this.kind, this.pos, this.maxHp, this.weapon) : hp = maxHp, home = pos;

  final int id;
  final ActorKind kind;
  @override
  Vec2 pos;

  /// Seconds a hostile stays alert: it then sees all round, not only ahead (plan Z2a).
  double alert = 0;

  /// Shouts (plan Z5c): hits taken, seconds to the next shout, seconds left running away.
  int hits = 0;
  double shoutCool = 0, fleeing = 0;
  bool fled = false;
  bool get angry => hits >= Balance.shoutAngryHits;

  /// The last blow it dealt and its age (drawing).
  Strike? strike;
  double strikeAge = 9;
  double heading = 0;
  double hp;
  double maxHp;
  WeaponKind weapon;
  double cool = 0;

  /// Patrol centre (hostiles) and current stroll target.
  Vec2 home;
  Vec2? stroll;
  double strollWait = 0;

  /// Patrol area index (hostiles), name index (crew).
  int area = -1, name = 0;

  /// Riding in this vehicle (crew).
  int? vehicleId;

  bool dead = false;
  double deadAge = 0;

  /// Crew progression (plan M7 §2.1): level 1..[Balance.crewLevelMax] and experience.
  int level = 1, xp = 0;

  /// A crew member left to guard the base (M9b): stays there, does not follow.
  bool guard = false;

  Team get team => switch (kind) {
    ActorKind.hostile => Team.enemy,
    ActorKind.cop => Team.law,
    _ => Team.player,
  };
}

/// A crew member who is not with the player: fallen, and waiting at the bar
/// once the next job is over (plan M7 §2.1).
class CrewRecord {
  CrewRecord(this.name, this.level, this.weapon);

  final int name;
  final int level;
  final WeaponKind weapon;

  /// Back at the bar and can be taken on again.
  bool back = false;
}

/// Something flying: a bullet, shell, rocket, grenade or a lick of flame.
class Shot {
  Shot(this.kind, this.team, this.weapon, this.pos, this.vel, this.left);

  final ShotKind kind;
  final Team team;
  final WeaponKind weapon;
  Vec2 pos;
  final Vec2 vel;

  /// Distance left (or, for a grenade, flight time left).
  double left;

  /// The vehicle it was fired from, which it cannot hit.
  int fromVehicle = -1;

  /// Fired from a roof: it flies over walls.
  bool overWalls = false;

  /// The player who fired it, where players may hit each other (plan Z6c).
  PlayerState? owner;

  /// Damage and blast radius shares (weapon tiers), and the crew member who
  /// fired it (an actor id, -1 for anyone else).
  double power = 1, reach = 1;
  int shooter = -1;

  /// Grenades: where from, where to and the whole flight time.
  Vec2 from = Vec2.zero, to = Vec2.zero;
  double flight = 0;
  bool done = false;

  /// Height above the ground for drawing (grenade arc).
  double get z {
    if (kind != ShotKind.grenade || flight <= 0) return 1.2;
    final t = 1 - left / flight;
    return 0.6 + 4 * (from - to).length * 0.12 * t * (1 - t);
  }
}

class Mine {
  Mine(this.pos, this.owner);

  final Vec2 pos;
  final int owner;
  double arm = Balance.mineArm;
}

/// A blast for drawing; it does its damage when made.
class Blast {
  Blast(this.pos, this.radius);

  final Vec2 pos;
  final double radius;
  double age = 0;
}

class _Patrol {
  _Patrol(this.centre);

  final Vec2 centre;
  final List<Actor> group = [];
  double cooldown = 0;
}

/// Weapons, damage, fire, mines, hostiles, crew and pickups (plan §8.2, §8.3, §8.7).
class Combat {
  Combat(this.sim) : rng = Rng(sim.worldSeed ^ 0x3C6EF372) {
    _initPatrols();
    _initPickups();
  }

  final Sim sim;
  final Rng rng;
  final List<Shot> shots = [];
  final List<Mine> mines = [];
  final List<Blast> blasts = [];
  final List<Actor> actors = [];
  final List<_Patrol> _patrols = [];

  /// Where the patrol groups gather (tests and the map read these).
  Iterable<Vec2> get patrolCentres => _patrols.map((p) => p.centre);

  /// Crew members who fell, or wait at the bar.
  final List<CrewRecord> records = [];

  /// Pickup spots that hold something now, and taken ones with time to come back.
  final Set<int> activePickups = {};
  final Map<int, double> takenPickups = {};

  /// The player's trail, newest last, for the crew to follow.
  final List<Vec2> trail = [];

  int _nextActorId = 1, _tick = 0;
  double _lastAlarm = -99;

  static const double _dt = Balance.tickDt;

  /// Barriers that bullets fly over: fences, hedges, water's edge, rails.
  static final int _shotIgnore =
      (1 << BarrierKind.fence) | (1 << BarrierKind.hedge) | (1 << BarrierKind.water) | (1 << BarrierKind.rail);

  CollisionMap get _collision => sim.collision;
  List<PickupSpot> get _spots => sim.world?.pickupSpots ?? const [];

  // ---------------------------------------------------------------- step

  void step(List<PlayerIntent> intents) {
    _tick++;
    for (var i = 0; i < sim.players.length; i++) {
      sim.events.by = i;
      _player(sim.players[i], intents[i]);
    }
    sim.events.by = null;
    _impacts();
    _shots();
    _mines();
    _vehicles();
    _actors();
    if (_tick % 30 == 5 && sim.spy == null) _patrol();
    if (_tick % 6 == 0 && sim.spy == null) _pickups();
    for (final b in blasts) {
      b.age += _dt;
    }
    blasts.removeWhere((b) => b.age > 0.7);
  }

  // ---------------------------------------------------------------- the player

  void _player(PlayerState p, PlayerIntent it) {
    if (p.fireCool > 0) p.fireCool = math.max(0, p.fireCool - _dt);
    final reloadPress = it.reload && !p.prevReload;
    p.prevReload = it.reload;
    final nextPress = it.nextWeapon && !p.prevNext;
    final prevPress = it.prevWeapon && !p.prevPrev;
    final minePress = it.mine && !p.prevMine;
    final dropPress = it.dropCrew && !p.prevDrop;
    p.prevNext = it.nextWeapon;
    p.prevPrev = it.prevWeapon;
    p.prevMine = it.mine;
    p.prevDrop = it.dropCrew;
    final slots = sim.spy == null ? weaponSlots.length : spySlots;
    if (nextPress) p.weaponSlot = (p.weaponSlot + 1) % slots;
    if (prevPress) p.weaponSlot = (p.weaponSlot - 1 + slots) % slots;
    final pick = it.weaponSlot;
    if (pick != null && pick >= 0 && pick < slots) p.weaponSlot = pick;
    if (p.comboLeft > 0) p.comboLeft = math.max(0, p.comboLeft - _dt);
    _stepReload(p);

    final v = sim.vehicleById(p.vehicleId);
    // Boarding and leaving take the crew along.
    if (p.vehicleId != p.lastVehicle) {
      if (p.lastVehicle != null) _crewOut(p.lastVehicle!);
      if (v != null && !v.spec.boat) _crewIn(p, v);
      p.lastVehicle = p.vehicleId;
    }
    if (dropPress && v != null) _crewOut(v.id);
    if (v == null) _leaveTrail(p);
    if (minePress && v != null && p.atHelm && !v.spec.boat && !v.wreck) _dropMine(v);

    if (p.hp <= 0) {
      _die(p);
      return;
    }
    if (v == null) _shove(p);
    if (reloadPress && (v == null || !p.atHelm)) _startReload(p);
    final firing = it.fire || it.fireAt != null;
    if (!firing || p.fireCool > 0) return;
    if (v == null && (p.stunned || p.rolling || p.jumping)) return;
    final target = it.fireAt ?? it.aimPoint;
    if (v != null && p.atHelm && !v.spec.boat) {
      if (v.wreck) return;
      final kind = v.spec.tank ? WeaponKind.cannon : WeaponKind.mg;
      var dir = v.forward;
      if (!v.spec.tank) dir = _assist(v.pos, dir) ?? dir;
      _fire(kind, Team.player, v.local(v.spec.length / 2 + 0.6, 0), dir, fromVehicle: v.id);
      p.fireCool = 1 / Balance.weapons[kind]!.rate;
      return;
    }
    final kind = p.weapon;
    final spec = Balance.weapons[kind]!;
    final ammo = p.ammo[kind] ?? 0;
    // Fists, and the butt of a gun for a foe right in front (plan Z2a); neither takes ammunition.
    if (kind == WeaponKind.fists || (v == null && p.roof == null && _buttTarget(p, it))) {
      _strike(p, it, butt: kind != WeaponKind.fists);
      return;
    }
    // A magazine (plan Z5): shots come from it; empty, it reloads by itself.
    final mag = p.magazineOf(kind);
    if (p.reloading != null) return;
    if (mag > 0 && p.loadedOf(kind) == 0) {
      if (ammo > 0) return _startReload(p);
      sim.events.add(SimEvent(SimEventKind.noAmmo, weapon: kind));
      p.fireCool = Balance.emptyClickEvery;
      return;
    }
    if (mag == 0 && ammo <= 0) {
      sim.events.add(SimEvent(SimEventKind.noAmmo, weapon: kind));
      p.fireCool = Balance.emptyClickEvery;
      return;
    }
    var dir = _aimOf(p, it);
    if (!(target != null && (target - p.pos).length > 0.3)) dir = _assist(p.pos, dir) ?? dir;
    p.heading = Sim.headingOf(dir);
    final from = p.pos + dir * 0.6;
    final t = p.tierOf(kind);
    final power = 1 + Balance.tierDamage * t, reach = 1 + Balance.tierRadius * t;
    if (kind == WeaponKind.grenade) {
      var to = target ?? p.pos + dir * (spec.range * 0.7);
      if ((to - p.pos).length > spec.range) to = p.pos + dir * spec.range;
      _throw(Team.player, from, to, power: power, reach: reach);
    } else {
      _fire(
        kind,
        Team.player,
        from,
        dir,
        fromVehicle: v?.id ?? -1,
        overWalls: p.roof != null,
        power: power,
        reach: reach,
        steadier: 1 - Balance.tierSteadier * t,
        owner: sim.spy == null ? null : p,
      );
    }
    if (mag > 0) {
      p.loaded[kind] = p.loadedOf(kind) - 1;
    } else {
      p.ammo[kind] = ammo - 1;
    }
    p.fireCool = 1 / (spec.rate * (1 + Balance.tierRate * t));
  }

  /// Starts reloading the weapon in hand, if it has a magazine to fill and rounds to fill it.
  void _startReload(PlayerState p) {
    final w = p.weapon;
    final mag = p.magazineOf(w);
    if (mag == 0 || p.reloading != null || p.loadedOf(w) >= mag || (p.ammo[w] ?? 0) <= 0) return;
    p
      ..reloading = w
      ..reloadLeft = p.reloadTimeOf(w);
    sim.events.add(SimEvent(SimEventKind.reload, weapon: w));
  }

  /// A reload runs on; another weapon taken up cancels it.
  void _stepReload(PlayerState p) {
    final w = p.reloading;
    if (w == null) return;
    if (p.weapon != w) {
      p
        ..reloading = null
        ..reloadLeft = 0;
      return;
    }
    p.reloadLeft -= _dt;
    if (p.reloadLeft > 0) return;
    final n = math.min(p.magazineOf(w) - p.loadedOf(w), p.ammo[w] ?? 0);
    p.loaded[w] = p.loadedOf(w) + n;
    p.ammo[w] = (p.ammo[w] ?? 0) - n;
    p
      ..reloading = null
      ..reloadLeft = 0;
    sim.events.add(SimEvent(SimEventKind.reloaded, weapon: w));
  }

  /// Turns [dir] onto the nearest hostile within the aim cone, if one is in sight.
  Vec2? _assist(Vec2 from, Vec2 dir) {
    Actor? best;
    var bestD = Balance.aimReach;
    for (final a in actors) {
      if (a.dead || !_foe(a)) continue;
      final d = a.pos - from;
      final len = d.length;
      if (len > bestD || len < 0.1) continue;
      final cos = (d.x * dir.x + d.y * dir.y) / len;
      if (cos < DMath.cos(Balance.aimCone)) continue;
      if (!lineOfSight(from, a.pos)) continue;
      best = a;
      bestD = len;
    }
    return best == null ? null : _unit(best.pos - from);
  }

  /// The hostile nearest to a tapped point, for locking aim on it.
  Actor? hostileNear(Vec2 p) => foeNear(p, Balance.aimLockReach);

  /// The foe nearest to [p] within [reach] (a tap, or L2 on a controller).
  Actor? foeNear(Vec2 p, double reach) {
    Actor? best;
    var bestD = reach;
    for (final a in actors) {
      if (a.dead || !_foe(a)) continue;
      final d = (a.pos - p).length;
      if (d < bestD) {
        best = a;
        bestD = d;
      }
    }
    return best;
  }

  /// Aim helps onto hostiles, and onto the police once it is after the player.
  bool _foe(Actor a) => a.kind == ActorKind.hostile || (a.kind == ActorKind.cop && sim.law.wanted >= 2);

  /// Wakes the player at the nearest bistro and takes the fine (plan M5).
  void _die(PlayerState p) {
    if (sim.spy case final spy?) return spy.fallen(p);
    if (identical(sim.law.arrest?.player, p)) sim.law.arrest = null;
    final v = sim.vehicleById(p.vehicleId);
    if (v != null) _crewOut(v.id);
    final (at, fine) = sim.shops.wake(p);
    p
      ..vehicleId = null
      ..atHelm = false
      ..pos = nearestFree(_collision, at, Balance.personRadius, maxDist: 12)
      ..hp = Balance.playerMaxHp
      ..armor = 0
      ..money -= fine;
    // Half the ammunition carried is gone; the base stash keeps its own (M9b).
    p.ammo.updateAll((_, n) => n - (n * Balance.deathAmmoLoss).floor());
    trail.clear();
    // The crew comes round with the player; guards stay at the base.
    for (final a in crew) {
      if (a.guard) continue;
      a.vehicleId = null;
      a.pos = nearestFree(_collision, p.pos, Balance.personRadius, maxDist: 6);
    }
    sim.events.add(SimEvent(SimEventKind.died, amount: fine));
  }

  /// Damage to a player on foot (a vest takes a share while it lasts).
  /// [by] is the player who did it, in a mode where they fight each other.
  void hurtPlayer(PlayerState p, double amount, {PlayerState? by, bool silent = false}) {
    if (amount <= 0 || p.untouchable) return;
    sim.spy?.hit(p, by, silent: silent);
    final soak = math.min(p.armor, amount * Balance.vestShare);
    p.armor -= soak;
    p.hp = math.max(0, p.hp - (amount - soak));
  }

  // ---------------------------------------------------------------- firing

  void _fire(
    WeaponKind kind,
    Team team,
    Vec2 from,
    Vec2 dir, {
    int fromVehicle = -1,
    bool overWalls = false,
    double power = 1,
    double reach = 1,
    double steadier = 1,
    int shooter = -1,
    bool lawful = false,
    PlayerState? owner,
  }) {
    final spec = Balance.weapons[kind]!;
    if (team == Team.player && !lawful) sim.law.crime(Crime.gunfire, from);
    if (team == Team.player) _alertNear(from, Balance.hostileSight);
    var d = dir;
    if (spec.spread > 0) {
      final a = (rng.nextDouble() * 2 - 1) * spec.spread * steadier;
      final c = DMath.cos(a), s = DMath.sin(a);
      d = Vec2(d.x * c - d.y * s, d.x * s + d.y * c);
    }
    final shotKind = switch (kind) {
      WeaponKind.rocket => ShotKind.rocket,
      WeaponKind.cannon => ShotKind.shell,
      WeaponKind.flamer => ShotKind.flame,
      _ => ShotKind.bullet,
    };
    shots.add(
      Shot(shotKind, team, kind, from, d * spec.speed, spec.range)
        ..fromVehicle = fromVehicle
        ..overWalls = overWalls
        ..power = power
        ..reach = reach
        ..shooter = shooter
        ..owner = owner,
    );
    _heard(from, kind == WeaponKind.flamer ? Balance.gunfireHeard * 0.5 : Balance.gunfireHeard);
  }

  void _throw(Team team, Vec2 from, Vec2 to, {double power = 1, double reach = 1}) {
    final spec = Balance.weapons[WeaponKind.grenade]!;
    final flight = math.max(0.4, (to - from).length / spec.speed);
    shots.add(
      Shot(ShotKind.grenade, team, WeaponKind.grenade, from, Vec2.zero, flight)
        ..from = from
        ..to = to
        ..flight = flight
        ..power = power
        ..reach = reach,
    );
  }

  /// Walkers and drivers hear it; not more often than every couple of seconds.
  void _heard(Vec2 at, double radius) {
    if (sim.time - _lastAlarm < 2) return;
    _lastAlarm = sim.time;
    sim.alarm(at, radius);
  }

  /// Nothing a bullet stops at lies between [a] and [b].
  bool lineOfSight(Vec2 a, Vec2 b) => _collision.clearLine(a, b, ignore: _shotIgnore);

  static Vec2 _unit(Vec2 v) {
    final l = v.length;
    return l > 1e-9 ? v * (1 / l) : const Vec2(0, -1);
  }

  // ---------------------------------------------------------------- shots

  void _shots() {
    for (final s in shots) {
      if (s.kind == ShotKind.grenade) {
        s.left -= _dt;
        final t = (1 - s.left / s.flight).clamp(0.0, 1.0);
        s.pos = s.from + (s.to - s.from) * t;
        if (s.left <= 0) {
          s.done = true;
          final spec = Balance.weapons[WeaponKind.grenade]!;
          blast(s.to, spec.radius * s.reach, spec.damage * s.power, by: s.team);
        }
        continue;
      }
      final step = math.min(s.vel.length * _dt, s.left);
      final dir = _unit(s.vel);
      var to = s.pos + dir * step;
      final wall = s.overWalls ? to : _collision.move(s.pos, to, 0.05, ignore: _shotIgnore);
      final hitWall = (wall - to).length > 1e-6;
      if (hitWall) to = wall;
      if (_hitAlong(s, s.pos, to)) {
        s.done = true;
        continue;
      }
      s.pos = to;
      s.left -= step;
      if (hitWall || s.left <= 1e-6) {
        s.done = true;
        if (s.kind == ShotKind.rocket || s.kind == ShotKind.shell) {
          final spec = Balance.weapons[s.weapon]!;
          blast(s.pos, spec.radius * s.reach, spec.damage * s.power, by: s.team);
        }
      }
    }
    shots.removeWhere((s) => s.done);
  }

  /// Finds the first thing on the segment and hits it. True if something was hit.
  bool _hitAlong(Shot s, Vec2 a, Vec2 b) {
    final seg = b - a;
    final len = seg.length;
    if (len < 1e-9) return false;
    var bestT = double.infinity;
    void Function()? hit;
    final spec = Balance.weapons[s.weapon]!;
    final damage = spec.damage * s.power;

    void person(Vec2 p, double r, void Function() onHit) {
      if (!_near(p, a, len + 2)) return;
      final t = _segCircle(a, seg, len, p, r);
      if (t != null && t < bestT) {
        bestT = t;
        hit = onHit;
      }
    }

    // People on foot.
    if (s.team != Team.player) {
      for (final p in sim.players) {
        if (p.vehicleId == null && !p.untouchable) person(p.pos, 0.5, () => hurtPlayer(p, damage));
      }
    }
    if (s.owner != null) {
      for (final p in sim.players) {
        if (identical(p, s.owner) || p.untouchable) continue;
        person(p.pos, 0.45, () => hurtPlayer(p, damage, by: s.owner));
      }
    }
    for (final ac in actors) {
      if (ac.dead || ac.vehicleId != null || ac.team == s.team) continue;
      person(ac.pos, 0.5, () => _hurtActor(ac, damage, s.team, s.shooter));
    }
    for (final w in sim.pedestrians.walkers) {
      if (w.dead) continue;
      person(w.pos, 0.45, () => _hurtWalker(w, damage, byPlayer: s.team == Team.player, by: s.owner));
    }
    // Vehicles: walk the segment.
    for (final v in sim.vehicles) {
      if (v.id == s.fromVehicle || !_near(v.pos, a, len + v.spec.length)) continue;
      if (s.team != Team.player && !_occupiedByPlayer(v) && !v.wreck) continue;
      final n = math.max(1, (len / 0.35).ceil());
      for (var i = 0; i <= n; i++) {
        final t = len * i / n;
        if (t >= bestT) break;
        final q = a + seg * (t / len);
        if (v.hullContains(q, 0.05)) {
          bestT = t;
          hit = () {
            if (s.kind == ShotKind.rocket || s.kind == ShotKind.shell) return;
            damageVehicle(v, damage, spec.damageKind, q);
          };
          break;
        }
      }
    }
    if (hit == null) return false;
    hit!();
    if (s.kind == ShotKind.rocket || s.kind == ShotKind.shell) {
      blast(a + seg * (bestT / len), spec.radius * s.reach, damage, by: s.team);
    }
    return true;
  }

  bool _occupiedByPlayer(VehicleState v) =>
      sim.players.any((p) => p.vehicleId == v.id) || actors.any((a) => a.vehicleId == v.id && !a.dead);

  static bool _near(Vec2 p, Vec2 q, double r) => (p.x - q.x).abs() < r && (p.y - q.y).abs() < r;

  /// Distance along a segment to where it enters a circle, if it does.
  static double? _segCircle(Vec2 a, Vec2 seg, double len, Vec2 c, double r) {
    final d = seg * (1 / len);
    final f = a - c;
    final b = f.x * d.x + f.y * d.y;
    final cc = f.x * f.x + f.y * f.y - r * r;
    if (cc <= 0) return 0;
    final disc = b * b - cc;
    if (disc < 0) return null;
    final t = -b - math.sqrt(disc);
    return t >= 0 && t <= len ? t : null;
  }

  // ---------------------------------------------------------------- damage

  /// Blast at [at]: damage falls to 40 % at the edge of [radius] (plan §8.3).
  /// [by] is the side whose shot or mine it was, if any.
  void blast(Vec2 at, double radius, double damage, {Team? by}) {
    blasts.add(Blast(at, radius));
    for (final v in List.of(sim.vehicles)) {
      if (!_near(v.pos, at, radius + v.spec.length)) continue;
      final d = v.hullDistance(at);
      if (d >= radius) continue;
      damageVehicle(v, damage * (1 - 0.6 * d / radius), DamageKind.blast, at);
    }
    double falloff(Vec2 p) {
      final d = (p - at).length;
      return d >= radius ? 0 : damage * (1 - 0.6 * d / radius);
    }

    // Thrown back and stunned (plan Z2a), harder near the centre.
    double share(Vec2 p) => math.max(0, 1 - (p - at).length / radius);
    Vec2 away(Vec2 p) => _unit(p - at);
    for (final p in sim.players) {
      if (p.vehicleId != null) continue;
      if (share(p.pos) > 0 && !p.untouchable && p.roof == null) {
        p.knock(away(p.pos), Balance.blastPush * share(p.pos), Balance.stunTime);
      }
      hurtPlayer(p, falloff(p.pos));
    }
    for (final a in actors) {
      if (a.dead || a.vehicleId != null) continue;
      if (share(a.pos) > 0) a.knock(away(a.pos), Balance.blastPush * share(a.pos), Balance.stunTime);
      _hurtActor(a, falloff(a.pos), by);
    }
    for (final w in sim.pedestrians.walkers) {
      if (w.dead) continue;
      if (share(w.pos) > 0) {
        sim.pedestrians.knock(w, at, away(w.pos), Balance.blastPush * share(w.pos), Balance.stunTime);
      }
      _hurtWalker(w, falloff(w.pos), byPlayer: by == Team.player);
    }
    for (final m in List.of(mines)) {
      // Mines nearby go off too.
      if ((m.pos - at).length < radius * 0.6 && m.arm <= 0) {
        mines.remove(m);
        blast(m.pos, Balance.mineRadius, Balance.mineDamage, by: Team.player);
      }
    }
    _lastAlarm = -99;
    _heard(at, Balance.blastHeard);
  }

  /// Damage to a vehicle by kind (plan §8.2): HP, the zone hit, fire.
  void damageVehicle(VehicleState v, double amount, DamageKind kind, Vec2 at) {
    if (v.wreck || amount <= 0) return;
    if (kind == DamageKind.fire) {
      v.scorch = v.sinceFlame < Balance.fireGap ? v.scorch + v.sinceFlame : 0;
      v.sinceFlame = 0;
    }
    final eff = amount * damageFactor(kind, v.toughness, exposure: v.scorch);
    if (kind == DamageKind.fire && v.toughness == Toughness.normal && v.scorch >= Balance.igniteAfterFlame) _ignite(v);
    if (eff <= 0) return;
    v.hp = math.max(0, v.hp - eff);
    v.wear[v.zoneAt(at).index] += eff;
    if (v.hp < v.spec.hp * Balance.burnBelow) _ignite(v);
    // A driven car that is shot at: the driver flees, or gets out if it burns.
    final car = sim.traffic.carOf(v.id);
    if (car != null) {
      if (v.burning) {
        sim.traffic.release(v.id);
        v.speed = 0;
        sim.pedestrians.addRunner(v.local(0, -(v.spec.width / 2 + 0.6)), at, _collision);
      } else {
        car.fleeing = true;
      }
    }
  }

  void _ignite(VehicleState v) {
    // Trams and trains do not burn: at no health left they stand as a wreck.
    if (v.spec.rail) {
      if (v.hp <= 0) v.wreck = true;
      return;
    }
    if (v.burning || v.wreck) return;
    v.burning = true;
    if (sim.players.any((p) => p.vehicleId == v.id)) sim.events.add(SimEvent(SimEventKind.burning, vehicle: v.kind));
  }

  void _hurtActor(Actor a, double amount, Team? by, [int shooter = -1]) {
    if (a.dead || amount <= 0) return;
    a.hp -= amount;
    a.alert = Balance.alertTime;
    if (by == Team.player) a.hits++;
    if (a.kind == ActorKind.hostile && a.hp > 0 && !a.fled && a.hp < a.maxHp * Balance.hostileFleeHp) {
      // Badly hurt: it runs for a while, once.
      a
        ..fled = true
        ..fleeing = Balance.hostileFleeTime;
      _shout(a, Shout.flee, sure: true);
    }
    if (a.kind == ActorKind.cop && by == Team.player) {
      sim.law.crime(a.hp > 0 ? Crime.copHit : Crime.copKilled, a.pos, seen: a.hp > 0);
    }
    if (a.hp > 0) return;
    a.dead = true;
    if (a.kind == ActorKind.hostile && by == Team.player) {
      for (final p in sim.players) {
        p.money += Balance.hostileReward / sim.players.length;
      }
      sim.influence.add(a.pos, Balance.influenceKill);
      for (final c in crew) {
        if (c.id == shooter) gainXp(c, Balance.crewXpKill);
      }
    }
    if (a.kind == ActorKind.crew) {
      // Fallen, not gone: back at the bar after the next job, one level down.
      records.add(CrewRecord(a.name, math.max(1, a.level - 1), a.weapon));
      sim.events.add(const SimEvent(SimEventKind.crewDown));
    }
  }

  // ---------------------------------------------------------------- crew progression (plan M7 §2.1)

  /// Adds experience; a member levels up on the thresholds in [Balance.crewXpLevels].
  void gainXp(Actor a, int amount) {
    a.xp += amount;
    while (a.level < Balance.crewLevelMax && a.xp >= Balance.crewXpLevels[a.level - 1]) {
      setLevel(a, a.level + 1);
      sim.events.add(SimEvent(SimEventKind.crewLevelUp, amount: a.level.toDouble(), crewName: a.name));
    }
  }

  /// Sets a member's level and its HP; experience is raised to the level's floor.
  void setLevel(Actor a, int level) {
    final hurt = a.maxHp - a.hp;
    a.level = level.clamp(1, Balance.crewLevelMax);
    a.maxHp = Balance.crewHp + Balance.crewHpPerLevel * (a.level - 1);
    a.hp = math.max(1, a.maxHp - hurt);
    if (a.level > 1) a.xp = math.max(a.xp, Balance.crewXpLevels[a.level - 2]);
  }

  /// A job is over: the crew learns from a job done, and the fallen come back to the bar.
  void jobEnded({required bool done}) {
    if (done) {
      for (final c in crew) {
        gainXp(c, Balance.crewXpJob);
      }
    }
    for (final r in records) {
      if (r.back) continue;
      r.back = true;
      sim.events.add(SimEvent(SimEventKind.crewBack, crewName: r.name));
    }
  }

  /// A name index no crew member nor record uses.
  int freeName() {
    final used = {for (final a in crew) a.name, for (final r in records) r.name};
    var n = 0;
    while (used.contains(n)) {
      n++;
    }
    return n;
  }

  /// Hurts a walker; the player's doing is a deed for the police, and a death costs the
  /// district's goodwill and money for the family (plan Z3).
  void _hurtWalker(Walker w, double amount, {bool byPlayer = false, PlayerState? by}) {
    if (w.dead || amount <= 0) return;
    w.hp -= amount;
    if (sim.spy case final spy?) {
      if (w.hp > 0) return;
      sim.pedestrians.kill(w);
      if (by != null) spy.wrong(by);
      return;
    }
    if (w.hp > 0) {
      if (byPlayer) sim.law.crime(Crime.walkerHit, w.pos);
      return;
    }
    sim.pedestrians.kill(w);
    if (!byPlayer) return;
    sim.law.crime(Crime.walkerKilled, w.pos);
    sim.influence.add(w.pos, -Balance.walkerKillInfluence);
    for (final p in sim.players) {
      final pay = math.min(p.money, Balance.compensation / sim.players.length);
      p.money -= pay;
      if (pay > 0) sim.events.add(SimEvent(SimEventKind.compensation, amount: pay, at: w.pos));
    }
  }

  // ---------------------------------------------------------------- vehicles

  /// Crashes and running people over.
  void _impacts() {
    for (final v in sim.vehicles) {
      final at = v.hitAt;
      if (at != null) {
        if (v.hitSpeed > Balance.impactMinSpeed) {
          final dmg = (v.hitSpeed - Balance.impactMinSpeed) * Balance.impactDamage;
          damageVehicle(v, dmg, DamageKind.impact, at);
          final o = v.hitOther;
          if (o != null) damageVehicle(o, dmg, DamageKind.impact, at);
        }
        v.hitAt = null;
      }
      if (v.spec.boat || sim.traffic.carOf(v.id) != null || v.speed.abs() <= Balance.carKnockMin) continue;
      if (v.speed.abs() <= Balance.runOverSpeed) {
        _carKnock(v);
        continue;
      }
      final dmg = (v.speed.abs() - Balance.runOverSpeed) * Balance.runOverDamage;
      final driven = sim.players.any((p) => p.vehicleId == v.id && p.atHelm);
      for (final a in actors) {
        if (a.dead || a.vehicleId != null || !_near(a.pos, v.pos, v.spec.length)) continue;
        if (v.hullDistance(a.pos) < 0.4) _hurtActor(a, dmg, driven ? Team.player : null);
      }
      for (final w in sim.pedestrians.walkers) {
        if (w.dead || !_near(w.pos, v.pos, v.spec.length)) continue;
        if (v.hullDistance(w.pos) < 0.4) _hurtWalker(w, dmg, byPlayer: driven);
      }
    }
  }

  /// Fire, blowing up and wrecks.
  void _vehicles() {
    for (final v in List.of(sim.vehicles)) {
      v.sinceFlame += _dt;
      if (v.sinceFlame > Balance.fireGap) v.scorch = 0;
      if (v.wreck) {
        v.wreckAge += _dt;
        v.speed = 0;
        if (v.wreckAge > Balance.wreckTime && sim.players.every((p) => (p.pos - v.pos).length > Balance.outOfView)) {
          sim.removeVehicle(v.id);
        }
        continue;
      }
      if (!v.burning) continue;
      v.hp = math.max(0, v.hp - v.spec.hp * Balance.burnRate * _dt);
      if (v.hp > 0) continue;
      if (v.fuse < 0) v.fuse = Balance.burnFuse;
      v.fuse -= _dt;
      if (v.fuse > 0) continue;
      _explode(v);
    }
  }

  void _explode(VehicleState v) {
    v
      ..burning = false
      ..wreck = true
      ..speed = 0
      ..fuse = -1;
    sim.traffic.release(v.id);
    // Whoever is inside takes the full blast.
    for (final p in sim.players) {
      if (p.vehicleId == v.id) {
        p.vehicleId = null;
        p.atHelm = false;
        hurtPlayer(p, Balance.wreckBlastDamage);
      }
    }
    for (final a in actors) {
      if (a.vehicleId == v.id) {
        a.vehicleId = null;
        a.pos = v.pos;
        _hurtActor(a, Balance.wreckBlastDamage, null);
      }
    }
    blast(v.pos, Balance.wreckBlastRadius, Balance.wreckBlastDamage);
  }

  /// Plating from the workshop (plan §8.2); tanks cannot have it.
  void armor(VehicleState v) {
    if (!v.spec.tank && !v.spec.boat) v.armored = true;
  }

  void repair(VehicleState v) {
    if (!v.wreck) v.repair();
  }

  // ---------------------------------------------------------------- mines

  void _dropMine(VehicleState v) {
    if (mines.length >= Balance.mineMax) {
      sim.events.add(const SimEvent(SimEventKind.mineLimit));
      return;
    }
    mines.add(Mine(v.local(-v.spec.length / 2 - 1.2, 0), v.id));
  }

  void _mines() {
    for (final m in List.of(mines)) {
      if (m.arm > 0) {
        m.arm -= _dt;
        continue;
      }
      var go = false;
      for (final v in sim.vehicles) {
        if (v.spec.boat || !_near(v.pos, m.pos, v.spec.length)) continue;
        if (v.hullDistance(m.pos) < Balance.mineTrigger * 0.3) go = true;
      }
      for (final a in actors) {
        if (!a.dead && a.vehicleId == null && (a.pos - m.pos).length < Balance.mineTrigger * 0.5) go = true;
      }
      for (final w in sim.pedestrians.walkers) {
        if (!w.dead && (w.pos - m.pos).length < Balance.mineTrigger * 0.5) go = true;
      }
      if (go && mines.remove(m)) blast(m.pos, Balance.mineRadius, Balance.mineDamage, by: Team.player);
    }
  }

  // ---------------------------------------------------------------- crew

  /// Adds a crew member behind the player (the bar hires them in M5).
  Actor addCrew(int name, {int level = 1, WeaponKind weapon = WeaponKind.pistol}) {
    final p = sim.players.first;
    final at = nearestFree(
      _collision,
      p.pos - Vec2(DMath.sin(p.heading), -DMath.cos(p.heading)) * 1.5,
      Balance.personRadius,
      maxDist: 6,
    );
    final a = Actor(_nextActorId++, ActorKind.crew, at, Balance.crewHp, weapon)..name = name;
    setLevel(a, level);
    a.hp = a.maxHp;
    actors.add(a);
    return a;
  }

  /// Adds a hostile, a fare or a VIP for a job; [hp] overrides the default.
  Actor spawnActor(ActorKind kind, Vec2 at, {double? hp, WeaponKind weapon = WeaponKind.smg}) {
    final pos = nearestFree(_collision, at, Balance.personRadius, maxDist: 10);
    final a = Actor(
      _nextActorId++,
      kind,
      pos,
      hp ?? (kind == ActorKind.hostile ? Balance.hostileHp : Balance.walkerHp),
      weapon,
    );
    actors.add(a);
    return a;
  }

  List<Actor> get crew => [
    for (final a in actors)
      if (a.kind == ActorKind.crew && !a.dead) a,
  ];

  /// Fires from a fixed gun of the player's side (the base turret, M9b).
  void fireFrom(WeaponKind kind, Vec2 from, Vec2 dir) => _fire(kind, Team.player, from, dir, lawful: true);

  /// Fires as [team] (a police officer, plan Z3).
  void fireAs(WeaponKind kind, Team team, Vec2 from, Vec2 dir) => _fire(kind, team, from, dir);

  /// The crew gets out of [vehicleId] (parking it in the base garage).
  void crewOutOf(int vehicleId) => _crewOut(vehicleId);

  void _crewIn(PlayerState p, VehicleState v) {
    var seats = v.spec.seats - 1 - actors.where((a) => a.vehicleId == v.id).length;
    for (final a in crew) {
      if (seats <= 0) break;
      if (a.guard) continue;
      if (a.vehicleId != null || (a.pos - p.pos).length > Balance.crewBoardReach) continue;
      a.vehicleId = v.id;
      seats--;
    }
  }

  void _crewOut(int vehicleId) {
    final v = sim.vehicleById(vehicleId);
    var k = 0;
    for (final a in actors) {
      // A fare stays in its seat; only the crew gets out with the player.
      if (a.vehicleId != vehicleId || a.kind != ActorKind.crew) continue;
      a.vehicleId = null;
      if (v != null) {
        final side = k.isEven ? 1.0 : -1.0;
        a.pos = nearestFree(
          _collision,
          v.local(-k * 0.8, side * (v.spec.width / 2 + 0.8)),
          Balance.personRadius,
          maxDist: 6,
        );
      }
      k++;
    }
  }

  void _leaveTrail(PlayerState p) {
    if (trail.isEmpty || (trail.last - p.pos).length > 0.5) {
      trail.add(p.pos);
      if (trail.length > 240) trail.removeAt(0);
    }
  }

  /// A point [back] metres behind the player along the trail.
  Vec2 _trailBack(double back) {
    final p = sim.players.first.pos;
    var left = back;
    var prev = p;
    for (var i = trail.length - 1; i >= 0; i--) {
      final d = (trail[i] - prev).length;
      if (d >= left) return prev + (trail[i] - prev) * (left / d);
      left -= d;
      prev = trail[i];
    }
    return prev;
  }

  // ---------------------------------------------------------------- actors

  void _actors() {
    var k = 0, g = 0;
    for (final a in actors) {
      if (a.dead) {
        a.deadAge += _dt;
        continue;
      }
      if (a.cool > 0) a.cool = math.max(0, a.cool - _dt);
      if (a.alert > 0) a.alert = math.max(0, a.alert - _dt);
      a.strikeAge += _dt;
      // Stunned (plan Z2a): slides with the hit and does nothing else.
      if (a.vehicleId == null && a.stepStun(_collision, _dt)) continue;
      switch (a.kind) {
        case ActorKind.crew when a.guard && sim.base.place != null:
          _guardThink(a, g++);
        case ActorKind.crew:
          _crewThink(a, k++);
        case ActorKind.hostile:
          _hostileThink(a);
        case ActorKind.cop:
          sim.law.think(a);
        case ActorKind.fare || ActorKind.vip:
          // Passengers ride; otherwise they stand and wait.
          final v = sim.vehicleById(a.vehicleId);
          if (v != null) {
            a.pos = v.pos;
          } else {
            a.vehicleId = null;
          }
      }
    }
    actors.removeWhere((a) => a.dead && a.deadAge > Balance.deadBodyTime);
    // Keep people apart.
    for (var i = 0; i < actors.length; i++) {
      final a = actors[i];
      if (a.dead || a.vehicleId != null) continue;
      for (var j = i + 1; j < actors.length; j++) {
        final b = actors[j];
        if (b.dead || b.vehicleId != null) continue;
        final d = a.pos - b.pos;
        final len = d.length;
        if (len >= 0.9 || len < 1e-6) continue;
        final push = d * ((0.9 - len) / len / 2);
        a.pos = _collision.move(a.pos, a.pos + push, Balance.personRadius);
        b.pos = _collision.move(b.pos, b.pos - push, Balance.personRadius);
      }
    }
  }

  Vec2 _bodyPos(PlayerState p) => sim.vehicleById(p.vehicleId)?.pos ?? p.pos;

  /// A hostile shouts [s], unless it shouted a moment ago; a shout only sometimes, unless [sure].
  void _shout(Actor a, Shout s, {bool sure = false}) {
    if (a.shoutCool > 0 || (!sure && rng.nextDouble() > Balance.shoutChance)) return;
    a.shoutCool = Balance.shoutEvery;
    sim.events.add(SimEvent(SimEventKind.shout, shout: s, at: a.pos));
  }

  void _hostileThink(Actor a) {
    if (a.shoutCool > 0) a.shoutCool -= _dt;
    Vec2? target;
    PlayerState? player;
    var best = Balance.hostileSight * sim.sightScale;
    for (final p in sim.players) {
      final d = (_bodyPos(p) - a.pos).length;
      if (d < best && _notices(a, _bodyPos(p))) {
        best = d;
        target = _bodyPos(p);
        player = p.vehicleId == null ? p : null;
      }
    }
    for (final c in actors) {
      if (c.dead || c.team != Team.player || c.vehicleId != null) continue;
      final d = (c.pos - a.pos).length;
      if (d < best && _notices(a, c.pos)) {
        best = d;
        target = c.pos;
        player = null;
      }
    }
    if (target == null) {
      a.fleeing = 0;
      _strollAbout(a);
      return;
    }
    if (a.alert <= 0) _shout(a, a.angry ? Shout.spotAngry : Shout.spot, sure: true);
    a.alert = Balance.alertTime;
    final dir = _unit(target - a.pos);
    if (a.fleeing > 0) {
      a.fleeing -= _dt;
      a.heading = Sim.headingOf(dir * -1);
      a.pos = _collision.move(a.pos, a.pos - dir * (Balance.hostileSpeed * _dt), Balance.personRadius);
      return;
    }
    a.heading = Sim.headingOf(dir);
    // Close in, it fights with fists (plan Z2a).
    if (best < Balance.fistsRange) {
      if (best > Balance.meleeReach * 0.8) {
        a.pos = _collision.move(a.pos, a.pos + dir * (Balance.hostileSpeed * _dt), Balance.personRadius);
      }
      if (a.cool <= 0 && best <= Balance.meleeReach + Balance.personRadius) {
        a
          ..strike = a.strike == Strike.left ? Strike.right : Strike.left
          ..strikeAge = 0
          ..cool = Balance.hostilePunchEvery;
        _blowAt(a.pos, dir, Team.enemy, Balance.hostilePunch, Balance.meleePush, Balance.stunTime, player: player);
      }
      return;
    }
    if (best > Balance.hostileKeep) {
      a.pos = _collision.move(a.pos, a.pos + dir * (Balance.hostileSpeed * _dt), Balance.personRadius);
    }
    if (best < Balance.hostileShootRange && a.cool <= 0 && lineOfSight(a.pos, target)) {
      _fire(a.weapon, Team.enemy, a.pos + dir * 0.6, dir);
      a.cool = Balance.hostileCooldown;
      _shout(a, a.angry ? Shout.fireAngry : Shout.fire);
    }
  }

  void _strollAbout(Actor a) {
    if (a.strollWait > 0) {
      a.strollWait -= _dt;
      return;
    }
    final s = a.stroll;
    if (s == null || (s - a.pos).length < 0.5) {
      final ang = rng.nextDouble() * 2 * math.pi;
      a.stroll = a.home + Vec2(DMath.sin(ang), -DMath.cos(ang)) * (rng.nextDouble() * 12);
      a.strollWait = 1 + rng.nextDouble() * 3;
      return;
    }
    final dir = _unit(s - a.pos);
    final next = _collision.move(a.pos, a.pos + dir * (Balance.hostileWalk * _dt), Balance.personRadius);
    if ((next - a.pos).length < Balance.hostileWalk * _dt * 0.3) a.stroll = null;
    a.pos = next;
    a.heading = Sim.headingOf(dir);
  }

  void _crewThink(Actor a, int index) {
    if (a.vehicleId != null) {
      final v = sim.vehicleById(a.vehicleId);
      if (v == null) {
        a.vehicleId = null;
        return;
      }
      a.pos = v.pos;
      _crewShoot(a, Balance.crewPassengerCooldown * _faster(a));
      return;
    }
    final player = sim.players.first;
    final goal = _trailBack(Balance.crewSpacing * (index + 1));
    final toPlayer = (_bodyPos(player) - a.pos).length;
    if (toPlayer > Balance.crewCatchUp && player.vehicleId == null) {
      a.pos = nearestFree(_collision, goal, Balance.personRadius, maxDist: 4);
    } else {
      final d = goal - a.pos;
      if (d.length > 0.6) {
        final dir = _unit(d);
        final speed = math.min(Balance.crewSpeed, d.length * 3);
        a.pos = _collision.move(a.pos, a.pos + dir * (speed * _dt), Balance.personRadius);
        a.heading = Sim.headingOf(dir);
      }
    }
    _crewShoot(a, Balance.crewCooldown * _faster(a));
  }

  /// A guard walks to its post by the base door and shoots from there.
  void _guardThink(Actor a, int index) {
    a.vehicleId = null;
    final post = sim.base.guardPost(index);
    final d = post - a.pos;
    if (d.length > 30) {
      a.pos = nearestFree(_collision, post, Balance.personRadius, maxDist: 4);
    } else if (d.length > 0.6) {
      final dir = _unit(d);
      a.pos = _collision.move(
        a.pos,
        a.pos + dir * (math.min(Balance.crewSpeed, d.length * 3) * _dt),
        Balance.personRadius,
      );
      a.heading = Sim.headingOf(dir);
    }
    _crewShoot(a, Balance.crewCooldown * _faster(a));
  }

  static double _faster(Actor a) => 1 - Balance.crewFasterPerLevel * (a.level - 1);

  void _crewShoot(Actor a, double cooldown) {
    if (a.cool > 0) return;
    Actor? foe;
    var best = Balance.crewSight * sim.sightScale;
    for (final h in actors) {
      if (h.dead || h.kind != ActorKind.hostile) continue;
      final d = (h.pos - a.pos).length;
      if (d < best && lineOfSight(a.pos, h.pos)) {
        best = d;
        foe = h;
      }
    }
    if (foe == null) return;
    final dir = _unit(foe.pos - a.pos);
    a.heading = Sim.headingOf(dir);
    final v = sim.vehicleById(a.vehicleId);
    _fire(
      a.weapon,
      Team.player,
      a.pos + dir * (v != null ? v.spec.width / 2 + 0.4 : 0.6),
      dir,
      fromVehicle: v?.id ?? -1,
      steadier: 1 - Balance.crewSteadierPerLevel * (a.level - 1),
      shooter: a.id,
    );
    a.cool = cooldown;
  }

  // ---------------------------------------------------------------- patrols

  void _initPatrols() {
    final net = sim.net;
    if (net.walks.isEmpty) return;
    final r = Rng(sim.worldSeed ^ 0x7F4A7C15);
    final cand = [
      for (final w in net.walks)
        if (w.rank <= 3 && w.length > 20) w.id,
    ];
    if (cand.isEmpty) return;
    final used = <int>{};
    for (var i = 0; i < Balance.patrolAreas && used.length < cand.length; i++) {
      final id = cand[r.nextInt(cand.length)];
      if (!used.add(id)) continue;
      final w = net.walks[id];
      _patrols.add(_Patrol(w.path.at(w.length / 2)));
    }
  }

  void _patrol() {
    for (var i = 0; i < _patrols.length; i++) {
      final pa = _patrols[i];
      if (pa.cooldown > 0) pa.cooldown -= _dt * 30;
      var d = double.infinity;
      for (final p in sim.players) {
        d = math.min(d, (_bodyPos(p) - pa.centre).length);
      }
      pa.group.removeWhere((a) => !actors.contains(a));
      final alive = pa.group.where((a) => !a.dead).toList();
      if (pa.group.isNotEmpty && alive.isEmpty) {
        pa.group.clear();
        pa.cooldown = Balance.patrolRespawn;
        continue;
      }
      if (alive.isNotEmpty && d > Balance.patrolSleep) {
        actors.removeWhere(pa.group.contains);
        pa.group.clear();
        continue;
      }
      if (pa.group.isEmpty && pa.cooldown <= 0 && d < Balance.patrolWake && d > Balance.patrolMinDistance) {
        var n = Balance.patrolGroupMin + rng.nextInt(Balance.patrolGroupMax - Balance.patrolGroupMin + 1);
        // The player's districts are quieter (M9a).
        if (sim.influence.ownedAt(pa.centre)) n = Balance.ownedPatrolGroup;
        for (var k = 0; k < n; k++) {
          final ang = rng.nextDouble() * 2 * math.pi;
          final at = nearestFree(
            _collision,
            pa.centre + Vec2(DMath.sin(ang), -DMath.cos(ang)) * 2.5,
            Balance.personRadius,
            maxDist: 8,
          );
          final a = Actor(_nextActorId++, ActorKind.hostile, at, Balance.hostileHp, WeaponKind.smg)
            ..area = i
            ..home = pa.centre;
          actors.add(a);
          pa.group.add(a);
        }
      }
    }
  }

  // ---------------------------------------------------------------- pickups

  void _initPickups() {
    final n = (_spots.length * Balance.pickupShare).round();
    if (n == 0) return;
    // A partial shuffle seeded by the world: the same spots for the same world.
    final r = Rng(sim.worldSeed ^ 0x1B873593);
    final idx = [for (var i = 0; i < _spots.length; i++) i];
    for (var i = 0; i < n; i++) {
      final j = i + r.nextInt(idx.length - i);
      final t = idx[i];
      idx[i] = idx[j];
      idx[j] = t;
      activePickups.add(idx[i]);
    }
  }

  /// What spot [i] holds: a vest, or ammunition for a weapon (fixed by the world seed).
  WeaponKind? pickupContent(int i) {
    final h = Rng(sim.worldSeed ^ (i * 0x9E3779B1)).nextDouble();
    if (h < Balance.pickupVestShare) return null;
    final k = ((h - Balance.pickupVestShare) / (1 - Balance.pickupVestShare) * handWeapons.length).floor();
    return handWeapons[k.clamp(0, handWeapons.length - 1)];
  }

  void _pickups() {
    const dt = _dt * 6;
    for (final e in takenPickups.entries.toList()) {
      final left = e.value - dt;
      if (left <= 0) {
        takenPickups.remove(e.key);
        activePickups.add(e.key);
      } else {
        takenPickups[e.key] = left;
      }
    }
    for (final p in sim.players) {
      if (p.vehicleId != null || p.roof != null) continue;
      for (final i in activePickups.toList()) {
        final s = _spots[i];
        if (!_near(s.pos, p.pos, Balance.pickupReach) || (s.pos - p.pos).length > Balance.pickupReach) continue;
        take(p, i);
      }
    }
  }

  /// Picks up spot [i]: ammunition or a vest; the spot fills again later.
  void take(PlayerState p, int i) {
    if (!activePickups.remove(i)) return;
    takenPickups[i] = Balance.pickupRespawn;
    final w = pickupContent(i);
    if (w == null) {
      p.armor = math.min(Balance.vestMax, p.armor + Balance.pickupVest);
    } else {
      final spec = Balance.weapons[w]!;
      p.ammo[w] = math.min(spec.ammoCap, (p.ammo[w] ?? 0) + spec.pack);
    }
    sim.events.add(SimEvent(SimEventKind.pickedUp, weapon: w));
  }

  // ---------------------------------------------------------------- state

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(rng.state);
    addInt(shots.length);
    addInt(mines.length);
    addInt(activePickups.length);
    for (final a in actors) {
      addInt(a.id);
      addDouble(a.pos.x);
      addDouble(a.pos.y);
      addDouble(a.hp);
      addDouble(a.stunLeft);
    }
  }

  Map<String, Object> toJson() => {
    'taken': {for (final e in takenPickups.entries) '${e.key}': e.value},
    'crew': [
      for (final a in crew)
        {'n': a.name, 'hp': a.hp, 'w': a.weapon.name, 'lv': a.level, 'xp': a.xp, if (a.guard) 'g': true},
    ],
    'records': [
      for (final r in records) {'n': r.name, 'lv': r.level, 'w': r.weapon.name, 'back': r.back},
    ],
  };

  void loadJson(Map<String, Object?> json) {
    final taken = (json['taken'] as Map?)?.cast<String, Object?>() ?? const {};
    for (final e in taken.entries) {
      final i = int.parse(e.key);
      activePickups.remove(i);
      takenPickups[i] = (e.value! as num).toDouble();
    }
    // The crew comes back next to the player.
    WeaponKind weapon(Object? name) => WeaponKind.values.asNameMap()[name] ?? WeaponKind.pistol;
    for (final c in ((json['crew'] as List?) ?? const []).cast<Map<String, Object?>>()) {
      final a = addCrew(c['n'] as int? ?? 0, level: c['lv'] as int? ?? 1, weapon: weapon(c['w']));
      a
        ..guard = c['g'] as bool? ?? false
        ..xp = math.max(a.xp, c['xp'] as int? ?? 0)
        ..hp = math.min(a.maxHp, (c['hp'] as num?)?.toDouble() ?? a.maxHp);
    }
    for (final r in ((json['records'] as List?) ?? const []).cast<Map<String, Object?>>()) {
      records.add(
        CrewRecord(r['n'] as int? ?? 0, r['lv'] as int? ?? 1, weapon(r['w']))..back = r['back'] as bool? ?? false,
      );
    }
  }
}
