import 'dart:collection';
import 'dart:math' as math;

import 'package:rajon/core/vec2.dart';

/// A* over a square grid of [cell] metres; [free] says whether a grid point is usable.
List<Vec2>? planGrid(Vec2 from, Vec2 to, double cell, bool Function(Vec2 p) free, {int maxExpanded = 3000000}) {
  int key(int x, int y) => (x + 30000) * 60000 + (y + 30000);
  final sx = (from.x / cell).round(), sy = (from.y / cell).round();
  final gx = (to.x / cell).round(), gy = (to.y / cell).round();
  final cache = HashMap<int, bool>();
  bool ok(int x, int y) => cache.putIfAbsent(key(x, y), () => free(Vec2(x * cell, y * cell)));
  final g = HashMap<int, double>();
  final parent = HashMap<int, int>();
  final open = GridQueue();
  double h(int x, int y) => math.sqrt(((x - gx) * (x - gx) + (y - gy) * (y - gy)).toDouble()) * 1.2;
  g[key(sx, sy)] = 0;
  open.add(h(sx, sy), sx, sy);
  const dirs = [(1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0), (1, 1, 1.4142), (1, -1, 1.4142), (-1, 1, 1.4142), (-1, -1, 1.4142)];
  var expanded = 0;
  while (open.isNotEmpty) {
    final (x, y) = open.pop();
    final k = key(x, y);
    if (x == gx && y == gy) {
      final out = <Vec2>[];
      var c = k;
      while (true) {
        out.add(Vec2((c ~/ 60000 - 30000) * cell, (c % 60000 - 30000) * cell));
        final p = parent[c];
        if (p == null) break;
        c = p;
      }
      return out.reversed.toList();
    }
    if (++expanded > maxExpanded) return null;
    final gk = g[k]!;
    for (final (dx, dy, cost) in dirs) {
      final nx = x + dx, ny = y + dy;
      if (!ok(nx, ny)) continue;
      if (dx != 0 && dy != 0 && (!ok(x + dx, y) || !ok(x, y + dy))) continue;
      final nk = key(nx, ny);
      final ng = gk + cost;
      if (ng < (g[nk] ?? double.infinity)) {
        g[nk] = ng;
        parent[nk] = k;
        open.add(ng + h(nx, ny), nx, ny);
      }
    }
  }
  return null;
}

/// Minimal binary heap of grid points by priority.
class GridQueue {
  final List<double> _p = [];
  final List<int> _x = [];
  final List<int> _y = [];

  bool get isNotEmpty => _p.isNotEmpty;

  void add(double p, int x, int y) {
    _p.add(p);
    _x.add(x);
    _y.add(y);
    var i = _p.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_p[parent] <= _p[i]) break;
      _swap(i, parent);
      i = parent;
    }
  }

  (int, int) pop() {
    final out = (_x[0], _y[0]);
    final last = _p.length - 1;
    _swap(0, last);
    _p.removeLast();
    _x.removeLast();
    _y.removeLast();
    var i = 0;
    while (true) {
      final l = i * 2 + 1, r = l + 1;
      var m = i;
      if (l < _p.length && _p[l] < _p[m]) m = l;
      if (r < _p.length && _p[r] < _p[m]) m = r;
      if (m == i) break;
      _swap(i, m);
      i = m;
    }
    return out;
  }

  void _swap(int a, int b) {
    final p = _p[a], x = _x[a], y = _y[a];
    _p[a] = _p[b];
    _x[a] = _x[b];
    _y[a] = _y[b];
    _p[b] = p;
    _x[b] = x;
    _y[b] = y;
  }
}
