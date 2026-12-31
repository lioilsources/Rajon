import 'dart:math' as math;

import '../balance.dart';
import '../dmath.dart';
import '../knock.dart';
import '../map/collision_map.dart';
import '../rng.dart';
import '../vec2.dart';
import 'road_net.dart';
import 'traffic.dart';

enum WalkerMode { walk, route, waitCross, flee }

/// One pedestrian.
class Walker with Knock {
  Walker(this.id, this.walk, this.s, this.dir, this.track, this.speed);

  final int id;

  /// Current sidewalk, arc length, direction along it (+1 A→B, −1 back) and track.
  int walk;
  double s;
  int dir;
  int track;

  /// Current sideways offset, easing towards the track.
  double lat = 0;
  final double speed;

  @override
  Vec2 pos = Vec2.zero;

  /// Radians, 0 north, clockwise.
  double heading = 0;
  WalkerMode mode = WalkerMode.walk;

  /// Waypoints while going round a corner, across a road or back to a sidewalk.
  final List<Vec2> route = [];

  /// Where the route ends: walk, arc length, direction.
  int nextWalk = -1;
  double nextS = 0;
  int nextDir = 1;

  /// The crossing being waited at or walked over, or -1; the one just decided on.
  int crossing = -1, lastCrossing = -1;

  /// Index in [route] from which the walker is on the roadway of [crossing].
  bool onRoad = false;
  double timer = 0;
  Vec2 fleeFrom = Vec2.zero;

  /// Seconds held up by somebody in the way (only counted in a confined crowd).
  double jam = 0;

  double hp = Balance.walkerHp;
  bool dead = false;
  double deadAge = 0;
}

/// Pedestrians on the sidewalk network (plan §8.5).
class Pedestrians {
  Pedestrians(this.net, int seed) : rng = Rng(seed ^ 0x68E31DA4);

  final RoadNet net;
  final Rng rng;
  final List<Walker> walkers = [];

  /// Walkers that are players blended in (plan Z6c): they go like any other, but the player
  /// stands for them everywhere else. Not in [walkers].
  final List<Walker> led = [];
  Iterable<Walker> get _all => led.isEmpty ? walkers : walkers.followedBy(led);

  /// Walkers keep to this area, [_crowd] of them; null: round the players.
  Vec2? _within;
  double _reach = 0;
  int _crowd = 0;

  void confine(Vec2 centre, double radius, int crowd) {
    // Whoever walked about before makes room for a new crowd.
    walkers
      ..forEach(_leaveCrossing)
      ..clear();
    _within = centre;
    _reach = radius;
    _crowd = crowd;
  }

  bool autoSpawn = true;
  int _nextId = 1, _tick = 0;

  final Map<int, int> _waiting = {}, _onCrossing = {};
  final Map<int, List<Walker>> _onWalk = {};

  static const double _dt = Balance.tickDt;

  /// A walker is on this crossing, or waits at an unsignalled one.
  bool crossingBlocked(int id) {
    if ((_onCrossing[id] ?? 0) > 0) return true;
    return (_waiting[id] ?? 0) > 0 && !net.crossings[id].signal;
  }

  /// Walkers in the roadway outside crossings (running away).
  Iterable<Vec2> get inRoad sync* {
    for (final w in _all) {
      if (w.mode == WalkerMode.flee && !w.dead) yield w.pos;
    }
  }

  /// A walker is killed: it lies where it fell for a while.
  void kill(Walker w) {
    if (w.dead) return;
    _leaveCrossing(w);
    w
      ..dead = true
      ..hp = 0
      ..route.clear();
  }

  Walker add(int walk, double s, {int dir = 1, int? track}) {
    final wk = net.walks[walk];
    final tracks = wk.tracks;
    final w = Walker(
      _nextId++,
      walk,
      s,
      dir,
      track ?? rng.nextInt(tracks.length),
      Balance.pedSpeedMin + rng.nextDouble() * (Balance.pedSpeedMax - Balance.pedSpeedMin),
    );
    w.lat = tracks[w.track.clamp(0, tracks.length - 1)];
    _placeOnWalk(w);
    walkers.add(w);
    return w;
  }

  /// An id no walker has: somebody dressed as nobody else here.
  int freshId() => _nextId++;

  /// A walker led for a player, on [walk] at [s], looking like [id].
  Walker leadOn(int walk, double s, int id) {
    final w = _ledWalker(id, walk, s, rng.nextDouble() < 0.5 ? 1 : -1)
      ..track = rng.nextInt(net.walks[walk].tracks.length);
    w.lat = net.walks[walk].tracks[w.track];
    _placeOnWalk(w);
    return w;
  }

  /// A walker led for a player standing at [pos] and facing [heading]: it goes to the nearest
  /// sidewalk in reach and along it. Null when there is none.
  Walker? lead(Vec2 pos, double heading, int id, CollisionMap collision) {
    (int, double)? best;
    var bestD = Balance.spyBlendReach;
    for (final i in net.walksNear(pos, bestD)) {
      final path = net.walks[i].path;
      final (s, _) = path.project(pos);
      final d = (path.at(s) - pos).length;
      if (d >= bestD || !collision.clearLine(pos, path.at(s))) continue;
      best = (i, s);
      bestD = d;
    }
    if (best == null) return null;
    final (walk, s) = best;
    final along = net.walks[walk].path.dirAt(s);
    final ahead = along.x * DMath.sin(heading) - along.y * DMath.cos(heading);
    final w = _ledWalker(id, walk, s, ahead >= 0 ? 1 : -1)
      ..pos = pos
      ..heading = heading
      ..mode = WalkerMode.route
      ..nextWalk = walk
      ..nextS = s;
    w
      ..nextDir = w.dir
      ..route.add(net.walks[walk].path.at(s));
    return w;
  }

  Walker _ledWalker(int id, int walk, double s, int dir) {
    final speed = Balance.pedSpeedMin + rng.nextDouble() * (Balance.pedSpeedMax - Balance.pedSpeedMin);
    final w = Walker(id, walk, s, dir, 0, speed);
    led.add(w);
    return w;
  }

  /// The player takes over from [w] again.
  void release(Walker w) {
    _leaveCrossing(w);
    led.remove(w);
  }

  /// Somebody who looked like walker [id] lies dead at [pos].
  void addBody(int id, Vec2 pos, double heading) => walkers.add(
    Walker(id, -1, 0, 1, 0, 0)
      ..pos = pos
      ..heading = heading
      ..hp = 0
      ..dead = true,
  );

  /// A walker standing at [crossing] on [walk], waiting to go over (tests).
  Walker addWaiting(int walk, int crossing) {
    final s = net.walks[walk].crossings.firstWhere((c) => c.$2 == crossing).$1;
    final w = add(walk, s)
      ..mode = WalkerMode.waitCross
      ..crossing = crossing
      ..lastCrossing = crossing;
    _waiting[crossing] = (_waiting[crossing] ?? 0) + 1;
    return w;
  }

  /// Someone who just left a car (or a stopped driver) and runs from [from].
  Walker addRunner(Vec2 pos, Vec2 from, CollisionMap collision) {
    final w = Walker(_nextId++, -1, 0, 1, 0, Balance.pedSpeedMax)
      ..pos = pos
      ..mode = WalkerMode.flee
      ..fleeFrom = from
      ..timer = Balance.pedFleeTime;
    walkers.add(w);
    return w;
  }

  /// A walker thrown along [dir] at [speed] and stunned for [stun] s; afterwards it runs from
  /// [from] (plan Z2a).
  void knock(Walker w, Vec2 from, Vec2 dir, double speed, double stun, {bool fall = false}) {
    if (w.dead) return;
    _leaveCrossing(w);
    w
      ..knock(dir, speed, stun, fall: fall)
      ..mode = WalkerMode.flee
      ..fleeFrom = from
      ..timer = Balance.pedFleeTime
      ..route.clear();
  }

  /// Gunfire at [at]: walkers within [radius] run away.
  void alarm(Vec2 at, double radius) {
    for (final w in _all) {
      if (w.dead || (w.pos - at).length > radius) continue;
      _leaveCrossing(w);
      w
        ..mode = WalkerMode.flee
        ..fleeFrom = at
        ..timer = Balance.pedFleeTime * (0.8 + 0.4 * rng.nextDouble())
        ..route.clear();
    }
  }

  // ---------------------------------------------------------------- step

  void step(TrafficHost host, Traffic traffic, CollisionMap collision) {
    _tick++;
    _onWalk.clear();
    for (final w in _all) {
      if (w.mode == WalkerMode.walk && !w.dead) (_onWalk[w.walk] ??= []).add(w);
    }
    for (final w in _all) {
      if (w.dead) {
        w.deadAge += _dt;
        continue;
      }
      // Knocked about (plan Z2a): slides, then runs from where the blow came.
      if (w.stepStun(collision, _dt)) continue;
      switch (w.mode) {
        case WalkerMode.walk:
          _walk(w, host);
        case WalkerMode.route:
          _followRoute(w);
        case WalkerMode.waitCross:
          _wait(w, host, traffic);
        case WalkerMode.flee:
          _flee(w, collision);
      }
    }
    _cull(host);
    if (autoSpawn && _tick % 15 == 2) _spawn(host, bootstrap: walkers.isEmpty);
  }

  void _placeOnWalk(Walker w) {
    final p = net.walks[w.walk].path;
    final d = p.dirAt(w.s);
    w.pos = p.at(w.s) + Vec2(-d.y, d.x) * w.lat;
    w.heading = RoadNet.heading(w.dir > 0 ? d : d * -1);
  }

  void _walk(Walker w, TrafficHost host) {
    final wk = net.walks[w.walk];
    final tracks = wk.tracks;
    if (w.track >= tracks.length) w.track = tracks.length - 1;
    // At the edge of the area they turn round.
    final c = _within;
    if (c != null && !_near(w.pos, c, _reach * 0.7) && (w.pos - c).length > _reach) {
      final d = wk.path.dirAt(w.s), back = c - w.pos;
      if ((d.x * back.x + d.y * back.y) * w.dir < 0) w.dir = -w.dir;
    }
    // Someone in the way on our track: move to a free one, else wait.
    var speed = w.speed;
    bool blocked(int track) {
      final lat = tracks[track];
      for (final o in _onWalk[w.walk] ?? const <Walker>[]) {
        if (identical(o, w)) continue;
        final ahead = (o.s - w.s) * w.dir;
        if (ahead > 0 && ahead < 1.2 && (o.lat - lat).abs() < 0.55) return true;
      }
      for (final p in host.viewers) {
        // A player blended in is one of the viewers too: not in their own way.
        if (!_near(p, w.pos, 2) || (p.x == w.pos.x && p.y == w.pos.y)) continue;
        final (ps, plat) = wk.path.project(p);
        final ahead = (ps - w.s) * w.dir;
        if (ahead > 0 && ahead < 1.2 && (plat - lat).abs() < 0.6) return true;
      }
      return false;
    }

    if (blocked(w.track)) {
      final order = [for (var i = 0; i < tracks.length; i++) i]
        ..sort((a, b) => (a - w.track).abs().compareTo((b - w.track).abs()));
      final free = order.where((t) => t != w.track && !blocked(t));
      if (free.isNotEmpty) {
        w.track = free.first;
      } else {
        // In a dense crowd two who meet on a narrow pavement would stand there for good:
        // after a moment they squeeze past.
        if (_within != null) w.jam += _dt;
        if (w.jam <= Balance.spyJam) speed = 0;
      }
    } else {
      w.jam = 0;
    }
    final target = tracks[w.track];
    final dl = target - w.lat;
    final step = 1.2 * _dt;
    w.lat += dl.abs() <= step ? dl : step * dl.sign;

    final before = w.s;
    w.s += w.dir * speed * _dt;
    // A crossing passed by: maybe go over.
    for (final (cs, cid) in wk.crossings) {
      final passed = w.dir > 0 ? (before < cs && w.s >= cs) : (before > cs && w.s <= cs);
      if (!passed || cid == w.lastCrossing) continue;
      w.lastCrossing = cid;
      if (rng.nextDouble() < Balance.pedCrossChance && net.otherSide(w.walk) >= 0) {
        w
          ..s = cs
          ..mode = WalkerMode.waitCross
          ..crossing = cid
          ..timer = 0;
        _waiting[cid] = (_waiting[cid] ?? 0) + 1;
        _placeOnWalk(w);
        return;
      }
    }
    if (w.s > wk.length || w.s < 0) {
      final atEnd = w.s > wk.length;
      w.s = w.s.clamp(0.0, wk.length);
      final corner = atEnd ? wk.cornerEnd : wk.cornerStart;
      if (corner != null && rng.nextDouble() < Balance.pedCornerChance) {
        final (pt, next, atStart) = corner;
        final nw = net.walks[next];
        w.route
          ..clear()
          ..add(pt)
          ..add(nw.path.at(atStart ? 0 : nw.length));
        w
          ..mode = WalkerMode.route
          ..nextWalk = next
          ..nextS = atStart ? 0 : nw.length
          ..nextDir = atStart ? 1 : -1;
        return;
      }
      w.dir = -w.dir;
    }
    _placeOnWalk(w);
  }

  void _followRoute(Walker w) {
    var left = w.speed * _dt;
    while (left > 0 && w.route.isNotEmpty) {
      final d = w.route.first - w.pos;
      final len = d.length;
      if (len > 1e-6) w.heading = RoadNet.heading(d);
      if (len <= left) {
        w.pos = w.route.removeAt(0);
        left -= len;
        // Left the kerb onto the crossing, or reached the far kerb.
        if (w.crossing >= 0) {
          if (!w.onRoad && w.route.length == 2) {
            w.onRoad = true;
            _onCrossing[w.crossing] = (_onCrossing[w.crossing] ?? 0) + 1;
          } else if (w.onRoad && w.route.length == 1) {
            _leaveCrossing(w);
          }
        }
      } else {
        w.pos = w.pos + d * (left / len);
        left = 0;
      }
    }
    if (w.route.isNotEmpty) return;
    _leaveCrossing(w);
    if (w.nextWalk < 0) {
      w.mode = WalkerMode.flee;
      w.timer = 0;
      return;
    }
    final tracks = net.walks[w.nextWalk].tracks;
    w
      ..walk = w.nextWalk
      ..s = w.nextS
      ..dir = w.nextDir
      ..track = w.track.clamp(0, tracks.length - 1)
      ..mode = WalkerMode.walk;
    final (_, lat) = net.walks[w.walk].path.project(w.pos);
    w.lat = lat;
  }

  void _leaveCrossing(Walker w) {
    if (w.crossing < 0) return;
    if (w.onRoad) {
      _onCrossing[w.crossing] = (_onCrossing[w.crossing] ?? 1) - 1;
    } else if (w.mode == WalkerMode.waitCross) {
      _waiting[w.crossing] = (_waiting[w.crossing] ?? 1) - 1;
    }
    w.onRoad = false;
    w.crossing = -1;
  }

  void _wait(Walker w, TrafficHost host, Traffic traffic) {
    w.timer += _dt;
    final c = net.crossings[w.crossing];
    if (w.timer > Balance.pedCrossPatience) {
      _waiting[c.id] = (_waiting[c.id] ?? 1) - 1;
      w
        ..crossing = -1
        ..mode = WalkerMode.walk;
      return;
    }
    if (!_mayCross(c, host, traffic)) return;
    final other = net.otherSide(w.walk);
    _waiting[c.id] = (_waiting[c.id] ?? 1) - 1;
    final ow = net.walks[other];
    final (os, _) = ow.path.project(net.walks[w.walk].right ? c.a : c.b);
    final here = net.walks[w.walk].right ? c.b : c.a, there = net.walks[w.walk].right ? c.a : c.b;
    w.route
      ..clear()
      ..add(here)
      ..add(there)
      ..add(ow.path.at(os));
    w
      ..mode = WalkerMode.route
      ..nextWalk = other
      ..nextS = os
      ..nextDir = w.dir
      ..onRoad = false;
  }

  /// Safe to step onto crossing [c]: pedestrian green, and no car too close to stop.
  bool _mayCross(CrossingSpot c, TrafficHost host, Traffic traffic) {
    if (c.junction >= 0) {
      final j = net.junctions[c.junction];
      for (final li in net.lanesOfEdge[c.edge] ?? const <int>[]) {
        if (net.lanes[li].to != j.id) continue;
        if (net.signalFor(li, host.time) != SignalState.red) return false;
      }
    }
    for (final car in traffic.cars) {
      if (!_near(car.vehicle.pos, c.a, 60)) continue;
      double? dist;
      if (!car.onConnector && net.lanes[car.lane].edge == c.edge) {
        final lane = net.lanes[car.lane];
        final cs = lane.crossings.firstWhere((x) => x.$2 == c.id, orElse: () => (-1.0, -1)).$1;
        if (cs < 0) continue;
        dist = cs - car.s;
      } else if (car.onConnector && net.lanes[net.connectors[car.conn].toLane].edge == c.edge) {
        final conn = net.connectors[car.conn];
        final lane = net.lanes[conn.toLane];
        final cs = lane.crossings.firstWhere((x) => x.$2 == c.id, orElse: () => (-1.0, -1)).$1;
        if (cs < 0) continue;
        dist = conn.length - car.s + cs;
      }
      if (dist == null) continue;
      // On the crossing now, or too close to stop for us.
      if (dist.abs() < car.length / 2 + 1.5) return false;
      if (dist > 0 && dist - car.length / 2 < car.speed * car.speed / (2 * Balance.carBrake) + 2) return false;
    }
    return true;
  }

  void _flee(Walker w, CollisionMap collision) {
    w.timer -= _dt;
    if (w.timer > 0) {
      var d = w.pos - w.fleeFrom;
      if (d.length < 1e-6) d = const Vec2(1, 0);
      final dir = d * (1 / d.length);
      w.heading = RoadNet.heading(dir);
      w.pos = collision.move(w.pos, w.pos + dir * (Balance.pedFleeSpeed * _dt), Balance.personRadius);
      return;
    }
    // Back to the nearest sidewalk, if there is one near.
    var best = double.infinity;
    for (final id in net.walksNear(w.pos, 25)) {
      final wk = net.walks[id];
      final (s, lat) = wk.path.project(w.pos);
      if (lat.abs() < best) {
        best = lat.abs();
        w
          ..nextWalk = id
          ..nextS = s
          ..nextDir = rng.nextDouble() < 0.5 ? 1 : -1;
      }
    }
    if (best.isInfinite) {
      w.timer = 1;
      return;
    }
    w.route
      ..clear()
      ..add(net.walks[w.nextWalk].path.at(w.nextS));
    w.mode = WalkerMode.route;
  }

  // ---------------------------------------------------------------- bubble

  static bool _near(Vec2 a, Vec2 b, double r) => (a.x - b.x).abs() < r && (a.y - b.y).abs() < r;

  double _nearestViewer(TrafficHost host, Vec2 p) {
    var best = double.infinity;
    for (final v in host.viewers) {
      best = math.min(best, (v - p).length);
    }
    return best;
  }

  void _cull(TrafficHost host) {
    walkers.removeWhere((w) {
      if (w.dead && w.deadAge > Balance.deadBodyTime) return true;
      final c = _within;
      if (c != null
          ? (w.pos - c).length <= _reach + Balance.pedSpawnMinDistance
          : _nearestViewer(host, w.pos) <= Balance.bubbleRadius + 10) {
        return false;
      }
      _leaveCrossing(w);
      return true;
    });
  }

  int target(TrafficHost host) {
    if (_within != null) return _crowd;
    var want = 0.0;
    final seen = <int>{};
    for (final p in host.viewers) {
      for (final id in net.walksNear(p, Balance.bubbleRadius)) {
        if (!seen.add(id)) continue;
        final w = net.walks[id];
        if ((w.path.at(w.length / 2) - p).length > Balance.bubbleRadius) continue;
        want += w.length * Balance.pedDensity[w.rank.clamp(1, 6)]!;
      }
    }
    if (seen.isEmpty) return 0;
    final scale = host.walkerScale;
    return (want * scale).round().clamp((Balance.pedMin * scale).round(), Balance.pedMax);
  }

  void _spawn(TrafficHost host, {required bool bootstrap}) {
    final want = target(host);
    if (walkers.length >= want) return;
    final cand = <int>[];
    final weight = <double>[];
    final seen = <int>{};
    for (final p in _within != null ? [_within!] : host.viewers) {
      for (final id in net.walksNear(p, _within != null ? _reach : Balance.bubbleRadius)) {
        if (!seen.add(id)) continue;
        final w = net.walks[id];
        if (w.length < 3) continue;
        cand.add(id);
        weight.add(w.length * Balance.pedDensity[w.rank.clamp(1, 6)]!);
      }
    }
    if (cand.isEmpty) return;
    final total = weight.fold(0.0, (a, b) => a + b);
    var budget = bootstrap ? want : 2;
    var tries = budget * 6;
    final minD = bootstrap ? 8.0 : Balance.pedSpawnMinDistance;
    while (budget > 0 && tries-- > 0 && walkers.length < want) {
      var r = rng.nextDouble() * total;
      var k = 0;
      while (k < cand.length - 1 && r >= weight[k]) {
        r -= weight[k];
        k++;
      }
      final wk = net.walks[cand[k]];
      final s = rng.nextDouble() * wk.length;
      final d = _nearestViewer(host, wk.path.at(s));
      if (_within case final c?) {
        if (d < minD || (wk.path.at(s) - c).length > _reach) continue;
      } else if (d < minD || d > Balance.bubbleRadius) {
        continue;
      }
      add(wk.id, s, dir: rng.nextDouble() < 0.5 ? 1 : -1);
      budget--;
    }
  }

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(rng.state);
    for (final w in _all) {
      addInt(w.id);
      addInt(w.mode.index);
      addDouble(w.pos.x);
      addDouble(w.pos.y);
    }
  }
}
