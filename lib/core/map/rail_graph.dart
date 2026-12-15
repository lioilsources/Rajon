import '../vec2.dart';
import 'world_data.dart' show ByteReader;

/// Track kinds, as written by tool/map/rail.py.
enum RailKind { tram, train }

/// A track between two nodes, polyline from A to B.
class RailEdge {
  const RailEdge(this.a, this.b, this.kind, this.points);

  final int a, b;
  final RailKind kind;
  final List<Vec2> points;
}

/// A stop [t] metres along [edge] from its node A.
class RailStop {
  const RailStop(this.edge, this.t);

  final int edge;
  final double t;
}

/// Where a train track cuts road edge [road], [t] metres along [edge].
class LevelCrossing {
  const LevelCrossing(this.edge, this.t, this.road);

  final int edge;
  final double t;
  final int road;
}

/// One step of a route: an edge, run from A to B or back.
class RouteStep {
  const RouteStep(this.edge, this.forward);

  final int edge;
  final bool forward;
}

/// A line from one track end to another.
class RailRoute {
  const RailRoute(this.kind, this.steps);

  final RailKind kind;
  final List<RouteStep> steps;
}

/// Tram and train tracks with stops, level crossings and routes (plan M7 §4.1).
class RailGraph {
  RailGraph(this.nodes, this.edges, this.stops, this.crossings, this.routes);

  final List<Vec2> nodes;
  final List<RailEdge> edges;
  final List<RailStop> stops;
  final List<LevelCrossing> crossings;
  final List<RailRoute> routes;

  static final RailGraph empty = RailGraph(const [], const [], const [], const [], const []);

  static RailGraph read(ByteReader r, double inv) {
    Vec2 xy() => Vec2(r.i16() * inv, r.i16() * inv);
    final nodes = [for (var i = r.u16(); i > 0; i--) xy()];
    final edges = <RailEdge>[];
    for (var i = r.u16(); i > 0; i--) {
      final a = r.u16(), b = r.u16(), kind = r.u8();
      r.u8();
      final n = r.u16();
      edges.add(RailEdge(a, b, RailKind.values[kind - 1], List.unmodifiable([for (var j = 0; j < n; j++) xy()])));
    }
    final stops = [for (var i = r.u16(); i > 0; i--) RailStop(r.u16(), r.u16() / 10)];
    final crossings = [for (var i = r.u16(); i > 0; i--) LevelCrossing(r.u16(), r.u16() / 10, r.u32())];
    final routes = <RailRoute>[];
    for (var i = r.u16(); i > 0; i--) {
      final kind = r.u8();
      r.u8();
      final n = r.u16();
      final steps = <RouteStep>[];
      for (var j = 0; j < n; j++) {
        final s = r.i16();
        steps.add(RouteStep(s.abs() - 1, s > 0));
      }
      routes.add(RailRoute(RailKind.values[kind - 1], steps));
    }
    return RailGraph(nodes, edges, stops, crossings, routes);
  }
}
