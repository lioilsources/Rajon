import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

/// Acceptance for M1: on foot from Vítězné náměstí to the Baba ruin and to the
/// Podbaba ferry, without getting stuck and without passing through walls.
///
/// A path is planned on a 0.5 m grid with the real collision map, then walked
/// by the simulation with ordinary stick intents.
void main() {
  final world = WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));
  final map = CollisionMap.fromBarriers(world.barriers);
  const r = Balance.personRadius;
  final start = nearestFree(map, world.places['spawn']!, r + 0.1);

  for (final goalName in ['baba_ruin', 'ferry_podbaba']) {
    test('walks from the start to $goalName', () {
      final goal = nearestFree(map, world.places[goalName]!, r + 0.1, maxDist: 60);
      final path = plan(map, start, goal);
      expect(path, isNotNull, reason: 'no path to $goalName');
      final sim = Sim(collision: map, spawn: start);
      final arrived = walk(sim, path!, map);
      expect(arrived, isTrue, reason: 'stuck at ${sim.players.first.pos}');
      expect((sim.players.first.pos - goal).length, lessThan(2));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

const double cell = 0.5;

/// A* over grid points where a slightly larger circle than a person fits.
List<Vec2>? plan(CollisionMap map, Vec2 from, Vec2 to) {
  int key(int x, int y) => (x + 30000) * 60000 + (y + 30000);
  final sx = (from.x / cell).round(), sy = (from.y / cell).round();
  final gx = (to.x / cell).round(), gy = (to.y / cell).round();
  final free = HashMap<int, bool>();
  bool ok(int x, int y) => free.putIfAbsent(key(x, y), () => map.isFree(Vec2(x * cell, y * cell), Balance.personRadius + 0.05));
  final g = HashMap<int, double>();
  final parent = HashMap<int, int>();
  final open = PriorityQueue();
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
    if (++expanded > 3000000) return null;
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

/// Follows the path with stick intents; false when progress stops.
bool walk(Sim sim, List<Vec2> path, CollisionMap map) {
  var i = 0;
  var best = 0;
  var sinceProgress = 0;
  for (var tick = 0; tick < 60 * 60 * 20; tick++) {
    final p = sim.players.first.pos;
    // Follow the planned points closely; a stick-steered person would too.
    while (i < path.length - 1 && (path[i] - p).length < 0.3) {
      i++;
    }
    if (i == path.length - 1 && (path[i] - p).length < 0.3) return true;
    final target = path[i];
    final d = target - p;
    final len = d.length;
    sim.step([PlayerIntent(move: len > 0 ? d * (1 / len) : Vec2.zero)]);
    final q = sim.players.first.pos;
    if (!map.isFree(q, Balance.personRadius * 0.95)) {
      fail('inside a barrier at $q');
    }
    if (i > best) {
      best = i;
      sinceProgress = 0;
    } else if (++sinceProgress > 60 * 5) {
      fail('stuck at ${sim.players.first.pos}, next path points ${path.sublist(i, math.min(path.length, i + 4))}');
    }
  }
  return false;
}

/// Minimal binary heap of grid points by priority.
class PriorityQueue {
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
