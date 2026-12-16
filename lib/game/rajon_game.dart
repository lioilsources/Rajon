import 'dart:async';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/fixed_step.dart';
import '../core/intent.dart';
import '../core/map/collision_map.dart';
import '../core/places/jobs.dart';
import '../core/places/shops.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import 'camera_rig.dart';
import 'feedback.dart';
import 'feedback_out.dart';
import 'debug_stats.dart';
import 'input_scheme.dart';
import 'keyboard_input.dart';
import 'map_assets.dart';
import 'palette.dart';
import 'tile_cache.dart';
import 'touch_input.dart';
import 'world_renderer.dart';

/// Flame shell around the pure [Sim]: turns input into intents, runs fixed
/// steps and draws. It reads the simulation and never changes it directly.
class RajonGame extends FlameGame with KeyboardEvents {
  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(_out.load());
  }

  @override
  void pauseEngine() {
    _out.stop();
    super.pauseEngine();
  }

  RajonGame({required this.map, Sim? sim, DebugStats? stats, TouchInput? touch})
    : sim = sim ?? Sim(collision: map.collision, spawn: _spawn(map), world: map.world),
      stats = stats ?? DebugStats(),
      touch = touch ?? TouchInput() {
    tiles = TileCache(map);
    renderer = WorldRenderer(tiles);
    _rig = CameraRig(this.sim.players.first.pos);
    cameraPos.value = _rig.pos;
  }

  final MapAssets map;
  final Sim sim;
  final DebugStats stats;
  final TouchInput touch;
  late final TileCache tiles;
  late final WorldRenderer renderer;

  /// Where the camera looks, for the minimap and the big map.
  final ValueNotifier<Vec2> cameraPos = ValueNotifier(Vec2.zero);

  /// Debug fly-through: the camera moves freely at [Balance.debugFlySpeed] and the player stands.
  final ValueNotifier<bool> flyMode = ValueNotifier(false);

  /// Events from the simulation for the HUD to show; replaced on each new one.
  final ValueNotifier<SimEvent?> lastEvent = ValueNotifier(null);

  /// Bumped every frame so the HUD can refresh its numbers.
  final ValueNotifier<int> hudTick = ValueNotifier(0);

  final FeedbackWatcher _feel = FeedbackWatcher();
  final FeedbackOut _out = FeedbackOut();

  late CameraRig _rig;
  Vec2 _flyCam = Vec2.zero;
  Vec2 _keyLook = Vec2.zero;
  final FixedStepper _stepper = FixedStepper();
  final Stopwatch _watch = Stopwatch();
  KeyboardState _keys = KeyboardState.none;
  int _stepsRun = 0;
  double _drawMicros = 0;

  /// Aim lock (plan §7): on a hostile while it lives, or on a point.
  Actor? _lockActor;
  Vec2? _lockPoint;
  Vec2? _fireAt;

  /// Where the aim is locked, if anywhere.
  Vec2? get aimLock => _lockActor?.pos ?? _lockPoint;

  /// Debug fly-through: puts the camera somewhere (turns fly mode on).
  void debugLookAt(Vec2 p) {
    flyMode.value = true;
    _flyCam = p;
  }

  /// Debug stand-ins for the workshop and the bar (M5): plate, repair, hire.
  void debugArmor() {
    final v = sim.vehicleById(sim.players.first.vehicleId);
    if (v != null) sim.combat.armor(v);
  }

  void debugRepair() {
    final v = sim.vehicleById(sim.players.first.vehicleId);
    if (v != null) sim.combat.repair(v);
  }

  void debugAddCrew() {
    if (sim.combat.crew.length < Balance.crewMax) sim.combat.addCrew(sim.combat.crew.length);
  }

  /// Buys at the place the player stands at: one fixed step with the order
  /// (the game is paused while a panel is open). Returns the outcome.
  SimEvent? buy(ShopOrder order) {
    sim.events.clear();
    sim.step([PlayerIntent(order: order)]);
    SimEvent? out;
    for (final e in sim.events) {
      if (e.kind == SimEventKind.paid || e.kind == SimEventKind.refused) out = e;
    }
    _out.play(_feel.frame(sim, sim.events, 0));
    sim.events.clear();
    hudTick.value++;
    return out;
  }

  /// Takes or drops a job at a dispatch (one fixed step, like [buy]).
  void jobCommand(JobCommand c) {
    sim.events.clear();
    sim.step([PlayerIntent(job: c)]);
    _out.play(_feel.frame(sim, sim.events, 0));
    if (sim.events.isNotEmpty) lastEvent.value = sim.events.last;
    sim.events.clear();
    hudTick.value++;
  }

  /// Current view width in metres (grows with vehicle speed).
  double get viewWidth => _rig.width;

  static Vec2 _spawn(MapAssets map) =>
      nearestFree(map.collision, map.world.places['spawn'] ?? Vec2.zero, Balance.personRadius + 0.1);

  @override
  Color backgroundColor() => Palette.night;

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keyboardFrom(keysPressed);
    if (!kReleaseMode && event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyV) {
      if (!flyMode.value) _flyCam = _rig.pos;
      flyMode.value = !flyMode.value;
    }
    return KeyEventResult.handled;
  }

  bool get _driving {
    final p = sim.players.first;
    return p.vehicleId != null && p.atHelm;
  }

  /// Screen pixels to world metres at ground level.
  Vec2 _toWorld(Vec2 px) {
    final v = WorldRenderer.projection(Size(size.x, size.y), _rig.pos.x, _rig.pos.y, _rig.width);
    final (x, y) = v.groundAt(px.x, px.y);
    return Vec2(x, y);
  }

  /// Taps lock the aim or clear it; a double tap fires there once.
  void _readTaps() {
    final player = sim.players.first;
    if (_lockActor != null && (_lockActor!.dead || !sim.combat.actors.contains(_lockActor))) _lockActor = null;
    if (_lockPoint != null && (_lockPoint! - player.pos).length > Balance.aimReach * 1.6) _lockPoint = null;
    if (size.x <= 0) {
      touch.taps.clear();
      return;
    }
    for (final (px, double) in touch.taps) {
      final at = _toWorld(px);
      if (double) {
        _fireAt = at;
        continue;
      }
      final lock = aimLock;
      if (lock != null && (lock - at).length < Balance.aimLockReach) {
        _lockActor = null;
        _lockPoint = null;
        continue;
      }
      _lockActor = sim.combat.hostileNear(at);
      _lockPoint = _lockActor == null ? at : null;
    }
    touch.taps.clear();
  }

  PlayerIntent _intent() {
    final k = _keys.intent(driving: _driving);
    final keyMove = k.move.length > 0 || k.throttle != null;
    final lookingByTouch = touch.look.length > Balance.lookDragThreshold;
    final move = keyMove ? k.move : (lookingByTouch ? Vec2.zero : touch.move);
    final mouse = touch.mouse;
    final aimPoint = mouse != null && size.x > 0 ? _toWorld(mouse) : aimLock;
    final stickFire = touch.aim.length > Balance.aimStickFire;
    return PlayerIntent(
      move: move,
      throttle: k.throttle,
      steer: k.steer,
      aimDir: touch.aim.length > 0 ? touch.aim : null,
      aimPoint: touch.aim.length > 0 ? null : aimPoint,
      fire: touch.fire || touch.mouseDown || stickFire,
      fireAt: _fireAt,
      jump: k.jump || touch.jump,
      vehicle: k.vehicle || touch.vehicle,
      deck: k.deck || touch.deck,
      interact: k.interact || touch.interact,
      nextWeapon: k.nextWeapon || touch.nextWeapon,
      mine: k.mine || touch.mine,
      dropCrew: k.dropCrew || touch.dropCrew,
    );
  }

  /// Look-around offset in metres, from a touch drag or Shift + keys.
  Vec2 _look(double dt) {
    final aspect = size.x > 0 ? size.y / size.x : 2.0;
    final max = _rig.maxLook(aspect);
    if (_keys.shift && (_keys.dir.x != 0 || _keys.dir.y != 0)) {
      _keyLook = _keyLook + _keys.dir.clampedToUnit() * (max * 1.5 * dt);
    } else {
      _keyLook = _keyLook * math.exp(-6 * dt);
    }
    final pxToM = size.x > 0 ? _rig.width / size.x : 0.0;
    // Dragging the world moves the camera the other way, like a map.
    var look = _keyLook + (touch.look.length > Balance.lookDragThreshold ? touch.look * -pxToM : Vec2.zero);
    if (look.length > max) look = look * (max / look.length);
    if (_keyLook.length > max) _keyLook = _keyLook * (max / _keyLook.length);
    return look;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _watch
      ..reset()
      ..start();
    _readTaps();
    var intent = _intent();
    final fly = flyMode.value;
    _stepsRun = _stepper.advance(dt);
    for (var i = 0; i < _stepsRun; i++) {
      sim.dayNight = Settings.dayNight.value;
      sim.weatherOn = Settings.weather.value;
      sim.step([fly ? PlayerIntent.idle : intent]);
      if (_fireAt != null) {
        // A double tap fires once.
        _fireAt = null;
        intent = _intent();
      }
    }
    renderer.aimMark = aimLock;
    renderer.jobTarget = sim.jobs.active?.target ?? sim.gang.target;
    _watch.stop();
    _out.play(_feel.frame(sim, sim.events, dt));
    if (sim.events.isNotEmpty) {
      final shown = sim.events.where((e) => e.kind != SimEventKind.tramBell && e.kind != SimEventKind.thunder);
      if (shown.isNotEmpty) lastEvent.value = shown.last;
      sim.events.clear();
    }
    final p = sim.players.first;
    final car = sim.vehicleById(p.vehicleId);
    if (fly) {
      _flyCam =
          _flyCam + (intent.move.length > 0 ? intent.move : _keys.dir.clampedToUnit()) * (Balance.debugFlySpeed * dt);
      _rig.pos = _flyCam;
    } else {
      _rig.update(
        dt,
        p.pos,
        velocity: car != null && p.atHelm ? car.forward * car.speed : Vec2.zero,
        maxSpeed: car?.spec.maxSpeed ?? 0,
        aspect: size.x > 0 ? size.y / size.x : 2.0,
        look: _look(dt),
      );
    }
    cameraPos.value = _rig.pos;
    hudTick.value++;
    // Published here, not from render: listeners may rebuild widgets, which is
    // not allowed during paint. The draw time is the previous frame's.
    stats.tiles = tiles.tiles.length;
    stats.buildings = renderer.drawnBuildings;
    stats.vehicles = renderer.drawnVehicles;
    stats.frame(dt, _watch.elapsedMicroseconds.toDouble(), _drawMicros, _stepsRun);
  }

  @override
  void render(Canvas canvas) {
    _watch
      ..reset()
      ..start();
    renderer.heightFactor = Settings.buildingHeight.value;
    if (size.x > 0) renderer.render(canvas, Size(size.x, size.y), sim, _rig.pos.x, _rig.pos.y, viewWidth: _rig.width);
    super.render(canvas);
    _watch.stop();
    _drawMicros = _watch.elapsedMicroseconds.toDouble();
  }

  @override
  void onRemove() {
    tiles.dispose();
    _out.dispose();
    super.onRemove();
  }
}
