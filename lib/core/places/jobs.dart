import 'dart:math' as math;

import '../balance.dart';
import '../combat/combat.dart';
import '../map/world_data.dart';
import '../rng.dart';
import '../sim.dart';
import '../vec2.dart';
import '../dmath.dart';
import '../intent.dart';

/// The five jobs of the prototype (plan §8.7), placed on the real map,
/// [clear]: drive the gang out of a corner of its district (M9c), a fourth offer, and
/// [amends]: a delivery for a district that hates the player (plan Z3).
enum JobKind { taxi, deliver, hit, protect, bomb, clear, amends }

/// A job a dispatch offers: where it starts ([a]), where it ends ([b]) and the pay.
class JobOffer {
  const JobOffer(this.kind, this.a, this.b, this.reward);

  final JobKind kind;
  final Vec2 a, b;
  final double reward;
}

/// What the player tells a dispatch: take offer [take], or drop the running job.
class JobCommand {
  const JobCommand.take(int index) : take = index, cancel = false;
  const JobCommand.cancel() : take = -1, cancel = true;

  final int take;
  final bool cancel;
}

/// The running job and how far along it is.
class Job {
  Job(this.offer, this.dispatch);

  final JobOffer offer;

  /// Index of the dispatch site in [WorldData.sites] that gave it.
  final int dispatch;

  /// 0: go to [JobOffer.a]; 1: the second part (ride, carry, guard, run).
  int stage = 0;

  /// The fare, the target or the VIP.
  int? actorId;

  /// The gang's group to drive out ([JobKind.clear]).
  final List<int> group = [];

  /// Guard time left, the bomb's fuse, planting progress, the next wave.
  double timer = 0, plant = 0, wave = 0;

  /// Where to go now.
  Vec2 get target => stage == 0 ? offer.a : offer.b;
}

/// Dispatches, their offers and the running job (plan §8.7).
///
/// The players share one job: anybody can take it, drop it and do any part of it, and
/// everybody gets the full pay and the reputation.
class Jobs {
  Jobs(this.sim) {
    _initPoints();
  }

  final Sim sim;

  /// Per dispatch site index: how many jobs it has handed out (picks the next offers).
  final Map<int, int> generation = {};
  Job? active;

  /// Road points in the main network where jobs can start or end.
  final List<Vec2> _points = [];

  static const double _dt = Balance.tickDt;

  List<Site> get _sites => sim.world?.sites ?? const [];

  void _initPoints() {
    final g = sim.world?.roads ?? RoadGraph.empty;
    if (g.edges.isEmpty) return;
    // The biggest connected part of the road graph.
    final adj = <int, List<int>>{};
    for (final e in g.edges) {
      (adj[e.a] ??= []).add(e.b);
      (adj[e.b] ??= []).add(e.a);
    }
    var best = <int>{};
    final seen = <int>{};
    for (final start in adj.keys.toList()..sort()) {
      if (seen.contains(start)) continue;
      final comp = <int>{start};
      final stack = [start];
      while (stack.isNotEmpty) {
        for (final m in adj[stack.removeLast()]!) {
          if (comp.add(m)) stack.add(m);
        }
      }
      seen.addAll(comp);
      if (comp.length > best.length) best = comp;
    }
    for (final e in g.edges) {
      if (!best.contains(e.a) || e.rank > 4 || e.points.length < 2) continue;
      final mid = e.points.length ~/ 2;
      _points.add((e.points[mid - 1 < 0 ? 0 : mid - 1] + e.points[mid]) * 0.5);
    }
  }

  /// The three offers of dispatch site [site], fixed by the world seed and how many it has given.
  List<JobOffer> offers(int site) {
    final s = _sites[site];
    final gen = generation[site] ?? 0;
    final r = Rng(sim.worldSeed ^ ((site + 1) * 0x9E3779B1) ^ (gen * 0x85EBCA6B));
    final out = <JobOffer>[];
    final kinds = [
      for (final k in JobKind.values)
        if (k != JobKind.clear && k != JobKind.amends) k,
    ];
    for (var i = 0; i < Balance.jobOffers && _points.isNotEmpty; i++) {
      final kind = kinds.removeAt(r.nextInt(kinds.length));
      final a = _pick(r, s.door, Balance.jobNear, Balance.jobFar);
      var b = a;
      if (kind == JobKind.taxi || kind == JobKind.deliver) b = _pick(r, a, Balance.jobLegMin, Balance.jobFar);
      final dist = (s.door - a).length + (a - b).length;
      final pay =
          (Balance.jobBase[kind.index] + dist * Balance.jobPerMetre[kind.index]) * _repShare(Balance.repRewardBonus);
      out.add(JobOffer(kind, a, b, pay.roundToDouble()));
    }
    final clear = _clearOffer(r);
    if (clear != null) out.add(clear);
    final amends = _amendsOffer(r);
    if (amends != null) out.add(amends);
    return out;
  }

  /// "Make amends": carry something across the first district that hates the player (plan Z3).
  JobOffer? _amendsOffer(Rng r) {
    final inf = sim.influence;
    for (var i = 0; i < inf.values.length; i++) {
      if (!inf.hated(i)) continue;
      final there = [
        for (final p in _points)
          if (inf.at(p) == i) p,
      ];
      if (there.length < 2) continue;
      final a = there[r.nextInt(there.length)];
      var b = there[r.nextInt(there.length)];
      for (var k = 0; k < 20 && (b - a).length < Balance.jobLegMin / 2; k++) {
        b = there[r.nextInt(there.length)];
      }
      return JobOffer(JobKind.amends, a, b, Balance.amendsReward);
    }
    return null;
  }

  /// "Drive the gang out": a road point in the gang's district, away from its seat;
  /// only while the gang is about (M9c).
  JobOffer? _clearOffer(Rng r) {
    final g = sim.gang;
    final seat = g.hq;
    if (seat == null || sim.calendar.days.floor() < g.restUntil) return null;
    final inf = sim.influence;
    final there = [
      for (final p in _points)
        if (inf.at(p) == g.hqDistrict && (p - seat).length > Balance.hqWake) p,
    ];
    if (there.isEmpty) return null;
    final a = there[r.nextInt(there.length)];
    return JobOffer(JobKind.clear, a, a, (Balance.clearReward * _repShare(Balance.repRewardBonus)).roundToDouble());
  }

  /// 1 plus [bonus] scaled by the best reputation among the players (plan M7 §2.3).
  double _repShare(double bonus) {
    final rep = sim.players.fold(0.0, (r, p) => math.max(r, p.reputation));
    return 1 + bonus * rep / Balance.repMax;
  }

  Vec2 _pick(Rng r, Vec2 from, double near, double far) {
    for (var tries = 0; tries < 200; tries++) {
      final p = _points[r.nextInt(_points.length)];
      final d = (p - from).length;
      if (d >= near && d <= far) return p;
    }
    return _points[r.nextInt(_points.length)];
  }

  /// The dispatch the player stands at, as an index into the world's sites.
  int? dispatchAt(PlayerState p) {
    final site = sim.shops.siteAt(p);
    if (site == null || site.role != SiteRole.dispatch) return null;
    return _sites.indexOf(site);
  }

  void command(PlayerState p, JobCommand c) {
    if (c.cancel) {
      if (active != null) {
        _clear();
        _ended(done: false);
        sim.events.toAll(const SimEvent(SimEventKind.jobFailed));
      }
      return;
    }
    final at = dispatchAt(p);
    if (at == null || active != null) return;
    final list = offers(at);
    if (c.take < 0 || c.take >= list.length) return;
    final job = Job(list[c.take], at);
    generation[at] = (generation[at] ?? 0) + 1;
    active = job;
    final o = job.offer;
    switch (o.kind) {
      case JobKind.taxi:
        job.actorId = sim.combat.spawnActor(ActorKind.fare, o.a).id;
      case JobKind.hit:
        job.actorId = sim.combat
            .spawnActor(ActorKind.hostile, o.a, hp: Balance.jobHitHp * _repShare(Balance.repHostileBonus))
            .id;
      case JobKind.protect:
        job.actorId = sim.combat.spawnActor(ActorKind.vip, o.a).id;
      case JobKind.clear:
        for (var k = 0; k < Balance.clearGroup; k++) {
          final ang = k * 2 * math.pi / Balance.clearGroup;
          job.group.add(
            sim.combat
                .spawnActor(
                  ActorKind.hostile,
                  o.a + Vec2(DMath.sin(ang), -DMath.cos(ang)) * 4,
                  hp: Balance.hostileHp * _repShare(Balance.repHostileBonus),
                )
                .id,
          );
        }
      case JobKind.deliver || JobKind.bomb || JobKind.amends:
        break;
    }
    sim.events.toAll(SimEvent(SimEventKind.jobTaken, job: o.kind));
  }

  Actor? _actor(Job j) {
    for (final a in sim.combat.actors) {
      if (a.id == j.actorId) return a;
    }
    return null;
  }

  void _clear() {
    final j = active;
    if (j == null) return;
    final a = _actor(j);
    // The fare and the VIP leave; a hit target stays around as an ordinary hostile.
    if (a != null && (a.kind == ActorKind.fare || a.kind == ActorKind.vip)) sim.combat.actors.remove(a);
    active = null;
  }

  /// Done by [p]: everybody is paid; the influence goes to the district [p] is in.
  void _pay(PlayerState p, double amount) {
    for (final q in sim.players) {
      q.money += amount;
    }
    sim.influence.add(_at(p), Balance.influenceJob);
    sim.events.toAll(SimEvent(SimEventKind.jobDone, job: active!.offer.kind, amount: amount));
    _clear();
    _ended(done: true);
  }

  void _fail() {
    final kind = active!.offer.kind;
    sim.influence.add(_at(_nearest(active!.target)), -Balance.influenceFail);
    _clear();
    _ended(done: false);
    sim.events.toAll(SimEvent(SimEventKind.jobFailed, job: kind));
  }

  /// Reputation and the crew after a job (plan M7 §2.1, §2.3).
  void _ended({required bool done}) {
    for (final p in sim.players) {
      p.reputation = (p.reputation + (done ? Balance.repJob : -Balance.repFail)).clamp(0, Balance.repMax);
    }
    sim.combat.jobEnded(done: done);
  }

  /// Where the player is for the job: the vehicle if in one.
  Vec2 _at(PlayerState p) => sim.vehicleById(p.vehicleId)?.pos ?? p.pos;

  /// The player nearest to [q]; the earlier one when equally near.
  PlayerState _nearest(Vec2 q) {
    var best = sim.players.first;
    for (final p in sim.players) {
      if ((_at(p) - q).length < (_at(best) - q).length) best = p;
    }
    return best;
  }

  bool _stoppedNear(PlayerState p, Vec2 q, double r) {
    final v = sim.vehicleById(p.vehicleId);
    if (v != null && v.speed.abs() > Balance.siteStopSpeed) return false;
    return (_at(p) - q).length < r;
  }

  /// One fixed step; [intents] has one entry per player.
  void step(List<PlayerIntent> intents) {
    final j = active;
    if (j == null || sim.players.isEmpty) return;
    final o = j.offer;
    switch (o.kind) {
      case JobKind.taxi:
        final fare = _actor(j);
        if (fare == null || fare.dead) return _fail();
        if (j.stage == 0) {
          for (final p in sim.players) {
            final v = sim.vehicleById(p.vehicleId);
            if (v == null || v.spec.boat || !_stoppedNear(p, fare.pos, Balance.jobReach)) continue;
            final taken =
                sim.players.where((q) => q.vehicleId == v.id).length +
                sim.combat.actors.where((a) => a.vehicleId == v.id && !a.dead).length;
            if (taken >= v.spec.seats) {
              if (sim.tick % 120 == 0) sim.events.add(const SimEvent(SimEventKind.noSeat));
              continue;
            }
            fare.vehicleId = v.id;
            j.stage = 1;
            sim.events.add(const SimEvent(SimEventKind.fareIn));
            return;
          }
        } else {
          if (fare.vehicleId == null) {
            // The car is gone or wrecked: pick the fare up again where they stand.
            j.stage = 0;
            return;
          }
          for (final p in sim.players) {
            if (fare.vehicleId != p.vehicleId || !_stoppedNear(p, o.b, Balance.jobReach)) continue;
            return _pay(p, o.reward);
          }
        }
      case JobKind.deliver || JobKind.amends:
        final p = sim.players.where((p) => _stoppedNear(p, j.target, Balance.jobReach)).firstOrNull;
        if (p == null) return;
        if (j.stage == 0) {
          j.stage = 1;
          sim.events.add(const SimEvent(SimEventKind.parcelIn));
        } else {
          if (o.kind == JobKind.amends) sim.influence.restore(sim.influence.at(o.b));
          _pay(p, o.reward);
        }
      case JobKind.hit:
        final t = _actor(j);
        if (t == null || t.dead) _pay(_nearest(t?.pos ?? o.a), o.reward);
      case JobKind.clear:
        final alive = sim.combat.actors.where((a) => j.group.contains(a.id) && !a.dead);
        if (alive.isEmpty) {
          sim.influence.add(o.a, Balance.clearInfluence);
          _pay(_nearest(o.a), o.reward);
        }
      case JobKind.protect:
        final vip = _actor(j);
        if (vip == null || vip.dead) return _fail();
        if (j.stage == 0) {
          if (sim.players.any((p) => (_at(p) - vip.pos).length < Balance.jobGuardReach)) {
            j
              ..stage = 1
              ..timer = Balance.jobGuardTime
              ..wave = 2;
            sim.events.add(const SimEvent(SimEventKind.guardStart));
          }
          return;
        }
        j.timer -= _dt;
        j.wave -= _dt;
        if (j.wave <= 0) {
          j.wave = Balance.jobWaveEvery;
          final r = sim.combat.rng;
          final ang = r.nextDouble() * 2 * math.pi;
          sim.combat.spawnActor(
            ActorKind.hostile,
            vip.pos + Vec2(DMath.sin(ang), -DMath.cos(ang)) * Balance.jobWaveDistance,
          );
        }
        if (j.timer <= 0) _pay(_nearest(vip.pos), o.reward);
      case JobKind.bomb:
        if (j.stage == 0) {
          final planting = sim.players.indexed.any(
            (e) => e.$2.vehicleId == null && (e.$2.pos - o.a).length < Balance.jobPlantReach && intents[e.$1].interact,
          );
          j.plant = planting ? j.plant + _dt : 0;
          if (j.plant >= Balance.jobPlantTime) {
            j
              ..stage = 1
              ..timer = Balance.jobFuse;
            sim.events.add(const SimEvent(SimEventKind.bombSet));
          }
          return;
        }
        j.timer -= _dt;
        if (j.timer > 0) return;
        sim.combat.blast(o.a, Balance.jobBombRadius, Balance.jobBombDamage);
        // Somebody got away alive.
        final safe = sim.players.where((p) => p.hp > 0 && (_at(p) - o.a).length > Balance.jobBombSafe).firstOrNull;
        safe == null ? _fail() : _pay(safe, o.reward);
    }
  }

  Map<String, Object?> toJson() => {
    'gen': {for (final e in generation.entries) '${e.key}': e.value},
  };

  /// Restores which offers each dispatch has; a running job is not kept (its people are not saved).
  void loadJson(Map<String, Object?>? json) {
    if (json == null) return;
    for (final e in ((json['gen'] as Map?) ?? const {}).entries) {
      generation[int.parse(e.key as String)] = e.value as int;
    }
  }
}
