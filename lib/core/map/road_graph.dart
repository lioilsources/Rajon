import 'dart:convert';

import '../vec2.dart';
import 'world_data.dart' show ByteReader;

/// Edge flags, as written by tool/map/graph.py.
abstract final class EdgeFlag {
  static const int oneway = 1, yieldA = 2, yieldB = 4, stopA = 8, stopB = 16, parkLeft = 32, parkRight = 64;

  /// Two lanes per direction (world v9).
  static const int twoLanes = 128;
}

/// A point where drivable ways meet or end.
class RoadNode {
  const RoadNode(this.pos, this.signal);

  final Vec2 pos;

  /// Traffic lights control this junction.
  final bool signal;
}

/// A zebra or signalled crossing, [t] metres along its edge from node A.
class Crossing {
  const Crossing(this.t, this.signal);

  final double t;
  final bool signal;
}

/// A drivable way between two [RoadNode]s, polyline from A to B.
class RoadEdge {
  RoadEdge({
    required this.a,
    required this.b,
    required this.rank,
    required this.flags,
    required this.width,
    required this.sidewalkLeft,
    required this.sidewalkRight,
    required this.points,
    required this.crossings,
    this.name = '',
  });

  final int a, b;

  /// Class rank for right of way: living street 1 … primary 5, trunk 6.
  final int rank;
  final int flags;

  /// Carriageway width and sidewalk widths left and right of A→B (0 = none), metres.
  final double width, sidewalkLeft, sidewalkRight;
  final List<Vec2> points;
  final List<Crossing> crossings;

  /// Street name from OSM, empty when it has none.
  final String name;

  bool get oneway => flags & EdgeFlag.oneway != 0;

  /// Lanes in each direction of travel.
  int get lanesPerDirection => flags & EdgeFlag.twoLanes != 0 ? 2 : 1;
  bool has(int flag) => flags & flag != 0;
}

/// Drivable network: what traffic and pedestrians walk along (plan §5.3 step 10).
class RoadGraph {
  RoadGraph(this.nodes, this.edges);

  final List<RoadNode> nodes;
  final List<RoadEdge> edges;

  static final RoadGraph empty = RoadGraph(const [], const []);

  static RoadGraph read(ByteReader r, double inv) {
    final nodes = <RoadNode>[];
    final nodeCount = r.u32();
    for (var i = 0; i < nodeCount; i++) {
      final x = r.i16() * inv, y = r.i16() * inv;
      final flags = r.u8();
      r.u8();
      nodes.add(RoadNode(Vec2(x, y), flags & 1 != 0));
    }
    final raw = <(int, int, int, int, double, double, double, List<Vec2>, List<Crossing>)>[];
    final edgeCount = r.u32();
    for (var i = 0; i < edgeCount; i++) {
      final a = r.u32(), b = r.u32(), rank = r.u8(), flags = r.u8();
      final width = r.u16() / 10, sl = r.u8() / 10, sr = r.u8() / 10;
      final n = r.u16();
      final pts = [for (var j = 0; j < n; j++) Vec2(r.i16() * inv, r.i16() * inv)];
      final cn = r.u8();
      final crossings = <Crossing>[];
      for (var j = 0; j < cn; j++) {
        final t = r.u16() / 10;
        final f = r.u8();
        r.u8();
        crossings.add(Crossing(t, f & 1 != 0));
      }
      raw.add((a, b, rank, flags, width, sl, sr, pts, crossings));
    }
    final names = [for (var i = r.u16(); i > 0; i--) utf8.decode(r.bytes(r.u8()))];
    final edges = <RoadEdge>[
      for (final (a, b, rank, flags, width, sl, sr, pts, crossings) in raw)
        () {
          final ni = r.u16();
          return RoadEdge(
            a: a,
            b: b,
            rank: rank,
            flags: flags,
            width: width,
            sidewalkLeft: sl,
            sidewalkRight: sr,
            points: List.unmodifiable(pts),
            crossings: crossings,
            name: ni < names.length ? names[ni] : '',
          );
        }(),
    ];
    return RoadGraph(nodes, edges);
  }

  /// Builds a graph by hand (tests).
  factory RoadGraph.of(List<RoadNode> nodes, List<RoadEdge> edges) => RoadGraph(nodes, edges);
}
