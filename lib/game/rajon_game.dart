import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/fixed_step.dart';
import '../core/intent.dart';
import '../core/sim.dart';
import 'debug_stats.dart';
import 'keyboard_input.dart';
import 'palette.dart';

/// Flame shell around the pure [Sim]: turns input into intents, runs fixed
/// steps and draws. It reads the simulation and never changes it directly.
class RajonGame extends FlameGame with KeyboardEvents {
  RajonGame({Sim? sim, DebugStats? stats}) : sim = sim ?? Sim(), stats = stats ?? DebugStats();

  final Sim sim;
  final DebugStats stats;
  final FixedStepper _stepper = FixedStepper();
  final Stopwatch _watch = Stopwatch();

  PlayerIntent _keyIntent = PlayerIntent.idle;
  int _stepsRun = 0;

  @override
  Color backgroundColor() => Palette.night;

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keyIntent = intentFromKeys(keysPressed);
    return KeyEventResult.handled;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _watch
      ..reset()
      ..start();
    _stepsRun = _stepper.advance(dt);
    for (var i = 0; i < _stepsRun; i++) {
      sim.step([_keyIntent]);
    }
    _watch.stop();
    // Published here, not from render: listeners may rebuild widgets, which is
    // not allowed during paint. The draw time is the previous frame's.
    stats.frame(dt, _watch.elapsedMicroseconds.toDouble(), _drawMicros, _stepsRun);
  }

  double _drawMicros = 0;

  @override
  void render(Canvas canvas) {
    _watch
      ..reset()
      ..start();
    _drawWorld(canvas);
    super.render(canvas);
    _watch.stop();
    _drawMicros = _watch.elapsedMicroseconds.toDouble();
  }

  /// Placeholder world until the map arrives in M1: a metre grid and the player.
  void _drawWorld(Canvas canvas) {
    if (size.x <= 0) return;
    final scale = size.x / Balance.viewWidthOnFoot;
    final player = sim.players.first;
    final cx = size.x / 2;
    final cy = size.y / 2;
    final gridPaint = Paint()
      ..color = Palette.grid
      ..strokeWidth = 1;
    const step = Balance.debugGridStep;
    final halfW = size.x / scale / 2;
    final halfH = size.y / scale / 2;
    for (var gx = ((player.pos.x - halfW) / step).floor() * step; gx <= player.pos.x + halfW; gx += step) {
      final sx = cx + (gx - player.pos.x) * scale;
      canvas.drawLine(Offset(sx, 0), Offset(sx, size.y), gridPaint);
    }
    for (var gy = ((player.pos.y - halfH) / step).floor() * step; gy <= player.pos.y + halfH; gy += step) {
      final sy = cy + (gy - player.pos.y) * scale;
      canvas.drawLine(Offset(0, sy), Offset(size.x, sy), gridPaint);
    }
    final r = Balance.personRadius * scale * 1.4;
    canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Palette.accent);
    final nose = Offset(cx + math.sin(player.heading) * r, cy - math.cos(player.heading) * r);
    canvas.drawCircle(nose, r * 0.35, Paint()..color = Palette.text);
  }
}
