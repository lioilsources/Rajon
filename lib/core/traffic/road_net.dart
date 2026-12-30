import 'dart:math' as math;

import '../balance.dart';
import '../map/road_graph.dart';
import '../vec2.dart';
import '../vehicle.dart' show wrapAngle;
import 'polyline.dart';
import '../dmath.dart';

enum Turn { straight, right, left, uturn }

/// One direction of travel along a road edge, trimmed back from both junctions.
class Lane {
  Lane({
    required this.id,
    required this.edge,
    required this.forward,
    required this.path,
    required this.from,
    required this.to,
    required this.rank,
    required this.yields,
    required this.stops,
    required this.speed,
    required this.offset,
    this.index = 0,
    this.count = 1,
  });

  final int id, edge;

  /// Position among the lanes of its direction, 0 the leftmost, of [count].
  final int index, count;

  /// Runs A→B of its edge.
  final bool forward;
  final Polyline path;

  /// Junction ids at the start and the end.
  final int from, to;

  /// Class rank of the road; [yields] and [stops] are the signs at the end.
  final int rank;
  final bool yields, stops;

  /// Speed limit, m/s.
  final double speed;

  /// Distance of the lane centre from the edge centre line, metres.
  final double offset;

  /// The lane the other way along the same edge, or -1.
  int opposite = -1;

  /// Connectors leaving at the end.
  final List<int> out = [];

  /// Crossings on this lane: arc length and crossing id.
  final List<(double, int)> crossings = [];

  /// Level crossings over a railway (M7b): arc length and gate id.
  final List<(double, int)> gates = [];

  double get length => path.length;

  /// Right-of-way priority at the end: signs beat class.
  int get priority => yields || stops ? 0 : rank;
}

/// A path through a junction from the end of one lane to the start of another.
class Connector {
  Connector(this.id, this.junction, this.fromLane, this.toLane, this.turn, this.path);

  final int id, junction, fromLane, toLane;
  final Turn turn;
  final Polyline path;

  /// Connectors of the same junction whose paths cross or merge with this one.
  final Set<int> conflicts = {};

  double get length => path.length;
}

/// A junction (or road end): its lanes in and out, connectors and signal.
class Junction {
  Junction(this.id, this.pos, this.signal);

  final int id;
  final Vec2 pos;
  final bool signal;
  final List<int> incoming = [], outgoing = [], connectors = [];

  /// Signal phase group per incoming lane id (0 or 1).
  final Map<int, int> phase = {};

  /// Signal cycle offset, seconds.
  double offset = 0;
}

enum SignalState { green, yellow, red }

/// A pedestrian crossing over a road edge.
class CrossingSpot {
  CrossingSpot(this.id, this.edge, this.t, this.signal, this.a, this.b, this.junction);

  final int id, edge;

  /// Metres along the edge from node A.
  final double t;
  final bool signal;

  /// Kerb points on the left and right of the edge (A→B).
  final Vec2 a, b;

  /// Signalled junction this crossing belongs to, or -1.
  final int junction;
}

/// One sidewalk: a side of an edge, trimmed at the corners, A→B direction.
class Walk {
  Walk(this.id, this.edge, this.right, this.path, this.width, this.kerbMargin, this.rank);

  final int id, edge;

  /// On the right of A→B (else left).
  final bool right;

  /// Centre line of the sidewalk.
  final Polyline path;
  final double width;

  /// Room kept free next to the kerb (parked cars stand half on the pavement).
  final double kerbMargin;
  final int rank;

  /// Corner at the start and at the end: (corner point, next walk, enter at its start?).
  (Vec2, int, bool)? cornerStart, cornerEnd;

  /// Crossings along the walk: arc length and crossing id.
  final List<(double, int)> crossings = [];

  double get length => path.length;

  /// Lateral offsets (right of the path) of the walking tracks.
  List<double> get tracks {
    // The kerb is on the road side; for a right-side walk that is the left of A→B travel.
    final inner = -width / 2 + kerbMargin + 0.45, outer = width / 2 - 0.45;
    final lo = right ? inner : -outer, hi = right ? outer : -inner;
    if (hi - lo < 0.3) return [(lo + hi) / 2];
    final n = math.min(3, ((hi - lo) / 0.7).floor() + 1);
    return [for (var i = 0; i < n; i++) lo + (hi - lo) * (n == 1 ? 0.5 : i / (n - 1))];
  }
}

/// Lanes, junctions, connectors, crossings and sidewalks derived from a [RoadGraph].
class RoadNet {
  RoadNet._(this.graph);

  final RoadGraph graph;
  final List<Lane> lanes = [];
  final List<Connector> connectors = [];
  final List<Junction> junctions = [];
  final List<CrossingSpot> crossings = [];
  final List<Walk> walks = [];

  /// Lane ids per edge (one or two).
  final Map<int, List<int>> lanesOfEdge = {};

  /// Walk ids per edge and side.
  final Map<(int, bool), int> walkOf = {};

  /// Lanes and walks per grid cell, for lookups by position.
  final Map<int, List<int>> _laneCells = {}, _walkCells = {};
  static const double _cell = 32;

  static final RoadNet empty = RoadNet.build(RoadGraph.empty);

  factory RoadNet.build(RoadGraph g) {
    final net = RoadNet._(g);
    net._build();
    return net;
  }

  // ---------------------------------------------------------------- lookups

  int _key(int cx, int cy) => (cx + 0x8000) << 16 | (cy + 0x8000);

  void _index(Map<int, List<int>> cells, int id, Polyline p) {
    final seen = <int>{};
    final n = math.max(1, (p.length / 8).ceil());
    for (var i = 0; i <= n; i++) {
      final q = p.at(p.length * i / n);
      final k = _key((q.x / _cell).floor(), (q.y / _cell).floor());
      if (seen.add(k)) (cells[k] ??= []).add(id);
    }
  }

  Iterable<int> _near(Map<int, List<int>> cells, Vec2 p, double r) sync* {
    final seen = <int>{};
    final x0 = ((p.x - r) / _cell).floor(), x1 = ((p.x + r) / _cell).floor();
    final y0 = ((p.y - r) / _cell).floor(), y1 = ((p.y + r) / _cell).floor();
    for (var cx = x0; cx <= x1; cx++) {
      for (var cy = y0; cy <= y1; cy++) {
        for (final id in cells[_key(cx, cy)] ?? const <int>[]) {
          if (seen.add(id)) yield id;
        }
      }
    }
  }

  /// Lane ids with some part within about [r] of [p] (sorted, deterministic).
  List<int> lanesNear(Vec2 p, double r) => _near(_laneCells, p, r).toList()..sort();

  /// Walk ids with some part within about [r] of [p] (sorted, deterministic).
  List<int> walksNear(Vec2 p, double r) => _near(_walkCells, p, r).toList()..sort();

  SignalState signalFor(int laneId, double time) {
    final lane = lanes[laneId];
    final j = junctions[lane.to];
    if (!j.signal) return SignalState.green;
    return phaseState(j, j.phase[laneId] ?? 0, time);
  }

  /// State of signal [group] at junction [j] (plan §8.4: green 12 s, yellow 2 s, all red 1 s).
  static SignalState phaseState(Junction j, int group, double time) {
    const g = Balance.signalGreen, y = Balance.signalYellow, r = Balance.signalAllRed;
    const half = g + y + r;
    var t = (time + j.offset) % (2 * half);
    if (group == 1) t = (t + half) % (2 * half);
    if (t < g) return SignalState.green;
    if (t < g + y) return SignalState.yellow;
    return SignalState.red;
  }

  // ---------------------------------------------------------------- build

  void _build() {
    final g = graph;
    for (var i = 0; i < g.nodes.length; i++) {
      junctions.add(Junction(i, g.nodes[i].pos, g.nodes[i].signal)..offset = (i * 7 % 30).toDouble());
    }
    final degree = List.filled(g.nodes.length, 0);
    final halfWidth = List.filled(g.nodes.length, 0.0);
    for (final e in g.edges) {
      for (final n in [e.a, e.b]) {
        degree[n]++;
        halfWidth[n] = math.max(halfWidth[n], e.width / 2);
      }
    }
    double trimAt(int n) => degree[n] >= 3 ? halfWidth[n] + 1.5 : (degree[n] == 2 ? 1.0 : 0.3);

    for (var ei = 0; ei < g.edges.length; ei++) {
      final e = g.edges[ei];
      final centre = Polyline(e.points);
      var ta = trimAt(e.a), tb = trimAt(e.b);
      final room = centre.length - 1;
      if (ta + tb > room) {
        final f = math.max(0.0, room) / (ta + tb);
        ta *= f;
        tb *= f;
      }
      final speed = Balance.trafficSpeed[e.rank.clamp(1, 6)]!;
      final n = e.lanesPerDirection;
      Lane make(bool fwd, int k) {
        final parkRight = fwd ? e.has(EdgeFlag.parkRight) : e.has(EdgeFlag.parkLeft);
        final kerbSide = fwd ? e.sidewalkRight : e.sidewalkLeft;
        double off;
        if (n == 1) {
          off = e.oneway ? 0.0 : math.min(e.width / 4, 1.75);
          if (!e.oneway && parkRight) off = math.max(0.9, math.min(off, e.width / 2 - (kerbSide > 0 ? 1.8 : 3.0)));
        } else {
          // Lanes side by side, k = 0 the leftmost (next to the centre line on a two-way road).
          final w = e.oneway ? e.width / n : e.width / (2 * n);
          off = e.oneway ? (k - (n - 1) / 2) * w : (k + 0.5) * w;
        }
        final base = fwd ? centre : Polyline(e.points.reversed.toList());
        final path = base.offset(off).slice(fwd ? ta : tb, base.length - (fwd ? tb : ta));
        final lane = Lane(
          id: lanes.length,
          edge: ei,
          forward: fwd,
          path: path,
          from: fwd ? e.a : e.b,
          to: fwd ? e.b : e.a,
          rank: e.rank,
          yields: fwd ? e.has(EdgeFlag.yieldB) : e.has(EdgeFlag.yieldA),
          stops: fwd ? e.has(EdgeFlag.stopB) : e.has(EdgeFlag.stopA),
          speed: speed,
          offset: off,
          index: k,
          count: n,
        );
        lanes.add(lane);
        (lanesOfEdge[ei] ??= []).add(lane.id);
        junctions[lane.from].outgoing.add(lane.id);
        junctions[lane.to].incoming.add(lane.id);
        _index(_laneCells, lane.id, path);
        return lane;
      }

      final fwd = [for (var k = 0; k < n; k++) make(true, k)];
      if (!e.oneway) {
        final back = [for (var k = 0; k < n; k++) make(false, k)];
        fwd.first.opposite = back.first.id;
        back.first.opposite = fwd.first.id;
      }
    }

    for (final j in junctions) {
      _connect(j);
      if (j.signal) _phases(j);
    }
    _crossings();
    _walks(degree);
  }

  void _connect(Junction j) {
    for (final li in j.incoming) {
      final a = lanes[li];
      final hin = _heading(a.path.dirAt(a.length));
      final all = <(int, Turn)>[];
      for (final lo in j.outgoing) {
        final b = lanes[lo];
        final turn = lo == a.opposite || b.edge == a.edge
            ? Turn.uturn
            : _turnOf(wrapAngle(_heading(b.path.dirAt(0)) - hin));
        all.add((lo, turn));
      }
      // Lane discipline where there is a way on from this lane; otherwise anything goes.
      final fit = [
        for (final o in all)
          if (_laneFits(a, lanes[o.$1], o.$2)) o,
      ];
      final options = fit.any((o) => o.$2 != Turn.uturn) ? fit : all;
      final any = options.any((o) => o.$2 != Turn.uturn);
      for (final (lo, turn) in options) {
        if (turn == Turn.uturn && any) continue;
        final b = lanes[lo];
        final path = Polyline.bezier(a.path.at(a.length), a.path.dirAt(a.length), b.path.at(0), b.path.dirAt(0));
        final c = Connector(connectors.length, j.id, li, lo, turn, path);
        connectors.add(c);
        j.connectors.add(c.id);
        a.out.add(c.id);
      }
    }
    final cs = j.connectors;
    for (var x = 0; x < cs.length; x++) {
      for (var y = x + 1; y < cs.length; y++) {
        final c1 = connectors[cs[x]], c2 = connectors[cs[y]];
        if (c1.fromLane == c2.fromLane) continue;
        final hit = c1.toLane == c2.toLane || Polyline.distance(c1.path, c2.path) < Balance.connectorClearance;
        if (hit) {
          c1.conflicts.add(c2.id);
          c2.conflicts.add(c1.id);
        }
      }
    }
  }

  /// On roads with more lanes per direction: turn left (or back) from the left lane into the
  /// left lane, right from the right lane into the right lane; straight on lane by lane, or into
  /// every lane where the counts differ.
  static bool _laneFits(Lane a, Lane b, Turn turn) {
    final left = a.index == 0, right = a.index == a.count - 1;
    return switch (turn) {
      Turn.left || Turn.uturn => left && b.index == 0,
      Turn.right => right && b.index == b.count - 1,
      Turn.straight => a.count != b.count || a.index == b.index,
    };
  }

  void _phases(Junction j) {
    if (j.incoming.isEmpty) return;
    double axis(int li) {
      final l = lanes[li];
      return _heading(l.path.dirAt(l.length)) % math.pi;
    }

    final a0 = axis(j.incoming.first);
    for (final li in j.incoming) {
      var d = (axis(li) - a0).abs();
      d = math.min(d, math.pi - d);
      j.phase[li] = d < math.pi / 4 ? 0 : 1;
    }
  }

  void _crossings() {
    final g = graph;
    for (var ei = 0; ei < g.edges.length; ei++) {
      final e = g.edges[ei];
      final centre = Polyline(e.points);
      for (final c in e.crossings) {
        final p = centre.at(c.t), d = centre.dirAt(c.t);
        final r = Vec2(-d.y, d.x);
        final half = e.width / 2 + 0.3;
        final near = c.t < centre.length / 2 ? e.a : e.b;
        final along = c.t < centre.length / 2 ? c.t : centre.length - c.t;
        final sigJ = junctions[near].signal && along < 40 ? near : -1;
        final spot = CrossingSpot(crossings.length, ei, c.t, c.signal || sigJ >= 0, p - r * half, p + r * half, sigJ);
        crossings.add(spot);
        for (final li in lanesOfEdge[ei] ?? const <int>[]) {
          final lane = lanes[li];
          final (s, _) = lane.path.project(p);
          lane.crossings.add((s, spot.id));
        }
      }
    }
    for (final l in lanes) {
      l.crossings.sort((x, y) => x.$1.compareTo(y.$1));
    }
  }

  void _walks(List<int> degree) {
    final g = graph;
    // Sidewalk centre lines, untrimmed, per edge and side.
    final offsets = <(int, bool), double>{};
    for (var ei = 0; ei < g.edges.length; ei++) {
      final e = g.edges[ei];
      for (final right in [false, true]) {
        final sw = right ? e.sidewalkRight : e.sidewalkLeft;
        if (sw <= 0) continue;
        offsets[(ei, right)] = e.width / 2 + sw / 2;
      }
    }
    // Corners: neighbouring edge ends around each node, clockwise.
    final ends = List.generate(g.nodes.length, (_) => <(double, int, bool)>[]);
    for (var ei = 0; ei < g.edges.length; ei++) {
      final p = g.edges[ei].points;
      ends[g.edges[ei].a].add((_heading(_firstDir(p)), ei, true));
      ends[g.edges[ei].b].add((_heading(_firstDir(p.reversed.toList())), ei, false));
    }
    final trimStart = <(int, bool), double>{}, trimEnd = <(int, bool), double>{};
    final corners = <((int, bool), bool, Vec2, (int, bool), bool)>[];
    for (var n = 0; n < g.nodes.length; n++) {
      final es = ends[n]..sort((x, y) => x.$1.compareTo(y.$1));
      if (es.length < 2) continue;
      for (var i = 0; i < es.length; i++) {
        final (h1, e1, atA1) = es[i];
        final (h2raw, e2, atA2) = es[(i + 1) % es.length];
        var gap = h2raw - h1;
        if (gap <= 0) gap += 2 * math.pi;
        // Leaving the node along e1, the corner towards e2 is on the right; along e2, on the left.
        final s1 = (e1, atA1 ? true : false), s2 = (e2, atA2 ? false : true);
        final o1 = offsets[s1], o2 = offsets[s2];
        if (o1 == null || o2 == null) continue;
        final off = (o1 + o2) / 2;
        final half = gap / 2;
        final dist = math.min(off / math.max(DMath.sin(half), 0.2), off * 3);
        final bis = h1 + half;
        final corner = g.nodes[n].pos + Vec2(DMath.sin(bis), -DMath.cos(bis)) * dist;
        final trim = math.max(0.0, dist * DMath.cos(half)) + 0.2;
        (atA1 ? trimStart : trimEnd)[s1] = trim;
        (atA2 ? trimStart : trimEnd)[s2] = trim;
        corners.add((s1, atA1, corner, s2, atA2));
      }
    }
    for (final MapEntry(key: k, value: off) in offsets.entries.toList()..sort((x, y) => _cmp(x.key, y.key))) {
      final (ei, right) = k;
      final e = g.edges[ei];
      final centre = Polyline(e.points).offset(right ? off : -off);
      var ta = trimStart[k] ?? 0.0, tb = trimEnd[k] ?? 0.0;
      if (ta + tb > centre.length) {
        final f = centre.length / (ta + tb);
        ta *= f;
        tb *= f;
      }
      final sw = right ? e.sidewalkRight : e.sidewalkLeft;
      final park = right ? e.has(EdgeFlag.parkRight) : e.has(EdgeFlag.parkLeft);
      final w = Walk(walks.length, ei, right, centre.slice(ta, centre.length - tb), sw, park ? 1.1 : 0.2, e.rank);
      walkOf[k] = w.id;
      walks.add(w);
      _index(_walkCells, w.id, w.path);
    }
    for (final (s1, atA1, corner, s2, atA2) in corners) {
      final w1 = walkOf[s1], w2 = walkOf[s2];
      if (w1 == null || w2 == null) continue;
      if (atA1) {
        walks[w1].cornerStart = (corner, w2, atA2);
      } else {
        walks[w1].cornerEnd = (corner, w2, atA2);
      }
      if (atA2) {
        walks[w2].cornerStart = (corner, w1, atA1);
      } else {
        walks[w2].cornerEnd = (corner, w1, atA1);
      }
    }
    for (final c in crossings) {
      for (final right in [false, true]) {
        final w = walkOf[(c.edge, right)];
        if (w == null) continue;
        final (s, _) = walks[w].path.project(right ? c.b : c.a);
        walks[w].crossings.add((s, c.id));
      }
    }
    for (final w in walks) {
      w.crossings.sort((x, y) => x.$1.compareTo(y.$1));
    }
  }

  /// Walk on the other side of the same edge, or -1.
  int otherSide(int walkId) {
    final w = walks[walkId];
    return walkOf[(w.edge, !w.right)] ?? -1;
  }

  static int _cmp((int, bool) a, (int, bool) b) {
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : (a.$2 ? 1 : 0).compareTo(b.$2 ? 1 : 0);
  }

  static Vec2 _firstDir(List<Vec2> p) {
    for (var i = 1; i < p.length; i++) {
      final d = p[i] - p[0];
      if (d.length > 0.5 || i == p.length - 1) return d;
    }
    return const Vec2(0, -1);
  }

  /// Heading: 0 north, clockwise.
  static double _heading(Vec2 d) => DMath.atan2(d.x, -d.y);

  static double heading(Vec2 d) => _heading(d);

  static Turn _turnOf(double delta) {
    if (delta.abs() <= Balance.straightAngle) return Turn.straight;
    if (delta.abs() >= Balance.uturnAngle) return Turn.uturn;
    return delta > 0 ? Turn.right : Turn.left;
  }
}
