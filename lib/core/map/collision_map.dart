import 'dart:math' as math;
import 'dart:typed_data';

import '../vec2.dart';
import 'world_data.dart';

/// Static collision geometry: barrier segments in a uniform grid.
///
/// Built once for the whole map, so collisions never depend on which render
/// tiles happen to be loaded (the simulation stays deterministic).
class CollisionMap {
  CollisionMap._(this.minX, this.minY, this.cell, this.cols, this.rows, this._seg, this._kind, this._start, this._items)
    : _stamp = Int32List(_kind.length);

  factory CollisionMap.fromBarriers(List<Barrier> barriers, {double cell = 8}) {
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    var count = 0;
    for (final b in barriers) {
      final p = b.points;
      for (var i = 0; i < p.length; i += 2) {
        minX = math.min(minX, p[i]);
        maxX = math.max(maxX, p[i]);
        minY = math.min(minY, p[i + 1]);
        maxY = math.max(maxY, p[i + 1]);
      }
      if (p.length >= 4) count += p.length ~/ 2 - 1;
    }
    if (count == 0) {
      minX = minY = 0;
      maxX = maxY = cell;
    }
    minX -= cell;
    minY -= cell;
    final cols = ((maxX - minX) / cell).ceil() + 2;
    final rows = ((maxY - minY) / cell).ceil() + 2;
    final seg = Float64List(count * 4);
    final kind = Uint8List(count);
    var s = 0;
    for (final b in barriers) {
      final p = b.points;
      for (var i = 0; i + 3 < p.length; i += 2) {
        seg[s * 4] = p[i];
        seg[s * 4 + 1] = p[i + 1];
        seg[s * 4 + 2] = p[i + 2];
        seg[s * 4 + 3] = p[i + 3];
        kind[s] = b.kind;
        s++;
      }
    }
    // Two passes into a compressed row layout: count per cell, then fill.
    final counts = Int32List(cols * rows + 1);
    void forCells(int i, void Function(int c) f) {
      final x0 = seg[i * 4], y0 = seg[i * 4 + 1], x1 = seg[i * 4 + 2], y1 = seg[i * 4 + 3];
      final cx0 = ((math.min(x0, x1) - minX) / cell).floor(), cx1 = ((math.max(x0, x1) - minX) / cell).floor();
      final cy0 = ((math.min(y0, y1) - minY) / cell).floor(), cy1 = ((math.max(y0, y1) - minY) / cell).floor();
      for (var cy = cy0; cy <= cy1; cy++) {
        for (var cx = cx0; cx <= cx1; cx++) {
          // Skip cells a long diagonal segment only touches through its bounding box.
          if (cx1 > cx0 && cy1 > cy0 && !_segTouchesCell(x0, y0, x1, y1, minX + cx * cell, minY + cy * cell, cell)) {
            continue;
          }
          f(cy * cols + cx);
        }
      }
    }

    for (var i = 0; i < count; i++) {
      forCells(i, (c) => counts[c + 1]++);
    }
    for (var c = 0; c < cols * rows; c++) {
      counts[c + 1] += counts[c];
    }
    final items = Int32List(counts[cols * rows]);
    final fill = Int32List.fromList(counts);
    for (var i = 0; i < count; i++) {
      forCells(i, (c) => items[fill[c]++] = i);
    }
    return CollisionMap._(minX, minY, cell, cols, rows, seg, kind, counts, items);
  }

  /// A map with nothing in it.
  factory CollisionMap.empty() => CollisionMap.fromBarriers(const []);

  final double minX, minY, cell;
  final int cols, rows;
  final Float64List _seg;
  final Uint8List _kind;
  final Int32List _start;
  final Int32List _items;
  final Int32List _stamp;
  int _query = 0;

  int get segmentCount => _kind.length;

  static bool _segTouchesCell(double x0, double y0, double x1, double y1, double cx, double cy, double size) {
    // Distance from the cell centre to the segment, against half the cell diagonal.
    final h = size / 2;
    final d = _distSq(cx + h, cy + h, x0, y0, x1, y1);
    return d <= h * h * 2 + 1e-9;
  }

  static double _distSq(double px, double py, double x0, double y0, double x1, double y1) {
    final dx = x1 - x0, dy = y1 - y0;
    final len = dx * dx + dy * dy;
    var t = len > 0 ? ((px - x0) * dx + (py - y0) * dy) / len : 0.0;
    t = t < 0 ? 0 : (t > 1 ? 1 : t);
    final qx = x0 + dx * t - px, qy = y0 + dy * t - py;
    return qx * qx + qy * qy;
  }

  /// Calls [f] once for each segment whose cell overlaps the box, in stable order.
  void _near(double x0, double y0, double x1, double y1, void Function(int s) f) {
    _query++;
    final cx0 = math.max(0, ((x0 - minX) / cell).floor()), cx1 = math.min(cols - 1, ((x1 - minX) / cell).floor());
    final cy0 = math.max(0, ((y0 - minY) / cell).floor()), cy1 = math.min(rows - 1, ((y1 - minY) / cell).floor());
    for (var cy = cy0; cy <= cy1; cy++) {
      for (var cx = cx0; cx <= cx1; cx++) {
        final c = cy * cols + cx;
        for (var k = _start[c]; k < _start[c + 1]; k++) {
          final s = _items[k];
          if (_stamp[s] == _query) continue;
          _stamp[s] = _query;
          f(s);
        }
      }
    }
  }

  /// Bit for a barrier kind in an ignore mask, e.g. `kindBit(BarrierKind.fence)`.
  static int kindBit(int kind) => 1 << kind;

  /// True when a circle at [p] with radius [r] overlaps no barrier (except
  /// kinds in [ignore], a mask of [kindBit]s).
  bool isFree(Vec2 p, double r, {int ignore = 0}) {
    var free = true;
    final r2 = r * r;
    _near(p.x - r, p.y - r, p.x + r, p.y + r, (s) {
      if (ignore != 0 && ignore & (1 << _kind[s]) != 0) return;
      if (free && _distSq(p.x, p.y, _seg[s * 4], _seg[s * 4 + 1], _seg[s * 4 + 2], _seg[s * 4 + 3]) < r2) {
        free = false;
      }
    });
    return free;
  }

  /// True when the segment from [a] to [b] crosses no barrier (except kinds in [ignore]).
  bool clearLine(Vec2 a, Vec2 b, {int ignore = 0}) {
    var clear = true;
    final ax = a.x, ay = a.y, bx = b.x, by = b.y;
    double cross(double ox, double oy, double px, double py, double qx, double qy) =>
        (px - ox) * (qy - oy) - (py - oy) * (qx - ox);
    _near(math.min(ax, bx), math.min(ay, by), math.max(ax, bx), math.max(ay, by), (s) {
      if (!clear || (ignore != 0 && ignore & (1 << _kind[s]) != 0)) return;
      final x0 = _seg[s * 4], y0 = _seg[s * 4 + 1], x1 = _seg[s * 4 + 2], y1 = _seg[s * 4 + 3];
      final d1 = cross(x0, y0, x1, y1, ax, ay), d2 = cross(x0, y0, x1, y1, bx, by);
      final d3 = cross(ax, ay, bx, by, x0, y0), d4 = cross(ax, ay, bx, by, x1, y1);
      if (((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0))) clear = false;
    });
    return clear;
  }

  /// Moves a circle from [from] towards [to] and returns where it can be.
  ///
  /// The circle slides along walls. Steps must be shorter than [r], which the
  /// fixed simulation step guarantees for walking.
  Vec2 move(Vec2 from, Vec2 to, double r, {int ignore = 0}) {
    var px = to.x, py = to.y;
    final r2 = r * r;
    for (var iter = 0; iter < 4; iter++) {
      var pushed = false;
      _near(px - r, py - r, px + r, py + r, (s) {
        if (ignore != 0 && ignore & (1 << _kind[s]) != 0) return;
        final x0 = _seg[s * 4], y0 = _seg[s * 4 + 1], x1 = _seg[s * 4 + 2], y1 = _seg[s * 4 + 3];
        final dx = x1 - x0, dy = y1 - y0;
        final len = dx * dx + dy * dy;
        var t = len > 0 ? ((px - x0) * dx + (py - y0) * dy) / len : 0.0;
        t = t < 0 ? 0 : (t > 1 ? 1 : t);
        final qx = x0 + dx * t, qy = y0 + dy * t;
        var ox = px - qx, oy = py - qy;
        final d2 = ox * ox + oy * oy;
        if (d2 >= r2) return;
        var d = math.sqrt(d2);
        if (d < 1e-9) {
          // Exactly on the line: push back to the side we came from.
          final l = math.sqrt(len);
          if (l == 0) return;
          ox = -dy / l;
          oy = dx / l;
          if (ox * (from.x - qx) + oy * (from.y - qy) < 0) {
            ox = -ox;
            oy = -oy;
          }
          d = 1;
        } else {
          ox /= d;
          oy /= d;
        }
        px = qx + ox * (r + 1e-6);
        py = qy + oy * (r + 1e-6);
        pushed = true;
      });
      if (!pushed) return Vec2(px, py);
    }
    final p = Vec2(px, py);
    // Wedged in a sharp corner: stay put rather than end up inside a wall.
    return isFree(p, r * 0.98, ignore: ignore) ? p : from;
  }
}

/// Nearest point to [p] where a circle of radius [r] fits, searching outwards
/// on a [step] grid up to [maxDist]; [p] itself if nothing is free.
Vec2 nearestFree(CollisionMap map, Vec2 p, double r, {double step = 0.5, double maxDist = 40}) {
  if (map.isFree(p, r)) return p;
  final rings = (maxDist / step).ceil();
  for (var k = 1; k <= rings; k++) {
    Vec2? best;
    var bestD = double.infinity;
    for (var i = -k; i <= k; i++) {
      for (final (dx, dy) in [(i, -k), (i, k), (-k, i), (k, i)]) {
        final q = Vec2(p.x + dx * step, p.y + dy * step);
        final d = (dx * dx + dy * dy).toDouble();
        if (d < bestD && map.isFree(q, r)) {
          best = q;
          bestD = d;
        }
      }
    }
    if (best != null) return best;
  }
  return p;
}
