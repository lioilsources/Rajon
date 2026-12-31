import 'dart:math' as math;

import '../balance.dart';
import '../combat/combat.dart';
import '../combat/weapons.dart';
import '../map/collision_map.dart';
import '../map/world_data.dart';
import '../rng.dart';
import '../sim.dart';
import '../traffic/traffic.dart';
import '../vec2.dart';
import '../dmath.dart';

/// What the police cares about (plan Z3), in the order of [Balance.crimeHeat].
enum Crime { speeding, carjack, gunfire, walkerHit, walkerKilled, copHit, copKilled }

/// The player's answer when caught.
enum ArrestChoice { surrender, bribe, flee }

/// [player] is caught: the level and what giving up or a bribe costs now.
class Arrest {
  Arrest(this.player, this.level, this.fine, this.bribe);

  final PlayerState player;
  final int level;
  final double fine, bribe;

  /// Seconds left to answer.
  double left = Balance.arrestAnswer;
}

/// A police car on its way to the nearest player, with officers inside.
class Chase {
  Chase(this.vehicleId, this.riders);

  final int vehicleId;
  int riders;
  double still = 0, reroute = 0;
}

/// A police car across the road at a district exit, with its officers.
class Roadblock {
  Roadblock(this.vehicleId, this.exit, this.cops);

  final int vehicleId;
  final int exit;
  final List<Actor> cops;
}

/// A road crossing a district border: where, which way the road runs, and the two districts.
class DistrictExit {
  const DistrictExit(this.pos, this.heading, this.a, this.b);

  final Vec2 pos;
  final double heading;
  final int a, b;
}

/// Wanted level, witnesses, the police on the streets and getting caught (plan Z3).
///
/// Deeds raise a heat; the heat gives the wanted level 0–5. Out of sight of the police the
/// level drops step by step. Police cars come along the roads, officers get out and run;
/// from level 3 cars block the district's exits, from level 4 the police shoots.
///
/// All players share one level: what one does counts for everybody, every officer goes for the
/// nearest player, and whoever is caught answers for all.
class Law {
  Law(this.sim) : rng = Rng(sim.worldSeed ^ 0x2545F491) {
    _initExits();
  }

  final Sim sim;
  final Rng rng;

  int wanted = 0;
  double heat = 0;

  /// Seconds the police has not seen any player.
  double unseen = 0;

  /// Seconds left in which the player cannot be caught (after running off).
  double grace = 0;

  /// The player has hurt an officer: the police shoots back whatever the level.
  bool armed = false;

  /// Waiting for the caught player's answer; the police leaves that player alone meanwhile.
  Arrest? arrest;

  /// Where the police last knew of a player: new cars and roadblocks go for whoever is nearest.
  Vec2? lastSeen;

  /// Districts with a "Wanted" poster (by index), from level 3 until the level is back to 0.
  final Set<int> posters = {};

  final List<Chase> chases = [];
  final List<Roadblock> blocks = [];
  final List<DistrictExit> exits = [];

  double _gunCool = 0, _hitCool = 0, _speedCool = 0, _megaCool = 0;

  static const double _dt = Balance.tickDt;

  Combat get _combat => sim.combat;
  CollisionMap get _collision => sim.collision;

  /// Officers on the streets.
  Iterable<Actor> get cops => _combat.actors.where((a) => a.kind == ActorKind.cop && !a.dead);

  static int levelFor(double heat) => Balance.wantedHeat.where((h) => heat >= h).length;

  /// Players the police can go for: all but the one being arrested.
  List<PlayerState> get _free => [
    for (final p in sim.players)
      if (!identical(p, arrest?.player)) p,
  ];

  /// The nearest of [from] to [at]; the earlier one when equally near.
  PlayerState _nearest(List<PlayerState> from, Vec2 at) {
    var best = from.first;
    var bestD = double.infinity;
    for (final p in from) {
      final d = (_body(p) - at).length;
      if (d < bestD) {
        best = p;
        bestD = d;
      }
    }
    return best;
  }

  /// Whom new cars and roadblocks are sent after.
  PlayerState _quarry(List<PlayerState> from) => lastSeen == null ? from.first : _nearest(from, lastSeen!);

  // ---------------------------------------------------------------- deeds and witnesses

  /// A deed at [at]; counts when somebody saw (or, for gunfire, heard) it, or [seen] says so.
  /// Returns whether it counted.
  bool crime(Crime c, Vec2 at, {bool seen = false}) {
    if (sim.spy != null) return false;
    if (_free.isEmpty) return false;
    switch (c) {
      case Crime.gunfire:
        if (_gunCool > 0) return false;
        _gunCool = Balance.gunfireEvery;
      case Crime.walkerHit:
        if (_hitCool > 0) return false;
        _hitCool = Balance.walkerHitEvery;
      default:
    }
    final heard = c == Crime.gunfire;
    if (!seen && !witnessed(at, range: heard ? Balance.crimeHeard : Balance.witnessRange, sight: !heard)) {
      return false;
    }
    final inf = sim.influence;
    final d = inf.at(at);
    var add = Balance.crimeHeat[c.index];
    if (inf.hated(d)) add *= Balance.hatedHeat;
    // In the player's own district the small things pass (plan Z3).
    if (inf.owned(d) && wanted == 0 && levelFor(heat + add) <= 1) return false;
    heat += add;
    if (c == Crime.copHit || c == Crime.copKilled) armed = true;
    unseen = 0;
    lastSeen = at;
    final level = levelFor(heat);
    if (level > wanted) _setWanted(level);
    return true;
  }

  /// Somebody saw [at]: a walker or the police within [range], with a clear view when [sight].
  bool witnessed(Vec2 at, {double range = Balance.witnessRange, bool sight = true}) {
    bool sees(Vec2 q) {
      final d = q - at;
      if (d.x.abs() > range || d.y.abs() > range || d.length > range) return false;
      return !sight || _combat.lineOfSight(q, at);
    }

    for (final w in sim.pedestrians.walkers) {
      if (!w.dead && sees(w.pos)) return true;
    }
    return policeSees(at, range: range, sight: sight);
  }

  /// An officer or a police car within [range] of [at] (with a clear view when [sight]).
  bool policeSees(Vec2 at, {double range = Balance.witnessRange, bool sight = true}) {
    bool sees(Vec2 q) {
      final d = q - at;
      if (d.x.abs() > range || d.y.abs() > range || d.length > range) return false;
      return !sight || _combat.lineOfSight(q, at);
    }

    for (final a in cops) {
      if (sees(a.pos)) return true;
    }
    for (final v in sim.vehicles) {
      if (v.kind == VehicleKind.police && !v.wreck && sees(v.pos)) return true;
    }
    return false;
  }

  void _setWanted(int level) {
    final was = wanted;
    wanted = level.clamp(0, Balance.wantedMax);
    if (wanted == was) return;
    if (wanted == 0) {
      heat = 0;
      armed = false;
      posters.clear();
      // The slate is clean: nobody has anything to answer for.
      arrest = null;
      _dismiss();
    } else {
      heat = math.max(heat, Balance.wantedHeat[wanted - 1]);
      if (wanted < was) heat = Balance.wantedHeat[wanted - 1];
    }
    if (wanted >= Balance.roadblockLevel) {
      final d = sim.influence.at(_body(_quarry(sim.players)));
      if (d >= 0) posters.add(d);
    }
    sim.events.toAll(
      SimEvent(wanted > was ? SimEventKind.wantedUp : SimEventKind.wantedDown, amount: wanted.toDouble()),
    );
  }

  /// The workshop or the police station makes the slate clean.
  void clear() {
    if (wanted == 0) return;
    _setWanted(0);
  }

  // ---------------------------------------------------------------- the step

  void step() {
    if (_gunCool > 0) _gunCool -= _dt;
    if (_hitCool > 0) _hitCool -= _dt;
    if (_speedCool > 0) _speedCool -= _dt;
    if (_megaCool > 0) _megaCool -= _dt;
    if (grace > 0) grace = math.max(0, grace - _dt);
    if (sim.players.isEmpty) return;
    _waitForAnswer();
    if (sim.tick % 15 == 0) {
      for (final (i, p) in sim.players.indexed) {
        sim.events.by = i;
        _speeding(p);
      }
      sim.events.by = null;
    }
    // One player's surroundings at a time.
    if (sim.tick % 300 == 11 && sim.traffic.autoSpawn) {
      _patrol(sim.players[(sim.tick ~/ 300) % sim.players.length]);
    }
    final free = _free;
    if (wanted == 0 || free.isEmpty) return;
    if (sim.tick % 15 == 0) {
      final seen = [
        for (final p in free)
          if (policeSees(_body(p), range: Balance.policeSight * sim.sightScale)) p,
      ];
      // With one of the players in their hands they do not give up on the rest.
      if (seen.isNotEmpty || arrest != null) {
        unseen = 0;
        if (seen.isNotEmpty) lastSeen = _body(_quarry(seen));
      } else {
        unseen += 15 * _dt;
        if (unseen >= Balance.loseTime[wanted - 1]) {
          unseen = 0;
          _setWanted(wanted - 1);
          if (wanted == 0) return;
        }
      }
    }
    if (sim.tick % 60 == 7) {
      final p = _quarry(free);
      _sendChases(p);
      _roadblocks(p);
      _dropLost();
    }
    _driveChases(free);
    for (final (i, p) in sim.players.indexed) {
      if (identical(p, arrest?.player)) continue;
      sim.events.by = i;
      _catch(p);
      _megaphone(p);
    }
    sim.events.by = null;
  }

  /// The caught player left the game, or has [Balance.arrestAnswer] seconds to choose.
  void _waitForAnswer() {
    final a = arrest;
    if (a == null) return;
    final i = sim.players.indexOf(a.player);
    if (i < 0) {
      arrest = null;
      return;
    }
    a.left -= _dt;
    if (a.left > 0) return;
    sim.events.by = i;
    answer(a.player, ArrestChoice.surrender);
    sim.events.by = null;
  }

  Vec2 _body(PlayerState p) => sim.vehicleById(p.vehicleId)?.pos ?? p.pos;

  // ---------------------------------------------------------------- speeding

  /// The speed limit (m/s) where [at] lies on a road, or null off the roads.
  double? limitAt(Vec2 at) {
    var rank = 0;
    for (final li in sim.net.lanesNear(at, 6)) {
      rank = math.max(rank, sim.net.lanes[li].rank);
    }
    if (rank == 0) return null;
    return Balance.speedLimit[rank.clamp(1, 6)]! / 3.6;
  }

  void _speeding(PlayerState p) {
    final v = sim.vehicleById(p.vehicleId);
    if (v == null || !p.atHelm || v.spec.boat || v.spec.rail || v.kind == VehicleKind.police) return;
    final limit = limitAt(v.pos);
    if (limit == null) return;
    final over = (v.speed.abs() - limit) * 3.6;
    if (over <= Balance.speedTolerance || !policeSees(v.pos)) return;
    if (wanted > 0) {
      crime(Crime.speeding, v.pos, seen: true);
      return;
    }
    if (_speedCool > 0) return;
    _speedCool = Balance.speedFineEvery;
    final fine = math.min(p.money, (Balance.speedFineBase + over * Balance.speedFinePerKmh).roundToDouble());
    p.money -= fine;
    sim.events.add(SimEvent(SimEventKind.speedFine, amount: fine, at: v.pos));
  }

  // ---------------------------------------------------------------- police cars

  int _footCopsNear(Vec2 at) {
    return cops.where((a) => a.vehicleId == null && !a.guard && (a.pos - at).length < 60).length;
  }

  void _sendChases(PlayerState p) {
    chases.removeWhere((c) {
      final v = sim.vehicleById(c.vehicleId);
      return v == null || v.wreck || v.burning;
    });
    final at = _body(p);
    final want = Balance.chaseCars[wanted] - (_footCopsNear(at) > 0 ? 1 : 0);
    if (chases.length >= want) return;
    // A patrol car about takes up the chase first.
    for (final v in sim.vehicles) {
      if (chases.length >= want) return;
      if (v.kind != VehicleKind.police || v.wreck || (v.pos - at).length > Balance.chaseFromMax) continue;
      final car = sim.traffic.carOf(v.id);
      if (car == null || car.kept || chases.any((c) => c.vehicleId == v.id)) continue;
      car
        ..kept = true
        ..fleeing = wanted >= 2;
      chases.add(Chase(v.id, Balance.chaseRiders));
      _route(car, at);
    }
    final net = sim.net;
    final routes = <(double, int, List<int>)>[];
    for (final li in net.lanesNear(at, Balance.chaseFromMax)) {
      final start = net.lanes[li].path.at(0);
      final d = (start - at).length;
      if (d < Balance.chaseFromMin || d > Balance.chaseFromMax) continue;
      // Nor out of thin air beside somebody else.
      if (sim.players.any((q) => !identical(q, p) && (start - _body(q)).length < Balance.chaseFromMin)) continue;
      final route = sim.traffic.routeTo(li, at, Balance.chaseStop);
      if (route == null) continue;
      var length = net.lanes[li].length;
      for (final cid in route) {
        length += net.connectors[cid].length + net.lanes[net.connectors[cid].toLane].length;
      }
      if (length > Balance.chaseDetour * d) continue;
      routes.add((length, li, route));
    }
    routes.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    final used = <int>{};
    for (final (_, li, route) in routes) {
      if (chases.length >= want) break;
      if (!used.add(net.lanes[li].edge)) continue;
      final c = sim.traffic.addCar(sim, VehicleKind.police, li, 1, speed: 8)
        ..kept = true
        ..fleeing = wanted >= 2;
      c.route.addAll(route);
      if (route.isNotEmpty) c.next = c.route.removeAt(0);
      chases.add(Chase(c.vehicle.id, Balance.chaseRiders));
    }
  }

  /// Keeps [Balance.patrolCars] police cars in the traffic around the player.
  void _patrol(PlayerState p) {
    final at = _body(p);
    final near = sim.vehicles
        .where((v) => v.kind == VehicleKind.police && (v.pos - at).length < Balance.bubbleRadius)
        .length;
    if (near >= Balance.patrolCars) return;
    final lanes = [
      for (final li in sim.net.lanesNear(at, Balance.chaseFromMax))
        if (sim.net.lanes[li].rank >= 3) li,
    ];
    if (lanes.isEmpty) return;
    final li = lanes[rng.nextInt(lanes.length)];
    final mid = sim.net.lanes[li].path.at(sim.net.lanes[li].length / 2);
    if (sim.players.any((q) => (q.pos - mid).length < Balance.spawnMinDistance)) return;
    sim.traffic.addFree(sim, VehicleKind.police, li, rng.nextDouble);
  }

  /// Points a police car on the road at [goal].
  void _route(TrafficCar c, Vec2 goal) {
    if (c.onConnector || c.granted) return;
    final route = sim.traffic.routeTo(c.lane, goal, Balance.chaseStop);
    if (route == null) return;
    c.route
      ..clear()
      ..addAll(route);
    c.next = c.route.isNotEmpty ? c.route.removeAt(0) : -1;
  }

  void _driveChases(List<PlayerState> free) {
    for (final c in List.of(chases)) {
      final v = sim.vehicleById(c.vehicleId);
      if (v == null || v.wreck) {
        chases.remove(c);
        continue;
      }
      final p = _nearest(free, v.pos);
      final at = _body(p);
      final pv = sim.vehicleById(p.vehicleId);
      final playerSlow = pv == null || pv.speed.abs() < Balance.chaseSlowPlayer;
      c.still = v.speed.abs() < 0.5 ? c.still + _dt : 0;
      final car = sim.traffic.carOf(v.id);
      final close = (v.pos - at).length < Balance.chaseStop;
      if (car != null && !(close && playerSlow) && c.still < Balance.chaseStill && !v.burning) {
        c.reroute -= _dt;
        if (c.reroute <= 0) {
          c.reroute = Balance.chaseReroute;
          car.fleeing = wanted >= 2;
          _route(car, at);
        }
        continue;
      }
      // Stop and get out.
      chases.remove(c);
      sim.traffic.release(v.id);
      v
        ..speed = 0
        ..fromTraffic = true;
      for (var k = 0; k < c.riders; k++) {
        final side = k.isEven ? 1.0 : -1.0;
        _cop(v.local(-k * 0.6, side * (v.spec.width / 2 + 0.8)));
      }
    }
  }

  Actor _cop(Vec2 at, {bool post = false}) {
    final weapon = wanted >= Balance.armedLevel + 1 ? WeaponKind.smg : WeaponKind.pistol;
    return _combat.spawnActor(ActorKind.cop, at, hp: Balance.copHp, weapon: weapon)
      ..guard = post
      ..home = at;
  }

  /// Officers left far behind go back to the station (they are taken off the map).
  void _dropLost() {
    final keep = {for (final b in blocks) ...b.cops};
    _combat.actors.removeWhere(
      (a) =>
          a.kind == ActorKind.cop &&
          !keep.contains(a) &&
          (a.dead || sim.players.every((q) => (a.pos - _body(q)).length > Balance.copLose)) &&
          sim.players.every((q) => (q.pos - a.pos).length > Balance.outOfView),
    );
  }

  /// Everyone goes home: officers off the map, cars left to the traffic clean-up.
  void _dismiss() {
    _combat.actors.removeWhere((a) => a.kind == ActorKind.cop);
    for (final c in chases) {
      final car = sim.traffic.carOf(c.vehicleId);
      if (car != null) {
        car
          ..kept = false
          ..fleeing = false
          ..route.clear();
      }
    }
    chases.clear();
    blocks.clear();
    for (final p in sim.players) {
      p.held = 0;
    }
  }

  // ---------------------------------------------------------------- roadblocks

  void _initExits() {
    final g = sim.world?.roads;
    final map = sim.world?.districts;
    if (g == null || map == null || map.districts.isEmpty) return;
    for (final e in g.edges) {
      if (e.rank < 3) continue;
      for (var i = 1; i < e.points.length; i++) {
        final a = e.points[i - 1], b = e.points[i];
        final da = map.at(a.x, a.y), db = map.at(b.x, b.y);
        if (da < 0 || db < 0 || da == db) continue;
        exits.add(DistrictExit((a + b) * 0.5, Sim.headingOf(b - a), da, db));
      }
    }
  }

  void _roadblocks(PlayerState p) {
    final at = _body(p);
    final d = sim.influence.at(at);
    if (wanted < Balance.roadblockLevel || d < 0) {
      _clearBlocks();
      return;
    }
    // Blocks of another district stay only while the player is near them.
    for (final b in List.of(blocks)) {
      final e = exits[b.exit];
      if (e.a != d && e.b != d && (e.pos - at).length > Balance.roadblockMax) _clearBlock(b);
    }
    final mine = blocks.where((b) => exits[b.exit].a == d || exits[b.exit].b == d).length;
    if (mine >= Balance.roadblocks) return;
    bool inRange(int i) {
      final r = (exits[i].pos - at).length;
      return r > Balance.roadblockMin && r < Balance.roadblockMax;
    }

    final cand = [
      for (var i = 0; i < exits.length; i++)
        if ((exits[i].a == d || exits[i].b == d) && !blocks.any((b) => b.exit == i) && inRange(i)) i,
    ]..sort((x, y) => (exits[x].pos - at).length.compareTo((exits[y].pos - at).length));
    for (final i in cand) {
      if (blocks.where((b) => exits[b.exit].a == d || exits[b.exit].b == d).length >= Balance.roadblocks) break;
      // Not two blocks on one stretch of road.
      if (blocks.any((b) => (exits[b.exit].pos - exits[i].pos).length < 40)) continue;
      if (sim.players.any((q) => (q.pos - exits[i].pos).length < Balance.outOfView)) continue;
      final e = exits[i];
      final across = e.heading + math.pi / 2;
      final v = sim.addVehicle(VehicleKind.police, e.pos, across, fuel: 60)..fromTraffic = true;
      final along = Vec2(DMath.sin(e.heading), -DMath.cos(e.heading));
      blocks.add(
        Roadblock(v.id, i, [
          _cop(nearestFree(_collision, e.pos + along * 3.5, Balance.personRadius, maxDist: 6), post: true),
          _cop(nearestFree(_collision, e.pos - along * 3.5, Balance.personRadius, maxDist: 6), post: true),
        ]),
      );
    }
  }

  void _clearBlock(Roadblock b) {
    blocks.remove(b);
    _combat.actors.removeWhere(b.cops.contains);
  }

  void _clearBlocks() {
    for (final b in List.of(blocks)) {
      _clearBlock(b);
    }
  }

  // ---------------------------------------------------------------- officers

  /// One officer's step (called by [Combat] for [ActorKind.cop]).
  void think(Actor a) {
    final v = sim.vehicleById(a.vehicleId);
    if (v != null) {
      a.pos = v.pos;
      return;
    }
    a.vehicleId = null;
    if (wanted == 0) return;
    final free = _free;
    if (free.isEmpty) return;
    final target = _body(_nearest(free, a.pos));
    final d = (target - a.pos).length;
    // At a roadblock the officers stay by the car unless the player comes close.
    final chase = !a.guard || d < 30;
    final goal = chase ? target : a.home;
    final to = goal - a.pos;
    if (to.length > Balance.arrestReach * 0.7) {
      final dir = to * (1 / to.length);
      final speed = chase ? Balance.copRun : Balance.copWalk;
      a.pos = _collision.move(a.pos, a.pos + dir * (speed * _dt), Balance.personRadius);
      a.heading = Sim.headingOf(dir);
    }
    if ((wanted >= Balance.armedLevel || armed) &&
        d < Balance.copShootRange &&
        a.cool <= 0 &&
        _combat.lineOfSight(a.pos, target)) {
      final dir = (target - a.pos) * (1 / math.max(d, 1e-6));
      a.heading = Sim.headingOf(dir);
      _combat.fireAs(a.weapon, Team.law, a.pos + dir * 0.6, dir);
      a.cool = Balance.copCooldown;
    }
  }

  // ---------------------------------------------------------------- caught

  void _catch(PlayerState p) {
    // One arrest at a time.
    if (grace > 0 || arrest != null) {
      p.held = 0;
      return;
    }
    final v = sim.vehicleById(p.vehicleId);
    final at = _body(p);
    final still = v == null || v.speed.abs() < Balance.arrestStill;
    final reach = Balance.arrestReach + (v == null ? 0 : v.spec.length / 2);
    var near = false, weak = false;
    for (final a in cops) {
      if (a.vehicleId != null) continue;
      final d = (a.pos - at).length;
      if (d < reach) near = true;
      if (d < Balance.arrestWeakReach) weak = true;
    }
    final caught = (near && still) || (weak && p.hp < Balance.arrestHp);
    p.held = caught ? p.held + _dt : 0;
    if (p.held < Balance.arrestHold) return;
    p.held = 0;
    arrest = Arrest(p, wanted, fine(), bribePrice(at));
    sim.events.add(SimEvent(SimEventKind.arrested, amount: wanted.toDouble()));
  }

  double fine() => wanted == 0 ? 0 : Balance.arrestFine[wanted - 1];

  /// The bribe at [at]: dearer with the level, cheaper with influence there.
  double bribePrice(Vec2 at) {
    if (wanted == 0) return 0;
    final inf = sim.influence;
    final i = inf.at(at);
    final share = i >= 0 && i < inf.values.length ? inf.values[i] / Balance.influenceMax : 0.0;
    var price = Balance.bribeBase[wanted - 1] * (1 - Balance.bribeInfluence * share);
    if (inf.owned(i)) price *= 1 - Balance.ownedBribeDiscount;
    return price.roundToDouble();
  }

  double _bribeChance(Vec2 at) {
    final inf = sim.influence;
    final i = inf.at(at);
    final share = i >= 0 && i < inf.values.length ? inf.values[i] / Balance.influenceMax : 0.0;
    return math.min(0.95, Balance.bribeChance[wanted - 1] + Balance.bribeInfluenceChance * share);
  }

  /// The caught player's answer to [arrest]; anybody else's means nothing.
  void answer(PlayerState p, ArrestChoice choice) {
    final a = arrest;
    if (a == null || !identical(a.player, p)) return;
    switch (choice) {
      case ArrestChoice.surrender:
        arrest = null;
        final fine = math.min(p.money, a.fine);
        p.money -= fine;
        if (a.level >= 2) {
          p.ammo.updateAll((w, n) => w == WeaponKind.pistol ? math.min(n, Balance.arrestPistolLeft) : 0);
          _toStation(p);
        }
        _setWanted(0);
        sim.events.add(SimEvent(SimEventKind.surrendered, amount: fine));
      case ArrestChoice.bribe:
        if (p.money < a.bribe) return;
        arrest = null;
        if (rng.nextDouble() < _bribeChance(_body(p))) {
          p.money -= a.bribe;
          _setWanted(0);
          sim.events.add(SimEvent(SimEventKind.bribed, amount: a.bribe));
        } else {
          _run();
          sim.events.add(const SimEvent(SimEventKind.bribeFailed));
        }
      case ArrestChoice.flee:
        arrest = null;
        _run();
        sim.events.add(const SimEvent(SimEventKind.fled));
    }
  }

  void _run() {
    grace = Balance.fleeGrace;
    heat = math.max(heat, Balance.wantedHeat[math.min(wanted, Balance.wantedMax - 1)]);
    _setWanted(wanted + 1);
  }

  /// Out of the car and in front of the nearest police station, the first player's crew along.
  void _toStation(PlayerState p) {
    Vec2? best;
    var bestD = double.infinity;
    for (final s in sim.world?.sites ?? const <Site>[]) {
      if (s.role != SiteRole.police) continue;
      final d = (s.door - p.pos).length;
      if (d < bestD) {
        best = s.door;
        bestD = d;
      }
    }
    if (best == null) return;
    final v = sim.vehicleById(p.vehicleId);
    if (v != null) _combat.crewOutOf(v.id);
    p
      ..vehicleId = null
      ..atHelm = false
      ..roof = null
      ..pos = nearestFree(_collision, best, Balance.personRadius, maxDist: 12);
    // The crew follows the first player.
    if (!identical(p, sim.players.first)) return;
    for (final c in _combat.crew) {
      if (c.guard) continue;
      c
        ..vehicleId = null
        ..pos = nearestFree(_collision, p.pos, Balance.personRadius, maxDist: 6);
    }
    _combat.trail.clear();
  }

  // ---------------------------------------------------------------- the megaphone

  void _megaphone(PlayerState p) {
    if (_megaCool > 0) return;
    final at = _body(p);
    var near = cops.any((a) => (a.pos - at).length < Balance.megaphoneReach * 0.6);
    for (final c in chases) {
      final v = sim.vehicleById(c.vehicleId);
      if (v != null && (v.pos - at).length < Balance.megaphoneReach) near = true;
    }
    if (!near) return;
    _megaCool = Balance.megaphoneEvery;
    final v = sim.vehicleById(p.vehicleId);
    sim.events.add(SimEvent(SimEventKind.megaphone, vehicle: v?.kind, at: at));
  }

  // ---------------------------------------------------------------- state

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(wanted);
    addDouble(heat);
    addDouble(unseen);
    addInt(rng.state);
    addInt(chases.length);
    addInt(blocks.length);
    addInt(arrest == null ? -1 : sim.players.indexOf(arrest!.player));
    addDouble(lastSeen?.x ?? 0);
    addDouble(lastSeen?.y ?? 0);
  }

  Map<String, Object> toJson() => {'w': wanted, 'heat': heat, 'armed': armed, 'posters': posters.toList()..sort()};

  /// Restores the level; the police comes again from out of view.
  void loadJson(Map<String, Object?>? json) {
    if (json == null) return;
    wanted = (json['w'] as int? ?? 0).clamp(0, Balance.wantedMax);
    heat = (json['heat'] as num?)?.toDouble() ?? 0;
    armed = json['armed'] as bool? ?? false;
    posters.addAll(((json['posters'] as List?) ?? const []).cast<int>());
  }
}
