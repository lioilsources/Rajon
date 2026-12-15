import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/map/world_data.dart';
import '../core/vec2.dart';
import '../game/map_assets.dart';
import '../game/palette.dart';
import '../game/site_style.dart';
import '../l10n/app_localizations.dart';
import 'site_names.dart';

/// Overview image coordinates of a world point.
Offset overviewPoint(MapAssets map, Vec2 p) {
  final w = map.world;
  return Offset((p.x - w.minX) / w.overviewMetresPerPixel, (p.y - w.minY) / w.overviewMetresPerPixel);
}

/// Minimap in the top-right corner; a tap opens the big map.
/// Tram and train tracks in overview pixels, and stops (M7b); built once per map.
final Expando<(Path, Path, List<Offset>)> _railPaths = Expando();

(Path, Path, List<Offset>) _rail(MapAssets map) => _railPaths[map] ??= () {
  final g = map.world.rail;
  final tram = Path(), train = Path();
  for (final e in g.edges) {
    final path = e.kind == RailKind.tram ? tram : train;
    for (var i = 0; i < e.points.length; i++) {
      final o = overviewPoint(map, e.points[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
  }
  final stops = <Offset>[];
  for (final s in g.stops) {
    final pts = g.edges[s.edge].points;
    var left = s.t;
    var at = pts.last;
    for (var i = 1; i < pts.length; i++) {
      final l = (pts[i] - pts[i - 1]).length;
      if (left <= l) {
        at = pts[i - 1] + (pts[i] - pts[i - 1]) * (l > 0 ? left / l : 0);
        break;
      }
      left -= l;
    }
    stops.add(overviewPoint(map, at));
  }
  return (tram, train, stops);
}();

/// Draws the tracks and stops; [k] is screen pixels per overview pixel.
void paintRail(Canvas canvas, MapAssets map, double k) {
  final (tram, train, stops) = _rail(map);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4 / k;
  canvas
    ..drawPath(train, line..color = const Color(0xCC9AA3A0))
    ..drawPath(tram, line..color = const Color(0xCCD0473B));
  final dot = Paint()..color = const Color(0xFFF4EFE4);
  for (final o in stops) {
    canvas.drawCircle(o, 1.6 / k, dot);
  }
}

class Minimap extends StatelessWidget {
  const Minimap({super.key, required this.map, required this.position, required this.span, this.onTap, this.target});

  final MapAssets map;
  final ValueNotifier<Vec2> position;

  /// Metres shown across.
  final double span;
  final VoidCallback? onTap;

  /// The running job's marker, if any (clamped to the edge when outside).
  final Vec2? Function()? target;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).mapButton,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: Palette.border, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(painter: _MinimapPainter(map, position, span, target)),
          ),
        ),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.map, this.position, this.span, this.target) : super(repaint: position);

  final MapAssets map;
  final ValueNotifier<Vec2> position;
  final double span;
  final Vec2? Function()? target;

  @override
  void paint(Canvas canvas, Size size) {
    final c = overviewPoint(map, position.value);
    final px = span / map.world.overviewMetresPerPixel;
    final src = Rect.fromCenter(center: c, width: px, height: px * size.height / size.width);
    canvas.drawImageRect(map.overview, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
    final k = size.width / src.width;
    canvas
      ..save()
      ..scale(k)
      ..translate(-src.left, -src.top);
    paintRail(canvas, map, k);
    canvas.restore();
    for (final s in map.world.sites) {
      final o = (overviewPoint(map, s.pos) - src.topLeft) * k;
      if (o.dx < -6 || o.dy < -6 || o.dx > size.width + 6 || o.dy > size.height + 6) continue;
      SiteStyle.paintBadge(canvas, o, 6, s.role);
    }
    final t = target?.call();
    if (t != null) {
      var o = (overviewPoint(map, t) - src.topLeft) * k;
      o = Offset(o.dx.clamp(5, size.width - 5), o.dy.clamp(5, size.height - 5));
      canvas
        ..drawCircle(o, 5, Paint()..color = Palette.night)
        ..drawCircle(o, 4, Paint()..color = Palette.warm);
    }
    canvas.drawCircle(size.center(Offset.zero), 4, Paint()..color = Palette.accent);
  }

  @override
  bool shouldRepaint(_MinimapPainter old) => old.map != map || old.span != span;
}

/// Full-screen map: pan with a finger, zoom with two. The game is paused meanwhile.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.map, required this.player});

  final MapAssets map;
  final Vec2 player;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final TransformationController _ctrl = TransformationController();
  bool _placed = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final img = widget.map.overview;
    final p = overviewPoint(widget.map, widget.player);
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(title: Text(l.mapTitle), backgroundColor: Palette.surface),
      body: LayoutBuilder(
        builder: (context, box) {
          if (!_placed) {
            _placed = true;
            const s = 1.5;
            _ctrl.value = Matrix4.identity()
              ..translateByDouble(box.maxWidth / 2 - p.dx * s, box.maxHeight / 2 - p.dy * s, 0, 1)
              ..scaleByDouble(s, s, 1, 1);
          }
          return Stack(
            children: [
              InteractiveViewer(
                transformationController: _ctrl,
                constrained: false,
                minScale: 0.15,
                maxScale: 8,
                boundaryMargin: const EdgeInsets.all(400),
                child: CustomPaint(
                  size: Size(img.width.toDouble(), img.height.toDouble()),
                  painter: _BigMapPainter(img, p, widget.map),
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: SafeArea(child: MapLegend(key: const Key('legend'))),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: SafeArea(
                  child: Text(l.osmAttribution, style: const TextStyle(color: Palette.muted, fontSize: 11)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Role icons with their names (plan §7, Mapa).
class MapLegend extends StatelessWidget {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Palette.surface.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(8)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.mapLegend,
            style: const TextStyle(color: Palette.text, fontWeight: FontWeight.w700, fontSize: 12),
          ),
          for (final r in SiteRole.values)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    key: Key('legend_${r.name}'),
                    radius: 9,
                    backgroundColor: SiteStyle.colour(r),
                    child: Icon(SiteStyle.icon(r), size: 12, color: const Color(0xFF15120F)),
                  ),
                  const SizedBox(width: 6),
                  Text(roleName(l, r), style: const TextStyle(color: Palette.text, fontSize: 12)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BigMapPainter extends CustomPainter {
  _BigMapPainter(this.image, this.player, this.map);

  final ui.Image image;
  final Offset player;
  final MapAssets map;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    paintRail(canvas, map, 1.5);
    for (final s in map.world.sites) {
      SiteStyle.paintBadge(canvas, overviewPoint(map, s.pos), 7, s.role);
    }
    canvas.drawCircle(player, 7, Paint()..color = Palette.text);
    canvas.drawCircle(player, 5, Paint()..color = Palette.accent);
  }

  @override
  bool shouldRepaint(_BigMapPainter old) => old.player != player;
}
