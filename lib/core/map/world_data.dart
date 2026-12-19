import 'dart:convert';
import 'dart:typed_data';

import '../vec2.dart';
import 'rail_graph.dart';
import 'road_graph.dart';

export 'rail_graph.dart';
export 'road_graph.dart';

/// Barrier kinds, as written by tool/map/build.py.
abstract final class BarrierKind {
  static const int building = 1;
  static const int fence = 2;
  static const int wall = 3;
  static const int hedge = 4;
  static const int cliff = 5;
  static const int rail = 6;
  static const int water = 7;
  static const int bound = 8;
}

/// Surface flags per 1 m cell, from tool/map/extras.py.
abstract final class Surface {
  static const int road = 1, foot = 2, water = 4;
}

/// What lies on the ground, cell by cell: road, walkable paving, navigable water.
class SurfaceGrid {
  SurfaceGrid(this.width, this.height, this.originX, this.originY, this.cell, this.cells);

  final int width, height;
  final double originX, originY, cell;
  final Uint8List cells;

  /// Flags at a world point; 0 outside the grid.
  int at(double x, double y) {
    final i = ((x - originX) / cell).floor(), j = ((y - originY) / cell).floor();
    if (i < 0 || j < 0 || i >= width || j >= height) return 0;
    return cells[j * width + i];
  }

  bool has(double x, double y, int flag) => at(x, y) & flag != 0;

  static final SurfaceGrid empty = SurfaceGrid(0, 0, 0, 0, 1, Uint8List(0));
}

/// Where a boat waits by the shore; ferries use pairs of these.
class Berth {
  const Berth(this.isFerry, this.pos, this.heading);

  final bool isFerry;
  final Vec2 pos;

  /// Boat heading at rest, radians (0 north, clockwise).
  final double heading;
}

/// Pickup spot kinds, as written by tool/map/extras.py.
abstract final class SpotKind {
  static const int bench = 1, bin = 2, bush = 3;
}

/// Roles of places (plan §8.6), as written by tool/map/sites.py.
enum SiteRole { dispatch, fuel, workshop, bistro, bar, armory, harbour, base, police }

/// A place with a role: where it stands and the door on the road network.
class Site {
  const Site(this.role, this.index, this.pos, this.door);

  final SiteRole role;

  /// Index among sites of the same role (picks the fictional name).
  final int index;
  final Vec2 pos, door;
}

/// A flat roof you can climb by its stairs (plan §8.1).
class Roof {
  const Roof(this.height, this.foot, this.top, this.ring);

  /// Metres above the ground.
  final double height;

  /// Stairs: the foot outside the wall, the top just inside on the roof.
  final Vec2 foot, top;

  /// The roof's outline.
  final List<Vec2> ring;

  /// Whether [p] is on the roof, at least [margin] metres in from the edge (roughly).
  bool contains(Vec2 p, [double margin = 0]) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) inside = !inside;
    }
    if (!inside || margin <= 0) return inside;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[j], ab = ring[i] - a;
      final len2 = ab.x * ab.x + ab.y * ab.y;
      final t = len2 == 0 ? 0.0 : (((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / len2).clamp(0.0, 1.0);
      if ((p - (a + ab * t)).length < margin) return false;
    }
    return true;
  }
}

/// A place where weapons or ammunition may lie (plan §8.3).
class PickupSpot {
  const PickupSpot(this.kind, this.pos);

  final int kind;
  final Vec2 pos;
}

/// A kerbside spot where the world seed may park a car.
class ParkingSlot {
  const ParkingSlot(this.pos, this.heading);

  final Vec2 pos;
  final double heading;
}

/// A named quarter of the map (M9a); [id] picks the l10n name (`district_<id>`).
class District {
  const District(this.id, this.center);

  final String id;

  /// The seed it grew from, used for its label.
  final Vec2 center;
}

/// Which district each cell of a coarse grid over the world belongs to.
class DistrictMap {
  DistrictMap(this.districts, this.width, this.height, this.originX, this.originY, this.cell, this.cells);

  final List<District> districts;
  final int width, height;
  final double originX, originY, cell;

  /// District index + 1 per cell, row by row; 0 is none.
  final Uint8List cells;

  /// Index into [districts] at a world point, or -1.
  int at(double x, double y) {
    final i = ((x - originX) / cell).floor(), j = ((y - originY) / cell).floor();
    if (i < 0 || j < 0 || i >= width || j >= height) return -1;
    return cells[j * width + i] - 1;
  }

  static final DistrictMap empty = DistrictMap(const [], 0, 0, 0, 0, 1, Uint8List(0));
}

/// One collision polyline in world metres.
class Barrier {
  const Barrier(this.kind, this.points);

  final int kind;

  /// x0, y0, x1, y1, … in metres.
  final Float64List points;
}

/// The whole-map data that the simulation needs: extent, places, collisions.
///
/// Read from assets/map/world.bin (already decompressed); format in docs/map-format.md.
class WorldData {
  WorldData({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
    required this.tileSize,
    required this.tilesX,
    required this.tilesY,
    required this.overviewMetresPerPixel,
    required this.places,
    required this.barriers,
    SurfaceGrid? surface,
    this.berths = const [],
    this.ferries = const [],
    this.parking = const [],
    RoadGraph? roads,
    this.pickupSpots = const [],
    this.sites = const [],
    this.roofs = const [],
    RailGraph? rail,
    DistrictMap? districts,
  }) : surface = surface ?? SurfaceGrid.empty,
       roads = roads ?? RoadGraph.empty,
       rail = rail ?? RailGraph.empty,
       districts = districts ?? DistrictMap.empty;

  final double minX, minY, maxX, maxY;
  final int tileSize, tilesX, tilesY;
  final double overviewMetresPerPixel;
  final Map<String, Vec2> places;
  final List<Barrier> barriers;
  final SurfaceGrid surface;
  final List<Berth> berths;

  /// Pairs of indices into [berths] that a ferry shuttles between.
  final List<(int, int)> ferries;
  final List<ParkingSlot> parking;

  /// Drivable network with sidewalks and crossings.
  final RoadGraph roads;

  /// Tram and train tracks, stops, level crossings and routes (M7b).
  final RailGraph rail;

  /// Benches, bins and park bushes where pickups may lie.
  final List<PickupSpot> pickupSpots;

  /// Places with a role, sorted by role.
  final List<Site> sites;

  /// Roofs with stairs.
  final List<Roof> roofs;

  /// Quarters of the map for influence (M9a).
  final DistrictMap districts;

  static const int formatVersion = 9;

  factory WorldData.parse(Uint8List bytes) {
    final r = ByteReader(bytes);
    r.expectMagic('RJWD');
    final version = r.u16();
    if (version != formatVersion) throw FormatException('world.bin version $version, expected $formatVersion');
    r.u16();
    r.f64();
    r.f64();
    final minX = r.f32(), minY = r.f32(), maxX = r.f32(), maxY = r.f32();
    final tileSize = r.u16(), tilesX = r.u16(), tilesY = r.u16(), units = r.u16();
    final overviewScale = r.f32();
    final places = <String, Vec2>{};
    final placeCount = r.u16();
    for (var i = 0; i < placeCount; i++) {
      final name = utf8.decode(r.bytes(r.u8()));
      places[name] = Vec2(r.f32(), r.f32());
    }
    final inv = 1 / units;
    final barrierCount = r.u32();
    final barriers = <Barrier>[];
    for (var i = 0; i < barrierCount; i++) {
      final kind = r.u8();
      r.u8();
      final n = r.u16();
      final pts = Float64List(n * 2);
      for (var j = 0; j < n * 2; j++) {
        pts[j] = r.i16() * inv;
      }
      barriers.add(Barrier(kind, pts));
    }
    final sw = r.u16(), sh = r.u16();
    final sx = r.f32(), sy = r.f32(), sc = r.f32();
    final surface = SurfaceGrid(sw, sh, sx, sy, sc, Uint8List.fromList(r.bytes(sw * sh)));
    final berths = <Berth>[];
    final berthCount = r.u16();
    for (var i = 0; i < berthCount; i++) {
      final kind = r.u8();
      r.u8();
      berths.add(Berth(kind == 1, Vec2(r.f32(), r.f32()), r.f32()));
    }
    final ferries = <(int, int)>[];
    final ferryCount = r.u16();
    for (var i = 0; i < ferryCount; i++) {
      ferries.add((r.u16(), r.u16()));
    }
    final parking = <ParkingSlot>[];
    final slotCount = r.u32();
    for (var i = 0; i < slotCount; i++) {
      final x = r.i16() * inv, y = r.i16() * inv;
      parking.add(ParkingSlot(Vec2(x, y), r.u8() / 256 * 2 * 3.141592653589793));
    }
    final roads = RoadGraph.read(r, inv);
    final spotCount = r.u32();
    final spots = <PickupSpot>[];
    for (var i = 0; i < spotCount; i++) {
      final x = r.i16() * inv, y = r.i16() * inv;
      final kind = r.u8();
      r.u8();
      spots.add(PickupSpot(kind, Vec2(x, y)));
    }
    final siteCount = r.u16();
    final sites = <Site>[];
    for (var i = 0; i < siteCount; i++) {
      final x = r.i16() * inv, y = r.i16() * inv, dx = r.i16() * inv, dy = r.i16() * inv;
      final role = r.u8(), k = r.u8();
      sites.add(Site(SiteRole.values[role - 1], k, Vec2(x, y), Vec2(dx, dy)));
    }
    final roofCount = r.u16();
    final roofs = <Roof>[];
    for (var i = 0; i < roofCount; i++) {
      final h = r.u16() / 10;
      final foot = Vec2(r.i16() * inv, r.i16() * inv), top = Vec2(r.i16() * inv, r.i16() * inv);
      final n = r.u8();
      roofs.add(Roof(h, foot, top, [for (var k = 0; k < n; k++) Vec2(r.i16() * inv, r.i16() * inv)]));
    }
    final rail = RailGraph.read(r, inv);
    final districtCount = r.u8();
    final districtList = [
      for (var i = 0; i < districtCount; i++) District(utf8.decode(r.bytes(r.u8())), Vec2(r.f32(), r.f32())),
    ];
    final dw = r.u16(), dh = r.u16();
    final dx0 = r.f32(), dy0 = r.f32(), dc = r.f32();
    final districts = DistrictMap(districtList, dw, dh, dx0, dy0, dc, Uint8List.fromList(r.bytes(dw * dh)));
    return WorldData(
      minX: minX,
      minY: minY,
      maxX: maxX,
      maxY: maxY,
      tileSize: tileSize,
      tilesX: tilesX,
      tilesY: tilesY,
      overviewMetresPerPixel: overviewScale,
      places: places,
      barriers: barriers,
      surface: surface,
      berths: berths,
      ferries: ferries,
      parking: parking,
      roads: roads,
      pickupSpots: spots,
      sites: sites,
      roofs: roofs,
      rail: rail,
      districts: districts,
    );
  }
}

/// Little-endian reader over a byte buffer.
class ByteReader {
  ByteReader(Uint8List bytes) : _data = ByteData.sublistView(bytes), _bytes = bytes;

  final ByteData _data;
  final Uint8List _bytes;
  int offset = 0;

  void expectMagic(String magic) {
    final got = String.fromCharCodes(bytes(magic.length));
    if (got != magic) throw FormatException('bad magic "$got", expected "$magic"');
  }

  Uint8List bytes(int n) {
    final out = Uint8List.sublistView(_bytes, offset, offset + n);
    offset += n;
    return out;
  }

  int u8() => _data.getUint8(offset++);

  int u16() {
    final v = _data.getUint16(offset, Endian.little);
    offset += 2;
    return v;
  }

  int i16() {
    final v = _data.getInt16(offset, Endian.little);
    offset += 2;
    return v;
  }

  int u32() {
    final v = _data.getUint32(offset, Endian.little);
    offset += 4;
    return v;
  }

  double f32() {
    final v = _data.getFloat32(offset, Endian.little);
    offset += 4;
    return v;
  }

  double f64() {
    final v = _data.getFloat64(offset, Endian.little);
    offset += 8;
    return v;
  }

  bool get done => offset >= _bytes.length;
}
