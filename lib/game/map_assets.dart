import 'dart:io' show gzip;
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../core/map/collision_map.dart';
import '../core/map/tile_data.dart';
import '../core/map/world_data.dart';

/// Map data loaded once before the game starts: world, collisions, overview image.
class MapAssets {
  MapAssets(this.world, this.collision, this.overview, this.bundle);

  final WorldData world;
  final CollisionMap collision;

  /// The whole map at [WorldData.overviewMetresPerPixel], for the minimap and the big map.
  final ui.Image overview;
  final AssetBundle bundle;

  static Future<MapAssets> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    final raw = (await b.load('assets/map/world.bin')).buffer.asUint8List();
    // Decompress, parse and index off the UI thread.
    final (world, collision) = await Isolate.run(() {
      final world = WorldData.parse(Uint8List.fromList(gzip.decode(raw)));
      return (world, CollisionMap.fromBarriers(world.barriers));
    });
    final png = (await b.load('assets/map/overview.png')).buffer.asUint8List();
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    return MapAssets(world, collision, frame.image, b);
  }

  /// Loads and parses one tile off the UI thread.
  Future<TileData> loadTile(int ix, int iy) async {
    final raw = (await bundle.load('assets/map/tiles/t_${ix}_$iy.bin')).buffer.asUint8List();
    final minX = world.minX, minY = world.minY;
    return Isolate.run(() => TileData.parse(Uint8List.fromList(gzip.decode(raw)), worldMinX: minX, worldMinY: minY));
  }
}
