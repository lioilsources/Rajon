import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/fixed_step.dart';
import '../core/intent.dart';
import '../core/map/collision_map.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import 'camera_rig.dart';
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

  late CameraRig _rig;
  Vec2 _flyCam = Vec2.zero;
  Vec2 _keyLook = Vec2.zero;
  final FixedStepper _stepper = FixedStepper();
  final Stopwatch _watch = Stopwatch();
  KeyboardState _keys = KeyboardState.none;
  int _stepsRun = 0;
  double _drawMicros = 0;

  /// Debug fly-through: puts the camera somewhere (turns fly mode on).
  void debugLookAt(Vec2 p) {
    flyMode.value = true;
    _flyCam = p;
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

  PlayerIntent _intent() {
    final k = _keys.intent(driving: _driving);
    final keyMove = k.move.length > 0 || k.throttle != null;
    final lookingByTouch = touch.look.length > Balance.lookDragThreshold;
    final move = keyMove ? k.move : (lookingByTouch ? Vec2.zero : touch.move);
    return PlayerIntent(
      move: move,
      throttle: k.throttle,
      steer: k.steer,
      aimDir: touch.aim.length > 0 ? touch.aim : null,
      jump: k.jump || touch.jump,
      vehicle: k.vehicle || touch.vehicle,
      deck: k.deck || touch.deck,
      interact: k.interact,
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
    final intent = _intent();
    final fly = flyMode.value;
    _stepsRun = _stepper.advance(dt);
    for (var i = 0; i < _stepsRun; i++) {
      sim.step([fly ? PlayerIntent.idle : intent]);
    }
    _watch.stop();
    if (sim.events.isNotEmpty) {
      lastEvent.value = sim.events.last;
      sim.events.clear();
    }
    final p = sim.players.first;
    final car = sim.vehicleById(p.vehicleId);
    if (fly) {
      _flyCam = _flyCam + (intent.move.length > 0 ? intent.move : _keys.dir.clampedToUnit()) * (Balance.debugFlySpeed * dt);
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
    super.onRemove();
  }
}
