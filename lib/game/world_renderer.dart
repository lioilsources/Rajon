import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/combat/weapons.dart';
import '../core/knock.dart';
import '../core/look/recipe.dart';
import '../core/look/wardrobe.dart';
import 'figure/figure_look.dart';
import 'gang_style.dart';
import 'portraits.dart';
import 'figure/figure_moves.dart';
import 'figure/figure_painter.dart';
import 'figure_animator.dart';
import '../core/map/tile_data.dart';
import '../core/map/world_data.dart';
import '../core/modes/spy.dart';
import '../core/sim.dart';
import '../core/traffic/road_net.dart';
import '../core/vec2.dart';
import 'combat_painter.dart';
import 'map_style.dart';
import 'palette.dart';
import 'scene_light.dart';
import 'weather_painter.dart';
import 'input_scheme.dart';
import 'site_style.dart';
import 'street_labels.dart';
import 'tile_cache.dart';
import 'vehicle_painter.dart';
import 'view_projection.dart';

/// Draws the world from above with central projection (plan §6).
///
/// Order: ground pictures → people on the ground → buildings and tree crowns
/// from the farthest to the nearest. Reads the simulation, never changes it.
class WorldRenderer {
  WorldRenderer(this.tiles);

  final TileCache tiles;

  final Paint _fill = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Path _path = Path();
  final Path _lit = Path();
  final Path _dark = Path();
  final List<_Obj> _objs = [];
  final Expando<Float32List> _ridges = Expando();

  final VehiclePainter _vehicles = VehiclePainter();

  /// Time-of-day colour; read by the game for the HUD too.
  final SceneLight light = SceneLight();

  /// Season and snow of the frame, and the rain and snow over it (M8).
  SeasonLook look = SeasonLook.summer;
  final WeatherPainter weatherPainter = WeatherPainter();
  final Paint _glow = Paint()..blendMode = BlendMode.plus;
  static final ui.Gradient _pool = ui.Gradient.radial(
    Offset.zero,
    1,
    const [Color(0x99F0C36A), Color(0x40F0C36A), Color(0x00F0C36A)],
    const [0, 0.5, 1],
  );
  final CombatPainter _combat = CombatPainter();

  /// Index of this device's player (set by the game).
  int me = 0;

  /// Where the player's aim is locked, drawn as a crosshair (set by the game).
  Vec2? aimMark;

  /// The running job's marker; off screen it shows as an arrow at the edge.
  Vec2? jobTarget;

  /// With Info on: the name to write under a place's sign (set by the UI, which has l10n).
  String Function(Site site)? siteLabel;

  /// The word on a "Wanted" poster (plan Z3), from l10n.
  String posterText = 'WANTED';

  /// Posters drawn in the last frame (tests).
  int drawnPosters = 0;

  /// Street names to draw on the roads (while driving), set by the game.
  List<StreetLabel> streetLabels = const [];

  /// The nearest pump while the tank runs low (plan Z1).
  Vec2? fuelTarget;
  final Map<(String, bool), TextPainter> _streetText = {};
  final Map<Site, TextPainter> _labels = {};
  final List<(double, int)> _nearVehicles = [];
  final List<PropData> _lamps = [];

  int drawnBuildings = 0;
  int drawnVehicles = 0;
  int drawnLamps = 0;

  /// Lamps mirrored in the wet road in the last frame (M8).
  int drawnReflections = 0;

  /// Projection for a view [viewWidth] metres wide; the camera rises with it.
  static ViewProjection projection(Size size, double camX, double camY, double viewWidth) => ViewProjection(
    cx: camX,
    cy: camY,
    scale: size.width / viewWidth,
    anchorX: size.width / 2,
    anchorY: size.height * Balance.playerScreenY,
    height: Balance.cameraHeightOnFoot * viewWidth / Balance.viewWidthOnFoot,
  );

  /// Cap on drawn building height as a fraction of the camera height (player setting).
  double heightFactor = Balance.maxDrawHeightFactor;

  void render(
    Canvas canvas,
    Size size,
    Sim sim,
    double camX,
    double camY, {
    double viewWidth = Balance.viewWidthOnFoot,
  }) {
    final v = projection(size, camX, camY, viewWidth);
    final scale = v.scale;
    final (x0, y0) = v.groundAt(0, 0);
    final (x1, y1) = v.groundAt(size.width, size.height);
    final weather = sim.weatherOn ? sim.weather : null;
    look = SeasonLook.of(sim.season, weather?.snow ?? 0);
    tiles.look = look;
    tiles.ensure(x0, y0, x1, y1);
    light.update(sim.darkness, sim.hour, overcast: weather?.overcast ?? 0, wet: weather?.wet ?? 0);
    final tint = light.filter;
    // The ground and what moves on it take the time-of-day colour in one layer.
    if (tint != null) canvas.saveLayer(Offset.zero & size, Paint()..colorFilter = tint);

    canvas.drawRect(Offset.zero & size, _fill..color = MapStyle.ground);
    final w = tiles.assets.world;
    final ts = w.tileSize.toDouble();
    final ix0 = ((x0 - w.minX) / ts).floor(), ix1 = ((x1 - w.minX) / ts).floor();
    final iy0 = ((y0 - w.minY) / ts).floor(), iy1 = ((y1 - w.minY) / ts).floor();

    canvas
      ..save()
      ..translate(v.anchorX, v.anchorY)
      ..scale(scale)
      ..translate(-camX, -camY);
    for (var iy = iy0; iy <= iy1; iy++) {
      for (var ix = ix0; ix <= ix1; ix++) {
        final t = tiles.at(ix, iy);
        if (t == null) continue;
        canvas
          ..save()
          ..translate(t.data.originX, t.data.originY)
          ..drawPicture(t.ground)
          ..restore();
      }
    }
    canvas.restore();

    if (sim.spy case final spy?) {
      canvas.drawCircle(
        Offset(v.sx(spy.centre.x, 0), v.sy(spy.centre.y, 0)),
        spy.radius * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.4 * scale
          ..color = Palette.warm.withValues(alpha: 0.6),
      );
    }
    _combat.ground(canvas, v, sim, x0, y0, x1, y1);
    // Posters stand on the pavement: cars and people pass in front of them.
    _drawPosters(canvas, v, sim, x0, y0, x1, y1);
    _drawTags(canvas, v, sim, x0, y0, x1, y1);

    // Vehicles, far to near, then people who are not inside one.
    _nearVehicles.clear();
    for (var i = 0; i < sim.vehicles.length; i++) {
      final c = sim.vehicles[i];
      final r = c.spec.length;
      if (c.pos.x + r < x0 || c.pos.x - r > x1 || c.pos.y + r < y0 || c.pos.y - r > y1) continue;
      final dx = c.pos.x - camX, dy = c.pos.y - camY;
      _nearVehicles.add((dx * dx + dy * dy, i));
    }
    _nearVehicles.sort((a, b) => b.$1.compareTo(a.$1));
    _time = sim.time;
    _anim.begin(sim.time);
    _wardrobe = sim.wardrobe;
    drawnFigures = 0;
    _vehicles
      ..time = sim.time
      ..siren = sim.law.wanted > 0;
    for (final (_, i) in _nearVehicles) {
      _vehicles.paint(canvas, v, sim.vehicles[i]);
    }
    drawnVehicles = _nearVehicles.length;
    for (final w in sim.pedestrians.walkers) {
      if (w.dead) continue;
      if (w.pos.x < x0 - 1 || w.pos.x > x1 + 1 || w.pos.y < y0 - 1 || w.pos.y > y1 + 1) continue;
      final s = _anim.state(FigureAnimator.walkerKey(w.id), w.pos, FigureAnimator.knocked(w));
      _drawPerson(canvas, v, w.pos, w.heading, 0, s, _look(FigureAnimator.walkerKey(w.id), w.id), scale: 0.85, body: w);
    }
    if (sim.spy case final spy?) _drawSpies(canvas, v, sim, spy);
    _combat.actors(sim, x0, y0, x1, y1, (a, colour, held) {
      final key = FigureAnimator.actorKey(a.id);
      final move =
          FigureAnimator.knocked(a) ??
          FigureAnimator.blow(a.strike, a.strikeAge) ??
          (held != null && a.cool > 0 ? FigureMove.aim : null);
      _drawPerson(
        canvas,
        v,
        a.pos,
        a.heading,
        0,
        _anim.state(key, a.pos, move),
        _actorLook(key, a, colour),
        scale: 0.95,
        held: FigureAnimator.held(held),
        body: a,
      );
    });
    if (tint != null) canvas.restore();
    _drawLights(canvas, v, sim, x0, y0, x1, y1);
    _drawSignals(canvas, v, sim, x0, y0, x1, y1);
    _drawGates(canvas, v, sim, x0, y0, x1, y1);
    _drawSiteDoors(canvas, v, x0, y0, x1, y1);
    _drawHorns(canvas, v, sim, x0, y0, x1, y1);
    for (final p in sim.players) {
      final inside = p.vehicleId != null && p.atHelm;
      if (inside || p.roof != null || sim.spy != null) continue;
      final z = p.vehicleId != null ? 1.4 : (p.jumping ? 0.8 * math.sin(math.pi * p.jumpLeft / Balance.jumpTime) : 0.0);
      if (p.rolling) _drawDust(canvas, v, p);
      _drawPlayer(canvas, v, sim, p, z);
    }

    // Buildings and crowns from tiles around the view (a building is stored in
    // the tile of its centroid, so look one tile further).
    _objs.clear();
    for (var iy = iy0 - 1; iy <= iy1 + 1; iy++) {
      for (var ix = ix0 - 1; ix <= ix1 + 1; ix++) {
        final t = tiles.at(ix, iy);
        if (t == null) continue;
        for (final b in t.data.buildings) {
          if (b.maxX < x0 || b.minX > x1 || b.maxY < y0 || b.minY > y1) continue;
          final dx = camX < b.minX ? b.minX - camX : (camX > b.maxX ? camX - b.maxX : 0.0);
          final dy = camY < b.minY ? b.minY - camY : (camY > b.maxY ? camY - b.maxY : 0.0);
          _objs.add(_Obj(dx * dx + dy * dy, b, null));
        }
        for (final p in t.data.props) {
          if (p.kind != PropKind.tree) continue;
          final r = p.a / 10;
          if (p.x + r < x0 || p.x - r > x1 || p.y + r < y0 || p.y - r > y1) continue;
          final d = math.max(0.0, math.sqrt((p.x - camX) * (p.x - camX) + (p.y - camY) * (p.y - camY)) - r);
          _objs.add(_Obj(d * d, null, p));
        }
      }
    }
    _objs.sort((a, b) => b.dist.compareTo(a.dist));
    drawnBuildings = 0;
    for (final o in _objs) {
      if (o.building != null) {
        _drawBuilding(canvas, v, o.building!);
        drawnBuildings++;
      } else {
        _drawTree(canvas, v, o.tree!);
      }
    }
    _drawStairs(canvas, v, x0, y0, x1, y1);
    // A player on a roof stands on top of it.
    for (final p in sim.players) {
      final i = p.roof;
      if (i == null) continue;
      _drawPlayer(canvas, v, sim, p, _roofZ(v, w.roofs[i]));
    }
    _combat.air(canvas, v, sim, x0, y0, x1, y1);
    _drawSiteSigns(canvas, v, x0, y0, x1, y1);
    _drawStreetLabels(canvas, v);
    if (weather != null) {
      weatherPainter.paint(canvas, size, weather, sim.time);
    } else {
      weatherPainter.drops = weatherPainter.flakes = 0;
    }
    _drawDoorArrows(canvas, size, v, Vec2(camX, camY));
    _drawJobTarget(canvas, size, v, sim.time);
    _drawFuelTarget(canvas, size, v, sim.time);
    final lock = aimMark;
    if (lock != null) {
      final c = Offset(v.sx(lock.x, 0), v.sy(lock.y, 0));
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.accent;
      canvas
        ..drawCircle(c, 0.9 * v.scale, paint)
        ..drawLine(c.translate(-1.3 * v.scale, 0), c.translate(-0.5 * v.scale, 0), paint)
        ..drawLine(c.translate(1.3 * v.scale, 0), c.translate(0.5 * v.scale, 0), paint);
    }
  }

  /// The players in "Na špiona" (plan Z6c): drawn among the walkers and just like them. Only
  /// what they do gives them away, a gun in hand, or the ring everybody sees after a mistake.
  void _drawSpies(Canvas canvas, ViewProjection v, Sim sim, Spy spy) {
    for (final (i, p) in sim.players.indexed) {
      final shown = spy.shown(i);
      if (shown || i == me) {
        canvas.drawCircle(
          Offset(v.sx(p.pos.x, 0), v.sy(p.pos.y, 0)),
          (shown ? 1.0 + 0.15 * math.sin(sim.time * 6) : 0.7) * v.scale,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (shown ? 0.22 : 0.08) * v.scale
            ..color = shown ? Palette.accent : Palette.text.withValues(alpha: 0.7),
        );
      }
      final look = spy.agents[i].look;
      final key = FigureAnimator.walkerKey(look);
      final guise = p.guise;
      if (guise == null && p.rolling) _drawDust(canvas, v, p);
      _drawPerson(
        canvas,
        v,
        p.pos,
        p.heading,
        guise == null && p.jumping ? 0.8 * math.sin(math.pi * p.jumpLeft / Balance.jumpTime) : 0,
        _anim.state(key, p.pos, guise != null ? FigureAnimator.knocked(guise) : _moveOf(p)),
        _look(key, look),
        scale: 0.85,
        held: FigureAnimator.held(guise == null ? p.weapon : null),
        body: guise ?? p,
      );
    }
  }

  /// What a player on foot does now, or null for walking.
  FigureMove? _moveOf(PlayerState p) {
    if (p.jumping) return FigureMove.jump;
    if (p.rolling) return FigureMove.roll;
    final move = FigureAnimator.knocked(p) ?? FigureAnimator.blow(p.strike, p.strikeAge);
    if (move != null || p.weapon == WeaponKind.fists || p.fireCool <= 0) return move;
    final since = 1 / Balance.weapons[p.weapon]!.rate - p.fireCool;
    return since < recoilTime ? FigureMove.recoil : FigureMove.aim;
  }

  /// The player's figure: a jump, a roll, being knocked about, a blow, firing, or walking.
  void _drawPlayer(Canvas canvas, ViewProjection v, Sim sim, PlayerState p, double z) {
    final i = sim.players.indexOf(p);
    final weapon = p.vehicleId == null ? p.weapon : null;
    final move = p.vehicleId != null ? FigureMove.stand : _moveOf(p);
    final key = FigureAnimator.playerKey(i < 0 ? 0 : i);
    // Two players (plan Z6a): each stands on a ring of their own colour.
    if (sim.players.length > 1 && p.vehicleId == null && i >= 0) {
      canvas.drawCircle(
        Offset(v.sx(p.pos.x, z), v.sy(p.pos.y, z)),
        0.75 * v.scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.14 * v.scale
          ..color = playerRing[i % playerRing.length],
      );
    }
    _drawPerson(
      canvas,
      v,
      p.pos,
      p.heading,
      z,
      _anim.state(key, p.pos, move),
      playerLook(i < 0 ? 0 : i),
      held: FigureAnimator.held(weapon),
      body: p,
    );
  }

  /// The ring colour under each player when more play (plans Z6a, Z6b).
  static const List<Color> playerRing = [
    Color(0xFFE85C2B),
    Color(0xFF3FB6E8),
    Color(0xFF8BC34A),
    Color(0xFFF2C14E),
    Color(0xFFB36AE2),
    Color(0xFFF06292),
    Color(0xFF4DB6AC),
    Color(0xFFECEFF1),
  ];

  /// Player [i] as dressed in the wardrobe (plan Z4).
  FigureLook playerLook(int i) {
    final r = _wardrobe.player(i);
    return _recipeLooks[r] ??= FigureLook.fromAttrs(r.full);
  }

  /// A crew member in their own look and the gang's colours.
  FigureLook _crewLook(Actor a) {
    final r = _wardrobe.crewMember(a.name);
    return _crewLooks[(r, _wardrobe.gang)] ??= GangLook.crew(r, _wardrobe.gang);
  }

  Wardrobe _wardrobe = Wardrobe();
  final Map<Recipe, FigureLook> _recipeLooks = {};
  final Map<(Recipe, GangStyle), FigureLook> _crewLooks = {};

  final FigureAnimator _anim = FigureAnimator();
  final Map<int, FigureLook> _looks = {};

  /// Figures drawn in the last frame (the soak test reads it).
  int drawnFigures = 0;

  FigureLook _look(int key, int id) => _looks[key] ??= FigureLook.forId(id);

  /// A hostile, crew member, officer or passenger: a look of its own in its side's colours.
  FigureLook _actorLook(int key, Actor a, Color colour) => a.kind == ActorKind.crew
      ? _crewLook(a)
      : _looks[a.kind == ActorKind.hostile && _wardrobe.gang.colourA == GangLook.rivalClash
            ? ~key
            : key] ??= switch (a.kind) {
          ActorKind.cop => FigureLook.forId(
            a.id,
          ).copyWith(top: Top.jacket, topColour: colour, hat: Hat.cap, hatColour: const Color(0xFF1B2A5C)),
          ActorKind.hostile => GangLook.rival(a.id, _wardrobe.gang),
          _ => FigureLook.forId(a.id).copyWith(topColour: colour),
        };

  void _drawPerson(
    Canvas canvas,
    ViewProjection v,
    Vec2 pos,
    double heading,
    double z,
    FigureState state,
    FigureLook look, {
    double scale = 1,
    Held held = Held.none,
    Knock? body,
  }) {
    final r = Balance.personRadius * Balance.spriteScale * scale * v.scale * v.k(z);
    final c = Offset(v.sx(pos.x, z), v.sy(pos.y, z));
    paintFigure(canvas, c, r, heading, poseFor(state, state.since), look, held: held);
    drawnFigures++;
    if (body != null && body.stunned && !body.down) _drawDazed(canvas, c, r);
  }

  /// The simulation's time this frame (dazed stars).
  double _time = 0;

  /// Little stars circling over a stunned head.
  void _drawDazed(Canvas canvas, Offset c, double r) {
    final t = _time * 6;
    for (var k = 0; k < 3; k++) {
      final a = t + k * 2 * math.pi / 3;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * r * 0.9, c.dy - r * 1.1 + math.sin(a) * r * 0.35),
        r * 0.16,
        _fill..color = Palette.warm,
      );
    }
  }

  /// Dust kicked up behind a rolling player.
  void _drawDust(Canvas canvas, ViewProjection v, PlayerState p) {
    final done = 1 - p.rollLeft / Balance.rollTime;
    for (var k = 1; k <= 3; k++) {
      final q = p.pos - p.rollDir * (k * 0.7);
      canvas.drawCircle(
        Offset(v.sx(q.x, 0), v.sy(q.y, 0)),
        v.scale * (0.25 + 0.12 * k) * (0.6 + done),
        _fill..color = Color.fromRGBO(190, 175, 150, (0.35 - 0.08 * k) * (1 - done * 0.5)),
      );
    }
  }

  /// Drawn roof height: the same cap as the buildings.
  double _roofZ(ViewProjection v, Roof r) => math.min(r.height, v.height * heightFactor);

  /// Stairs up the wall of every climbable roof in view.
  void _drawStairs(Canvas canvas, ViewProjection v, double x0, double y0, double x1, double y1) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final r in tiles.assets.world.roofs) {
      final f = r.foot;
      if (f.x < x0 - 20 || f.x > x1 + 20 || f.y < y0 - 20 || f.y > y1 + 20) continue;
      final h = _roofZ(v, r);
      final d = r.top - r.foot;
      final side = Vec2(-d.y, d.x) * (0.7 / d.length);
      const steps = 8;
      paint
        ..strokeWidth = 0.12 * v.scale
        ..color = MapStyle.stairs;
      for (final s in [-1.0, 1.0]) {
        final a = f + side * s, b = r.top + side * s;
        canvas.drawLine(Offset(v.sx(a.x, 0), v.sy(a.y, 0)), Offset(v.sx(b.x, h), v.sy(b.y, h)), paint);
      }
      paint.strokeWidth = 0.08 * v.scale;
      for (var k = 1; k < steps; k++) {
        final t = k / steps;
        final c = f + d * t;
        final z = h * t;
        final a = c + side, b = c - side;
        canvas.drawLine(Offset(v.sx(a.x, z), v.sy(a.y, z)), Offset(v.sx(b.x, z), v.sy(b.y, z)), paint);
      }
    }
  }

  void _drawJobTarget(Canvas canvas, Size size, ViewProjection v, double time) {
    final t = jobTarget;
    if (t == null) return;
    final c = Offset(v.sx(t.x, 0), v.sy(t.y, 0));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Palette.warm;
    const margin = 28.0;
    final inside = c.dx > margin && c.dy > margin && c.dx < size.width - margin && c.dy < size.height - margin;
    if (inside) {
      final r = (2.5 + 0.6 * math.sin(time * 4)) * v.scale;
      canvas
        ..drawCircle(c, r, paint)
        ..drawCircle(c, r * 0.45, _fill..color = Palette.warm.withValues(alpha: 0.5));
      return;
    }
    _edgeArrow(canvas, size, v, c, margin, 14, Palette.warm);
  }

  /// A blinking arrow to the nearest pump, or a ring on it when in view.
  void _drawFuelTarget(Canvas canvas, Size size, ViewProjection v, double time) {
    final t = fuelTarget;
    if (t == null || math.sin(time * 6) < -0.3) return;
    final c = Offset(v.sx(t.x, 0), v.sy(t.y, 0));
    const margin = 28.0;
    final inside = c.dx > margin && c.dy > margin && c.dx < size.width - margin && c.dy < size.height - margin;
    if (inside) {
      canvas.drawCircle(
        c,
        2.2 * v.scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = MapStyle.fuel,
      );
      return;
    }
    _edgeArrow(canvas, size, v, c, margin, 12, MapStyle.fuel);
  }

  /// An arrow at the screen edge from the view anchor towards [c]; returns its tip.
  Offset _edgeArrow(Canvas canvas, Size size, ViewProjection v, Offset c, double margin, double len, Color colour) {
    final centre = Offset(v.anchorX, v.anchorY);
    final d = c - centre;
    final k = math.min(
      (d.dx.abs() < 1e-6 ? double.infinity : ((size.width / 2 - margin) / d.dx.abs())),
      (d.dy.abs() < 1e-6 ? double.infinity : ((size.height / 2 - margin) / d.dy.abs())),
    );
    final tip = Offset(size.width / 2, size.height / 2) + d * k;
    final a = math.atan2(d.dy, d.dx);
    final path = Path()
      ..moveTo(tip.dx + math.cos(a) * len, tip.dy + math.sin(a) * len)
      ..lineTo(tip.dx + math.cos(a + 2.5) * len, tip.dy + math.sin(a + 2.5) * len)
      ..lineTo(tip.dx + math.cos(a - 2.5) * len, tip.dy + math.sin(a - 2.5) * len)
      ..close();
    canvas
      ..drawPath(path, _fill..color = const Color(0xCC000000))
      ..drawPath(path.shift(Offset(-math.cos(a), -math.sin(a)) * 1.5), _fill..color = colour);
    return tip;
  }

  /// Arrows to place doors that are off screen while the place's sign is in view or near
  /// (the door may sit around a corner or in a courtyard).
  void _drawDoorArrows(Canvas canvas, Size size, ViewProjection v, Vec2 at) {
    const margin = 22.0;
    for (final s in tiles.assets.world.sites) {
      final c = Offset(v.sx(s.door.x, 0), v.sy(s.door.y, 0));
      final inside = c.dx > 0 && c.dy > 0 && c.dx < size.width && c.dy < size.height;
      if (inside || (s.pos - at).length > Balance.doorArrowReach) continue;
      final tip = _edgeArrow(canvas, size, v, c, margin, 11, SiteStyle.colour(s.role));
      final back = tip - (c - tip) / (c - tip).distance * 14;
      SiteStyle.paintBadge(canvas, back, 7, s.role);
    }
  }

  /// A coloured pad on the road where a place's panel opens.
  void _drawSiteDoors(Canvas canvas, ViewProjection v, double x0, double y0, double x1, double y1) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.25 * v.scale;
    for (final s in tiles.assets.world.sites) {
      final d = s.door;
      if (d.x < x0 - 8 || d.x > x1 + 8 || d.y < y0 - 8 || d.y > y1 + 8) continue;
      final c = Offset(v.sx(d.x, 0), v.sy(d.y, 0));
      final colour = SiteStyle.colour(s.role);
      canvas
        ..drawCircle(c, Balance.siteDoorRadius * v.scale, _fill..color = colour.withValues(alpha: 0.14))
        ..drawCircle(c, Balance.siteDoorRadius * v.scale, paint..color = colour.withValues(alpha: 0.8));
    }
  }

  /// "Wanted" posters by the places of each district the player is wanted in (plan Z3);
  /// a silhouette until the wardrobe gives the player a portrait (Z4).
  void _drawPosters(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    drawnPosters = 0;
    final posters = sim.law.posters;
    if (posters.isEmpty) return;
    final map = tiles.assets.world.districts;
    final face = sim.wardrobe.face(0);
    for (final s in tiles.assets.world.sites) {
      // Beside the door, clear of its ring and its sign.
      final out = s.door - s.pos;
      final n = out.length > 0.1 ? out * (1 / out.length) : const Vec2(0, 1);
      final p = s.door + Vec2(-n.y, n.x) * 6.5;
      if (p.x < x0 - 4 || p.x > x1 + 4 || p.y < y0 - 4 || p.y > y1 + 4) continue;
      if (!posters.contains(map.at(s.pos.x, s.pos.y))) continue;
      drawnPosters++;
      final c = Offset(v.sx(p.x, 1.6), v.sy(p.y, 1.6));
      final u = v.scale * 0.7;
      final paper = Rect.fromCenter(center: c, width: 2.4 * u, height: 3.2 * u);
      canvas
        ..drawRect(paper.shift(Offset(0.15 * u, 0.2 * u)), _fill..color = const Color(0x66000000))
        ..drawRect(paper, _fill..color = const Color(0xFFEFE6CF))
        ..drawRect(Rect.fromLTWH(paper.left, paper.top, paper.width, 0.7 * u), _fill..color = const Color(0xFFB8322B));
      // The player's portrait (plan Z4 §5.3), or the silhouette: head and shoulders.
      final img = face.isEmpty ? null : Portraits.image(face);
      if (img != null) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromCenter(center: c + Offset(0, 0.5 * u), width: 2.0 * u, height: 2.0 * u),
          _fill..color = const Color(0xFFFFFFFF),
        );
      } else {
        canvas
          ..drawCircle(c + Offset(0, 0.05 * u), 0.45 * u, _fill..color = const Color(0xFF2A2522))
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: c + Offset(0, 1.05 * u), width: 1.5 * u, height: 0.9 * u),
              Radius.circular(0.4 * u),
            ),
            _fill,
          );
      }
      if (u > 5) {
        final tp = _posterText.putIfAbsent(
          posterText,
          () => TextPainter(
            text: TextSpan(
              text: posterText,
              style: const TextStyle(color: Color(0xFFFFF4E0), fontSize: 9, fontWeight: FontWeight.w900),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
        );
        canvas
          ..save()
          ..translate(c.dx, paper.top + 0.35 * u)
          ..scale(math.min(1, paper.width * 0.9 / tp.width))
          ..translate(-tp.width / 2, -tp.height / 2);
        tp.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
  }

  final Map<String, TextPainter> _posterText = {};

  /// Tags sprayed by the places (plan Z4 §5.3): the player's emblem in their districts,
  /// the rival's hand elsewhere, and the gang's flag at the base.
  void _drawTags(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    drawnTags = 0;
    final sites = tiles.assets.world.sites;
    final map = tiles.assets.world.districts;
    final gang = sim.wardrobe.gang;
    final baseSite = sim.base.site;
    for (var i = 0; i < sites.length; i++) {
      final s = sites[i];
      final base = i == baseSite;
      // Every other place gets a tag; the base always flies the flag.
      if (!base && (s.pos.x * 7.3 + s.pos.y * 3.1).floor().isOdd) continue;
      final out = s.door - s.pos;
      final n = out.length > 0.1 ? out * (1 / out.length) : const Vec2(0, 1);
      // The other side of the door from the poster.
      final p = s.door + Vec2(n.y, -n.x) * 5.5;
      if (p.x < x0 - 4 || p.x > x1 + 4 || p.y < y0 - 4 || p.y > y1 + 4) continue;
      final u = v.scale;
      if (base) {
        _drawFlag(canvas, v, p, gang, sim.time);
        drawnTags++;
        continue;
      }
      final d = map.at(s.pos.x, s.pos.y);
      if (d < 0) continue;
      final c = Offset(v.sx(p.x, 1.2), v.sy(p.y, 1.2));
      final r = 0.8 * u;
      if (sim.influence.owned(d)) {
        canvas.drawCircle(c, r * 1.05, _fill..color = GangLook.colour(gang.colourB).withValues(alpha: 0.7));
        GangLook.paintEmblem(canvas, c, r * 0.8, gang.emblem, GangLook.colour(gang.colourA).withValues(alpha: 0.9));
      } else {
        GangLook.paintHand(canvas, c, r, GangLook.rivalColour(gang).withValues(alpha: 0.85));
      }
      // Paint running down from the tag.
      final drip = Paint()
        ..color = (sim.influence.owned(d) ? GangLook.colour(gang.colourA) : GangLook.rivalColour(gang)).withValues(
          alpha: 0.6,
        )
        ..strokeWidth = 0.08 * u
        ..strokeCap = StrokeCap.round;
      for (final (dx, len) in const [(-0.35, 0.5), (0.2, 0.8)]) {
        canvas.drawLine(c + Offset(dx * u, 0.7 * u), c + Offset(dx * u, (0.7 + len) * u), drip);
      }
      drawnTags++;
    }
  }

  /// The gang's flag on a pole: its two colours and its emblem, waving.
  void _drawFlag(Canvas canvas, ViewProjection v, Vec2 at, GangStyle gang, double time) {
    final u = v.scale;
    final foot = Offset(v.sx(at.x, 0), v.sy(at.y, 0));
    final top = Offset(v.sx(at.x, 4.5), v.sy(at.y, 4.5));
    canvas.drawLine(
      foot,
      top,
      Paint()
        ..color = const Color(0xFF8C8C8C)
        ..strokeWidth = 0.15 * u,
    );
    final w = 2.4 * u, h = 1.5 * u;
    final wave = math.sin(time * 3) * 0.12 * u;
    final cloth = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(top.dx + w / 2, top.dy - wave, top.dx + w, top.dy + wave)
      ..lineTo(top.dx + w, top.dy + h + wave)
      ..quadraticBezierTo(top.dx + w / 2, top.dy + h - wave, top.dx, top.dy + h)
      ..close();
    canvas
      ..drawPath(cloth, _fill..color = GangLook.colour(gang.colourA))
      ..drawRect(Rect.fromLTWH(top.dx, top.dy + h * 0.78, w, h * 0.22), _fill..color = GangLook.colour(gang.colourB));
    GangLook.paintEmblem(
      canvas,
      Offset(top.dx + w / 2, top.dy + h * 0.42),
      h * 0.3,
      gang.emblem,
      GangLook.colour(gang.colourB),
    );
  }

  /// Tags and flags drawn in the last frame (the tag test reads it).
  int drawnTags = 0;

  /// Street names lying on the roads: the current street bright, side streets dimmer.
  void _drawStreetLabels(Canvas canvas, ViewProjection v) {
    for (final s in streetLabels) {
      final tp = _streetText.putIfAbsent(
        (s.name, s.current),
        () => TextPainter(
          text: TextSpan(
            text: s.name,
            style: TextStyle(
              color: s.current ? Palette.text : Palette.text.withValues(alpha: 0.85),
              fontSize: s.current ? 15 : 12,
              fontWeight: s.current ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      final c = Offset(v.sx(s.pos.x, 0.3), v.sy(s.pos.y, 0.3));
      final r = Rect.fromCenter(center: Offset.zero, width: tp.width + 12, height: tp.height + 4);
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(s.angle)
        ..drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)),
          _fill..color = Palette.night.withValues(alpha: s.current ? 0.72 : 0.55),
        );
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  /// A sign with the role's icon above each place in view, over the roofs.
  void _drawSiteSigns(Canvas canvas, ViewProjection v, double x0, double y0, double x1, double y1) {
    const z = 6.0;
    for (final s in tiles.assets.world.sites) {
      for (final (p, big) in [(s.pos, true), (s.door, false)]) {
        if (p.x < x0 - 6 || p.x > x1 + 6 || p.y < y0 - 6 || p.y > y1 + 6) continue;
        final c = Offset(v.sx(p.x, big ? z : 0.2), v.sy(p.y, big ? z : 0.2));
        SiteStyle.paintBadge(canvas, c, (big ? 1.4 : 0.9) * v.scale * (big ? v.k(z) : 1), s.role);
        final label = siteLabel;
        if (big && label != null && Settings.info.value) {
          final tp = _labels.putIfAbsent(
            s,
            () => TextPainter(
              text: TextSpan(
                text: label(s),
                style: const TextStyle(
                  color: Palette.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(blurRadius: 3)],
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout(),
          );
          tp.paint(canvas, c + Offset(-tp.width / 2, 1.6 * v.scale * v.k(z)));
        }
      }
    }
  }

  /// Pools of light under the street lamps, headlight cones and the lamp heads (M7a.2).
  void _drawLights(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    final g = light.glow;
    drawnLamps = 0;
    drawnReflections = 0;
    if (g <= 0) return;
    final wet = sim.weatherOn ? sim.weather.wet : 0.0;
    final reach = Balance.lampReach;
    final w = tiles.assets.world;
    final ts = w.tileSize.toDouble();
    final ix0 = ((x0 - reach - w.minX) / ts).floor(), ix1 = ((x1 + reach - w.minX) / ts).floor();
    final iy0 = ((y0 - reach - w.minY) / ts).floor(), iy1 = ((y1 + reach - w.minY) / ts).floor();
    _glow
      ..shader = _pool
      ..color = Color.from(alpha: g, red: 1, green: 1, blue: 1);
    _lamps.clear();
    for (var iy = iy0; iy <= iy1; iy++) {
      for (var ix = ix0; ix <= ix1; ix++) {
        final t = tiles.at(ix, iy);
        if (t == null) continue;
        for (final p in t.data.props) {
          if (p.kind != PropKind.lamp) continue;
          if (p.x + reach < x0 || p.x - reach > x1 || p.y + reach < y0 || p.y - reach > y1) continue;
          _lamps.add(p);
          canvas
            ..save()
            ..translate(v.sx(p.x, 0), v.sy(p.y, 0))
            ..scale(reach * v.scale)
            ..drawCircle(Offset.zero, 1, _glow)
            ..restore();
        }
      }
    }
    _glow.shader = null;
    // Headlights of every car with someone at the wheel.
    final driven = <int>{for (final p in sim.players) ?p.vehicleId};
    final beam = Paint()..blendMode = BlendMode.plus;
    final spot = Paint()..color = Color.from(alpha: g, red: 1, green: 0.95, blue: 0.8);
    for (final c in sim.vehicles) {
      final train = sim.rail.trainOf(c.id);
      if (train != null && !identical(train.cars.first, c)) continue;
      if (c.wreck || (!driven.contains(c.id) && sim.traffic.carOf(c.id) == null && train == null)) continue;
      final far = c.spec.length / 2 + Balance.headlightReach;
      if (c.pos.x + far < x0 || c.pos.x - far > x1 || c.pos.y + far < y0 || c.pos.y - far > y1) continue;
      final half = c.spec.width / 2 * 0.8, front = c.spec.length / 2;
      final widen = half + Balance.headlightReach * Balance.headlightSpread;
      final a = c.local(front, -half), b = c.local(front, half);
      final fa = c.local(far, -widen), fb = c.local(far, widen);
      Offset o(Vec2 p) => Offset(v.sx(p.x, 0), v.sy(p.y, 0));
      _path
        ..reset()
        ..moveTo(o(a).dx, o(a).dy)
        ..lineTo(o(fa).dx, o(fa).dy)
        ..lineTo(o(fb).dx, o(fb).dy)
        ..lineTo(o(b).dx, o(b).dy)
        ..close();
      beam.shader = ui.Gradient.linear(o(c.local(front, 0)), o(c.local(far, 0)), [
        Color.from(alpha: 0.26 * g * (1 + 0.5 * wet), red: 1, green: 0.95, blue: 0.8),
        const Color(0x00FFF2CC),
      ]);
      canvas.drawPath(_path, beam);
      final z = c.spec.height * 0.5, r = 0.18 * v.scale;
      canvas
        ..drawCircle(Offset(v.sx(a.x, z), v.sy(a.y, z)), r, spot)
        ..drawCircle(Offset(v.sx(b.x, z), v.sy(b.y, z)), r, spot);
    }
    drawnLamps = _lamps.length;
    // Lamp heads above the pools.
    const h = Balance.lampHeight;
    if (wet > 0.05) _drawReflections(canvas, v, g * wet);
    final head = Paint()..color = Color.from(alpha: 0.6 + 0.4 * g, red: 1, green: 0.88, blue: 0.6);
    for (final p in _lamps) {
      canvas.drawCircle(Offset(v.sx(p.x, h), v.sy(p.y, h)), 0.28 * v.scale * v.k(h), head);
    }
  }

  /// Level crossings: two red lamps blinking by turns while the barriers are down (M7b).
  /// A wet road mirrors each lamp head: a streak from the foot of the post to
  /// where the head shows in the water, the head turned over the foot (M8).
  void _drawReflections(Canvas canvas, ViewProjection v, double strength) {
    const h = Balance.lampHeight;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final p in _lamps) {
      final foot = Offset(v.sx(p.x, 0), v.sy(p.y, 0));
      final head = Offset(v.sx(p.x, h), v.sy(p.y, h));
      // Straight under the camera the head hides the post: a short streak down the screen.
      var d = foot - head;
      if (d.distance < 4 * v.scale) d = Offset(0, 4 * v.scale);
      final mirror = foot + d;
      final len = d.distance;
      final w = 0.32 * v.scale;
      paint.shader = ui.Gradient.linear(foot, mirror + d * 0.4, [
        Color.from(alpha: 0.32 * strength, red: 0.98, green: 0.8, blue: 0.45),
        const Color(0x00F0C36A),
      ]);
      canvas
        ..save()
        ..translate(foot.dx, foot.dy)
        ..rotate(math.atan2(d.dy, d.dx))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-w, -w, len * 1.4 + w, w * 2), Radius.circular(w)), paint)
        ..restore();
      drawnReflections++;
    }
  }

  void _drawGates(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    final on = (sim.time * 2).floor().isEven;
    for (final g in sim.rail.gates) {
      if (!g.closed || g.pos.x < x0 - 10 || g.pos.x > x1 + 10 || g.pos.y < y0 - 10 || g.pos.y > y1 + 10) continue;
      for (final (dx, lit) in [(-0.5, on), (0.5, !on)]) {
        final c = Offset(v.sx(g.pos.x + dx, 2), v.sy(g.pos.y, 2));
        final r = 0.3 * v.scale * v.k(2);
        canvas
          ..drawCircle(c, r * 1.5, _fill..color = MapStyle.lampBox)
          ..drawCircle(c, r, _fill..color = lit ? MapStyle.lampRed : const Color(0xFF3A1A16));
      }
    }
  }

  /// A lamp at the stop line of every lane into a signalled junction in view.
  void _drawSignals(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    final net = sim.net;
    for (final j in net.junctions) {
      if (!j.signal || j.pos.x < x0 - 20 || j.pos.x > x1 + 20 || j.pos.y < y0 - 20 || j.pos.y > y1 + 20) continue;
      for (final li in j.incoming) {
        final lane = net.lanes[li];
        final d = lane.path.dirAt(lane.length);
        // At the kerb on the right of the stop line.
        final p = lane.path.at(lane.length) + Vec2(-d.y, d.x) * 1.6;
        final colour = switch (net.signalFor(li, sim.time)) {
          SignalState.green => MapStyle.lampGreen,
          SignalState.yellow => MapStyle.lampYellow,
          SignalState.red => MapStyle.lampRed,
        };
        final c = Offset(v.sx(p.x, 2.5), v.sy(p.y, 2.5));
        final r = 0.32 * v.scale * v.k(2.5);
        canvas
          ..drawCircle(c, r * 1.5, _fill..color = MapStyle.lampBox)
          ..drawCircle(c, r, _fill..color = colour);
      }
    }
  }

  /// Two arcs ahead of every honking car, blinking.
  void _drawHorns(Canvas canvas, ViewProjection v, Sim sim, double x0, double y0, double x1, double y1) {
    if ((sim.time * 4).floor().isOdd) return;
    for (final c in sim.traffic.cars) {
      if (!c.honking) continue;
      final car = c.vehicle;
      if (car.pos.x < x0 - 5 || car.pos.x > x1 + 5 || car.pos.y < y0 - 5 || car.pos.y > y1 + 5) continue;
      final front = car.local(car.spec.length / 2 + 0.4, 0);
      final z = car.spec.height;
      final centre = Offset(v.sx(front.x, z), v.sy(front.y, z));
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15 * v.scale
        ..color = MapStyle.honk;
      // Screen angle of the heading: 0 north, clockwise, so subtract a quarter turn.
      final a = car.heading - math.pi / 2;
      for (final r in [0.8, 1.5]) {
        final rr = r * v.scale * v.k(z);
        canvas.drawArc(Rect.fromCircle(center: centre, radius: rr), a - 0.6, 1.2, false, paint);
      }
    }
  }

  void _drawTree(Canvas canvas, ViewProjection v, PropData t) {
    final z = math.min(t.b.toDouble(), v.height * heightFactor);
    final k = v.k(z);
    final c = Offset(v.sx(t.x, z), v.sy(t.y, z));
    final r = t.a / 10 * v.scale * k;
    final (crown, lit) = look.tree(t.x, t.y);
    canvas.drawCircle(c, r, _fill..color = light.apply(crown));
    canvas.drawCircle(c.translate(-r * 0.2, -r * 0.2), r * 0.6, _fill..color = light.apply(lit));
  }

  void _drawBuilding(Canvas canvas, ViewProjection v, BuildingData b) {
    final z = math.min(b.height, v.height * heightFactor);
    final wallBase = MapStyle.wall(b);
    final hasWindows = b.kind != BuildingKind.garage && b.kind != BuildingKind.roof && z >= 5;
    if (b.kind != BuildingKind.roof) {
      // A dark line round the foot: where the house ends and the yard begins (plan Z1).
      _path.reset();
      for (final ring in b.rings) {
        final n = ring.length ~/ 2;
        _path.moveTo(v.sx(ring[0], 0), v.sy(ring[1], 0));
        for (var i = 1; i < n; i++) {
          _path.lineTo(v.sx(ring[i * 2], 0), v.sy(ring[i * 2 + 1], 0));
        }
        _path.close();
      }
      _stroke
        ..color = MapStyle.buildingFoot
        ..strokeWidth = math.max(1.5, v.scale * 0.35);
      canvas.drawPath(_path, _stroke);
      // Walls that face the camera; far ones first for concave footprints.
      final walls = <(double, Float32List, int)>[];
      for (final ring in b.rings) {
        final n = ring.length ~/ 2;
        for (var i = 0; i < n; i++) {
          final j = (i + 1) % n;
          final ax = ring[i * 2], ay = ring[i * 2 + 1], bx = ring[j * 2], by = ring[j * 2 + 1];
          if (!v.wallFacesCamera(ax, ay, bx, by)) continue;
          final mx = (ax + bx) / 2 - v.cx, my = (ay + by) / 2 - v.cy;
          walls.add((mx * mx + my * my, ring, i));
        }
      }
      walls.sort((a, b) => b.$1.compareTo(a.$1));
      for (final (_, ring, i) in walls) {
        final n = ring.length ~/ 2;
        final j = (i + 1) % n;
        final ax = ring[i * 2], ay = ring[i * 2 + 1], bx = ring[j * 2], by = ring[j * 2 + 1];
        _path
          ..reset()
          ..moveTo(v.sx(ax, 0), v.sy(ay, 0))
          ..lineTo(v.sx(bx, 0), v.sy(by, 0))
          ..lineTo(v.sx(bx, z), v.sy(by, z))
          ..lineTo(v.sx(ax, z), v.sy(ay, z))
          ..close();
        // Light from the south-west: shade walls by which way they face.
        final len = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
        final nx = (by - ay) / len, ny = -(bx - ax) / len;
        final light = 0.62 + 0.25 * (-nx * 0.6 + ny * 0.8);
        canvas.drawPath(_path, _fill..color = this.light.apply(_shade(wallBase, light)));
        if (hasWindows && len >= 2.5) _drawWindows(canvas, v, b, ax, ay, bx, by, len, z, i);
      }
    }
    final roofColour = light.apply(look.roof(MapStyle.roof(b)));
    _path.reset();
    for (final ring in b.rings) {
      final n = ring.length ~/ 2;
      _path.moveTo(v.sx(ring[0], z), v.sy(ring[1], z));
      for (var i = 1; i < n; i++) {
        _path.lineTo(v.sx(ring[i * 2], z), v.sy(ring[i * 2 + 1], z));
      }
      _path.close();
    }
    _path.fillType = PathFillType.evenOdd;
    canvas.drawPath(_path, _fill..color = roofColour);
    _stroke
      ..color = _shade(roofColour, 1.4)
      ..strokeWidth = math.max(1, v.scale * 0.18);
    canvas.drawPath(_path, _stroke);
    if (!b.has(BuildingKind.flagFlat) && (b.kind == BuildingKind.house || b.kind == BuildingKind.terrace)) {
      final r = _ridges[b] ??= _ridge(b);
      _stroke
        ..color = _shade(roofColour, 0.7)
        ..strokeWidth = math.max(1, v.scale * 0.18);
      canvas.drawLine(Offset(v.sx(r[0], z), v.sy(r[1], z)), Offset(v.sx(r[2], z), v.sy(r[3], z)), _stroke);
    }
  }

  void _drawWindows(
    Canvas canvas,
    ViewProjection v,
    BuildingData b,
    double ax,
    double ay,
    double bx,
    double by,
    double len,
    double z,
    int wall,
  ) {
    final floors = (z / 3).floor();
    final perFloor = (len / 3).floor();
    if (floors <= 0 || perFloor <= 0) return;
    final ux = (bx - ax) / len, uy = (by - ay) / len;
    final pad = (len - perFloor * 3) / 2;
    // No lights by day, every fifth window at dusk, every third at night.
    final d = light.darkness;
    final litEvery = d < 0.25 ? 0 : (d < 0.75 ? 5 : 3);
    _lit.reset();
    _dark.reset();
    for (var f = 0; f < floors; f++) {
      final z0 = f * 3 + 1.0, z1 = f * 3 + 2.2;
      if (z1 > z) break;
      for (var k = 0; k < perFloor; k++) {
        final t0 = pad + k * 3 + 0.9, t1 = t0 + 1.2;
        final p0x = ax + ux * t0, p0y = ay + uy * t0, p1x = ax + ux * t1, p1y = ay + uy * t1;
        final lit = litEvery > 0 && ((b.id * 31 + wall * 17 + f * 7 + k * 13) & 0xFFFF) % litEvery == 0;
        (lit ? _lit : _dark)
          ..moveTo(v.sx(p0x, z0), v.sy(p0y, z0))
          ..lineTo(v.sx(p1x, z0), v.sy(p1y, z0))
          ..lineTo(v.sx(p1x, z1), v.sy(p1y, z1))
          ..lineTo(v.sx(p0x, z1), v.sy(p0y, z1))
          ..close();
      }
    }
    canvas.drawPath(_dark, _fill..color = light.apply(MapStyle.windowDark));
    canvas.drawPath(_lit, _fill..color = MapStyle.window);
  }

  /// Ridge of a pitched roof: along the longest edge, through the middle.
  static Float32List _ridge(BuildingData b) {
    final ring = b.rings.first;
    final n = ring.length ~/ 2;
    var best = 0.0, ux = 1.0, uy = 0.0;
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final dx = ring[j * 2] - ring[i * 2], dy = ring[j * 2 + 1] - ring[i * 2 + 1];
      final l = dx * dx + dy * dy;
      if (l > best) {
        best = l;
        final s = math.sqrt(l);
        ux = dx / s;
        uy = dy / s;
      }
    }
    final cx = (b.minX + b.maxX) / 2, cy = (b.minY + b.maxY) / 2;
    var lo = double.infinity, hi = -double.infinity;
    for (var i = 0; i < n; i++) {
      final t = (ring[i * 2] - cx) * ux + (ring[i * 2 + 1] - cy) * uy;
      lo = math.min(lo, t);
      hi = math.max(hi, t);
    }
    final mid = (lo + hi) / 2, half = (hi - lo) / 2 * 0.7;
    return Float32List.fromList([
      cx + ux * (mid - half),
      cy + uy * (mid - half),
      cx + ux * (mid + half),
      cy + uy * (mid + half),
    ]);
  }

  static Color _shade(Color c, double f) =>
      Color.from(alpha: c.a, red: (c.r * f).clamp(0, 1), green: (c.g * f).clamp(0, 1), blue: (c.b * f).clamp(0, 1));
}

class _Obj {
  _Obj(this.dist, this.building, this.tree);

  final double dist;
  final BuildingData? building;
  final PropData? tree;
}
