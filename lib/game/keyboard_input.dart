import 'package:flutter/services.dart';

import '../core/intent.dart';
import '../core/vec2.dart';

/// Keyboard scheme (macOS): WASD or arrows move, north is up on screen.
PlayerIntent intentFromKeys(Set<LogicalKeyboardKey> keys) {
  var x = 0.0;
  var y = 0.0;
  bool down(LogicalKeyboardKey a, LogicalKeyboardKey b) => keys.contains(a) || keys.contains(b);
  if (down(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft)) x -= 1;
  if (down(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight)) x += 1;
  if (down(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp)) y -= 1;
  if (down(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown)) y += 1;
  return PlayerIntent(
    move: Vec2(x, y).clampedToUnit(),
    jump: keys.contains(LogicalKeyboardKey.space),
    vehicle: keys.contains(LogicalKeyboardKey.keyE),
    interact: keys.contains(LogicalKeyboardKey.keyF),
  );
}
