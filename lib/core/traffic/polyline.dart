import 'dart:math' as math;

import '../vec2.dart';

/// A polyline with arc-length lookups. Immutable after construction.
class Polyline {
  Polyline(List<Vec2> points) : points = List.unmodifiable(points), _cum = _cumulative(points);

  final List<Vec2> points;
  final List<double> _cum;

  double get length => _cum.last;

  static List<double> _cumulative(List<Vec2> p) {
    final out = List<double>.filled(p.length, 0);
    for (var i = 1; i < p.length; i++) {
      out[i] = out[i - 1] + (p[i] - p[i - 1]).length;
    }
    return out;
  }

  int _segment(double s) {
    var lo = 0, hi = points.length - 2;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_cum[mid] <= s) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Point at arc length [s] (clamped to the ends).
  Vec2 at(double s) {
    if (points.length == 1) return points.first;
    final c = s.clamp(0.0, length);
    final i = _segment(c);
    final seg = _cum[i + 1] - _cum[i];
    final f = seg > 0 ? (c - _cum[i]) / seg : 0.0;
    final a = points[i], b = points[i + 1];
    return Vec2(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f);
  }

  /// Unit direction at arc length [s].
  Vec2 dirAt(double s) {
    if (points.length < 2) return const Vec2(0, -1);
    var i = _segment(s.clamp(0.0, length));
    // Skip zero-length segments.
    while (i < points.length - 2 && _cum[i + 1] - _cum[i] < 1e-9) {
      i++;
    }
    final d = points[i + 1] - points[i];
    final l = d.length;
    return l > 0 ? d * (1 / l) : const Vec2(0, -1);
  }

  /// Nearest point: arc length and signed distance to it (positive to the right of travel).
  (double s, double lateral) project(Vec2 p) {
    var bestD = double.infinity, bestS = 0.0, bestLat = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1];
      final d = b - a;
      final len2 = d.x * d.x + d.y * d.y;
      var f = len2 > 0 ? ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / len2 : 0.0;
      f = f.clamp(0.0, 1.0);
      final q = Vec2(a.x + d.x * f, a.y + d.y * f);
      final dist = (p - q).length;
      if (dist < bestD) {
        bestD = dist;
        bestS = _cum[i] + f * math.sqrt(len2);
        final l = math.sqrt(len2);
        // Right of travel in x-east / y-south numbers is (-dy, dx). Beyond an end the
        // offset is the full distance to that end, so far points never look close.
        final side = l > 0 ? ((p.x - a.x) * -d.y + (p.y - a.y) * d.x) : 0;
        bestLat = side >= 0 ? dist : -dist;
      }
    }
    return (bestS, bestLat);
  }

  /// The part between arc lengths [from] and [to].
  Polyline slice(double from, double to) {
    final a = from.clamp(0.0, length), b = to.clamp(a, length);
    final out = <Vec2>[at(a)];
    for (var i = 1; i < points.length - 1; i++) {
      if (_cum[i] > a && _cum[i] < b) out.add(points[i]);
    }
    out.add(at(b));
    return Polyline(out);
  }

  /// Offset sideways by [d] metres (positive to the right of travel).
  Polyline offset(double d) {
    if (d == 0 || points.length < 2) return this;
    final out = <Vec2>[];
    for (var i = 0; i < points.length; i++) {
      final n0 = i > 0 ? _normal(points[i - 1], points[i]) : null;
      final n1 = i < points.length - 1 ? _normal(points[i], points[i + 1]) : null;
      var n = n0 == null ? n1! : (n1 == null ? n0 : n0 + n1);
      final l = n.length;
      if (l < 1e-9) {
        n = n1 ?? n0!;
      } else {
        n = n * (1 / l);
      }
      // Keep the offset distance at a bend, within reason.
      var scale = 1.0;
      if (n0 != null && n1 != null) {
        final c = n.x * n0.x + n.y * n0.y;
        if (c > 0.5) scale = 1 / c;
      }
      out.add(points[i] + n * (d * scale));
    }
    return Polyline(out);
  }

  static Vec2 _normal(Vec2 a, Vec2 b) {
    final d = b - a;
    final l = d.length;
    if (l < 1e-9) return Vec2.zero;
    return Vec2(-d.y / l, d.x / l);
  }

  /// A cubic Bezier from [p0] leaving along [d0] to [p3] arriving along [d3].
  factory Polyline.bezier(Vec2 p0, Vec2 d0, Vec2 p3, Vec2 d3, {int segments = 10}) {
    final k = math.max(0.5, (p3 - p0).length / 3);
    final p1 = p0 + d0 * k, p2 = p3 - d3 * k;
    return Polyline([
      for (var i = 0; i <= segments; i++)
        () {
          final t = i / segments, u = 1 - t;
          final a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, e = t * t * t;
          return Vec2(p0.x * a + p1.x * b + p2.x * c + p3.x * e, p0.y * a + p1.y * b + p2.y * c + p3.y * e);
        }(),
    ]);
  }

  /// Smallest distance from [p] to the polyline.
  double distanceTo(Vec2 p) {
    var best = double.infinity;
    for (var i = 0; i < points.length - 1; i++) {
      final d = _ptSeg(p, points[i], points[i + 1]);
      if (d < best) best = d;
    }
    return points.length == 1 ? (p - points.first).length : best;
  }

  /// Smallest distance between two polylines (segment to segment).
  static double distance(Polyline a, Polyline b) {
    var best = double.infinity;
    for (var i = 0; i < a.points.length - 1; i++) {
      for (var j = 0; j < b.points.length - 1; j++) {
        final d = _segSeg(a.points[i], a.points[i + 1], b.points[j], b.points[j + 1]);
        if (d < best) best = d;
      }
    }
    return best;
  }

  static double _segSeg(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
    if (_intersect(a, b, c, d)) return 0;
    return math.min(math.min(_ptSeg(a, c, d), _ptSeg(b, c, d)), math.min(_ptSeg(c, a, b), _ptSeg(d, a, b)));
  }

  static double _cross(Vec2 o, Vec2 a, Vec2 b) => (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);

  static bool _intersect(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
    final d1 = _cross(c, d, a), d2 = _cross(c, d, b), d3 = _cross(a, b, c), d4 = _cross(a, b, d);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  static double _ptSeg(Vec2 p, Vec2 a, Vec2 b) {
    final d = b - a;
    final len2 = d.x * d.x + d.y * d.y;
    var f = len2 > 0 ? ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / len2 : 0.0;
    f = f.clamp(0.0, 1.0);
    return (p - Vec2(a.x + d.x * f, a.y + d.y * f)).length;
  }
}
