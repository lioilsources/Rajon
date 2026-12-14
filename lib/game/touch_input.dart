import '../core/vec2.dart';

/// Shared state between the touch widgets and the game.
///
/// [move] is the left stick, [aim] the right stick in scheme B (length 0..1,
/// north is -y). Buttons are held flags; the core acts on presses. [look] is
/// the look-around drag in screen pixels, zero when the finger is up.
class TouchInput {
  Vec2 move = Vec2.zero;
  Vec2 aim = Vec2.zero;
  bool vehicle = false;
  bool jump = false;
  bool deck = false;
  Vec2 look = Vec2.zero;
}
