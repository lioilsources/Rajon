import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/road_graph.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/traffic/road_net.dart';
import 'package:rajon/core/traffic/traffic.dart';
import 'package:rajon/core/vec2.dart';

/// Arms of a crossroads, clockwise from north.
enum Arm { north, east, south, west }

Vec2 armEnd(Arm a, double len) => switch (a) {
  Arm.north => Vec2(0, -len),
  Arm.east => Vec2(len, 0),
  Arm.south => Vec2(0, len),
  Arm.west => Vec2(-len, 0),
};

/// A four-way junction at the origin; every edge runs from the arm end (A) to the centre (B).
RoadNet crossroads({
  double len = 80,
  Map<Arm, int> rank = const {},
  Set<Arm> yieldArms = const {},
  bool signal = false,
  Map<Arm, List<Crossing>> crossings = const {},
  double width = 7,
  double sidewalk = 0,
  Set<Arm> twoLanes = const {},
}) {
  final nodes = [RoadNode(Vec2.zero, signal), for (final a in Arm.values) RoadNode(armEnd(a, len), false)];
  final edges = [
    for (final a in Arm.values)
      RoadEdge(
        a: a.index + 1,
        b: 0,
        rank: rank[a] ?? 2,
        flags: (yieldArms.contains(a) ? EdgeFlag.yieldB : 0) | (twoLanes.contains(a) ? EdgeFlag.twoLanes : 0),
        width: twoLanes.contains(a) ? 14 : width,
        sidewalkLeft: sidewalk,
        sidewalkRight: sidewalk,
        points: [armEnd(a, len), Vec2.zero],
        crossings: crossings[a] ?? const [],
      ),
  ];
  return RoadNet.build(RoadGraph.of(nodes, edges));
}

/// A straight two-way road from (0, len) north to (0, 0); forward lane heads north.
RoadNet straightRoad({double len = 200, List<Crossing> crossings = const [], double sidewalk = 0}) {
  final nodes = [RoadNode(Vec2(0, len), false), const RoadNode(Vec2.zero, false)];
  final edges = [
    RoadEdge(
      a: 0,
      b: 1,
      rank: 2,
      flags: 0,
      width: 7,
      sidewalkLeft: sidewalk,
      sidewalkRight: sidewalk,
      points: [Vec2(0, len), Vec2.zero],
      crossings: crossings,
    ),
  ];
  return RoadNet.build(RoadGraph.of(nodes, edges));
}

/// The lane running from [arm] into the centre.
int laneIn(RoadNet net, Arm arm) => net.lanes.firstWhere((l) => l.edge == arm.index && l.forward).id;

/// The lane leaving the centre along [arm].
int laneOut(RoadNet net, Arm arm) => net.lanes.firstWhere((l) => l.edge == arm.index && !l.forward).id;

int connector(RoadNet net, Arm from, Arm to) {
  final a = laneIn(net, from), b = laneOut(net, to);
  return net.connectors.firstWhere((c) => c.fromLane == a && c.toLane == b).id;
}

/// A simulation with no automatic spawning, the player far away (but inside the bubble).
Sim quietSim(RoadNet net, {Vec2 player = const Vec2(30, 30)}) => Sim(roads: net, populate: false, spawn: player);

/// Puts a car on the lane in from [from], [dist] metres before its stop line, heading to [to].
TrafficCar carTo(Sim sim, Arm from, Arm to, double dist, {double speed = 8, VehicleKind kind = VehicleKind.sedan}) {
  final lane = laneIn(sim.net, from);
  final l = sim.net.lanes[lane];
  final spec = Balance.vehicles[kind]!;
  return sim.traffic.addCar(
    sim,
    kind,
    lane,
    l.length - dist - spec.length / 2,
    speed: speed,
    next: connector(sim.net, from, to),
  );
}

void run(Sim sim, double seconds, [void Function()? each]) {
  final n = (seconds * Balance.ticksPerSecond).round();
  for (var i = 0; i < n; i++) {
    sim.step(const [PlayerIntent.idle]);
    each?.call();
  }
}
