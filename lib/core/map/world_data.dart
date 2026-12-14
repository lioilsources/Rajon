import 'dart:convert';
import 'dart:typed_data';

import '../vec2.dart';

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
  });

  final double minX, minY, maxX, maxY;
  final int tileSize, tilesX, tilesY;
  final double overviewMetresPerPixel;
  final Map<String, Vec2> places;
  final List<Barrier> barriers;

  static const int formatVersion = 1;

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
