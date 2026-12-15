import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

import 'map_assets_test.dart' show loadWorld;

double _length(List<Vec2> pts) {
  var s = 0.0;
  for (var i = 1; i < pts.length; i++) {
    s += (pts[i] - pts[i - 1]).length;
  }
  return s;
}

void main() {
  final rail = loadWorld().rail;

  test('world.bin has tram and train tracks, stops and routes (M7b.1)', () {
    expect(rail.edges.where((e) => e.kind == RailKind.tram), isNotEmpty);
    expect(rail.edges.where((e) => e.kind == RailKind.train), isNotEmpty);
    expect(rail.stops.length, greaterThan(20));
    expect(rail.routes.where((r) => r.kind == RailKind.tram), isNotEmpty);
    expect(rail.routes.where((r) => r.kind == RailKind.train), isNotEmpty);
  });

  test('every route is connected and keeps to its kind of track', () {
    for (final r in rail.routes) {
      int? at;
      for (final s in r.steps) {
        final e = rail.edges[s.edge];
        expect(e.kind, r.kind);
        final (a, b) = s.forward ? (e.a, e.b) : (e.b, e.a);
        if (at != null) expect(a, at);
        at = b;
      }
    }
  });

  test('stops lie on their edges; level crossings are on train track', () {
    for (final s in rail.stops) {
      expect(s.t, inInclusiveRange(0, _length(rail.edges[s.edge].points) + 0.1));
    }
    for (final c in rail.crossings) {
      expect(rail.edges[c.edge].kind, RailKind.train);
      expect(c.t, inInclusiveRange(0, _length(rail.edges[c.edge].points) + 0.1));
    }
  });
}
