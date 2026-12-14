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

import 'route_planner.dart';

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
      final path = planGrid(start, goal, 0.5, (p) => map.isFree(p, Balance.personRadius + 0.05));
      expect(path, isNotNull, reason: 'no path to $goalName');
      final sim = Sim(collision: map, spawn: start);
      final arrived = walk(sim, path!, map);
      expect(arrived, isTrue, reason: 'stuck at ${sim.players.first.pos}');
      expect((sim.players.first.pos - goal).length, lessThan(2));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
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

