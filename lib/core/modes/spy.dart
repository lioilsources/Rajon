import 'dart:math' as math;

import '../balance.dart';
import '../combat/weapons.dart';
import '../map/collision_map.dart';
import '../rng.dart';
import '../sim.dart';
import '../vec2.dart';

/// One player's part in [Spy].
class SpyAgent {
  int score = 0;

  /// Rounds won.
  int wins = 0;

  /// The walker id this player is dressed as: they look like the walker with that id would.
  int look = 0;

  /// Seconds everybody still sees this player outlined, and seconds spent out of the area.
  double revealed = 0, outside = 0;

  /// Who hit this player last, how, and for how long it still counts.
  PlayerState? hitBy;
  bool silent = false;
  double hitLeft = 0;
}

/// "Na špiona" (plan Z6c §7.3): players hide among the walkers of a small area and quietly
/// take each other out. Everything else of the game (police, jobs, gangs, cars, shops) rests.
///
/// Whoever kills a walker instead is outlined for a while and loses a point.
class Spy {
  Spy(this.sim, this.district) : rng = Rng(sim.worldSeed ^ 0x51A7E) {
    agents.addAll([for (final _ in sim.players) SpyAgent()]);
    _newRound();
  }

  final Sim sim;

  /// The district chosen by the host, by its map id; an unknown one means anywhere.
  final String district;
  final Rng rng;

  /// In the order of [Sim.players].
  final List<SpyAgent> agents = [];

  /// The round's area.
  Vec2 centre = Vec2.zero;
  double radius = 0;

  int round = 0;

  /// Seconds left of the round, or of the break after it.
  double left = 0;

  /// Between rounds: scores show, nobody can act.
  bool paused = false;

  /// Sidewalks inside the area.
  final List<int> _walks = [];

  static const double _dt = Balance.tickDt;

  SpyAgent of(PlayerState p) => agents[sim.players.indexOf(p)];

  /// Everybody sees player [i] for who they are.
  bool shown(int i) => paused || agents[i].revealed > 0;

  // ---------------------------------------------------------------- rounds

  void _newRound() {
    round++;
    paused = false;
    left = Balance.spyRound;
    radius = Balance.spyRadius + Balance.spyRadiusPerPlayer * sim.players.length;
    _pickArea();
    sim.pedestrians.confine(centre, radius, Balance.spyCrowd + Balance.spyCrowdPerPlayer * sim.players.length);
    for (final a in agents) {
      a
        ..score = 0
        ..revealed = 0;
    }
    // Everybody off the old places first, so nobody is kept away from where somebody was.
    for (final p in sim.players) {
      p.pos = const Vec2(1e6, 1e6);
    }
    for (final p in sim.players) {
      _enter(p);
    }
    sim.events.toAll(SimEvent(SimEventKind.spyRound, amount: round.toDouble()));
  }

  /// The busiest of a few places in the district: the one with the most sidewalk around.
  void _pickArea() {
    final net = sim.net;
    final map = sim.influence.map;
    final want = map.districts.indexWhere((d) => d.id == district);
    Vec2 mid(int id) => net.walks[id].path.at(net.walks[id].length / 2);
    var ids = [
      for (final w in net.walks)
        if (want >= 0 && map.at(mid(w.id).x, mid(w.id).y) == want) w.id,
    ];
    if (ids.isEmpty) ids = [for (final w in net.walks) w.id];
    centre = sim.spawnPoint;
    var best = 0.0;
    for (var k = 0; k < Balance.spyAreaTries && ids.isNotEmpty; k++) {
      final c = mid(ids[rng.nextInt(ids.length)]);
      final length = _walksIn(c).fold(0.0, (sum, id) => sum + net.walks[id].length);
      if (length <= best) continue;
      best = length;
      centre = c;
    }
    _walks
      ..clear()
      ..addAll(_walksIn(centre));
  }

  List<int> _walksIn(Vec2 c) => [
    for (final w in sim.net.walks)
      if (w.length >= 3 && (w.path.at(w.length / 2) - c).length < radius - w.length / 2) w.id,
  ];

  /// Puts [p] on a sidewalk away from the others as one more walker, in new clothes.
  void _enter(PlayerState p) {
    final a = of(p);
    if (p.guise case final g?) sim.pedestrians.release(g);
    p
      ..guise = null
      ..hp = Balance.playerMaxHp
      ..armor = 0
      ..vehicleId = null
      ..atHelm = false
      ..roof = null
      ..vel = Vec2.zero
      ..jumpLeft = 0
      ..rollLeft = 0
      ..stunLeft = 0
      ..comboLeft = 0
      ..strike = null
      ..reloading = null
      ..reloadLeft = 0
      ..weaponSlot = 0;
    p.ammo.updateAll((_, _) => 0);
    p.loaded
      ..clear()
      ..[weaponOfSpies] = Balance.spyRounds;
    a
      ..look = sim.pedestrians.freshId()
      ..outside = 0
      ..hitBy = null
      ..hitLeft = 0;

    double alone(Vec2 at) =>
        sim.players.fold(double.infinity, (d, o) => identical(o, p) ? d : math.min(d, (o.pos - at).length));
    (int, double)? spot;
    var bestD = -1.0;
    for (var k = 0; k < Balance.spySpotTries && _walks.isNotEmpty; k++) {
      final id = _walks[rng.nextInt(_walks.length)];
      final s = rng.nextDouble() * sim.net.walks[id].length;
      final d = alone(sim.net.walks[id].path.at(s));
      if (d <= bestD) continue;
      spot = (id, s);
      bestD = d;
      if (d >= Balance.pedSpawnMinDistance) break;
    }
    if (spot == null) {
      p.pos = nearestFree(sim.collision, centre, Balance.personRadius);
      return;
    }
    final g = sim.pedestrians.leadOn(spot.$1, spot.$2, a.look);
    p
      ..guise = g
      ..guiseHeld = true
      ..pos = g.pos
      ..heading = g.heading;
  }

  // ---------------------------------------------------------------- what happens

  /// [p] was hurt by [by] (null: a tram and the like).
  void hit(PlayerState p, PlayerState? by, {bool silent = false}) {
    sim.dropGuise(p);
    if (by == null) return;
    of(p)
      ..hitBy = by
      ..silent = silent
      ..hitLeft = Balance.spyHitCounts;
  }

  /// [p] is out: a body stays, whoever did it scores, and [p] comes back as somebody else.
  void fallen(PlayerState p) {
    final a = of(p);
    sim.pedestrians.addBody(a.look, p.pos, p.heading);
    final by = a.hitLeft > 0 ? a.hitBy : null;
    final points = by == null || paused ? 0 : (a.silent ? Balance.spySilent : Balance.spyLoud);
    if (by != null && sim.players.contains(by)) of(by).score += points;
    sim.events.toAll(
      SimEvent(
        SimEventKind.spyKill,
        player: by == null ? null : sim.players.indexOf(by),
        other: sim.players.indexOf(p),
        amount: points.toDouble(),
      ),
    );
    _enter(p);
  }

  /// [p] killed somebody who only lives here.
  void wrong(PlayerState p) {
    if (paused) return;
    final a = of(p);
    a
      ..score -= Balance.spyWrong
      ..revealed = Balance.spyReveal;
    sim.events.toAll(SimEvent(SimEventKind.spyWrong, player: sim.players.indexOf(p)));
  }

  /// The player at [index] is leaving the game (still in [Sim.players]).
  void leave(int index) {
    final p = sim.players[index];
    if (p.guise case final g?) sim.pedestrians.release(g);
    for (final a in agents) {
      if (identical(a.hitBy, p)) a.hitBy = null;
    }
    agents.removeAt(index);
  }

  void step() {
    left -= _dt;
    if (left <= 0) {
      if (paused) return _newRound();
      paused = true;
      left = Balance.spyBreak;
      sim.combat.shots.clear();
      final top = agents.fold(0, (m, a) => math.max(m, a.score));
      for (final a in agents) {
        if (top > 0 && a.score == top) a.wins++;
      }
      sim.events.toAll(const SimEvent(SimEventKind.spyOver));
    }
    for (final (i, a) in agents.indexed) {
      final p = sim.players[i];
      if (a.revealed > 0) a.revealed = math.max(0, a.revealed - _dt);
      if (a.hitLeft > 0) a.hitLeft = math.max(0, a.hitLeft - _dt);
      if (p.guise != null && p.hp > 0) p.hp = math.min(Balance.playerMaxHp, p.hp + Balance.spyHeal * _dt);
      if ((p.pos - centre).length <= radius + Balance.spyEdge) {
        a.outside = 0;
        continue;
      }
      a.outside += _dt;
      // Out of the area there is nowhere to hide.
      if (a.outside > Balance.spyOutside) a.revealed = math.max(a.revealed, 1);
    }
  }

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(rng.state);
    addInt(round);
    addInt(paused ? 1 : 0);
    addDouble(left);
    addDouble(centre.x);
    addDouble(centre.y);
    for (final a in agents) {
      addInt(a.score);
      addInt(a.wins);
      addInt(a.look);
      addDouble(a.revealed);
      addDouble(a.outside);
    }
  }
}
