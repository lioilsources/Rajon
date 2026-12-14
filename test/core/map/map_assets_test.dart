import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

import 'package:rajon/core/map/tile_data.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

WorldData loadWorld() => WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));

void main() {
  test('world.bin has the extent, places and barriers', () {
    final w = loadWorld();
    expect(w.maxX - w.minX, closeTo(4000, 100));
    expect(w.maxY - w.minY, closeTo(3800, 100));
    for (final name in ['spawn', 'baba_ruin', 'ferry_podbaba', 'kamycka_roundabout']) {
      expect(w.places, contains(name));
    }
    expect(w.barriers.length, greaterThan(5000));
    expect(w.barriers.where((b) => b.kind == BarrierKind.water), isNotEmpty);
  });

  test('every tile parses and the one at the start has streets and buildings', () {
    final w = loadWorld();
    var buildings = 0;
    for (var iy = 0; iy < w.tilesY; iy++) {
      for (var ix = 0; ix < w.tilesX; ix++) {
        final bytes = gzip.decode(File('assets/map/tiles/t_${ix}_$iy.bin').readAsBytesSync());
        final t = TileData.parse(Uint8List.fromList(bytes), worldMinX: w.minX, worldMinY: w.minY);
        expect(t.ix, ix);
        expect(t.iy, iy);
        buildings += t.buildings.length;
        for (final m in t.meshes) {
          expect(m.indices.length % 3, 0);
          for (final i in m.indices) {
            expect(i, lessThan(m.positions.length ~/ 2));
          }
        }
      }
    }
    expect(buildings, greaterThan(7000));
    final s = w.places['spawn']!;
    final t = TileData.parse(
      Uint8List.fromList(gzip.decode(File(
        'assets/map/tiles/t_${((s.x - w.minX) / w.tileSize).floor()}_${((s.y - w.minY) / w.tileSize).floor()}.bin',
      ).readAsBytesSync())),
      worldMinX: w.minX,
      worldMinY: w.minY,
    );
    expect(t.meshes.where((m) => m.kind == GroundKind.road), isNotEmpty);
    expect(t.meshes.where((m) => m.kind == GroundKind.sidewalk), isNotEmpty);
    expect(t.buildings, isNotEmpty);
  });

  test('world.bin carries the road graph with junctions, signals and crossings', () {
    final g = loadWorld().roads;
    expect(g.nodes.length, greaterThan(1000));
    expect(g.edges.length, greaterThan(1000));
    expect(g.nodes.where((n) => n.signal), isNotEmpty);
    expect(g.edges.expand((e) => e.crossings), isNotEmpty);
    final degree = List.filled(g.nodes.length, 0);
    for (final e in g.edges) {
      degree[e.a]++;
      degree[e.b]++;
      expect(e.points.length, greaterThanOrEqualTo(2));
      expect((e.points.first - g.nodes[e.a].pos).length, lessThan(0.2));
      expect((e.points.last - g.nodes[e.b].pos).length, lessThan(0.2));
    }
    expect(degree.where((d) => d >= 3).length, greaterThan(300));
  });

  test('every place role is on the map at least three times, spread out, by a road', () {
    final w = loadWorld();
    final lines = [for (final e in w.roads.edges) e.points];
    double toRoad(Vec2 p) {
      var best = double.infinity;
      for (final pts in lines) {
        for (var i = 0; i + 1 < pts.length; i++) {
          best = math.min(best, _segDist(p, pts[i], pts[i + 1]));
        }
      }
      return best;
    }

    for (final role in SiteRole.values) {
      final of = w.sites.where((s) => s.role == role).toList();
      expect(of.length, greaterThanOrEqualTo(3), reason: role.name);
      for (var i = 0; i < of.length; i++) {
        expect(toRoad(of[i].door), lessThan(0.5), reason: '${role.name} door');
        for (var j = i + 1; j < of.length; j++) {
          expect((of[i].pos - of[j].pos).length, greaterThan(150), reason: '${role.name} spread');
        }
      }
    }
  });
}

double _segDist(Vec2 p, Vec2 a, Vec2 b) {
  final ab = b - a;
  final len2 = ab.x * ab.x + ab.y * ab.y;
  final t = len2 == 0 ? 0.0 : (((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).length;
}
