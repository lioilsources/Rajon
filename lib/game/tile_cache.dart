import 'dart:math' as math;
import 'dart:ui' as ui;

import '../core/balance.dart';
import '../core/map/tile_data.dart';
import 'map_assets.dart';
import 'map_style.dart';
import 'weather_painter.dart';

/// A loaded tile: its data and the ground pre-recorded as a picture.
class LoadedTile {
  LoadedTile(this.data, this.ground);

  final TileData data;

  /// Ground meshes and small props in tile-local metres.
  ui.Picture ground;
}

/// Keeps the tiles around the camera loaded. Loading and parsing run off the
/// UI thread; a missing tile is simply not drawn until it arrives.
class TileCache {
  TileCache(this.assets);

  final MapAssets assets;
  final Map<int, LoadedTile> tiles = {};
  final Set<int> _pending = {};
  bool _disposed = false;

  int _key(int ix, int iy) => iy * 1000 + ix;

  LoadedTile? at(int ix, int iy) => tiles[_key(ix, iy)];

  int get pending => _pending.length;

  /// Season and snow of the ground (M8); a change re-records the loaded tiles.
  SeasonLook get look => _look;
  SeasonLook _look = SeasonLook.summer;
  set look(SeasonLook l) {
    if (l.key == _look.key) return;
    _look = l;
    for (final t in tiles.values) {
      t.ground.dispose();
      t.ground = _record(t.data, l);
    }
  }

  /// Requests tiles covering the world rectangle plus a margin, drops far ones.
  void ensure(double x0, double y0, double x1, double y1) {
    final w = assets.world;
    final size = w.tileSize.toDouble();
    const m = Balance.tilePreloadMargin;
    final ix0 = math.max(0, ((x0 - w.minX) / size).floor() - m);
    final ix1 = math.min(w.tilesX - 1, ((x1 - w.minX) / size).floor() + m);
    final iy0 = math.max(0, ((y0 - w.minY) / size).floor() - m);
    final iy1 = math.min(w.tilesY - 1, ((y1 - w.minY) / size).floor() + m);
    for (var iy = iy0; iy <= iy1; iy++) {
      for (var ix = ix0; ix <= ix1; ix++) {
        final k = _key(ix, iy);
        if (tiles.containsKey(k) || _pending.contains(k)) continue;
        _pending.add(k);
        assets.loadTile(ix, iy).then((data) {
          _pending.remove(k);
          if (_disposed) return;
          tiles[k] = LoadedTile(data, _record(data, _look));
        });
      }
    }
    // Keep one more ring than requested so walking back and forth does not reload.
    final drop = <int>[];
    for (final e in tiles.entries) {
      final t = e.value.data;
      if (t.ix < ix0 - 1 || t.ix > ix1 + 1 || t.iy < iy0 - 1 || t.iy > iy1 + 1) drop.add(e.key);
    }
    for (final k in drop) {
      tiles.remove(k)!.ground.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    for (final t in tiles.values) {
      t.ground.dispose();
    }
    tiles.clear();
  }

  static ui.Picture _record(TileData t, SeasonLook look) {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final paint = ui.Paint();
    for (final m in t.meshes) {
      if (m.kind == GroundKind.wall || m.kind == GroundKind.fence || m.kind == GroundKind.hedge) {
        paint.color = MapStyle.barrierShadow;
        canvas
          ..save()
          ..translate(MapStyle.barrierShadowX, MapStyle.barrierShadowY)
          ..drawVertices(
            ui.Vertices.raw(ui.VertexMode.triangles, m.positions, indices: m.indices),
            ui.BlendMode.srcOver,
            paint,
          )
          ..restore();
      }
      paint.color = look.ground(m.kind);
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, m.positions, indices: m.indices),
        ui.BlendMode.srcOver,
        paint,
      );
    }
    for (final p in t.props) {
      final x = p.x - t.originX, y = p.y - t.originY;
      switch (p.kind) {
        case PropKind.bench:
          final a = p.a / 256 * 2 * math.pi;
          canvas
            ..save()
            ..translate(x, y)
            ..rotate(a)
            ..drawRect(const ui.Rect.fromLTWH(-0.8, -0.25, 1.6, 0.5), paint..color = MapStyle.bench)
            ..restore();
        case PropKind.bin:
          canvas.drawCircle(ui.Offset(x, y), 0.3, paint..color = MapStyle.bin);
        case PropKind.signal:
          canvas.drawCircle(ui.Offset(x, y), 0.25, paint..color = MapStyle.signal);
        case PropKind.lamp:
          canvas.drawCircle(ui.Offset(x, y), 0.15, paint..color = MapStyle.lampPost);
      }
    }
    return rec.endRecording();
  }
}
