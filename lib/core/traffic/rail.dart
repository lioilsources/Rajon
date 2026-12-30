import 'dart:math' as math;

import '../balance.dart';
import '../map/rail_graph.dart';
import '../rng.dart';
import '../vec2.dart';
import '../vehicle.dart';
import 'polyline.dart';
import 'road_net.dart';
import '../dmath.dart';

/// What the rail traffic needs from the simulation.
abstract interface class RailHost {
  double get time;

  /// How deep into the night, 0..1; at night every other departure is left out.
  double get night;

  /// Where the players are: trams and trains exist around them.
  List<Vec2> get viewers;

  /// Things a tram brakes for: position and radius.
  List<(Vec2, double)> get railObstacles;

  VehicleState addRailCar(VehicleKind kind, Vec2 pos, double heading);
  void removeVehicle(int id);
  VehicleState? vehicleById(int? id);

  /// Someone rides in this car: the train is not taken away.
  bool hasPassenger(int vehicleId);

  /// A tram stopped and rang its bell.
  void tramBell(Vec2 at);
}

/// One way along a route: the track, its stops and level crossings, arc lengths from the start.
class RailLine {
  RailLine(this.kind, this.path, this.stops, this.gates, this.offset);

  final RailKind kind;
  final Polyline path;
  final List<double> stops;

  /// Level crossings on the line: arc length and gate id.
  final List<(double, int)> gates;

  /// First departure, seconds of play.
  final double offset;

  double get interval => kind == RailKind.tram ? Balance.tramInterval : Balance.trainInterval;
  double get cruise => kind == RailKind.tram ? Balance.tramCruise : Balance.trainCruise;
  double get average => kind == RailKind.tram ? Balance.tramCruise * Balance.tramAverage : Balance.trainCruise;
}

/// A tram or train on its line: [s] is the front's arc length.
class RailTrain {
  RailTrain(this.line, this.departure, this.cars, this.s);

  final int line;
  final int departure;
  final List<VehicleState> cars;
  double s;
  double speed = 0;

  /// Seconds left standing at a stop; the next stop to halt at.
  double dwell = 0;
  int nextStop = 0;

  double get length => cars.fold(0.0, (a, c) => a + c.spec.length) + Balance.railCarGap * math.max(0, cars.length - 1);
}

/// A level crossing: barriers down while a train is near.
class RailGate {
  RailGate(this.pos);

  final Vec2 pos;
  bool closed = false;
}

/// Trams and trains on their lines by a timetable (plan M7 §4.2). Deterministic: departures
/// follow from the time, the cars move by fixed rules.
class Rail {
  Rail(RailGraph graph, RoadNet net, int seed) {
    final rng = Rng(seed ^ 0x7a11);
    gates.addAll([for (final c in graph.crossings) RailGate(Polyline(graph.edges[c.edge].points).at(c.t))]);
    // Gates stand on the lanes of the road they cut.
    for (var g = 0; g < graph.crossings.length; g++) {
      final c = graph.crossings[g];
      for (final li in net.lanesOfEdge[c.road] ?? const <int>[]) {
        final lane = net.lanes[li];
        final (s, _) = lane.path.project(gates[g].pos);
        lane.gates.add((s, g));
      }
    }
    for (final kind in RailKind.values) {
      final want = kind == RailKind.tram ? Balance.tramLines : Balance.trainLines;
      final usedEnds = <int>{};
      var picked = 0;
      for (final r in graph.routes) {
        if (r.kind != kind || picked >= want || r.steps.isEmpty) continue;
        final first = r.steps.first, last = r.steps.last;
        final a = first.forward ? graph.edges[first.edge].a : graph.edges[first.edge].b;
        final b = last.forward ? graph.edges[last.edge].b : graph.edges[last.edge].a;
        if (usedEnds.contains(a) && usedEnds.contains(b)) continue;
        usedEnds.addAll([a, b]);
        picked++;
        final (path, stops, gateAt) = _trace(graph, r);
        final interval = kind == RailKind.tram ? Balance.tramInterval : Balance.trainInterval;
        for (final back in [false, true]) {
          final len = path.length;
          lines.add(
            RailLine(
              kind,
              back ? Polyline(path.points.reversed.toList()) : path,
              back ? [for (final s in stops.reversed) len - s] : stops,
              back ? [for (final (s, g) in gateAt.reversed) (len - s, g)] : gateAt,
              rng.nextDouble() * interval,
            ),
          );
        }
      }
    }
  }

  final List<RailLine> lines = [];
  final List<RailGate> gates = [];
  final List<RailTrain> trains = [];
  final Map<int, RailTrain> _byVehicle = {};
  final Set<int> _spawned = {};

  /// Turn off to keep tests free of trams.
  bool autoSpawn = true;

  RailTrain? trainOf(int? vehicleId) => vehicleId == null ? null : _byVehicle[vehicleId];

  bool gateClosed(int id) => id >= 0 && id < gates.length && gates[id].closed;

  static (Polyline, List<double>, List<(double, int)>) _trace(RailGraph g, RailRoute r) {
    final pts = <Vec2>[];
    final stops = <double>[];
    final gateAt = <(double, int)>[];
    var base = 0.0;
    for (final step in r.steps) {
      final e = g.edges[step.edge];
      final ep = step.forward ? e.points : e.points.reversed.toList();
      final len = Polyline(e.points).length;
      for (final st in g.stops) {
        if (st.edge == step.edge) stops.add(base + (step.forward ? st.t : len - st.t));
      }
      for (var k = 0; k < g.crossings.length; k++) {
        final c = g.crossings[k];
        if (c.edge == step.edge) gateAt.add((base + (step.forward ? c.t : len - c.t), k));
      }
      pts.addAll(pts.isEmpty ? ep : ep.skip(1));
      base += len;
    }
    stops.sort();
    gateAt.sort((a, b) => a.$1.compareTo(b.$1));
    return (Polyline(pts), stops, gateAt);
  }

  static const double _dt = Balance.tickDt;

  void step(RailHost host, int tick) {
    if (autoSpawn && tick % Balance.ticksPerSecond == 0) _spawn(host);
    final obstacles = host.railObstacles;
    for (final t in List.of(trains)) {
      _move(host, t, obstacles);
    }
    for (final g in gates) {
      g.closed = false;
    }
    for (final t in trains) {
      final line = lines[t.line];
      if (line.kind != RailKind.train) continue;
      for (final (s, id) in line.gates) {
        if (t.s > s - Balance.gateWarn && t.s - t.length < s + 5) gates[id].closed = true;
      }
    }
  }

  // ---------------------------------------------------------------- timetable

  void _spawn(RailHost host) {
    final now = host.time;
    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      final len = line.path.length;
      final kHi = ((now - line.offset) / line.interval).floor();
      final kLo = ((now - line.offset - len / line.average) / line.interval).ceil();
      for (var k = math.max(0, kLo); k <= kHi; k++) {
        final key = li * 1000000 + k;
        if (_spawned.contains(key)) continue;
        if (k.isOdd && host.night > 0.5) continue;
        final sNom = (now - line.offset - k * line.interval) * line.average;
        final at = line.path.at(sNom);
        final views = host.viewers;
        if (!views.any((p) => (p - at).length < Balance.bubbleRadius)) continue;
        // Never out of thin air in view, unless coming in at the end of the line.
        if (sNom > 30 && views.any((p) => (p - at).length < Balance.railSpawnMin)) continue;
        _spawned.add(key);
        _add(host, li, k, sNom);
      }
    }
    // Forget departures long gone.
    _spawned.removeWhere((key) {
      final line = lines[key ~/ 1000000];
      final k = key % 1000000;
      return now - line.offset - k * line.interval > line.path.length / line.average + line.interval;
    });
  }

  RailTrain _add(RailHost host, int li, int k, double s) {
    final line = lines[li];
    final kinds = line.kind == RailKind.tram
        ? List.filled(Balance.tramCars, VehicleKind.tram)
        : [VehicleKind.locomotive, ...List.filled(Balance.trainCarriages, VehicleKind.carriage)];
    final cars = [for (final kind in kinds) host.addRailCar(kind, line.path.at(s), 0)];
    final t = RailTrain(li, k, cars, 0);
    t.s = math.max(s, t.length);
    t.speed = line.cruise;
    while (t.nextStop < line.stops.length && line.stops[t.nextStop] < t.s + 1) {
      t.nextStop++;
    }
    for (final c in cars) {
      _byVehicle[c.id] = t;
    }
    trains.add(t);
    _place(line, t);
    return t;
  }

  /// Adds a tram or train at [s] along line [li] (tests).
  RailTrain addTrain(RailHost host, int li, double s) => _add(host, li, -1 - trains.length, s);

  void _remove(RailHost host, RailTrain t) {
    for (final c in t.cars) {
      _byVehicle.remove(c.id);
      host.removeVehicle(c.id);
    }
    trains.remove(t);
  }

  // ---------------------------------------------------------------- moving

  void _move(RailHost host, RailTrain t, List<(Vec2, double)> obstacles) {
    final line = lines[t.line];
    // A car gone (towed away as a wreck) ends the whole train.
    if (t.cars.any((c) => host.vehicleById(c.id) == null)) {
      _remove(host, t);
      return;
    }
    final riders = t.cars.any((c) => host.hasPassenger(c.id));
    final head = line.path.at(t.s);
    final far = Balance.bubbleRadius + 60;
    if (!riders && (t.s - t.length > line.path.length || host.viewers.every((p) => (p - head).length > far))) {
      _remove(host, t);
      return;
    }
    if (t.cars.any((c) => c.wreck)) {
      t.speed = 0;
    } else if (t.dwell > 0) {
      t.dwell -= _dt;
      t.speed = 0;
    } else {
      final tram = line.kind == RailKind.tram;
      var limit = line.cruise;
      if (tram) {
        if (t.nextStop < line.stops.length) {
          final d = line.stops[t.nextStop] - t.s;
          if (d <= 0.3) {
            t.nextStop++;
            t.dwell = Balance.tramDwell;
            t.speed = 0;
            host.tramBell(head);
            _place(line, t);
            return;
          }
          limit = math.min(limit, math.sqrt(2 * Balance.tramBrake * d) + 0.3);
        }
        final clear = _clearAhead(line, t, obstacles);
        if (clear != null) limit = math.min(limit, math.sqrt(2 * Balance.tramBrake * math.max(0, clear - 3)));
      }
      // At the end of the line with a rider aboard: stop there.
      if (riders) limit = math.min(limit, math.sqrt(2 * Balance.tramBrake * math.max(0, line.path.length - t.s)));
      final accel = tram ? Balance.tramAccel : Balance.trainAccel;
      if (t.speed < limit) {
        t.speed = math.min(limit, t.speed + accel * _dt);
      } else {
        // Brakes have a limit: a tram too fast for what is ahead does not stop in time.
        t.speed = math.max(limit, t.speed - Balance.tramBrake * _dt);
      }
    }
    t.s += t.speed * _dt;
    _place(line, t);
  }

  /// Distance to the first obstacle on the track ahead, or null.
  double? _clearAhead(RailLine line, RailTrain t, List<(Vec2, double)> obstacles) {
    final head = line.path.at(t.s);
    final reach = Balance.tramLook + 4;
    final near = [
      for (final o in obstacles)
        if ((o.$1.x - head.x).abs() < reach && (o.$1.y - head.y).abs() < reach) o,
    ];
    if (near.isEmpty) return null;
    // Only what stands on the track itself: cars in the next lane are not in the way.
    final half = t.cars.first.spec.width / 2 * 0.8;
    for (var d = 1.0; d <= Balance.tramLook; d += 1.5) {
      final p = line.path.at(t.s + d);
      for (final (q, r) in near) {
        if ((q - p).length < half + r * 0.5) return d;
      }
    }
    return null;
  }

  void _place(RailLine line, RailTrain t) {
    var s = t.s;
    for (final c in t.cars) {
      final mid = s - c.spec.length / 2;
      final front = line.path.at(s), back = line.path.at(s - c.spec.length);
      c.pos = line.path.at(mid);
      final d = front - back;
      if (d.length > 0.01) c.heading = DMath.atan2(d.x, -d.y);
      c.speed = t.speed;
      s -= c.spec.length + Balance.railCarGap;
    }
  }
}
