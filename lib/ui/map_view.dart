import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/balance.dart';
import '../core/map/world_data.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import '../game/gamepad/pad.dart';
import '../game/gamepad/pad_controls.dart';
import '../game/gamepad/pad_keys.dart';
import '../game/map_assets.dart';
import '../game/palette.dart';
import '../game/site_style.dart';
import '../l10n/app_localizations.dart';
import 'map_marks.dart';
import 'pad_navigator.dart';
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

/// Each district's area in overview pixels, as runs of grid cells (M9a); built once per map.
final Expando<List<Path>> _districtPaths = Expando();

List<Path> districtPaths(MapAssets map) => _districtPaths[map] ??= () {
  final d = map.world.districts;
  final paths = [for (final _ in d.districts) Path()];
  final k = d.cell / map.world.overviewMetresPerPixel;
  final ox = (d.originX - map.world.minX) / map.world.overviewMetresPerPixel;
  final oy = (d.originY - map.world.minY) / map.world.overviewMetresPerPixel;
  for (var j = 0; j < d.height; j++) {
    var i = 0;
    while (i < d.width) {
      final v = d.cells[j * d.width + i];
      var e = i + 1;
      while (e < d.width && d.cells[j * d.width + e] == v) {
        e++;
      }
      if (v > 0 && v <= paths.length) {
        paths[v - 1].addRect(Rect.fromLTRB(ox + i * k, oy + j * k, ox + e * k, oy + (j + 1) * k));
      }
      i = e;
    }
  }
  return paths;
}();

/// Colour of a district by the player's [influence] (0 the gang's, 100 the player's).
Color districtColour(double influence) {
  final t = (influence / Balance.influenceMax).clamp(0.0, 1.0);
  final owned = influence >= Balance.influenceOwned;
  return Color.lerp(Palette.gang, Palette.accent, t)!.withValues(alpha: owned ? 0.34 : 0.18);
}

/// Districts tinted by influence, with names and percentages (M9a).
void paintDistricts(Canvas canvas, MapAssets map, List<double> influence, AppLocalizations l, double k) {
  final paths = districtPaths(map);
  final districts = map.world.districts.districts;
  for (var i = 0; i < paths.length && i < influence.length; i++) {
    canvas.drawPath(paths[i], Paint()..color = districtColour(influence[i]));
  }
  for (var i = 0; i < districts.length && i < influence.length; i++) {
    final owned = influence[i] >= Balance.influenceOwned;
    final tp = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: TextStyle(
          color: Palette.text,
          fontSize: 13 / k,
          fontWeight: FontWeight.w800,
          shadows: const [Shadow(blurRadius: 3, color: Color(0xFF000000))],
        ),
        children: [
          TextSpan(text: districtName(l, districts[i].id)),
          TextSpan(
            text: '\n${influence[i].round()} %${owned ? ' · ${l.districtOwned}' : ''}',
            style: TextStyle(
              fontSize: 11 / k,
              fontWeight: FontWeight.w600,
              color: owned ? Palette.warm : Palette.muted,
            ),
          ),
        ],
      ),
    )..layout();
    tp.paint(canvas, overviewPoint(map, districts[i].center) - Offset(tp.width / 2, tp.height / 2));
  }
}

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

/// A place's door on a map: a small dot in the role's colour, tied to the place's badge by a line.
void paintDoor(Canvas canvas, Offset badge, Offset door, SiteRole role, double r) {
  final colour = SiteStyle.colour(role);
  if ((door - badge).distance > r * 2) {
    canvas.drawLine(
      badge,
      door,
      Paint()
        ..color = colour.withValues(alpha: 0.8)
        ..strokeWidth = 1.2,
    );
  }
  canvas
    ..drawCircle(door, r + 1, Paint()..color = const Color(0xCC000000))
    ..drawCircle(door, r, Paint()..color = Palette.text)
    ..drawCircle(door, r * 0.55, Paint()..color = colour);
}

/// The corner map: tap opens the big map, pinch zooms (plan K8).
class Minimap extends StatefulWidget {
  const Minimap({
    super.key,
    required this.map,
    required this.position,
    required this.span,
    this.onTap,
    this.target,
    this.sim,
    this.me,
  });

  /// Index of this device's player; the first when null.
  final int Function()? me;

  final MapAssets map;
  final ValueNotifier<Vec2> position;

  /// Metres shown across at the start.
  final double span;
  final VoidCallback? onTap;

  /// The running job's marker, if any (clamped to the edge when outside).
  final Vec2? Function()? target;

  /// The simulation, for the player's arrow and the people around; null draws just the centre dot.
  final Sim Function()? sim;

  @override
  State<Minimap> createState() => _MinimapState();
}

class _MinimapState extends State<Minimap> {
  /// Kept across rebuilds and screens for the session.
  static double? _span;
  double _startSpan = 0;

  double get span => _span ?? widget.span;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).mapButton,
      child: GestureDetector(
        onTap: widget.onTap,
        onScaleStart: (_) => _startSpan = span,
        onScaleUpdate: (d) {
          if (d.pointerCount < 2) return;
          setState(
            () => _span = (_startSpan / d.scale).clamp(Balance.minimapSpanMin, Balance.minimapSpanMax).toDouble(),
          );
        },
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: Palette.border, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(
              painter: _MinimapPainter(widget.map, widget.position, span, widget.target, widget.sim, widget.me),
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.map, this.position, this.span, this.target, this.sim, this.me) : super(repaint: position);

  final MapAssets map;
  final ValueNotifier<Vec2> position;
  final double span;
  final Vec2? Function()? target;
  final Sim Function()? sim;
  final int Function()? me;

  @override
  void paint(Canvas canvas, Size size) {
    final c = overviewPoint(map, position.value);
    final px = span / map.world.overviewMetresPerPixel;
    final src = Rect.fromCenter(center: c, width: px, height: px * size.height / size.width);
    canvas.drawImageRect(map.overview, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
    final k = size.width / src.width;
    Offset at(Vec2 p) => (overviewPoint(map, p) - src.topLeft) * k;
    bool shown(Offset o) => o.dx > -6 && o.dy > -6 && o.dx < size.width + 6 && o.dy < size.height + 6;
    canvas
      ..save()
      ..scale(k)
      ..translate(-src.left, -src.top);
    paintRail(canvas, map, k);
    canvas.restore();
    for (final s in map.world.sites) {
      final o = at(s.pos), d = at(s.door);
      if (shown(d)) paintDoor(canvas, o, d, s.role, 2.6);
    }
    for (final s in map.world.sites) {
      final o = at(s.pos);
      if (shown(o)) SiteStyle.paintBadge(canvas, o, 6, s.role);
    }
    final world = sim?.call();
    if (world != null) {
      if (MapMarks.area(world) case (final c, final r)?) {
        MapMarks.paintArea(canvas, at(c), r / map.world.overviewMetresPerPixel * k);
      }
    }
    if (world != null) MapMarks.paint(canvas, MapMarks.of(world, position.value, span * 0.75, me: me?.call() ?? 0), at);
    final t = target?.call();
    if (t != null) {
      var o = at(t);
      o = Offset(o.dx.clamp(5, size.width - 5), o.dy.clamp(5, size.height - 5));
      canvas
        ..drawCircle(o, 5, Paint()..color = Palette.night)
        ..drawCircle(o, 4, Paint()..color = Palette.warm);
    }
    if (world == null) {
      canvas.drawCircle(size.center(Offset.zero), 4, Paint()..color = Palette.accent);
    } else {
      final at0 = MapMarks.self(world, me?.call() ?? 0);
      MapMarks.paintSelf(canvas, at(at0.pos), at0.heading);
    }
  }

  @override
  bool shouldRepaint(_MinimapPainter old) => old.map != map || old.span != span;
}

/// Full-screen map: pan with a finger, zoom with two. The game is paused meanwhile.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.map,
    required this.player,
    this.heading = 0,
    this.marks = const [],
    this.influence = const [],
    this.gangSeat,
    this.area,
  });

  /// The area of "Na špiona" (plan Z6c), if it is played.
  final (Vec2, double)? area;

  final MapAssets map;
  final Vec2 player;

  /// Where the player faces (0 = north, clockwise).
  final double heading;

  /// People around when the map was opened (the game is paused).
  final List<MapMark> marks;

  /// The player's influence per district; empty hides the districts layer.
  final List<double> influence;

  /// Where the rival gang sits (M9c), marked on the map.
  final Vec2? gangSeat;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with SingleTickerProviderStateMixin {
  final TransformationController _ctrl = TransformationController();
  bool _placed = false;
  late final Ticker _ticker = createTicker(_padFrame);
  Duration _last = Duration.zero;
  Size _box = Size.zero;

  @override
  void initState() {
    super.initState();
    // The controller pans with the left stick and zooms with L2 / R2 (G3).
    PadNavigator.sticksTaken.value = true;
    unawaited(_ticker.start());
  }

  void _padFrame(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    final pad = Pad.reader;
    if (!pad.connected || dt == 0) return;
    final move = PadControls.stick(pad.axes[0], pad.axes[1]);
    final zoom = PadControls.trigger(pad.buttons[PadIdx.r2]) - PadControls.trigger(pad.buttons[PadIdx.l2]);
    if (move.length == 0 && zoom == 0) return;
    final m = _ctrl.value.clone();
    final scale = m.getMaxScaleOnAxis();
    final centre = Offset(_box.width / 2, _box.height / 2);
    // Pan: the stick pushes the view, so the map moves the other way.
    m.leftTranslateByDouble(-move.x * Balance.padMapPan * dt, -move.y * Balance.padMapPan * dt, 0, 1);
    if (zoom != 0) {
      final k = (scale * math.pow(Balance.padMapZoom, zoom * dt)).clamp(0.15, 8.0) / scale;
      m
        ..leftTranslateByDouble(-centre.dx, -centre.dy, 0, 1)
        ..leftMultiply(Matrix4.diagonal3Values(k, k, 1))
        ..leftTranslateByDouble(centre.dx, centre.dy, 0, 1);
    }
    _ctrl.value = m;
  }

  /// The place tapped last; its name shows next to its badge.
  Site? _picked;

  void _tap(Offset at) {
    final reach = 22 / _ctrl.value.getMaxScaleOnAxis();
    Site? best;
    var bestD = reach;
    for (final s in widget.map.world.sites) {
      for (final p in [s.pos, s.door]) {
        final d = (overviewPoint(widget.map, p) - at).distance;
        if (d < bestD) {
          best = s;
          bestD = d;
        }
      }
    }
    setState(() => _picked = best);
  }

  /// The districts layer is on by default (a switch in the legend).
  static bool showDistricts = true;

  @override
  void dispose() {
    _ticker.dispose();
    PadNavigator.sticksTaken.value = false;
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
          _box = box.biggest;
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
                child: GestureDetector(
                  key: const Key('bigMap'),
                  onTapUp: (d) => _tap(d.localPosition),
                  child: CustomPaint(
                    size: Size(img.width.toDouble(), img.height.toDouble()),
                    painter: _BigMapPainter(
                      img,
                      p,
                      widget.map,
                      showDistricts ? widget.influence : const [],
                      l,
                      widget.gangSeat == null ? null : overviewPoint(widget.map, widget.gangSeat!),
                      widget.heading,
                      widget.marks,
                      _picked,
                      widget.area,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: SafeArea(
                  child: MapLegend(
                    key: const Key('legend'),
                    districts: widget.influence.isEmpty ? null : showDistricts,
                    onDistricts: (v) => setState(() => showDistricts = v),
                  ),
                ),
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
  const MapLegend({super.key, this.districts, this.onDistricts});

  /// Whether the districts layer shows; null leaves the switch out.
  final bool? districts;
  final ValueChanged<bool>? onDistricts;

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
          if (districts != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.districtsToggle, style: const TextStyle(color: Palette.text, fontSize: 12)),
                Switch(
                  key: const Key('districtsSwitch'),
                  value: districts!,
                  onChanged: onDistricts,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BigMapPainter extends CustomPainter {
  _BigMapPainter(
    this.image,
    this.player,
    this.map,
    this.influence,
    this.l,
    this.seat,
    this.heading,
    this.marks,
    this.picked,
    this.area,
  );

  final (Vec2, double)? area;

  final ui.Image image;
  final Offset player;
  final MapAssets map;
  final List<double> influence;
  final AppLocalizations l;
  final Offset? seat;
  final double heading;
  final List<MapMark> marks;
  final Site? picked;

  void _label(Canvas canvas, Offset at, String text) {
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Palette.text,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          shadows: [Shadow(blurRadius: 3, color: Color(0xFF000000))],
        ),
      ),
    )..layout();
    tp.paint(canvas, at + Offset(-tp.width / 2, 12));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    if (influence.isNotEmpty) paintDistricts(canvas, map, influence, l, 1);
    paintRail(canvas, map, 1.5);
    for (final s in map.world.sites) {
      paintDoor(canvas, overviewPoint(map, s.pos), overviewPoint(map, s.door), s.role, 3);
    }
    for (final s in map.world.sites) {
      SiteStyle.paintBadge(canvas, overviewPoint(map, s.pos), 7, s.role);
    }
    final s = seat;
    if (s != null) {
      canvas
        ..drawCircle(s, 10, Paint()..color = const Color(0xCC000000))
        ..drawCircle(s, 8, Paint()..color = Palette.gang);
      _label(canvas, s, l.mapGangSeat(l.gangName));
    }
    if (area case (final c, final r)?) {
      MapMarks.paintArea(canvas, overviewPoint(map, c), r / map.world.overviewMetresPerPixel);
    }
    MapMarks.paint(canvas, marks, (p) => overviewPoint(map, p), scale: 0.8);
    final pick = picked;
    if (pick != null) _label(canvas, overviewPoint(map, pick.pos), siteName(l, pick));
    MapMarks.paintSelf(canvas, player, heading, size: 9);
  }

  @override
  bool shouldRepaint(_BigMapPainter old) =>
      old.player != player || old.influence != influence || old.picked != picked || old.marks != marks;
}
