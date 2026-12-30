import 'dart:math' as math;

import '../balance.dart';
import '../rng.dart';
import '../vec2.dart';
import '../vehicle.dart';
import 'polyline.dart';
import 'road_net.dart';
import '../dmath.dart';

/// What traffic needs from the rest of the simulation.
abstract interface class TrafficHost {
  double get time;

  /// Share of the usual number of cars and of walkers (fewer at night).
  double get trafficScale;
  double get walkerScale;

  /// Share of the usual traffic speed (slower in rain and on snow, M8).
  double get trafficSpeed;

  /// Where the players are: the bubble is around them.
  List<Vec2> get viewers;

  /// Every vehicle in the world (traffic sets its own ones' positions).
  List<VehicleState> get allVehicles;

  VehicleState spawnVehicle(VehicleKind kind, Vec2 pos, double heading);
  void removeVehicle(int id);

  /// People in the roadway other than on crossings: players on foot, walkers on the run.
  Iterable<Vec2> get peopleInRoad;

  /// A walker is on this crossing, or waits at an unsignalled one.
  bool crossingBlocked(int crossingId);

  /// The barriers of level crossing [gateId] are down (M7b).
  bool gateClosed(int gateId);
}

/// One car driven by the simulation.
class TrafficCar {
  TrafficCar(this.vehicle, this.lane, this.s);

  final VehicleState vehicle;

  /// Current lane, or the lane it came from while on [conn].
  int lane;

  /// Current connector through a junction, or -1 when on a lane.
  int conn = -1;

  /// Connector chosen at the end of the lane, or -1.
  int next = -1;

  /// Arc length along the lane or connector.
  double s;
  double speed = 0;

  /// Allowed into the junction ahead.
  bool granted = false;

  /// Time spent waiting at the stop line, for breaking right-of-way circles.
  double wait = 0;

  /// Has come to a halt at a stop sign.
  bool stoppedAtSign = false;

  /// Time standing behind something that does not move; honks past [Balance.honkAfter].
  double stuck = 0;
  bool behindStill = false;

  /// Sideways shift from the lane centre (overtaking), positive to the right.
  double lateral = 0, lateralTarget = 0;

  /// Overtaking until this arc length on the lane; negative when not.
  double overtakeUntil = -1;

  /// Time since it last moved.
  double still = 0;

  /// Drives off from gunfire: faster, ignores lights and signs.
  bool fleeing = false;

  /// Connectors to take next, in order (a gang car driving to a raid, M9c); empty: pick at random.
  final List<int> route = [];

  /// Not taken away when far from the players (the gang lets it go itself).
  bool kept = false;

  /// Why it drives as it does (debug): what limits it, why it may not enter.
  String limit = '', denied = '';

  bool get onConnector => conn >= 0;
  bool get honking => stuck >= Balance.honkAfter;
  bool get overtaking => overtakeUntil >= 0 || lateral.abs() > 0.05;
  int get id => vehicle.id;
  double get length => vehicle.spec.length;
  double get width => vehicle.spec.width;
}

/// Kind of thing that limits a car's speed.
enum _Limit { free, car, still, stopLine, crossing }

/// Cars on the road network (plan §8.4). Deterministic: own [Rng], fixed order.
class Traffic {
  Traffic(this.net, int seed) : rng = Rng(seed ^ 0x2545F491);

  final RoadNet net;
  final Rng rng;
  final List<TrafficCar> cars = [];

  /// Spawn new cars around the players to keep the bubble filled.
  bool autoSpawn = true;

  /// Cars taken away after standing still too long (the safety valve), for tests and stats.
  int stuckRemoved = 0;

  /// Why the removed ones stood (debug).
  final List<String> stuckLog = [];

  final Map<int, List<TrafficCar>> _onLane = {}, _onConn = {};
  final Map<int, TrafficCar> _byVehicle = {};
  List<VehicleState> _still = const [];
  List<Vec2> _people = const [];
  int _tick = 0;

  static const double _dt = Balance.tickDt;

  TrafficCar? carOf(int vehicleId) => _byVehicle[vehicleId];

  /// Puts a car on [lane] at arc length [s] (tests, spawning).
  TrafficCar addCar(TrafficHost host, VehicleKind kind, int lane, double s, {double speed = 0, int? next}) {
    final l = net.lanes[lane];
    final v = host.spawnVehicle(kind, l.path.at(s), RoadNet.heading(l.path.dirAt(s)));
    final c = TrafficCar(v, lane, s)..speed = speed;
    c.next = next ?? _pickNext(l, c);
    cars.add(c);
    _byVehicle[v.id] = c;
    _place(c);
    return c;
  }

  /// Stops driving a car (a player took it, or the driver ran away); the vehicle stays.
  TrafficCar? release(int vehicleId) {
    final c = _byVehicle.remove(vehicleId);
    if (c == null) return null;
    cars.remove(c);
    return c;
  }

  void _remove(TrafficHost host, TrafficCar c) {
    _byVehicle.remove(c.id);
    cars.remove(c);
    host.removeVehicle(c.id);
  }

  // ---------------------------------------------------------------- step

  void step(TrafficHost host) {
    _tick++;
    _index(host);
    for (final j in _activeJunctions()) {
      _gate(host, j);
    }
    for (final c in List.of(cars)) {
      _drive(host, c);
    }
    _cull(host);
    if (autoSpawn && _tick % 15 == 1) _spawn(host, bootstrap: cars.isEmpty);
  }

  void _index(TrafficHost host) {
    _onLane.clear();
    _onConn.clear();
    for (final c in cars) {
      (c.onConnector ? (_onConn[c.conn] ??= []) : (_onLane[c.lane] ??= [])).add(c);
    }
    for (final l in _onLane.values) {
      l.sort((a, b) => a.s.compareTo(b.s));
    }
    for (final l in _onConn.values) {
      l.sort((a, b) => a.s.compareTo(b.s));
    }
    // Vehicles not driven by traffic that might stand in a lane. A moving tram or train is
    // not waited for (it does not wait for traffic either, so the two never block each other).
    final vs = host.viewers;
    final reach = Balance.bubbleRadius + 40;
    _still = [
      for (final v in host.allVehicles)
        if (!_byVehicle.containsKey(v.id) &&
            !v.spec.boat &&
            !(v.spec.rail && v.speed.abs() > 0.5) &&
            vs.any((p) => _near(p, v.pos, reach)))
          v,
    ];
    _people = host.peopleInRoad.toList();
  }

  static bool _near(Vec2 a, Vec2 b, double r) => (a.x - b.x).abs() < r && (a.y - b.y).abs() < r;

  Iterable<int> _activeJunctions() {
    final js = <int>{};
    for (final c in cars) {
      if (c.onConnector) {
        js.add(net.connectors[c.conn].junction);
      } else if (c.next >= 0) {
        js.add(net.lanes[c.lane].to);
      }
    }
    return js.toList()..sort();
  }

  // ---------------------------------------------------------------- junctions

  double _toLine(TrafficCar c) => net.lanes[c.lane].length - c.s - c.length / 2;

  double _decision(TrafficCar c) => math.max(8, c.speed * c.speed / (2 * Balance.decisionBrake) + 8);

  double _horizon(TrafficCar c) => math.max(_decision(c) + 4, c.speed * Balance.yieldHorizon + 6);

  /// Decides who may enter junction [jid] this step. Grants are kept until the car enters.
  void _gate(TrafficHost host, int jid) {
    final j = net.junctions[jid];
    final occupants = <TrafficCar>[];
    final approach = <TrafficCar>[];
    for (final cid in j.connectors) {
      occupants.addAll(_onConn[cid] ?? const []);
    }
    for (final li in j.incoming) {
      // From the front of the lane back: behind a car still waiting nobody may go first.
      var waitingAhead = false;
      for (final c in (_onLane[li] ?? const <TrafficCar>[]).reversed) {
        if (c.next < 0) continue;
        // The light changed and there is still room to stop: take the grant back.
        if (c.granted && j.signal && !c.fleeing) {
          final st = net.signalFor(c.lane, host.time);
          if (st != SignalState.green && _toLine(c) > c.speed * c.speed / (2 * Balance.carBrake) + 1) c.granted = false;
        }
        if (c.granted) {
          occupants.add(c);
        } else {
          if (!waitingAhead && _toLine(c) <= _horizon(c)) approach.add(c);
          waitingAhead = true;
        }
      }
    }
    if (approach.isEmpty) return;
    approach.sort((a, b) => a.id.compareTo(b.id));
    final time = host.time;
    bool red(TrafficCar c) {
      if (c.fleeing) return false;
      final st = net.signalFor(c.lane, time);
      if (st == SignalState.red) return true;
      if (st == SignalState.yellow) return _toLine(c) > c.speed * 0.8;
      return false;
    }

    final yieldOnly = <TrafficCar>[];
    var granted = false;
    for (final c in approach) {
      if (_toLine(c) > _decision(c)) continue;
      final lane = net.lanes[c.lane];
      if (lane.stops && !c.stoppedAtSign && !c.fleeing) {
        c.denied = 'stop sign';
        continue;
      }
      if (red(c)) {
        c.denied = 'red';
        continue;
      }
      final conn = net.connectors[c.next];
      final occ = occupants.where((o) => _conflict(conn, o));
      if (occ.isNotEmpty) {
        c.denied = 'occupied by ${occ.first.id}';
        continue;
      }
      if (!_exitFree(c, conn, occupants)) {
        c.denied = 'exit';
        continue;
      }
      c.denied = 'yield';
      final yields = !c.fleeing &&
          approach.any((d) => d != c && conn.conflicts.contains(d.next) && !red(d) && _priority(j, d, c));
      if (yields) {
        yieldOnly.add(c);
        continue;
      }
      c.granted = true;
      c.denied = '';
      occupants.add(c);
      granted = true;
    }
    // Everyone waits for someone on the right: the longest waiting goes.
    if (!granted && yieldOnly.isNotEmpty) {
      final waiting = yieldOnly.where((c) => c.speed < 0.3 && c.wait >= Balance.deadlockWait).toList()
        ..sort((a, b) {
          final w = b.wait.compareTo(a.wait);
          return w != 0 ? w : a.id.compareTo(b.id);
        });
      if (waiting.isNotEmpty) {
        final pick = waiting.first;
        final waitingIds = {for (final c in approach) c.id};
        // Only if nobody it yields to is moving towards the junction.
        final movingAhead = approach.any((d) =>
            d != pick && net.connectors[pick.next].conflicts.contains(d.next) && d.speed > 0.5 && waitingIds.contains(d.id));
        if (!movingAhead) pick.granted = true;
      }
    }
  }

  bool _conflict(Connector conn, TrafficCar o) {
    final oc = o.onConnector ? o.conn : o.next;
    if (oc < 0 || oc == conn.id) return false;
    final other = net.connectors[oc];
    if (other.fromLane == conn.fromLane) return false;
    if (!conn.conflicts.contains(oc)) return false;
    // Already well through and merging into the same lane ahead of us: just follow.
    if (o.onConnector && other.toLane == conn.toLane && o.s > other.length * 0.5) return false;
    return true;
  }

  bool _exitFree(TrafficCar c, Connector conn, List<TrafficCar> occupants) {
    final to = net.lanes[conn.toLane];
    var room = to.length;
    final first = _onLane[conn.toLane];
    if (first != null && first.isNotEmpty) {
      final f = first.first;
      room = f.s - f.length / 2 + (f.speed > 2 ? f.speed * 1.5 : 0);
    }
    for (final o in occupants) {
      final oc = o.onConnector ? o.conn : o.next;
      if (oc >= 0 && net.connectors[oc].toLane == conn.toLane) room -= o.length + 1.5;
    }
    final need = c.length + 1.5;
    if (room < need) {
      // A very short lane: enter only when nothing is there.
      final empty = (first == null || first.isEmpty) &&
          !occupants.any((o) => (o.onConnector ? o.conn : o.next) >= 0 &&
              net.connectors[o.onConnector ? o.conn : o.next].toLane == conn.toLane);
      if (!(to.length < need && empty)) return false;
    }
    for (final (s, id) in to.crossings) {
      if (s > 8) break;
      if (_crossingBlocked(id)) return false;
    }
    return true;
  }

  bool Function(int) _crossingBlocked = (_) => false;
  double _speedScale = 1;

  /// Whether [d] goes before [c] at junction [j] (plan §8.4).
  bool _priority(Junction j, TrafficCar d, TrafficCar c) {
    final ld = net.lanes[d.lane], lc = net.lanes[c.lane];
    final td = net.connectors[d.next].turn, tc = net.connectors[c.next].turn;
    final hd = RoadNet.heading(ld.path.dirAt(ld.length)), hc = RoadNet.heading(lc.path.dirAt(lc.length));
    final delta = wrapAngle(hd - hc);
    final opposite = delta.abs() > 5 * math.pi / 6;
    if (!j.signal && ld.priority != lc.priority) return ld.priority > lc.priority;
    if (opposite) {
      if (tc == Turn.left && td != Turn.left) return true;
      if (td == Turn.left && tc != Turn.left) return false;
      if (tc == Turn.uturn && td != Turn.uturn) return true;
      if (td == Turn.uturn && tc != Turn.uturn) return false;
    }
    // From the right: d heads to c's left.
    if (delta < -math.pi / 6 && delta > -5 * math.pi / 6) return true;
    if (delta > math.pi / 6 && delta < 5 * math.pi / 6) return false;
    return d.id < c.id;
  }

  // ---------------------------------------------------------------- driving

  Polyline _path(TrafficCar c) => c.onConnector ? net.connectors[c.conn].path : net.lanes[c.lane].path;

  double _limit(TrafficCar c) {
    double v;
    if (c.onConnector) {
      final t = net.connectors[c.conn].turn;
      v = switch (t) {
        Turn.straight => math.min(Balance.connectorSpeedStraight, net.lanes[net.connectors[c.conn].toLane].speed),
        Turn.uturn => Balance.connectorSpeedUturn,
        _ => Balance.connectorSpeedTurn,
      };
    } else {
      v = net.lanes[c.lane].speed;
    }
    if (c.overtaking) v = math.min(v, Balance.overtakeSpeed);
    v *= _speedScale;
    return c.fleeing ? v * Balance.fleeSpeedFactor : v;
  }

  void _drive(TrafficHost host, TrafficCar c) {
    _crossingBlocked = host.crossingBlocked;
    _speedScale = host.trafficSpeed;
    final look = Balance.lookAhead + c.speed * Balance.lookAheadTime;
    var gap = double.infinity, leadV = 0.0;
    var why = _Limit.free;
    TrafficCar? leadCar;
    VehicleState? stillObstacle;
    double stillAt = 0;

    void consider(double g, double v, _Limit w, {TrafficCar? car, VehicleState? obstacle, double at = 0}) {
      if (g < gap) {
        gap = g;
        leadV = v;
        why = w;
        leadCar = car;
        stillObstacle = obstacle;
        stillAt = at;
      }
    }

    // Path ahead: current piece, then (if allowed) the junction and the next lane.
    final segs = <(bool conn, int id, double offset)>[];
    if (c.onConnector) {
      segs.add((true, c.conn, -c.s));
      final conn = net.connectors[c.conn];
      segs.add((false, conn.toLane, conn.length - c.s));
    } else {
      final lane = net.lanes[c.lane];
      segs.add((false, c.lane, -c.s));
      if (c.next >= 0 && c.granted) {
        final conn = net.connectors[c.next];
        segs.add((true, c.next, lane.length - c.s));
        segs.add((false, conn.toLane, lane.length - c.s + conn.length));
      } else {
        // The model keeps a standstill gap; the line itself is the thing to stop at.
        consider(lane.length - c.s - c.length / 2 - 0.3 + Balance.carGap, 0, _Limit.stopLine);
      }
    }
    for (var k = 0; k < segs.length; k++) {
      final (isConn, id, off) = segs[k];
      if (off > look) break;
      final list = (isConn ? _onConn[id] : _onLane[id]) ?? const <TrafficCar>[];
      for (final o in list) {
        if (identical(o, c) || (k == 0 && o.s <= c.s)) continue;
        // Side by side while overtaking: not in our way.
        if (!isConn && (o.lateral - c.lateral).abs() > (o.width + c.width) / 2 - 0.2) continue;
        consider(off + o.s - (o.length + c.length) / 2, o.speed, _Limit.car, car: o);
        break;
      }
      if (!isConn) {
        for (final (s, cid) in net.lanes[id].crossings) {
          final d = off + s - c.length / 2 - 2;
          if (d < 0 || d > look) continue;
          if (!host.crossingBlocked(cid)) continue;
          // Too close to stop: drive on; the walker waits.
          if (c.speed * c.speed / (2 * d.clamp(0.01, 1e9)) > Balance.carBrakeMax * 0.7) continue;
          consider(d, 0, _Limit.crossing);
        }
        for (final (s, gid) in net.lanes[id].gates) {
          final d = off + s - c.length / 2 - 3;
          if (d < 0 || d > look || !host.gateClosed(gid)) continue;
          if (c.speed * c.speed / (2 * d.clamp(0.01, 1e9)) > Balance.carBrakeMax) continue;
          consider(d, 0, _Limit.crossing);
        }
      }
    }
    // Still vehicles, people and overtakers in the current piece.
    final path = _path(c);
    final myLat = c.onConnector ? 0.0 : c.lateral;
    final pos = c.vehicle.pos;
    // Junction paths are short and kerbside cars around corners would look like they block them.
    for (final o in c.onConnector ? const <VehicleState>[] : _still) {
      if (!_near(o.pos, pos, look + 10)) continue;
      final f = _footprint(o, path);
      if (f.sHi <= c.s || f.sLo >= path.length - 0.05) continue;
      // Sticks into our way by more than a mirror's width?
      final overlap = math.min(f.latHi, myLat + c.width / 2) - math.max(f.latLo, myLat - c.width / 2);
      if (overlap < Balance.obstacleOverlap) continue;
      consider(f.sLo - c.s - c.length / 2, 0, _Limit.still, obstacle: o, at: (f.sLo + f.sHi) / 2);
    }
    if (!c.onConnector) {
      final opp = net.lanes[c.lane].opposite;
      for (final o in _onLane[opp] ?? const <TrafficCar>[]) {
        if (o.lateral.abs() < 0.3 || !_near(o.vehicle.pos, pos, look + 10)) continue;
        final (so, lat) = path.project(o.vehicle.pos);
        if (so <= c.s || (lat - myLat).abs() >= (c.width + o.width) / 2 - 0.2) continue;
        consider(so - c.s - (c.length + o.length) / 2, 0, _Limit.car, car: o);
      }
    }
    for (final p in _people) {
      if (!_near(p, pos, look + 5)) continue;
      final (so, lat) = path.project(p);
      if (so <= c.s || so > path.length + 1 || (lat - myLat).abs() > c.width / 2 + 0.6) continue;
      consider(so - c.s - c.length / 2 - 1, 0, _Limit.still);
    }

    c.limit = '${why.name}${leadCar != null ? ' ${leadCar!.id}' : ''}${stillObstacle != null ? ' v${stillObstacle!.id}' : ''} ${gap.toStringAsFixed(1)}';

    // Intelligent driver model.
    final v0 = _limit(c);
    final v = c.speed;
    var a = Balance.carAccel * (1 - DMath.powInt(v / v0, 4));
    if (gap.isFinite) {
      if (gap <= 0.05) {
        a = -Balance.carBrakeMax;
      } else {
        final sStar = Balance.carGap +
            math.max(0.0, v * Balance.carTimeGap + v * (v - leadV) / (2 * math.sqrt(Balance.carAccel * Balance.carBrake)));
        a -= Balance.carAccel * (sStar / gap) * (sStar / gap);
      }
    }
    a = a.clamp(-Balance.carBrakeMax, Balance.carAccel);
    c.speed = math.max(0, v + a * _dt);
    if (gap.isFinite && gap <= 0.05) c.speed = 0;

    // Holdups behind something still: honk, then overtake.
    c.behindStill = c.speed < 0.3 && (why == _Limit.still || (why == _Limit.car && leadCar!.behindStill));
    if (c.behindStill) {
      c.stuck += _dt;
    } else {
      c.stuck = 0;
    }
    if (!c.onConnector &&
        why == _Limit.still &&
        stillObstacle != null &&
        c.stuck >= Balance.overtakeAfter &&
        c.overtakeUntil < 0) {
      _tryOvertake(c, stillObstacle!, stillAt);
    }

    // Stop sign and waiting bookkeeping.
    if (!c.onConnector) {
      final toLine = _toLine(c);
      if (toLine < 2 && c.speed < 0.3) {
        c.stoppedAtSign = true;
        c.wait += _dt;
      } else if (toLine >= 2) {
        c.wait = 0;
      }
    }
    c.still = c.speed < 0.1 ? c.still + _dt : 0;

    _advance(c, c.speed * _dt);
    _shift(c);
    _place(c);
  }

  /// The hull of [o] in [path]'s frame: arc length and lateral ranges.
  ({double sLo, double sHi, double latLo, double latHi}) _footprint(VehicleState o, Polyline path) {
    var sLo = double.infinity, sHi = -double.infinity, lLo = double.infinity, lHi = -double.infinity;
    final hl = o.spec.length / 2, hw = o.spec.width / 2;
    for (final (a, b) in [(hl, hw), (hl, -hw), (-hl, hw), (-hl, -hw)]) {
      final (s, lat) = path.project(o.local(a, b));
      sLo = math.min(sLo, s);
      sHi = math.max(sHi, s);
      lLo = math.min(lLo, lat);
      lHi = math.max(lHi, lat);
    }
    return (sLo: sLo, sHi: sHi, latLo: lLo, latHi: lHi);
  }

  void _tryOvertake(TrafficCar c, VehicleState obstacle, double at) {
    final lane = net.lanes[c.lane];
    if (lane.opposite < 0 || lane.offset <= 0) return;
    final until = _footprint(obstacle, lane.path).sHi + c.length / 2 + Balance.overtakeMargin;
    if (until > lane.length - 2) return;
    final opp = net.lanes[lane.opposite];
    final (sMe, _) = opp.path.project(c.vehicle.pos);
    final (sEnd, _) = opp.path.project(lane.path.at(until));
    final passTime = (until - c.s) / Balance.overtakeSpeed + 2;
    for (final o in _onLane[opp.id] ?? const <TrafficCar>[]) {
      final reach = o.speed * passTime + 10;
      if (o.s > sEnd - reach && o.s < sMe + o.length + 2) return;
    }
    // Something on the other side in the way?
    final passLat = -2 * lane.offset;
    for (final o in _still) {
      if (identical(o, obstacle) || !_near(o.pos, c.vehicle.pos, until - c.s + 15)) continue;
      final f = _footprint(o, lane.path);
      if (f.sHi < c.s - 2 || f.sLo > until + 2) continue;
      final overlap = math.min(f.latHi, passLat + c.width / 2) - math.max(f.latLo, passLat - c.width / 2);
      if (overlap >= Balance.obstacleOverlap) return;
    }
    // Cars coming out of the junction behind the stretch onto the opposite lane.
    for (final cid in net.junctions[opp.from].connectors) {
      final conn = net.connectors[cid];
      if (conn.toLane == opp.id && (_onConn[cid]?.isNotEmpty ?? false)) return;
    }
    c.overtakeUntil = until;
    c.lateralTarget = -2 * lane.offset;
  }

  void _shift(TrafficCar c) {
    if (c.overtakeUntil >= 0 && !c.onConnector && c.s >= c.overtakeUntil) {
      c.overtakeUntil = -1;
      c.lateralTarget = 0;
    }
    final d = c.lateralTarget - c.lateral;
    final step = Balance.overtakeShiftSpeed * _dt;
    c.lateral += d.abs() <= step ? d : step * d.sign;
  }

  void _advance(TrafficCar c, double ds) {
    c.s += ds;
    for (var guard = 0; guard < 8; guard++) {
      if (c.onConnector) {
        final conn = net.connectors[c.conn];
        if (c.s < conn.length) return;
        c.s -= conn.length;
        c.lane = conn.toLane;
        c.conn = -1;
        c.granted = false;
        c.stoppedAtSign = false;
        c.wait = 0;
        c.next = _pickNext(net.lanes[c.lane], c);
      } else {
        final lane = net.lanes[c.lane];
        if (c.s < lane.length) return;
        if (!c.granted || c.next < 0) {
          c.s = lane.length;
          c.speed = 0;
          return;
        }
        // Into the junction; an overtake ends here.
        c.s -= lane.length;
        c.conn = c.next;
        c.next = -1;
        c.granted = false;
        c.overtakeUntil = -1;
        c.lateral = 0;
        c.lateralTarget = 0;
      }
    }
  }

  int _pickNext(Lane lane, [TrafficCar? car]) {
    if (lane.out.isEmpty) return -1;
    final route = car?.route;
    if (route != null && route.isNotEmpty) {
      if (lane.out.contains(route.first)) return route.removeAt(0);
      route.clear();
    }
    var total = 0.0;
    final w = <double>[];
    for (final cid in lane.out) {
      final t = net.connectors[cid].turn;
      final x = switch (t) {
        Turn.straight => 3.0,
        Turn.uturn => 0.05,
        _ => 1.4,
      };
      w.add(x);
      total += x;
    }
    var r = rng.nextDouble() * total;
    for (var i = 0; i < w.length; i++) {
      if (r < w[i]) return lane.out[i];
      r -= w[i];
    }
    return lane.out.last;
  }

  void _place(TrafficCar c) {
    final path = _path(c);
    final d = path.dirAt(c.s);
    final r = Vec2(-d.y, d.x);
    c.vehicle
      ..pos = path.at(c.s) + r * c.lateral
      ..heading = RoadNet.heading(d)
      ..speed = c.speed;
  }

  // ---------------------------------------------------------------- bubble

  double _nearestViewer(TrafficHost host, Vec2 p) {
    var best = double.infinity;
    for (final v in host.viewers) {
      best = math.min(best, (v - p).length);
    }
    return best;
  }

  void _cull(TrafficHost host) {
    for (final c in List.of(cars)) {
      final d = _nearestViewer(host, c.vehicle.pos);
      final stuck = c.still > Balance.stuckRemoveAfter && d > Balance.outOfView;
      if (c.kept) continue;
      if (d > Balance.bubbleRadius + 15 || stuck) {
        if (stuck) {
          stuckRemoved++;
          final l = net.lanes[c.lane];
          stuckLog.add('car ${c.id} lane ${c.lane} conn ${c.conn} s ${c.s.toStringAsFixed(1)}/${l.length.toStringAsFixed(1)} '
              'next ${c.next} granted ${c.granted} limit ${c.limit} denied ${c.denied} j ${l.to} signal ${net.junctions[l.to].signal}');
        }
        _remove(host, c);
      }
    }
  }

  /// The connectors from the end of [fromLane] to a lane passing within [reach] of [goal]
  /// (shortest by length), or null when there is no way.
  List<int>? routeTo(int fromLane, Vec2 goal, double reach) {
    bool arrives(int li) => net.lanes[li].path.distanceTo(goal) <= reach;
    if (arrives(fromLane)) return [];
    final dist = <int, double>{fromLane: 0};
    final via = <int, int>{};
    final open = <int>{fromLane};
    while (open.isNotEmpty) {
      var li = open.first;
      for (final o in open) {
        if (dist[o]! < dist[li]! || (dist[o] == dist[li] && o < li)) li = o;
      }
      open.remove(li);
      if (li != fromLane && arrives(li)) {
        final out = <int>[];
        for (var at = li; at != fromLane;) {
          final cid = via[at]!;
          out.add(cid);
          at = net.connectors[cid].fromLane;
        }
        return out.reversed.toList();
      }
      final base = dist[li]! + net.lanes[li].length;
      if (base > 3000) continue;
      for (final cid in net.lanes[li].out) {
        final conn = net.connectors[cid];
        if (conn.turn == Turn.uturn) continue;
        final nd = base + conn.length;
        if (nd < (dist[conn.toLane] ?? double.infinity)) {
          dist[conn.toLane] = nd;
          via[conn.toLane] = cid;
          open.add(conn.toLane);
        }
      }
    }
    return null;
  }

  /// How many cars the bubble around the players should hold.
  int target(TrafficHost host) {
    var want = 0.0;
    final seen = <int>{};
    for (final p in host.viewers) {
      for (final li in net.lanesNear(p, Balance.bubbleRadius)) {
        if (!seen.add(li)) continue;
        final l = net.lanes[li];
        final inside = _insideLength(l.path, p, Balance.bubbleRadius);
        want += inside * Balance.trafficDensity[l.rank.clamp(1, 6)]!;
      }
    }
    return math.min(Balance.trafficMax, (want * host.trafficScale).round());
  }

  static double _insideLength(Polyline path, Vec2 p, double r) {
    final n = math.max(1, (path.length / 10).ceil());
    var inside = 0;
    for (var i = 0; i <= n; i++) {
      if ((path.at(path.length * i / n) - p).length <= r) inside++;
    }
    return path.length * inside / (n + 1);
  }

  void _spawn(TrafficHost host, {required bool bootstrap}) {
    final want = target(host);
    var budget = bootstrap ? want : 2;
    if (cars.length >= want || host.viewers.isEmpty) return;
    final minD = bootstrap ? 25.0 : Balance.spawnMinDistance;
    // Candidate lanes, weighted by length and class.
    final cand = <int>[];
    final weight = <double>[];
    final seen = <int>{};
    for (final p in host.viewers) {
      for (final li in net.lanesNear(p, Balance.bubbleRadius)) {
        if (!seen.add(li)) continue;
        final l = net.lanes[li];
        if (l.length < 8) continue;
        cand.add(li);
        // Per road, not per lane: a second lane makes room, not more cars.
        weight.add(l.length * Balance.trafficDensity[l.rank.clamp(1, 6)]! / l.count);
      }
    }
    if (cand.isEmpty) return;
    final total = weight.fold(0.0, (a, b) => a + b);
    var tries = budget * 6;
    while (budget > 0 && tries-- > 0 && cars.length < want) {
      var r = rng.nextDouble() * total;
      var k = 0;
      while (k < cand.length - 1 && r >= weight[k]) {
        r -= weight[k];
        k++;
      }
      final lane = net.lanes[cand[k]];
      final s = 4 + rng.nextDouble() * (lane.length - 8);
      final p = lane.path.at(s);
      final d = _nearestViewer(host, p);
      if (d < minD || d > Balance.bubbleRadius) continue;
      if (!_freeAt(lane, s, p)) continue;
      final kind = _pickKind();
      final c = addCar(host, kind, lane.id, s, speed: lane.speed * 0.6);
      _index(host);
      if (c.next < 0) _remove(host, c);
      budget--;
    }
  }

  /// Puts a [kind] car on a free stretch of [lane] (a police patrol, plan Z3); [pick] gives
  /// the point along it, so the traffic's own dice are left alone. Null when there is no room.
  TrafficCar? addFree(TrafficHost host, VehicleKind kind, int laneId, double Function() pick) {
    final lane = net.lanes[laneId];
    if (lane.length < 12) return null;
    final s = 4 + pick() * (lane.length - 8);
    if (!_freeAt(lane, s, lane.path.at(s))) return null;
    final c = addCar(host, kind, lane.id, s, speed: lane.speed * 0.6);
    _index(host);
    if (c.next < 0) {
      _remove(host, c);
      return null;
    }
    return c;
  }

  bool _freeAt(Lane lane, double s, Vec2 p) {
    for (final o in _onLane[lane.id] ?? const <TrafficCar>[]) {
      if ((o.s - s).abs() < 14) return false;
    }
    for (final o in _still) {
      if (_near(o.pos, p, 8)) {
        final (so, lat) = lane.path.project(o.pos);
        if ((so - s).abs() < 10 && lat.abs() < 2.2) return false;
      }
    }
    return true;
  }

  VehicleKind _pickKind() {
    final total = Balance.trafficMix.values.fold(0, (a, b) => a + b);
    var r = rng.nextInt(total);
    for (final e in Balance.trafficMix.entries) {
      if (r < e.value) return e.key;
      r -= e.value;
    }
    return VehicleKind.sedan;
  }

  // ---------------------------------------------------------------- gunfire

  /// Drivers within [radius] of [at] react: half drive off, half stop and run.
  /// Returns the cars whose drivers got out (released, standing still).
  List<VehicleState> alarm(TrafficHost host, Vec2 at, double radius) {
    final out = <VehicleState>[];
    for (final c in List.of(cars)) {
      if ((c.vehicle.pos - at).length > radius) continue;
      if (rng.nextDouble() < Balance.driveOffShare) {
        c.fleeing = true;
      } else {
        release(c.id);
        c.vehicle.speed = 0;
        out.add(c.vehicle);
      }
    }
    return out;
  }

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(rng.state);
    for (final c in cars) {
      addInt(c.id);
      addInt(c.lane);
      addInt(c.conn);
      addInt(c.next);
      addDouble(c.s);
      addDouble(c.speed);
      addDouble(c.lateral);
    }
  }
}

