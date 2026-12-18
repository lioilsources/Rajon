import 'dart:typed_data';

import 'world_data.dart';

/// Ground mesh kinds, as written by tool/map/build.py.
abstract final class GroundKind {
  static const int grass = 1, forest = 2, pitch = 3, railArea = 4, parking = 5, water = 6, plaza = 7, path = 8;
  static const int steps = 9, sidewalk = 10, ballast = 11, road = 12, marking = 13, zebra = 14, rail = 15;
  static const int cliff = 16, fence = 17, wall = 18, hedge = 19, pier = 20, garden = 21, cemetery = 22, sand = 23;
  static const int kerb = 24;
}

/// Building kinds and flags, as written by tool/map/build.py.
abstract final class BuildingKind {
  static const int house = 1, terrace = 2, block = 3, highrise = 4, industrial = 5, special = 6, garage = 7;
  static const int roof = 8;

  static const int flagBaba = 1, flagRelation = 2, flagChurch = 4, flagStation = 8, flagStadium = 16;
  static const int flagFlat = 32;
}

abstract final class PropKind {
  static const int tree = 1, bench = 2, bin = 3, signal = 4, bush = 5, lamp = 6;
}

/// Triangles of one ground kind, in tile-local metres.
class GroundMesh {
  const GroundMesh(this.kind, this.layer, this.positions, this.indices);

  final int kind;
  final int layer;

  /// x, y pairs in metres from the tile's north-west corner.
  final Float32List positions;
  final Uint16List indices;
}

class BuildingData {
  BuildingData(this.id, this.kind, this.flags, this.height, this.rings) {
    var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
    final outer = rings.first;
    for (var i = 0; i < outer.length; i += 2) {
      if (outer[i] < x0) x0 = outer[i];
      if (outer[i] > x1) x1 = outer[i];
      if (outer[i + 1] < y0) y0 = outer[i + 1];
      if (outer[i + 1] > y1) y1 = outer[i + 1];
    }
    minX = x0;
    minY = y0;
    maxX = x1;
    maxY = y1;
  }

  /// OSM way or relation id; stable between map builds.
  final int id;
  final int kind;
  final int flags;

  /// Metres.
  final double height;

  /// Outer ring first (counter-clockwise in x-east/y-south numbers), then
  /// courtyards (clockwise). World metres, x, y pairs, not closed.
  final List<Float32List> rings;

  late final double minX, minY, maxX, maxY;

  bool has(int flag) => flags & flag != 0;
}

class PropData {
  const PropData(this.kind, this.a, this.b, this.x, this.y);

  final int kind;

  /// Tree: crown radius in decimetres; bench: angle in 1/256 turns.
  final int a;

  /// Tree: height in metres.
  final int b;

  /// World metres.
  final double x, y;
}

/// One 256 × 256 m map tile (format in docs/map-format.md).
class TileData {
  TileData(this.ix, this.iy, this.layer, this.originX, this.originY, this.meshes, this.buildings, this.props);

  final int ix, iy, layer;

  /// World position of the tile's north-west corner.
  final double originX, originY;
  final List<GroundMesh> meshes;
  final List<BuildingData> buildings;
  final List<PropData> props;

  static const int formatVersion = 1;

  /// [worldMinX] and [worldMinY] place the tile in the world (see [WorldData]).
  factory TileData.parse(Uint8List bytes, {required double worldMinX, required double worldMinY}) {
    final r = ByteReader(bytes);
    r.expectMagic('RJTL');
    final version = r.u16();
    if (version != formatVersion) throw FormatException('tile version $version, expected $formatVersion');
    final layer = r.u8();
    r.u8();
    final ix = _signed16(r.u16()), iy = _signed16(r.u16());
    final size = r.u16();
    final inv = 1 / r.u16();
    final ox = worldMinX + ix * size, oy = worldMinY + iy * size;

    final meshes = <GroundMesh>[];
    final meshCount = r.u16();
    for (var m = 0; m < meshCount; m++) {
      final kind = r.u8(), meshLayer = r.u8();
      final nv = r.u32(), ni = r.u32();
      final pos = Float32List(nv * 2);
      for (var i = 0; i < nv * 2; i++) {
        pos[i] = r.i16() * inv;
      }
      final idx = Uint16List(ni);
      for (var i = 0; i < ni; i++) {
        idx[i] = r.u16();
      }
      meshes.add(GroundMesh(kind, meshLayer, pos, idx));
    }

    final buildings = <BuildingData>[];
    final bCount = r.u32();
    for (var b = 0; b < bCount; b++) {
      final id = r.u32(), kind = r.u8(), flags = r.u8();
      final height = r.u16() / 10;
      final ringCount = r.u16();
      final rings = <Float32List>[];
      for (var k = 0; k < ringCount; k++) {
        final n = r.u16();
        final pts = Float32List(n * 2);
        for (var i = 0; i < n; i++) {
          pts[i * 2] = ox + r.i16() * inv;
          pts[i * 2 + 1] = oy + r.i16() * inv;
        }
        rings.add(pts);
      }
      if (rings.isNotEmpty && rings.first.length >= 6) buildings.add(BuildingData(id, kind, flags, height, rings));
    }

    final props = <PropData>[];
    final pCount = r.u32();
    for (var p = 0; p < pCount; p++) {
      final kind = r.u8(), a = r.u8(), b = r.u8();
      r.u8();
      props.add(PropData(kind, a, b, ox + r.i16() * inv, oy + r.i16() * inv));
    }
    return TileData(ix, iy, layer, ox, oy, meshes, buildings, props);
  }

  static int _signed16(int v) => v >= 0x8000 ? v - 0x10000 : v;
}
