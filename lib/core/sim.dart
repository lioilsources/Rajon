import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'balance.dart';
import 'combat/combat.dart';
import 'combat/weapons.dart';
import 'intent.dart';
import 'knock.dart';
import 'law/law.dart';
import 'look/wardrobe.dart';
import 'map/collision_map.dart';
import 'map/world_data.dart';
import 'modes/spy.dart';
import 'places/base.dart';
import 'places/districts.dart';
import 'places/gang.dart';
import 'places/jobs.dart';
import 'places/shops.dart';
import 'rng.dart';
import 'traffic/pedestrians.dart';
import 'traffic/rail.dart';
import 'traffic/road_net.dart';
import 'traffic/traffic.dart';
import 'vec2.dart';
import 'vehicle.dart';
import 'weather.dart';
import 'dmath.dart';

/// One player's state. Players are a list (length one for now) so multiplayer
/// can be added without a global "the player".
class PlayerState with Knock {
  PlayerState({required this.pos, this.heading = 0});

  @override
  Vec2 pos;

  /// Walking velocity, m/s (plan Z2a): it builds up and dies down quickly.
  Vec2 vel = Vec2.zero;

  /// Seconds this player has been too far from the first one (plan Z6a).
  double apart = 0;

  /// Seconds an officer has had hold of this player (plan Z3).
  double held = 0;

  /// Sprint left, seconds; run dry it waits for [Balance.sprintRestart].
  double stamina = Balance.sprintTime;
  bool tired = false, sprinting = false;

  /// A roll in progress: time left and direction; then a pause.
  double rollLeft = 0, rollCooldown = 0;
  Vec2 rollDir = Vec2.zero;

  bool get rolling => rollLeft > 0;

  /// The first part of a roll: nothing hits the player.
  bool get untouchable => rollLeft > Balance.rollTime - Balance.rollSafe;

  /// Fists: the next blow of the combo (0 left, 1 right, 2 kick) and how long it waits.
  int combo = 0;
  double comboLeft = 0;

  /// The last blow and its age, for drawing and sound.
  Strike? strike;
  double strikeAge = 0;

  /// Radians, 0 = north, clockwise positive.
  double heading;

  double hp = Balance.playerMaxHp;
  double armor = 0;
  double money = Balance.startMoney;

  /// The vehicle the player is in, if any.
  int? vehicleId;

  /// In a boat: at the helm (driving) or walking on deck. Land vehicles are always at the helm.
  bool atHelm = false;

  /// Position on a deck in the boat's frame: along (forward) and across (right).
  double deckAlong = 0, deckAcross = 0;

  /// Jump in progress: time left, velocity, take-off point; then a pause.
  double jumpLeft = 0;
  Vec2 jumpVel = Vec2.zero;
  Vec2 jumpFrom = Vec2.zero;
  double jumpCooldown = 0;

  bool get jumping => jumpLeft > 0;

  /// Carries a full jerrycan, poured in on getting into a car with little fuel (plan Z1).
  bool jerrycan = false;

  /// Selected slot (index in [weaponSlots]) and ammunition per hand weapon.
  int weaponSlot = startSlot;
  final Map<WeaponKind, int> ammo = {for (final w in handWeapons) w: Balance.weapons[w]!.ammoStart};
  double fireCool = 0;

  WeaponKind get weapon => weaponSlots[weaponSlot];

  /// Upgrade tier per hand weapon, 0 (as bought) to [Balance.weaponTierMax] (plan M7 §2.2).
  final Map<WeaponKind, int> tier = {};

  /// Standing with the dispatches, 0..[Balance.repMax] (plan M7 §2.3).
  double reputation = 0;

  int tierOf(WeaponKind w) => tier[w] ?? 0;

  /// Magazines (plan Z5): rounds loaded per weapon (the rest of [ammo] is the reserve), the
  /// magazine and reload tiers, and a reload under way.
  final Map<WeaponKind, int> loaded = {};
  final Map<WeaponKind, int> magTier = {}, reloadTier = {};
  double reloadLeft = 0;
  WeaponKind? reloading;

  /// Rounds a full magazine of [w] holds (0: no magazine).
  int magazineOf(WeaponKind w) =>
      (Balance.weapons[w]!.magazine * (1 + Balance.magTierGain * (magTier[w] ?? 0))).round();

  /// Seconds to reload [w].
  double reloadTimeOf(WeaponKind w) => Balance.weapons[w]!.reload * (1 - Balance.reloadTierCut * (reloadTier[w] ?? 0));

  /// Rounds in the magazine and in the reserve as drawn: reading only, a weapon never
  /// loaded shows as loaded from the reserve.
  (int loaded, int reserve) roundsOf(WeaponKind w) {
    final all = ammo[w] ?? 0;
    final l = loaded[w];
    if (l != null) return (l, all);
    final n = math.min(magazineOf(w), all);
    return (n, all - n);
  }

  /// Rounds in [w]'s magazine. A weapon never loaded yet (a new game, an older save) is
  /// loaded from the reserve at once.
  int loadedOf(WeaponKind w) {
    final mag = magazineOf(w);
    if (mag == 0) return 0;
    return loaded[w] ??= () {
      final n = math.min(mag, ammo[w] ?? 0);
      ammo[w] = (ammo[w] ?? 0) - n;
      return n;
    }();
  }

  /// How many crew members the reputation allows.
  int get crewSlots => Balance.repCrewSlot.where((r) => reputation >= r).length;

  /// The vehicle the crew last boarded with the player (combat bookkeeping).
  int? lastVehicle;

  /// The roof the player stands on (index into the world's roofs), if any.
  int? roof;

  /// The walker this player goes as while blended in (plan Z6c), and whether the stick was
  /// already pushed when it began (it takes over only after a release).
  Walker? guise;
  bool guiseHeld = false;

  // Previous button states, to act on presses only.
  bool _prevVehicle = false, _prevJump = false, _prevDeck = false, _prevInteract = false, _prevHorn = false;
  bool prevNext = false, prevPrev = false, prevMine = false, prevDrop = false, prevReload = false;
}

/// Things the player should hear about; the game turns them into messages.
enum SimEventKind {
  /// A second player joined, left, or was pulled back to the first (plan Z6a).
  playerJoined,
  playerLeft,
  regrouped,

  /// A player got in beside another player at the wheel (plan Z6a).
  passenger,

  /// A hostile shouted (plan Z5c): [SimEvent.shout] and where.
  shout,
  carjacked,
  boarded,
  leftVehicle,
  noVehicle,
  dockFirst,
  splash,
  emptyTank,

  /// A rattler's engine died for a moment (plan Z5b).
  stall,
  onDeck,
  atHelm,
  noAmmo,
  burning,
  crewDown,
  died,
  mineLimit,
  pickedUp,
  paid,
  refused,
  jobTaken,
  jobDone,
  jobFailed,
  noSeat,
  fareIn,
  parcelIn,
  guardStart,
  bombSet,
  roofUp,
  roofDown,
  roofFall,
  crewLevelUp,
  crewBack,
  tramBell,
  railWait,
  thunder,
  districtWon,
  districtLost,
  tribute,
  raidWarning,
  raidStart,
  raidRepelled,
  raidLost,
  lowFuel,
  jerrycan,
  gangBeaten,
  horn,

  /// Fists and the roll (plan Z2a): a blow that hit, one that missed, a silent takedown, a roll.
  punch,
  swing,
  takedown,
  roll,

  /// A reload begun, and one finished (plan Z5).
  reload,
  reloaded,

  /// The law (plan Z3).
  wantedUp,
  wantedDown,
  arrested,
  surrendered,
  bribed,
  bribeFailed,
  fled,
  speedFine,
  compensation,
  districtHated,
  megaphone,
  wantedCleared,

  /// "Na špiona" (plan Z6c): a round begins and ends, [SimEvent.player] took out
  /// [SimEvent.other] or killed a walker, blended in, or found no sidewalk to do it on.
  spyRound,
  spyOver,
  spyKill,
  spyWrong,
  spyBlend,
  spyNoWalk,
}

class SimEvent {
  const SimEvent(
    this.kind, {
    this.vehicle,
    this.weapon,
    this.item,
    this.refusal,
    this.job,
    this.amount = 0,
    this.crewName,
    this.district,
    this.atBase = false,
    this.at,
    this.shout,
    this.player,
    this.other,
  });

  /// Players it is about, by index at that moment.
  final int? player, other;

  final SimEventKind kind;
  final VehicleKind? vehicle;

  /// What a hostile shouted ([SimEventKind.shout], plan Z5c).
  final Shout? shout;

  /// The weapon (no ammunition, ammunition picked up); null with [pickedUp] means a vest.
  final WeaponKind? weapon;

  /// Purchases: what, why not, and the money (paid, missing, or the fine on [died]).
  final ShopItem? item;
  final ShopRefusal? refusal;
  final JobKind? job;
  final double amount;

  /// The crew member's name index (level up, back at the bar).
  final int? crewName;

  /// The district won, lost or raided, by its map id.
  final String? district;

  /// A raid on the player's base (M9c).
  final bool atBase;

  /// Where it happened, when a sound should fade with distance.
  final Vec2? at;
}

/// A ferry shuttling between two berths on its own.
class FerryState {
  FerryState(this.vehicleId, this.a, this.b);

  final int vehicleId;
  final Berth a, b;
  bool towardsB = true;
  double wait = Balance.ferryWait;
}

/// What happened since the last frame, and through whose hands. Over the network each
/// device shows only its own player's messages (plan Z6b).
class SimEvents extends ListBase<SimEvent> {
  final List<SimEvent> _events = [];
  final List<int?> _by = [];

  /// Index of the player being stepped; null for the world's own doing.
  int? by;

  /// Adds what concerns everybody, whoever is being stepped.
  void toAll(SimEvent e) {
    _events.add(e);
    _by.add(null);
  }

  /// Events of player [i] and of nobody in particular.
  List<SimEvent> of(int i) => [
    for (final (k, e) in _events.indexed)
      if (_by[k] == null || _by[k] == i) e,
  ];

  @override
  int get length => _events.length;

  /// Only shortens (a [clear]); [add] is the way to grow.
  @override
  set length(int n) {
    _events.length = n;
    _by.length = n;
  }

  @override
  void add(SimEvent e) {
    _events.add(e);
    _by.add(by);
  }

  @override
  SimEvent operator [](int i) => _events[i];

  @override
  void operator []=(int i, SimEvent e) => _events[i] = e;
}

/// The whole game simulation. Pure Dart, deterministic, fixed step.
///
/// Rendering only reads it. Same seed + same intents = same [fingerprint].
class Sim implements TrafficHost, RailHost {
  Sim({
    int seed = Balance.defaultWorldSeed,
    CollisionMap? collision,
    Vec2 spawn = Vec2.zero,
    this.world,
    RoadNet? roads,
    bool populate = true,
  }) : worldSeed = seed,
       rng = Rng(seed),
       weather = Weather(seed),
       collision = collision ?? CollisionMap.empty(),
       spawnPoint = spawn,
       players = [PlayerState(pos: spawn)] {
    physics = VehiclePhysics(this.collision, world?.surface ?? SurfaceGrid.empty);
    net = roads ?? (world != null ? RoadNet.build(world!.roads) : RoadNet.empty);
    traffic = Traffic(net, seed)..autoSpawn = populate;
    pedestrians = Pedestrians(net, seed)..autoSpawn = populate;
    rail = Rail(world?.rail ?? RailGraph.empty, net, seed)..autoSpawn = populate;
    if (world != null) _populate(world!, spawn);
    combat = Combat(this);
    shops = Shops(this);
    jobs = Jobs(this);
    influence = Influence(this);
    base = Base(this);
    gang = Gang(this);
    law = Law(this);
  }

  /// Wanted level, witnesses, the police and arrests (plan Z3).
  late final Law law;

  /// The game of "Na špiona" (plan Z6c), or null in the ordinary game.
  Spy? spy;

  /// Turns this new game into "Na špiona" in [district] with the players in it now.
  void startSpy(String district) {
    combat.activePickups.clear();
    spy = Spy(this, district);
  }

  /// The player no longer goes as a walker.
  void dropGuise(PlayerState p) {
    final g = p.guise;
    if (g == null) return;
    pedestrians.release(g);
    p
      ..guise = null
      ..vel = Vec2.zero
      ..pos = nearestFree(collision, g.pos, Balance.personRadius, maxDist: 5);
  }

  /// The rival gang: raids and its seat (M9c).
  late final Gang gang;

  /// How the player, the gang and the crew look (plan Z4). Only drawn.
  final Wardrobe wardrobe = Wardrobe();

  /// The player's base (M9b).
  late final Base base;

  /// The player's influence by district (M9a).
  late final Influence influence;

  /// Dispatch offers and the running job (plan §8.7).
  late final Jobs jobs;

  /// Places, purchases and waking up after death (plan §8.6).
  late final Shops shops;

  /// Where a player comes back after dying.
  final Vec2 spawnPoint;

  /// Weapons, damage, fire, hostiles, crew and pickups (plan §8.2, §8.3, §8.7).
  late final Combat combat;

  final int worldSeed;

  /// Static map geometry; empty in tests that need no map.
  final CollisionMap collision;
  final WorldData? world;
  final Rng rng;
  final List<PlayerState> players;
  final List<VehicleState> vehicles = [];
  final List<FerryState> ferries = [];
  late final VehiclePhysics physics;

  /// Lanes, junctions and sidewalks; cars and walkers on them (plan §8.4, §8.5).
  late final RoadNet net;
  late final Traffic traffic;
  late final Pedestrians pedestrians;

  /// Trams and trains (M7b).
  late final Rail rail;
  int _nextVehicleId = 1;

  /// Events from the last steps; the caller drains them.
  final SimEvents events = SimEvents();

  /// Steps run so far.
  int tick = 0;

  @override
  double get time => tick * Balance.tickDt;

  // ---------------------------------------------------------------- day and night (M7a.2)

  /// Game time in seconds since midnight of the first day; one day is [Balance.dayLength].
  double clock = Balance.newGameHour / 24 * Balance.dayLength;

  /// Day and night on; off keeps the endless dusk (a player setting, set by the game).
  bool dayNight = true;

  /// Hour of the day, 0 to 24.
  double get hour => (clock % Balance.dayLength) / Balance.dayLength * 24;

  /// How dark the scene is: 0 day, 0.5 dusk, 1 deep night. Winter days are short (M8).
  double get darkness => dayNight ? darknessAt(_solarHour) : Balance.duskDarkness;

  /// The hour on the equinox clock: in winter mornings stay dark longer and evenings come sooner.
  double get _solarHour {
    final w = calendar.winterness, h = hour;
    return (h < 12 ? h - w * Balance.winterDawnShift : h + w * Balance.winterDuskShift).clamp(0, 24).toDouble();
  }

  static double darknessAt(double hour) {
    const t = Balance.darknessByHour;
    for (var i = 1; i < t.length; i++) {
      if (hour <= t[i].$1) {
        final (h0, d0) = t[i - 1];
        final (h1, d1) = t[i];
        return d0 + (d1 - d0) * ((hour - h0) / (h1 - h0)).clamp(0, 1);
      }
    }
    return t.last.$2;
  }

  /// How deep into the night, 0 at dusk or brighter, 1 in deep night.
  @override
  double get night => ((darkness - Balance.duskDarkness) / (1 - Balance.duskDarkness)).clamp(0, 1).toDouble();

  /// Sight of hostiles and crew as a share of the daytime one (night and weather).
  double get sightScale => (1 - (1 - Balance.nightSight) * night) * (weatherOn ? weather.sight : 1);

  @override
  double get trafficScale => 1 - (1 - Balance.nightTraffic) * night;

  @override
  double get walkerScale => (1 - (1 - Balance.nightWalkers) * night) * (weatherOn ? weather.walkers : 1);

  @override
  double get trafficSpeed => weatherOn ? weather.trafficSpeed : 1;

  // ---------------------------------------------------------------- seasons and weather (M8)

  /// Days and seasons from [clock].
  Calendar get calendar => Calendar(clock);
  Season get season => calendar.season;

  /// The sky, rain, snow and lightning; it runs even when off, only without effect.
  final Weather weather;

  /// Weather on; off keeps a clear sky (a player setting, set by the game).
  bool weatherOn = true;

  // ---------------------------------------------------------------- traffic host

  @override
  List<Vec2> get viewers => [for (final p in players) p.pos];

  @override
  List<VehicleState> get allVehicles => vehicles;

  @override
  VehicleState spawnVehicle(VehicleKind kind, Vec2 pos, double heading) =>
      addVehicle(kind, pos, heading, fuel: 60)..fromTraffic = true;

  @override
  void removeVehicle(int id) {
    vehicles.removeWhere((v) => v.id == id);
    for (final p in players) {
      if (p.vehicleId == id) p.vehicleId = null;
    }
    for (final a in combat.actors) {
      if (a.vehicleId == id) a.vehicleId = null;
    }
  }

  @override
  Iterable<Vec2> get peopleInRoad sync* {
    for (final p in players) {
      if (p.vehicleId == null && p.guise == null) yield p.pos;
    }
    yield* pedestrians.inRoad;
  }

  @override
  bool crossingBlocked(int crossingId) => pedestrians.crossingBlocked(crossingId);

  @override
  bool gateClosed(int gateId) => rail.gateClosed(gateId);

  // ---------------------------------------------------------------- rail host (M7b)

  @override
  List<(Vec2, double)> get railObstacles => [
    for (final v in vehicles)
      if (!v.spec.rail && !v.spec.boat && traffic.carOf(v.id) == null) (v.pos, v.spec.width / 2),
    for (final p in players)
      if (p.vehicleId == null && p.roof == null) (p.pos, Balance.personRadius),
    for (final w in pedestrians.walkers)
      if (!w.dead) (w.pos, Balance.personRadius),
    for (final a in combat.actors)
      if (!a.dead && a.vehicleId == null) (a.pos, Balance.personRadius),
  ];

  @override
  VehicleState addRailCar(VehicleKind kind, Vec2 pos, double heading) => addVehicle(kind, pos, heading, fuel: 100);

  @override
  bool hasPassenger(int vehicleId) =>
      players.any((p) => p.vehicleId == vehicleId) || combat.actors.any((a) => a.vehicleId == vehicleId);

  @override
  void tramBell(Vec2 at) {
    if (players.any((p) => (p.pos - at).length < Balance.tramBellRange)) {
      events.add(SimEvent(SimEventKind.tramBell, at: at));
    }
  }

  /// Trams and trains are not stopped by anything: what is in their way is pushed aside and hurt.
  void _railImpacts() {
    for (final t in rail.trains) {
      if (t.speed < 1) continue;
      for (final car in t.cars) {
        final r = car.right;
        for (final o in vehicles) {
          if (o.spec.rail || o.spec.boat || o.wreck || traffic.carOf(o.id) != null) continue;
          if (car.hullDistance(o.pos) > o.spec.width / 2) continue;
          final d = o.pos - car.pos;
          final lat = d.x * r.x + d.y * r.y;
          final side = lat >= 0 ? 1.0 : -1.0;
          final out = side * (car.spec.width / 2 + o.spec.width / 2 + 0.3) - lat;
          o.pos = collision.move(o.pos, o.pos + r * out, o.spec.width / 2);
          o.speed = 0;
          combat.damageVehicle(o, t.speed * Balance.railHitVehicle, DamageKind.impact, o.pos);
        }
        for (final p in players) {
          if (p.vehicleId != null || p.roof != null || p.jumping) continue;
          if (car.hullDistance(p.pos) > Balance.personRadius) continue;
          final d = p.pos - car.pos;
          final lat = d.x * r.x + d.y * r.y;
          final out = (lat >= 0 ? 1.0 : -1.0) * (car.spec.width / 2 + Balance.personRadius + 0.4) - lat;
          p.pos = collision.move(p.pos, p.pos + r * out, Balance.personRadius);
          combat.hurtPlayer(p, t.speed * Balance.railHitPerson);
        }
      }
    }
  }

  /// Gunfire at [at] (plan §8.4–8.5): walkers run, drivers drive off or get out and run.
  void alarm(Vec2 at, double radius) {
    for (final v in traffic.alarm(this, at, radius)) {
      pedestrians.addRunner(v.local(0, -(v.spec.width / 2 + 0.6)), at, collision);
    }
    pedestrians.alarm(at, radius);
  }

  static const double _dt = Balance.tickDt;
  static final int _jumpIgnore = (1 << BarrierKind.fence) | (1 << BarrierKind.hedge) | (1 << BarrierKind.water);

  @override
  VehicleState? vehicleById(int? id) {
    if (id == null) return null;
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// Adds a vehicle and returns it (tests and the world seed use this).
  VehicleState addVehicle(VehicleKind kind, Vec2 pos, double heading, {double fuel = 80}) {
    final v = VehicleState(id: _nextVehicleId++, kind: kind, pos: pos, heading: heading, fuel: fuel);
    vehicles.add(v);
    return v;
  }

  /// Advances exactly one fixed step. [intents] has one entry per player.
  void step(List<PlayerIntent> intents) {
    assert(intents.length == players.length);
    final spy = this.spy;
    if (spy != null && spy.paused) intents = [for (final _ in players) PlayerIntent.idle];
    for (final f in ferries) {
      _runFerry(f);
    }
    traffic.step(this);
    pedestrians.step(this, traffic, collision);
    rail.step(this, tick);
    _railImpacts();
    for (final p in players) {
      final v = vehicleById(p.vehicleId);
      if (v != null && v.spec.rail) p.pos = v.local(p.deckAlong, p.deckAcross);
    }
    for (var i = 0; i < players.length; i++) {
      events.by = i;
      _stepPlayer(players[i], intents[i]);
      if (leashed && i > 0) _leash(players[i]);
    }
    events.by = null;
    combat.step(intents);
    if (spy != null) {
      spy.step();
    } else {
      _stepTown(intents);
    }
    if (tick % Balance.ticksPerSecond == 0) _clearAbandoned();
    tick++;
    clock += _dt;
    if (weather.step(_dt, season, hour) && weatherOn) events.add(const SimEvent(SimEventKind.thunder));
    physics.grip = weatherOn ? weather.grip : 1;
  }

  /// Shops, jobs, gangs and the police: everything a mode of its own leaves out.
  void _stepTown(List<PlayerIntent> intents) {
    for (var i = 0; i < players.length; i++) {
      events.by = i;
      final answer = intents[i].arrest;
      if (answer != null) law.answer(players[i], answer);
      final order = intents[i].order;
      if (order != null) shops.buy(players[i], order);
      final job = intents[i].job;
      if (job != null) jobs.command(players[i], job);
    }
    events.by = null;
    jobs.step(intents);
    influence.step();
    base.step();
    gang.step();
    law.step();
  }

  /// Traffic cars whose drivers ran off pile up as the traffic sends new ones:
  /// far from every player, nobody in them and not the player's, they go.
  void _clearAbandoned() {
    final keep = <int>{
      for (final p in players) ...[?p.vehicleId, ?p.lastVehicle],
      for (final a in combat.actors) ?a.vehicleId,
      // Roadblocks stand far off on purpose; chase cars are driven by the law, not the traffic.
      for (final b in law.blocks) b.vehicleId,
      for (final c in law.chases) c.vehicleId,
    };
    final far = Balance.bubbleRadius + Balance.abandonedMargin;
    vehicles.removeWhere(
      (v) =>
          v.fromTraffic &&
          !v.wreck &&
          traffic.carOf(v.id) == null &&
          !keep.contains(v.id) &&
          players.every((p) => (p.pos - v.pos).length > far),
    );
  }

  // ---------------------------------------------------------------- players

  /// Players on one device stay within [Balance.coopLeash] of the first; over the
  /// network everybody has their own camera and goes where they like (plan Z6b).
  bool leashed = true;

  /// Another player joins beside the first (plan Z6a); null when there is no room.
  PlayerState? join({int limit = Balance.maxPlayers}) {
    if (players.length >= limit) return null;
    final first = players.first;
    final at = nearestFree(collision, first.pos + const Vec2(1.5, 1), Balance.personRadius, maxDist: 8);
    final p = PlayerState(pos: at, heading: first.heading);
    players.add(p);
    events.add(const SimEvent(SimEventKind.playerJoined));
    return p;
  }

  /// The player at [index] leaves, by default the last who joined; one always stays.
  void leave([int? index]) {
    if (players.length <= 1) return;
    final i = index ?? players.length - 1;
    spy?.leave(i);
    players.removeAt(i);
    events.add(const SimEvent(SimEventKind.playerLeft));
  }

  /// Pulls [p] back beside the first player after [Balance.coopLeashTime] seconds too far away.
  void _leash(PlayerState p) {
    final first = players.first;
    if ((p.pos - first.pos).length <= Balance.coopLeash) {
      p.apart = 0;
      return;
    }
    p.apart += _dt;
    if (p.apart < Balance.coopLeashTime) return;
    p
      ..apart = 0
      ..vehicleId = null
      ..atHelm = false
      ..roof = null
      ..vel = Vec2.zero
      ..pos = nearestFree(collision, first.pos + const Vec2(1.5, 1), Balance.personRadius, maxDist: 10);
    events.add(const SimEvent(SimEventKind.regrouped));
  }

  void _stepPlayer(PlayerState p, PlayerIntent intent) {
    final vehiclePress = intent.vehicle && !p._prevVehicle && spy == null;
    final jumpPress = intent.jump && !p._prevJump;
    final deckPress = intent.deck && !p._prevDeck;
    p._prevVehicle = intent.vehicle;
    p._prevJump = intent.jump;
    p._prevDeck = intent.deck;
    final interactPress = intent.interact && !p._prevInteract;
    p._prevInteract = intent.interact;
    final hornPress = intent.horn && !p._prevHorn;
    p._prevHorn = intent.horn;
    if (p.jumpCooldown > 0) p.jumpCooldown = math.max(0, p.jumpCooldown - _dt);
    if (p.rollCooldown > 0) p.rollCooldown = math.max(0, p.rollCooldown - _dt);
    p.strikeAge += _dt;

    if (spy != null && _stepGuise(p, intent, interactPress)) return;
    final v = vehicleById(p.vehicleId);
    if (v != null) {
      p
        ..stunLeft = 0
        ..rollLeft = 0
        ..vel = Vec2.zero;
    }
    // Stunned: slides with the hit and does nothing else (plan Z2a).
    if (v == null && p.stepStun(collision, _dt, slide: p.roof == null)) {
      p.vel = Vec2.zero;
      if (p.roof == null) p.pos = _pushOutOfVehicles(p.pos, p.pos);
      return;
    }
    if (v == null && p.roof != null) {
      _onRoof(p, intent, jumpPress, interactPress);
      return;
    }
    if (v == null && spy == null && interactPress && !p.jumping && !p.rolling && _climb(p)) return;
    if (v == null) {
      if (p.jumping) {
        _continueJump(p);
      } else if (p.rolling) {
        _continueRoll(p);
      } else if (jumpPress && p.jumpCooldown == 0 && p.rollCooldown == 0) {
        // One button: a jump over a low obstacle or onto a boat, else a roll (plan Z2a).
        _leapsOver(p, intent.move) ? _startJump(p, intent.move) : _startRoll(p, intent.move);
      } else {
        _walk(p, intent.move, sprint: intent.sprint);
        final aim = intent.aimDir;
        if (aim != null && aim.length > 0.2) p.heading = headingOf(aim);
      }
      if (vehiclePress && !p.jumping && !p.rolling) _board(p);
      return;
    }

    final boat = v.spec.boat;
    if ((boat || v.spec.rail) && !p.atHelm) {
      // Walking on deck; a boat coasts, a ferry, a tram or a train runs on its own.
      if (v.kind != VehicleKind.ferry && !v.spec.rail) _coast(v);
      _walkOnDeck(p, v, intent.move);
      if (jumpPress && p.jumpCooldown == 0) {
        p.vehicleId = null;
        _startJump(p, intent.move);
        return;
      }
      if (deckPress && v.kind != VehicleKind.ferry && !v.spec.rail) {
        p.atHelm = true;
        events.add(const SimEvent(SimEventKind.atHelm));
      }
      if (vehiclePress) {
        if (v.spec.rail && v.speed.abs() > 0.3) {
          events.add(const SimEvent(SimEventKind.railWait));
        } else {
          _stepOff(p, v);
        }
      }
      return;
    }

    // A passenger in a land vehicle (plan Z6a): rides along; the vehicle button gets out.
    if (!p.atHelm) {
      p
        ..pos = v.pos
        ..heading = v.heading;
      final aim = intent.aimDir;
      if (aim != null && aim.length > 0.2) p.heading = headingOf(aim);
      if (vehiclePress) _leaveLand(p, v, stop: false);
      return;
    }

    // At the controls.
    var throttle = intent.throttle ?? 0, steer = intent.steer ?? 0;
    if (intent.throttle == null && intent.steer == null) (throttle, steer) = stickDrive(v, intent.move);
    if (v.fuel <= 0 && throttle > 0 && tick % (Balance.ticksPerSecond * 3) == 0) {
      events.add(const SimEvent(SimEventKind.emptyTank));
    }
    final fuelBefore = v.fuel;
    if (v.spec.stalls && v.stall == 0 && throttle > 0.3 && v.fuel > 0 && rng.nextDouble() < Balance.stallChance * _dt) {
      v.stall = Balance.stallTime;
      events.add(SimEvent(SimEventKind.stall, vehicle: v.kind, at: v.pos));
    }
    physics.drive(v, throttle, steer, _near(v), _dt, handbrake: intent.handbrake);
    if (fuelBefore >= Balance.lowFuel && v.fuel < Balance.lowFuel && !v.spec.rail) {
      events.add(const SimEvent(SimEventKind.lowFuel));
    }
    if (hornPress && !boat && !v.spec.rail) {
      events.add(SimEvent(SimEventKind.horn, vehicle: v.kind, at: v.pos));
      // Walkers in front step out of the way.
      pedestrians.alarm(v.pos + v.forward * Balance.hornAhead, Balance.hornScare);
    }
    p.pos = v.pos;
    p.heading = v.heading;
    if (boat && deckPress) {
      p.atHelm = false;
      p.deckAlong = -v.spec.length * 0.2;
      p.deckAcross = 0;
      events.add(const SimEvent(SimEventKind.onDeck));
      return;
    }
    if (vehiclePress) {
      boat ? _stepOff(p, v) : _leaveLand(p, v);
    }
  }

  /// Blending in (plan Z6c): one button makes the player one of the walkers and back; the
  /// stick, a blow or a roll ends it as well. True when the walker went for the player.
  bool _stepGuise(PlayerState p, PlayerIntent intent, bool press) {
    var g = p.guise;
    if (g != null) {
      final pushed = intent.move.length > Balance.spyBlendStick;
      if (!pushed) p.guiseHeld = false;
      if (press || intent.fire || intent.fireAt != null || intent.jump || (pushed && !p.guiseHeld)) {
        dropGuise(p);
        return false;
      }
    } else {
      if (!press || p.stunned || p.jumping || p.rolling) return false;
      g = pedestrians.lead(p.pos, p.heading, spy!.of(p).look, collision);
      if (g == null) {
        events.add(const SimEvent(SimEventKind.spyNoWalk));
        return false;
      }
      p
        ..guise = g
        ..guiseHeld = true
        ..vel = Vec2.zero
        ..sprinting = false;
      events.add(const SimEvent(SimEventKind.spyBlend));
    }
    p
      ..pos = g.pos
      ..heading = g.heading
      ..stamina = math.min(Balance.sprintTime, p.stamina + Balance.sprintRecover * _dt);
    if (p.stamina >= Balance.sprintRestart) p.tired = false;
    return true;
  }

  List<Roof> get roofs => world?.roofs ?? const [];

  /// Up the stairs when at their foot.
  bool _climb(PlayerState p) {
    for (var i = 0; i < roofs.length; i++) {
      if ((roofs[i].foot - p.pos).length < Balance.stairsReach) {
        p
          ..roof = i
          ..pos = roofs[i].top;
        events.add(const SimEvent(SimEventKind.roofUp));
        return true;
      }
    }
    return false;
  }

  /// On a roof: walk inside its outline, take the stairs down, or jump off (and get hurt).
  void _onRoof(PlayerState p, PlayerIntent intent, bool jumpPress, bool interactPress) {
    final r = roofs[p.roof!];
    if (interactPress && (r.top - p.pos).length < Balance.stairsReach) {
      p
        ..roof = null
        ..pos = r.foot;
      events.add(const SimEvent(SimEventKind.roofDown));
      return;
    }
    final m = intent.move.clampedToUnit();
    if (jumpPress && p.jumpCooldown == 0) {
      final dir = m.length > 0.1 ? m * (1 / m.length) : Vec2(DMath.sin(p.heading), -DMath.cos(p.heading));
      final land = p.pos + dir * Balance.jumpDistance;
      p.jumpCooldown = Balance.jumpCooldown;
      if (r.contains(land, Balance.personRadius)) {
        p.pos = land;
        return;
      }
      // Over the edge: down to the ground, hurt by the fall.
      var out = land;
      for (var k = 0; k < 40 && r.contains(out); k++) {
        out = out + dir * 0.5;
      }
      p
        ..roof = null
        ..pos = nearestFree(collision, out + dir * (Balance.personRadius + 0.2), Balance.personRadius, maxDist: 8)
        ..hp = math.max(0, p.hp - Balance.roofFallDamage);
      events.add(const SimEvent(SimEventKind.roofFall));
      return;
    }
    if (m.length > 0) {
      final target = p.pos + m * (Balance.walkSpeed * _dt);
      if (r.contains(target, Balance.personRadius)) p.pos = target;
      p.heading = headingOf(m);
    }
    final aim = intent.aimDir;
    if (aim != null && aim.length > 0.2) p.heading = headingOf(aim);
  }

  /// Walking with a quick build-up and stop, and the sprint (plan Z2a).
  void _walk(PlayerState p, Vec2 move, {bool sprint = false}) {
    final m = move.clampedToUnit();
    p.sprinting = sprint && m.length > 0.5 && !p.tired && p.stamina > 0;
    if (p.sprinting) {
      p.stamina = math.max(0, p.stamina - _dt);
      if (p.stamina == 0) p.tired = true;
    } else {
      p.stamina = math.min(Balance.sprintTime, p.stamina + Balance.sprintRecover * _dt);
      if (p.tired && p.stamina >= Balance.sprintRestart) p.tired = false;
    }
    final pace = Balance.walkSpeed * (p.sprinting ? Balance.sprintFactor : 1);
    final want = m * pace;
    final rate = m.length > 0 ? Balance.walkSpeed / Balance.walkAccelTime : Balance.walkSpeed / Balance.walkStopTime;
    final dv = want - p.vel;
    final most = rate * _dt;
    p.vel = dv.length <= most ? want : p.vel + dv * (most / dv.length);
    if (m.length > 0) p.heading = headingOf(m);
    if (p.vel.length < 1e-6) {
      p.vel = Vec2.zero;
      return;
    }
    final from = p.pos;
    p.pos = _pushOutOfVehicles(collision.move(from, from + p.vel * _dt, Balance.personRadius), from);
    // Against a wall the speed goes too, so it does not build up there.
    p.vel = (p.pos - from) * (1 / _dt);
  }

  /// The jump button jumps (not rolls) towards a boat in reach or over a fence, hedge or the
  /// water's edge right ahead.
  bool _leapsOver(PlayerState p, Vec2 move) {
    final dir = _facing(p, move);
    for (final v in vehicles) {
      if (v.spec.boat && v.hullDistance(p.pos) < Balance.jumpDistance + 0.5) return true;
    }
    final end = p.pos + dir * Balance.jumpDistance;
    return !collision.clearLine(p.pos, end) && collision.clearLine(p.pos, end, ignore: _jumpIgnore);
  }

  Vec2 _facing(PlayerState p, Vec2 move) {
    final m = move.clampedToUnit();
    return m.length > 0.1 ? m * (1 / m.length) : Vec2(DMath.sin(p.heading), -DMath.cos(p.heading));
  }

  void _startRoll(PlayerState p, Vec2 move) {
    p
      ..rollDir = _facing(p, move)
      ..rollLeft = Balance.rollTime
      ..heading = headingOf(_facing(p, move));
    events.add(SimEvent(SimEventKind.roll, at: p.pos));
  }

  void _continueRoll(PlayerState p) {
    final step = math.min(_dt, p.rollLeft);
    final from = p.pos;
    final to = from + p.rollDir * (Balance.rollDistance / Balance.rollTime * step);
    p.pos = _pushOutOfVehicles(collision.move(from, to, Balance.personRadius), from);
    p.rollLeft -= step;
    if (p.rollLeft > 1e-9) return;
    p
      ..rollLeft = 0
      ..rollCooldown = Balance.rollPause
      ..vel = p.rollDir * Balance.walkSpeed;
  }

  Vec2 _pushOutOfVehicles(Vec2 pos, Vec2 from) {
    var q = pos;
    for (final v in vehicles) {
      final dx = v.pos.x - q.x, dy = v.pos.y - q.y;
      final lim = v.spec.length / 2 + 1;
      if (dx.abs() > lim || dy.abs() > lim) continue;
      if (v.spec.boat) continue;
      for (final o in v.circleOffsets) {
        final c = v.pos + v.forward * o;
        final d = q - c;
        final min = v.circleRadius + Balance.personRadius;
        final len = d.length;
        if (len < min && len > 0) q = c + d * (min / len);
      }
    }
    // Never be pushed into a wall by a car.
    return collision.isFree(q, Balance.personRadius * 0.98) ? q : from;
  }

  void _startJump(PlayerState p, Vec2 move) {
    final dir = _facing(p, move);
    p.jumpFrom = p.pos;
    p.jumpVel = dir * (Balance.jumpDistance / Balance.jumpTime);
    p.jumpLeft = Balance.jumpTime;
    p.heading = headingOf(dir);
  }

  void _continueJump(PlayerState p) {
    final step = math.min(_dt, p.jumpLeft);
    p.pos = collision.move(p.pos, p.pos + p.jumpVel * step, Balance.personRadius, ignore: _jumpIgnore);
    p.jumpLeft -= step;
    if (p.jumpLeft > 1e-9) return;
    p.jumpLeft = 0;
    p.jumpCooldown = Balance.jumpCooldown;
    // Landed on a boat?
    for (final v in vehicles) {
      if (v.spec.boat && v.hullContains(p.pos, -0.2)) {
        _putOnDeck(p, v, p.pos);
        events.add(SimEvent(SimEventKind.onDeck, vehicle: v.kind));
        return;
      }
    }
    final surface = world?.surface;
    final wet =
        surface != null &&
        surface.cells.isNotEmpty &&
        surface.at(p.pos.x, p.pos.y) & (Surface.water | Surface.foot | Surface.road) == Surface.water;
    if (wet) {
      p.pos = p.jumpFrom;
      events.add(const SimEvent(SimEventKind.splash));
      return;
    }
    if (!collision.isFree(p.pos, Balance.personRadius)) {
      final settled = collision.move(p.jumpFrom, p.pos, Balance.personRadius);
      p.pos = collision.isFree(settled, Balance.personRadius * 0.98) ? settled : p.jumpFrom;
    }
  }

  void _board(PlayerState p) {
    VehicleState? best;
    var bestD = Balance.boardReach;
    for (final v in vehicles) {
      if (v.wreck) continue;
      final d = v.hullDistance(p.pos);
      if (d <= bestD) {
        best = v;
        bestD = d;
      }
    }
    if (best == null) {
      events.add(const SimEvent(SimEventKind.noVehicle));
      return;
    }
    if (best.spec.rail) {
      // Only into a tram, and only while it stands.
      if (best.kind != VehicleKind.tram || best.speed.abs() > 0.3) {
        events.add(const SimEvent(SimEventKind.railWait));
        return;
      }
      _putOnDeck(p, best, best.pos);
    } else if (best.kind == VehicleKind.ferry) {
      _putOnDeck(p, best, best.pos);
    } else if (players.any((o) => !identical(o, p) && o.vehicleId == best!.id && o.atHelm)) {
      // Beside the other player at the wheel (plan Z6a): rides along and may shoot.
      p
        ..vehicleId = best.id
        ..atHelm = false
        ..pos = best.pos;
      events.add(SimEvent(SimEventKind.passenger, vehicle: best.kind));
      return;
    } else {
      // Taking a car from its driver: the driver gets out and runs.
      if (traffic.release(best.id) != null) {
        pedestrians.addRunner(best.local(0, -(best.spec.width / 2 + 0.6)), p.pos, collision);
        law.crime(Crime.carjack, best.pos);
        p.vehicleId = best.id;
        p.atHelm = true;
        p.pos = best.pos;
        events.add(SimEvent(SimEventKind.carjacked, vehicle: best.kind));
        _pour(p, best);
        return;
      }
      p.vehicleId = best.id;
      p.atHelm = true;
      p.pos = best.pos;
    }
    events.add(SimEvent(SimEventKind.boarded, vehicle: best.kind));
    _pour(p, best);
  }

  /// Empties the player's jerrycan into a road vehicle that is low on fuel.
  void _pour(PlayerState p, VehicleState v) {
    if (!p.jerrycan || v.spec.rail || v.spec.boat || v.fuel >= Balance.jerrycanBelow) return;
    p.jerrycan = false;
    v.fuel = math.min(Balance.fuelTank, v.fuel + Balance.jerrycanFuel);
    events.add(const SimEvent(SimEventKind.jerrycan));
  }

  void _putOnDeck(PlayerState p, VehicleState v, Vec2 at) {
    final d = at - v.pos;
    p.vehicleId = v.id;
    p.atHelm = false;
    p.deckAlong = d.x * v.forward.x + d.y * v.forward.y;
    p.deckAcross = d.x * v.right.x + d.y * v.right.y;
    _clampDeck(p, v);
    p.pos = v.local(p.deckAlong, p.deckAcross);
  }

  void _clampDeck(PlayerState p, VehicleState v) {
    final la = v.spec.length / 2 - 0.6, lc = v.spec.width / 2 - 0.5;
    p.deckAlong = p.deckAlong.clamp(-la, la);
    p.deckAcross = p.deckAcross.clamp(-lc, lc);
  }

  void _walkOnDeck(PlayerState p, VehicleState v, Vec2 move) {
    final m = move.clampedToUnit();
    if (m.length > 0) {
      final f = v.forward, r = v.right;
      p.deckAlong += (m.x * f.x + m.y * f.y) * Balance.deckWalkSpeed * _dt;
      p.deckAcross += (m.x * r.x + m.y * r.y) * Balance.deckWalkSpeed * _dt;
      _clampDeck(p, v);
      p.heading = headingOf(m);
    }
    p.pos = v.local(p.deckAlong, p.deckAcross);
  }

  void _coast(VehicleState v) {
    v.speed *= DMath.exp(-Balance.boatCoastDecay * _dt);
    physics.advance(v, _near(v), _dt);
  }

  void _leaveLand(PlayerState p, VehicleState v, {bool stop = true}) {
    final w = v.spec.width / 2 + Balance.personRadius + 0.4;
    Vec2? spot;
    for (final side in [1.0, -1.0]) {
      final q = nearestFree(collision, v.pos + v.right * (w * side), Balance.personRadius, maxDist: 2);
      if (collision.isFree(q, Balance.personRadius) && v.hullDistance(q) > Balance.personRadius) {
        spot = q;
        break;
      }
    }
    p.vehicleId = null;
    p.atHelm = false;
    p.pos = spot ?? nearestFree(collision, v.pos + v.right * w, Balance.personRadius, maxDist: 8);
    if (stop) v.speed = 0;
    events.add(SimEvent(SimEventKind.leftVehicle, vehicle: v.kind));
  }

  /// Off a boat onto land within reach of the hull, if there is any.
  void _stepOff(PlayerState p, VehicleState v) {
    final surface = world?.surface;
    Vec2? best;
    var bestD = double.infinity;
    for (var a = 0; a < 32; a++) {
      final ang = a / 32 * 2 * math.pi;
      final dir = Vec2(DMath.sin(ang), -DMath.cos(ang));
      final edge = _hullEdge(v, dir);
      for (var d = 0.5; d <= Balance.stepOffReach; d += 0.5) {
        final q = edge + dir * d;
        if (surface != null &&
            surface.cells.isNotEmpty &&
            surface.at(q.x, q.y) & (Surface.foot | Surface.road) == 0 &&
            surface.has(q.x, q.y, Surface.water)) {
          continue;
        }
        if (!collision.isFree(q, Balance.personRadius)) continue;
        final dd = (q - p.pos).length;
        if (dd < bestD) {
          best = q;
          bestD = dd;
        }
        break;
      }
    }
    if (best == null) {
      events.add(const SimEvent(SimEventKind.dockFirst));
      return;
    }
    p.vehicleId = null;
    p.atHelm = false;
    p.pos = best;
    events.add(SimEvent(SimEventKind.leftVehicle, vehicle: v.kind));
  }

  Vec2 _hullEdge(VehicleState v, Vec2 dir) {
    var t = 0.0;
    while (t < v.spec.length && v.hullContains(v.pos + dir * t)) {
      t += 0.25;
    }
    return v.pos + dir * t;
  }

  Iterable<VehicleState> _near(VehicleState v) sync* {
    final lim = v.spec.length + 12;
    for (final o in vehicles) {
      if (identical(o, v)) continue;
      if ((o.pos.x - v.pos.x).abs() < lim && (o.pos.y - v.pos.y).abs() < lim) yield o;
    }
  }

  // ---------------------------------------------------------------- ferries

  void _runFerry(FerryState f) {
    final v = vehicleById(f.vehicleId)!;
    if (f.wait > 0) {
      f.wait -= _dt;
      v.speed = 0;
    } else {
      final target = f.towardsB ? f.b : f.a;
      final d = target.pos - v.pos;
      final len = d.length;
      if (len < 0.05) {
        v.pos = target.pos;
        v.speed = 0;
        f.towardsB = !f.towardsB;
        f.wait = Balance.ferryWait;
      } else {
        final step = math.min(Balance.ferrySpeed * _dt, len);
        v.speed = Balance.ferrySpeed;
        v.pos = v.pos + d * (step / len);
      }
    }
    // Passengers ride along.
    for (final p in players) {
      if (p.vehicleId == v.id) p.pos = v.local(p.deckAlong, p.deckAcross);
    }
  }

  // ---------------------------------------------------------------- world

  void _populate(WorldData w, Vec2 spawn) {
    for (final b in w.berths) {
      if (!b.isFerry) addVehicle(VehicleKind.boat, b.pos, b.heading);
    }
    for (final (a, b) in w.ferries) {
      final ferry = addVehicle(VehicleKind.ferry, w.berths[a].pos, w.berths[a].heading, fuel: 100);
      ferries.add(FerryState(ferry.id, w.berths[a], w.berths[b]));
    }
    // A showcase of every kind on the nearest free kerbside slots.
    final bySpawn = [for (var i = 0; i < w.parking.length; i++) i]
      ..sort((a, b) {
        final c = (w.parking[a].pos - spawn).length.compareTo((w.parking[b].pos - spawn).length);
        return c != 0 ? c : a.compareTo(b);
      });
    final used = <int>{};
    var k = 0;
    for (final i in bySpawn) {
      if (k >= Balance.showcase.length) break;
      if (_park(Balance.showcase[k], w.parking[i])) {
        used.add(i);
        k++;
      }
    }
    final park = Rng(worldSeed ^ 0x5bd1e995);
    final total = Balance.parkedMix.values.fold(0, (a, b) => a + b);
    for (var i = 0; i < w.parking.length; i++) {
      if (used.contains(i) || park.nextDouble() >= Balance.parkedFill) continue;
      var pick = park.nextInt(total);
      var kind = Balance.parkedMix.keys.first;
      for (final e in Balance.parkedMix.entries) {
        if (pick < e.value) {
          kind = e.key;
          break;
        }
        pick -= e.value;
      }
      _park(kind, w.parking[i], fuel: 30 + park.nextDouble() * 60);
    }
  }

  bool _park(VehicleKind kind, ParkingSlot slot, {double fuel = 80}) {
    final spec = Balance.vehicles[kind]!;
    // Slots fit a car; anything wider stands further onto the pavement (to the right of the slot).
    final out = math.max(0.0, (spec.width - Balance.vehicles[VehicleKind.sedan]!.width) / 2);
    final pos = slot.pos + Vec2(DMath.cos(slot.heading), DMath.sin(slot.heading)) * out;
    final probe = VehicleState(id: -1, kind: kind, pos: pos, heading: slot.heading);
    for (final o in probe.circleOffsets) {
      if (!collision.isFree(probe.pos + probe.forward * o, spec.width / 2)) return false;
    }
    for (final v in vehicles) {
      if ((v.pos - pos).length < (spec.length + v.spec.length) / 2 + 0.5) return false;
    }
    addVehicle(kind, pos, slot.heading, fuel: fuel);
    return true;
  }

  // ---------------------------------------------------------------- state

  /// atan2 with north = 0 and clockwise positive.
  static double headingOf(Vec2 d) => DMath.atan2(d.x, -d.y);

  /// Stable hash of the full simulation state, for determinism tests and save checks.
  int fingerprint() {
    final h = _Fnv32();
    _fingerprintInto((_) => h);
    return h.value;
  }

  /// The [fingerprint] split by system, to find where two devices drift apart.
  Map<String, int> fingerprintParts() {
    final parts = <String, _Fnv32>{};
    _fingerprintInto((name) => parts.putIfAbsent(name, _Fnv32.new));
    return {for (final e in parts.entries) e.key: e.value.value};
  }

  void _fingerprintInto(_Fnv32 Function(String part) at) {
    var h = at('clock');
    h.addInt(worldSeed);
    h.addInt(tick);
    h.addDouble(clock);
    h = at('weather');
    weather.fingerprint(h.addInt, h.addDouble);
    h = at('influence');
    influence.fingerprint(h.addInt, h.addDouble);
    h = at('base');
    base.fingerprint(h.addInt);
    h = at('gang');
    gang.fingerprint(h.addInt);
    h = at('law');
    law.fingerprint(h.addInt, h.addDouble);
    h = at('rail');
    for (final t in rail.trains) {
      h.addInt(t.line);
      h.addDouble(t.s);
    }
    h = at('rng');
    h.addInt(rng.state);
    h = at('players');
    for (final p in players) {
      h.addDouble(p.pos.x);
      h.addDouble(p.pos.y);
      h.addDouble(p.heading);
      h.addInt(p.vehicleId ?? -1);
      h.addDouble(p.jumpLeft);
      h.addDouble(p.vel.x);
      h.addDouble(p.vel.y);
      h.addDouble(p.rollLeft);
      h.addDouble(p.stunLeft);
      h.addDouble(p.stamina);
      h.addDouble(p.reloadLeft);
      for (final w in handWeapons) {
        h.addInt(p.loaded[w] ?? -1);
      }
    }
    if (spy case final spy?) spy.fingerprint(at('spy').addInt, at('spy').addDouble);
    h = at('traffic');
    traffic.fingerprint(h.addInt, h.addDouble);
    h = at('pedestrians');
    pedestrians.fingerprint(h.addInt, h.addDouble);
    h = at('combat');
    combat.fingerprint(h.addInt, h.addDouble);
    h = at('vehicles');
    for (final v in vehicles) {
      h.addInt(v.id);
      h.addDouble(v.pos.x);
      h.addDouble(v.pos.y);
      h.addDouble(v.heading);
      h.addDouble(v.speed);
      h.addDouble(v.fuel);
      h.addDouble(v.hp);
    }
  }

  /// Version of [toJson]; a save of another version starts a new game.
  /// Versions 3 (before M7) and 4 (before M9) still load: what they lack starts from scratch.
  /// Version 8 put the fists in slot 0 of the weapon bar (plan Z2a): older slots move up one.
  /// Version 9 added the wardrobe (plan Z4); older saves get the default looks.
  static const int saveVersion = 9;
  static const Set<int> _readable = {3, 4, 5, 6, 7, 8, 9};

  /// Versioned, JSON-ready snapshot of the state.
  Map<String, Object> toJson() => {
    'v': saveVersion,
    'spawn': [spawnPoint.x, spawnPoint.y],
    'seed': worldSeed,
    'tick': tick,
    'clock': clock,
    'weather': weather.toJson(),
    'rng': rng.state,
    // Only the first player is kept: a second one joins again with a controller (plan Z6a).
    'players': [
      for (final p in players.take(1))
        {
          'x': p.pos.x,
          'y': p.pos.y,
          'h': p.heading,
          'hp': p.hp,
          'armor': p.armor,
          'money': p.money,
          'slot': p.weaponSlot,
          'can': p.jerrycan,
          'ammo': {for (final e in p.ammo.entries) e.key.name: e.value},
          'veh': ?(rail.trainOf(p.vehicleId) == null ? p.vehicleId : null),
          'helm': p.atHelm,
          'da': p.deckAlong,
          'roof': ?p.roof,
          'tier': {for (final e in p.tier.entries) e.key.name: e.value},
          'mag': {for (final e in p.loaded.entries) e.key.name: e.value},
          'mt': {for (final e in p.magTier.entries) e.key.name: e.value},
          'rt': {for (final e in p.reloadTier.entries) e.key.name: e.value},
          if (p.reloading != null) 'rl': [p.reloading!.name, p.reloadLeft],
          'rep': p.reputation,
          'dc': p.deckAcross,
        },
    ],
    'vehicles': [
      for (final v in vehicles)
        if (traffic.carOf(v.id) == null && rail.trainOf(v.id) == null)
          {
            'id': v.id,
            'k': v.kind.name,
            'x': v.pos.x,
            'y': v.pos.y,
            'h': v.heading,
            's': v.speed,
            'hp': v.hp,
            'f': v.fuel,
            'arm': v.armored,
            'dirt': v.dirt,
            'paint': ?v.paint,
            'wear': v.wear,
            'burn': v.burning,
            'wreck': v.wreck,
            if (v.fromTraffic) 'ft': true,
          },
    ],
    'combat': combat.toJson(),
    'sites': shops.toJson(),
    'jobs': jobs.toJson(),
    'districts': influence.toJson(),
    'base': base.toJson(),
    'gang': gang.toJson(),
    'law': law.toJson(),
    'look': wardrobe.toJson(),
  };

  /// Restores a snapshot made by [toJson]. Ferry routes come from [world].
  static Sim fromJson(Map<String, Object?> json, {CollisionMap? collision, WorldData? world}) {
    if (!_readable.contains(json['v'])) {
      throw FormatException('unsupported save version ${json['v']}');
    }
    // Built with the world so places and pickups exist; its own parked cars
    // and ferries are dropped for the saved ones.
    final spawn = (json['spawn'] as List?)?.cast<num>();
    final sim =
        Sim(
            seed: json['seed']! as int,
            collision: collision,
            world: world,
            populate: false,
            spawn: spawn == null ? Vec2.zero : Vec2(spawn[0].toDouble(), spawn[1].toDouble()),
          )
          ..tick = json['tick']! as int
          ..clock = (json['clock'] as num?)?.toDouble() ?? Balance.newGameHour / 24 * Balance.dayLength
          ..rng.state = json['rng']! as int;
    sim.weather.load((json['weather'] as Map?)?.cast<String, Object?>());
    sim.vehicles.clear();
    sim.ferries.clear();
    sim.traffic.autoSpawn = true;
    sim.pedestrians.autoSpawn = true;
    double d(Object? o) => (o! as num).toDouble();
    for (final v in (json['vehicles']! as List).cast<Map<String, Object?>>()) {
      sim.vehicles.add(
        VehicleState(
            id: v['id']! as int,
            kind: VehicleKind.values.byName(v['k']! as String),
            pos: Vec2(d(v['x']), d(v['y'])),
            heading: d(v['h']),
            hp: d(v['hp']),
            fuel: d(v['f']),
          )
          ..speed = d(v['s'])
          ..armored = v['arm'] as bool? ?? false
          ..dirt = (v['dirt'] as num?)?.toDouble() ?? 0
          ..paint = v['paint'] as int?
          ..burning = v['burn'] as bool? ?? false
          ..wreck = v['wreck'] as bool? ?? false
          ..fromTraffic = v['ft'] as bool? ?? false
          ..wear.setAll(0, [
            for (final w in (v['wear'] as List? ?? const []).take(VehicleZone.values.length)) (w as num).toDouble(),
          ]),
      );
    }
    sim._nextVehicleId = sim.vehicles.fold(0, (m, v) => math.max(m, v.id)) + 1;
    if (world != null) {
      final ferryIds = [
        for (final v in sim.vehicles)
          if (v.kind == VehicleKind.ferry) v.id,
      ];
      for (var i = 0; i < world.ferries.length && i < ferryIds.length; i++) {
        final (a, b) = world.ferries[i];
        sim.ferries.add(FerryState(ferryIds[i], world.berths[a], world.berths[b]));
      }
    }
    final version = json['v']! as int;
    final saved = (json['players']! as List).cast<Map<String, Object?>>();
    sim.players
      ..clear()
      ..addAll([
        for (final p in saved)
          PlayerState(pos: Vec2(d(p['x']), d(p['y'])), heading: d(p['h']))
            ..hp = d(p['hp'])
            ..armor = (p['armor'] as num?)?.toDouble() ?? 0
            ..weaponSlot = ((p['slot'] as int? ?? 0) + (version < 8 ? 1 : 0)).clamp(0, weaponSlots.length - 1)
            ..ammo.addAll({
              for (final e in ((p['ammo'] as Map?) ?? const {}).entries)
                ?WeaponKind.values.asNameMap()[e.key]: (e.value as num).toInt(),
            })
            ..money = d(p['money'])
            ..jerrycan = p['can'] as bool? ?? false
            ..vehicleId = p['veh'] as int?
            ..atHelm = p['helm']! as bool
            ..deckAlong = d(p['da'])
            ..deckAcross = d(p['dc'])
            ..roof = p['roof'] as int?
            ..tier.addAll({
              for (final e in ((p['tier'] as Map?) ?? const {}).entries)
                ?WeaponKind.values.asNameMap()[e.key]: (e.value as num).toInt().clamp(0, Balance.weaponTierMax),
            })
            ..reputation = (p['rep'] as num?)?.toDouble() ?? 0
            .._loadMagazines(p),
      ]);
    for (final p in sim.players) {
      p.lastVehicle = p.vehicleId;
    }
    sim.shops.loadJson(json['sites'] as List?);
    sim.jobs.loadJson((json['jobs'] as Map?)?.cast<String, Object?>());
    sim.influence.loadJson((json['districts'] as Map?)?.cast<String, Object?>());
    sim.base.loadJson((json['base'] as Map?)?.cast<String, Object?>());
    sim.gang.loadJson((json['gang'] as Map?)?.cast<String, Object?>());
    sim.law.loadJson((json['law'] as Map?)?.cast<String, Object?>());
    sim.wardrobe.load(json['look']);
    sim.combat.loadJson((json['combat'] as Map?)?.cast<String, Object?>() ?? const {});
    return sim;
  }
}

/// FNV-1a over the raw bytes of the state.
class _Fnv32 {
  int value = 0x811C9DC5;
  final ByteData _buf = ByteData(8);

  void _bytes(int count) {
    for (var i = 0; i < count; i++) {
      value ^= _buf.getUint8(i);
      value = (value * 0x01000193) & 0xFFFFFFFF;
    }
  }

  void addInt(int v) {
    _buf.setInt64(0, v);
    _bytes(8);
  }

  void addDouble(double v) {
    _buf.setFloat64(0, v);
    _bytes(8);
  }
}

extension on PlayerState {
  /// Magazines from a save (plan Z5); an older save has none, and weapons load on first use.
  void _loadMagazines(Map<String, Object?> j) {
    Map<WeaponKind, int> ints(Object? m, int max) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        ?WeaponKind.values.asNameMap()[e.key]: (e.value as num).toInt().clamp(0, max),
    };
    loaded.addAll(ints(j['mag'], 1 << 20));
    magTier.addAll(ints(j['mt'], Balance.weaponTierMax));
    reloadTier.addAll(ints(j['rt'], Balance.weaponTierMax));
    if (j['rl'] case [final String w, final num left]) {
      reloading = WeaponKind.values.asNameMap()[w];
      reloadLeft = reloading == null ? 0 : left.toDouble();
    }
  }
}
