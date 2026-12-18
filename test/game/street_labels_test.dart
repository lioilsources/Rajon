import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/map/road_graph.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/street_labels.dart';

import '../core/map/map_assets_test.dart' show loadWorld;

RoadEdge edge(int a, int b, List<Vec2> pts, String name) => RoadEdge(
  a: a,
  b: b,
  rank: 3,
  flags: 0,
  width: 7,
  sidewalkLeft: 0,
  sidewalkRight: 0,
  points: pts,
  crossings: const [],
  name: name,
);

void main() {
  test('the street under the car and the side streets at the junction ahead', () {
    // A main street west to east with a junction at x 50: Boční goes north, Druhá south.
    const j = Vec2(50, 0);
    final g = RoadGraph.of(
      [
        const RoadNode(Vec2(0, 0), false),
        const RoadNode(j, false),
        const RoadNode(Vec2(100, 0), false),
        const RoadNode(Vec2(50, -60), false),
        const RoadNode(Vec2(50, 60), false),
      ],
      [
        edge(0, 1, const [Vec2(0, 0), j], 'Hlavní'),
        edge(1, 2, const [j, Vec2(100, 0)], 'Hlavní'),
        edge(1, 3, const [j, Vec2(50, -60)], 'Boční'),
        edge(4, 1, const [Vec2(50, 60), j], 'Druhá'),
      ],
    );
    final labels = StreetLabels(g).near(const Vec2(20, 1), const Vec2(1, 0));
    final current = labels.where((l) => l.current).single;
    expect(current.name, 'Hlavní');
    expect(current.pos.x, greaterThan(20), reason: 'ahead of the car');
    expect(labels.where((l) => !l.current).map((l) => l.name), unorderedEquals(['Boční', 'Druhá']));
    final side = labels.firstWhere((l) => l.name == 'Boční');
    expect(side.pos.y, lessThan(-5), reason: 'into the side street');
    expect(side.angle.abs(), lessThanOrEqualTo(1.5708 + 1e-9), reason: 'never upside down');

    // Far from every junction: only the current street.
    final far = StreetLabels(g).near(const Vec2(-60, 0), const Vec2(1, 0));
    expect(far, isEmpty, reason: 'off the road and far away');
  });

  test('the map carries street names: Evropská is named', () {
    final world = loadWorld();
    final names = {for (final e in world.roads.edges) e.name};
    expect(names, containsAll(['Evropská', 'Na Hanspaulce', 'Šárecká']));
    final e = world.roads.edges.firstWhere((e) => e.name == 'Evropská');
    final mid = e.points[e.points.length ~/ 2];
    final labels = StreetLabels(world.roads).near(mid, e.points.last - e.points.first);
    expect(labels.firstWhere((l) => l.current).name, 'Evropská');
  });
}
