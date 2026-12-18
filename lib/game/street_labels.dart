import 'dart:math' as math;

import '../core/balance.dart';
import '../core/map/road_graph.dart';
import '../core/vec2.dart';

/// A street name to draw on the road: where, along which direction (radians, screen x axis),
/// and whether it is the street the player drives on.
class StreetLabel {
  const StreetLabel(this.name, this.pos, this.angle, {this.current = false});

  final String name;
  final Vec2 pos;
  final double angle;
  final bool current;
}

/// Street names around a driving player: the street they are on, and the side streets at the
/// junctions near them, where they could turn (dogfood 17. 12.). Reads the map only.
class StreetLabels {
  StreetLabels(this.graph) {
    for (var i = 0; i < graph.edges.length; i++) {
      final e = graph.edges[i];
      (_atNode[e.a] ??= []).add(i);
      (_atNode[e.b] ??= []).add(i);
    }
  }

  final RoadGraph graph;
  final Map<int, List<int>> _atNode = {};

  /// The closest point on [pts] to [p]: its distance, position and the segment direction.
  static (double, Vec2, Vec2) project(List<Vec2> pts, Vec2 p) {
    var best = double.infinity;
    var at = pts.first;
    var dir = const Vec2(1, 0);
    for (var i = 0; i + 1 < pts.length; i++) {
      final a = pts[i], b = pts[i + 1], ab = b - a;
      final len2 = ab.x * ab.x + ab.y * ab.y;
      if (len2 < 1e-9) continue;
      final t = (((p - a).x * ab.x + (p - a).y * ab.y) / len2).clamp(0.0, 1.0);
      final q = a + ab * t;
      final d = (p - q).length;
      if (d < best) {
        best = d;
        at = q;
        dir = ab * (1 / math.sqrt(len2));
      }
    }
    return (best, at, dir);
  }

  /// A point [dist] metres along the edge from node [from], and the direction there.
  static (Vec2, Vec2) along(RoadEdge e, int from, double dist) {
    final pts = from == e.a ? e.points : e.points.reversed.toList();
    var left = dist;
    for (var i = 0; i + 1 < pts.length; i++) {
      final seg = pts[i + 1] - pts[i];
      final len = seg.length;
      if (len < 1e-9) continue;
      if (left <= len || i + 2 == pts.length) {
        final dir = seg * (1 / len);
        return (pts[i] + dir * math.min(left, len), dir);
      }
      left -= len;
    }
    return (pts.first, const Vec2(1, 0));
  }

  /// Angle of [dir] on screen, turned so the text never reads upside down.
  static double upright(Vec2 dir) {
    var a = math.atan2(dir.y, dir.x);
    if (a > math.pi / 2) a -= math.pi;
    if (a < -math.pi / 2) a += math.pi;
    return a;
  }

  /// The edge under [pos] (index or -1), the closest point on it and its direction there.
  (int, Vec2, Vec2) under(Vec2 pos, Vec2 forward) {
    var cur = -1;
    var curDist = double.infinity;
    Vec2 curAt = pos, curDir = forward;
    for (var i = 0; i < graph.edges.length; i++) {
      final e = graph.edges[i];
      final p0 = e.points.first;
      if ((p0 - pos).length > 400) continue;
      final (d, at, dir) = project(e.points, pos);
      if (d < curDist && d <= e.width / 2 + Balance.streetLabelSnap) {
        cur = i;
        curDist = d;
        curAt = at;
        curDir = dir;
      }
    }
    return (cur, curAt, curDir);
  }

  /// The speed limit of the street under [pos], km/h, or null off the road network.
  int? limitAt(Vec2 pos) {
    final (cur, _, _) = under(pos, const Vec2(1, 0));
    return cur < 0 ? null : Balance.speedLimit[graph.edges[cur].rank.clamp(1, 6)];
  }

  List<StreetLabel> near(Vec2 pos, Vec2 forward) {
    // The street under the car.
    final (cur, curAt, curDir) = under(pos, forward);
    final out = <StreetLabel>[];
    final current = cur >= 0 ? graph.edges[cur].name : '';
    if (current.isNotEmpty) {
      final ahead = curDir.x * forward.x + curDir.y * forward.y >= 0 ? curDir : curDir * -1;
      out.add(StreetLabel(current, curAt + ahead * Balance.streetLabelAhead, upright(curDir), current: true));
    }
    // Side streets at the junctions within reach.
    final seen = <String>{if (current.isNotEmpty) current};
    final nodes = <(double, int)>[];
    for (var n = 0; n < graph.nodes.length; n++) {
      final d = (graph.nodes[n].pos - pos).length;
      if (d <= Balance.streetLabelReach && (_atNode[n]?.length ?? 0) >= 3) nodes.add((d, n));
    }
    nodes.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, n) in nodes) {
      for (final ei in _atNode[n]!) {
        final e = graph.edges[ei];
        if (e.name.isEmpty || seen.contains(e.name)) continue;
        seen.add(e.name);
        final (p, dir) = along(e, n, Balance.streetLabelFromJunction + e.width / 2);
        out.add(StreetLabel(e.name, p, upright(dir)));
      }
    }
    return out;
  }
}
