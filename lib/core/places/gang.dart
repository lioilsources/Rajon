import 'dart:math' as math;

import '../balance.dart';
import '../combat/combat.dart';
import '../combat/weapons.dart';
import '../rng.dart';
import '../sim.dart';
import '../vec2.dart';
import 'base.dart';
import '../dmath.dart';

/// A raid on the way or under way.
class Raid {
  Raid(this.at, this.district, {required this.onBase, required this.size});

  final Vec2 at;

  /// The district raided, or -1 when it is the base.
  final int district;
  final bool onBase;
  final int size;

  /// Seconds of warning left; then the fight, [left] seconds long.
  double warning = Balance.raidWarning;
  double left = Balance.raidDuration;
  final List<Actor> raiders = [];

  /// Cars still bringing raiders: vehicle id, how many ride in it, seconds on the road.
  final List<RaidCar> cars = [];
  bool get started => warning <= 0;
}

/// A gang car on its way to a raid.
class RaidCar {
  RaidCar(this.vehicleId, this.riders);

  final int vehicleId;
  final int riders;
  double driven = 0, still = 0;
}

/// The rival gang (M9c, plan 06 §4): its seat in the district farthest from the
/// start, raids on the player's base and districts, and the assault on the seat.
class Gang {
  Gang(this.sim) : rng = Rng(sim.worldSeed ^ 0x6A9C1E37) {
    final d = sim.world?.districts.districts ?? const [];
    if (d.isEmpty) return;
    var best = 0;
    for (var i = 1; i < d.length; i++) {
      if ((d[i].center - sim.spawnPoint).length > (d[best].center - sim.spawnPoint).length) best = i;
    }
    hqDistrict = best;
    // The seat stands by the road nearest the district's heart.
    final nodes = sim.world!.roads.nodes;
    var seat = d[best].center;
    var bestD = double.infinity;
    for (final n in nodes) {
      final dd = (n.pos - d[best].center).length;
      if (dd < bestD) {
        bestD = dd;
        seat = n.pos;
      }
    }
    hq = seat;
  }

  final Sim sim;
  final Rng rng;

  /// The gang's seat and its district (index), or null on a map without districts.
  Vec2? hq;
  int hqDistrict = -1;

  /// The game day the next raid may come, and the hour it starts.
  int raidDay = 1;
  double raidHour = -1;

  /// Lying low after losing the seat until this game day.
  int restUntil = 0;
  int beaten = 0;

  Raid? raid;
  final List<Actor> defenders = [];

  int get _day => sim.calendar.days.floor();
  double get _hour => (sim.calendar.days - _day) * 24;

  /// Where the player should look: the raid's target.
  Vec2? get target => raid?.at;

  void step() {
    if (hq == null || sim.tick % 6 != 0) return;
    const dt = 6 * Balance.tickDt;
    _seat();
    final r = raid;
    if (r != null) return _runRaid(r, dt);
    if (_day < raidDay || _day < restUntil) return;
    if (raidHour < 0) raidHour = Balance.raidHourMin + rng.nextDouble() * (Balance.raidHourMax - Balance.raidHourMin);
    if (_hour < raidHour) return;
    raidDay = _day + 1;
    raidHour = -1;
    _plan();
  }

  void _plan() {
    final inf = sim.influence;
    final base = sim.base.place;
    final owned = [
      for (var i = 0; i < inf.values.length; i++)
        if (inf.owned(i)) i,
    ];
    if (base == null && owned.isEmpty) return;
    final size = math.min(Balance.raidMax, Balance.raidMin + _day ~/ Balance.raidGrowthDays);
    final onBase = base != null && (owned.isEmpty || rng.nextDouble() < 0.5);
    if (onBase) {
      raid = Raid(base.door, inf.at(base.door), onBase: true, size: size);
    } else {
      final i = owned[rng.nextInt(owned.length)];
      raid = Raid(inf.map.districts[i].center, i, onBase: false, size: size);
    }
    sim.events.add(SimEvent(SimEventKind.raidWarning, district: _districtId(raid!), atBase: onBase));
  }

  String? _districtId(Raid r) => r.district < 0 ? null : sim.influence.map.districts[r.district].id;

  bool _playerNear(Vec2 at) =>
      sim.players.any((p) => ((sim.vehicleById(p.vehicleId)?.pos ?? p.pos) - at).length < Balance.raidNear);

  void _runRaid(Raid r, double dt) {
    if (!r.started) {
      r.warning -= dt;
      if (r.warning > 0) return;
      if (!_playerNear(r.at)) return _resolveAway(r);
      final byCar = _sendCars(r);
      for (var k = byCar; k < r.size; k++) {
        final ang = rng.nextDouble() * 2 * math.pi;
        _raider(r, r.at + Vec2(DMath.sin(ang), -DMath.cos(ang)) * Balance.raidSpawnDistance);
      }
      sim.events.add(SimEvent(SimEventKind.raidStart, district: _districtId(r), atBase: r.onBase));
      return;
    }
    r.left -= dt;
    _unload(r, dt);
    // Raiders head for the target; once there they hold it.
    for (final a in r.raiders) {
      if (!a.dead && (a.pos - r.at).length > 6) a.stroll = r.at;
    }
    if (r.cars.isEmpty && r.raiders.every((a) => a.dead)) return _won(r);
    if (r.left <= 0) {
      _clearRaid(r);
      _lost(r);
    }
  }

  Actor _raider(Raid r, Vec2 at, {double hp = Balance.hostileHp}) {
    final a = sim.combat.spawnActor(ActorKind.hostile, at, hp: hp)..home = r.at;
    r.raiders.add(a);
    return a;
  }

  /// Puts gang cars on roads leading to the target; returns how many raiders ride.
  /// The shortest drives win; a road that only leads round about is left out.
  int _sendCars(Raid r) {
    final net = sim.net;
    final routes = <(double, int, List<int>)>[];
    for (final li in net.lanesNear(r.at, Balance.raidCarTo)) {
      final start = net.lanes[li].path.at(0);
      if (!_carStart(start, r.at)) continue;
      final route = sim.traffic.routeTo(li, r.at, Balance.raidCarStop);
      if (route == null) continue;
      var length = net.lanes[li].length;
      for (final cid in route) {
        length += net.connectors[cid].length + net.lanes[net.connectors[cid].toLane].length;
      }
      if (length > Balance.raidCarDetour * (start - r.at).length) continue;
      routes.add((length, li, route));
    }
    routes.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    final cars = (r.size / Balance.raidCarSeats).ceil();
    var riding = 0;
    final used = <int>{};
    for (final (_, li, route) in routes) {
      if (r.cars.length >= cars || riding >= r.size) break;
      if (!used.add(net.lanes[li].edge)) continue;
      final c = sim.traffic.addCar(sim, r.cars.length.isEven ? VehicleKind.van : VehicleKind.sedan, li, 1, speed: 6)
        ..kept = true
        ..fleeing = true;
      c.route.addAll(route);
      // The first turn is already picked from the lane's end.
      if (route.isNotEmpty) c.next = c.route.removeAt(0);
      final n = math.min(Balance.raidCarSeats, r.size - riding);
      r.cars.add(RaidCar(c.vehicle.id, n));
      riding += n;
    }
    return riding;
  }

  bool _carStart(Vec2 p, Vec2 target) {
    final d = (p - target).length;
    if (d < Balance.raidCarFrom || d > Balance.raidCarTo) return false;
    return sim.players.any((pl) => (pl.pos - p).length < Balance.raidCarViewer);
  }

  /// Cars that have arrived, stalled or been shot up let their raiders out.
  void _unload(Raid r, double dt) {
    for (final car in List.of(r.cars)) {
      final v = sim.vehicleById(car.vehicleId);
      car.driven += dt;
      if (v != null) car.still = v.speed.abs() < 0.5 ? car.still + dt : 0;
      final out =
          v == null ||
          v.wreck ||
          v.burning ||
          (v.pos - r.at).length < Balance.raidCarStop ||
          car.driven > Balance.raidCarDrive ||
          car.still > Balance.raidCarStill;
      if (!out) continue;
      r.cars.remove(car);
      if (v == null) continue;
      sim.traffic.release(v.id);
      v.speed = 0;
      final hurt = v.wreck || v.burning;
      for (var k = 0; k < car.riders; k++) {
        final side = k.isEven ? 1.0 : -1.0;
        _raider(
          r,
          v.local(-k * 0.9, side * (v.spec.width / 2 + 0.9)),
          hp: hurt ? Balance.hostileHp / 2 : Balance.hostileHp,
        );
      }
    }
  }

  void _clearRaid(Raid r) {
    sim.combat.actors.removeWhere(r.raiders.contains);
    for (final car in r.cars) {
      final c = sim.traffic.carOf(car.vehicleId);
      if (c != null) c.kept = false;
    }
    r.cars.clear();
  }

  /// Nobody there to fight: the guards, the turret, the wall and the medic decide.
  void _resolveAway(Raid r) {
    var defence = 0.0;
    if (r.onBase) {
      final b = sim.base;
      defence += Balance.defenceGuard * sim.combat.crew.where((a) => a.guard).length;
      if (b.built.contains(BaseUpgrade.turret)) defence += Balance.defenceTurret;
      if (b.built.contains(BaseUpgrade.wall)) defence += Balance.defenceWall;
      if (b.built.contains(BaseUpgrade.medic)) defence += Balance.defenceMedic;
    } else {
      final v = sim.influence.values[r.district];
      defence += math.max(0, (v - Balance.influenceOwned) / Balance.defenceInfluenceStep);
    }
    final chance = defence / (defence + r.size);
    rng.nextDouble() < chance ? _won(r) : _lost(r);
  }

  void _won(Raid r) {
    raid = null;
    for (final p in sim.players) {
      p.money += Balance.raidReward / sim.players.length;
    }
    if (r.district >= 0) sim.influence.add(r.at, Balance.raidWinInfluence);
    sim.events.add(
      SimEvent(SimEventKind.raidRepelled, district: _districtId(r), atBase: r.onBase, amount: Balance.raidReward),
    );
  }

  void _lost(Raid r) {
    raid = null;
    if (r.district >= 0) sim.influence.add(r.at, -Balance.raidLossInfluence);
    if (r.onBase) {
      final s = sim.base.stash;
      s.updateAll((_, n) => n - (n * Balance.raidStashLoss).ceil());
      s.removeWhere((_, n) => n <= 0);
    }
    sim.events.add(SimEvent(SimEventKind.raidLost, district: _districtId(r), atBase: r.onBase));
  }

  /// The seat's defenders wake as the player comes; taking the seat beats the gang.
  void _seat() {
    final seat = hq!;
    var d = double.infinity;
    for (final p in sim.players) {
      d = math.min(d, ((sim.vehicleById(p.vehicleId)?.pos ?? p.pos) - seat).length);
    }
    if (defenders.isNotEmpty) {
      if (defenders.every((a) => a.dead)) {
        defenders.clear();
        _beaten();
      } else if (d > Balance.hqSleep) {
        sim.combat.actors.removeWhere(defenders.contains);
        defenders.clear();
      }
      return;
    }
    if (_day < restUntil || d > Balance.hqWake) return;
    for (var k = 0; k < Balance.hqDefenders; k++) {
      final ang = k * 2 * math.pi / Balance.hqDefenders;
      final a = sim.combat.spawnActor(
        ActorKind.hostile,
        seat + Vec2(DMath.sin(ang), -DMath.cos(ang)) * (4 + k % 3 * 3),
        hp: Balance.hqHp,
        weapon: k.isEven ? WeaponKind.smg : WeaponKind.pistol,
      )..home = seat;
      defenders.add(a);
    }
  }

  void _beaten() {
    beaten++;
    restUntil = _day + Balance.gangRestDays;
    raidDay = math.max(raidDay, restUntil);
    final r = raid;
    if (r != null) {
      _clearRaid(r);
      raid = null;
    }
    for (final p in sim.players) {
      p.money += Balance.hqReward / sim.players.length;
    }
    sim.influence.add(hq!, Balance.influenceMax);
    sim.events.add(const SimEvent(SimEventKind.gangBeaten, amount: Balance.hqReward));
  }

  void fingerprint(void Function(int) addInt) {
    addInt(rng.state);
    addInt(raidDay);
    addInt(restUntil);
    addInt(beaten);
    addInt(raid == null ? 0 : 1 + raid!.raiders.length);
  }

  /// A raid under way is not kept (its people are not saved); its day is spent.
  Map<String, Object?> toJson() => {'rng': rng.state, 'day': raidDay, 'rest': restUntil, 'beaten': beaten};

  void loadJson(Map<String, Object?>? json) {
    if (json == null) {
      raidDay = math.max(1, _day + 1);
      return;
    }
    rng.state = json['rng'] as int? ?? rng.state;
    raidDay = json['day'] as int? ?? _day + 1;
    restUntil = json['rest'] as int? ?? 0;
    beaten = json['beaten'] as int? ?? 0;
  }
}
