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
import 'debug_stats.dart';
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
    : sim = sim ?? Sim(collision: map.collision, spawn: _spawn(map)),
      stats = stats ?? DebugStats(),
      touch = touch ?? TouchInput() {
    tiles = TileCache(map);
    renderer = WorldRenderer(tiles);
    _camera = this.sim.players.first.pos;
    cameraPos.value = _camera;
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

  late Vec2 _camera;
  final FixedStepper _stepper = FixedStepper();
  final Stopwatch _watch = Stopwatch();
  PlayerIntent _keyIntent = PlayerIntent.idle;
  int _stepsRun = 0;
  double _drawMicros = 0;

  /// Debug fly-through: puts the camera somewhere (turns fly mode on).
  void debugLookAt(Vec2 p) {
    flyMode.value = true;
    _camera = p;
  }

  static Vec2 _spawn(MapAssets map) =>
      nearestFree(map.collision, map.world.places['spawn'] ?? Vec2.zero, Balance.personRadius + 0.1);

  @override
  Color backgroundColor() => Palette.night;

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keyIntent = intentFromKeys(keysPressed);
    if (!kReleaseMode && event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyV) {
      flyMode.value = !flyMode.value;
    }
    return KeyEventResult.handled;
  }

  PlayerIntent _intent() {
    final move = _keyIntent.move.length > 0 ? _keyIntent.move : touch.move;
    return PlayerIntent(move: move, jump: _keyIntent.jump, vehicle: _keyIntent.vehicle, interact: _keyIntent.interact);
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
    _camera = fly ? _camera + intent.move * (Balance.debugFlySpeed * dt) : sim.players.first.pos;
    cameraPos.value = _camera;
    // Published here, not from render: listeners may rebuild widgets, which is
    // not allowed during paint. The draw time is the previous frame's.
    stats.tiles = tiles.tiles.length;
    stats.buildings = renderer.drawnBuildings;
    stats.frame(dt, _watch.elapsedMicroseconds.toDouble(), _drawMicros, _stepsRun);
  }

  @override
  void render(Canvas canvas) {
    _watch
      ..reset()
      ..start();
    if (size.x > 0) renderer.render(canvas, Size(size.x, size.y), sim, _camera.x, _camera.y);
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
