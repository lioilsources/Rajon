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

  /// Reload, set by tapping the weapon in hand; cleared once read.
  bool reload = false;
  bool fire = false;
  bool nextWeapon = false;
  bool mine = false;
  bool dropCrew = false;
  bool interact = false;

  /// Held handbrake button at the controls of a car.
  bool handbrake = false;

  /// Held horn button at the controls of a car.
  bool horn = false;
  Vec2 look = Vec2.zero;

  /// Taps on the world in screen pixels since the last frame; `true` marks a double tap.
  final List<(Vec2, bool)> taps = [];

  /// Mouse pointer over the world (screen pixels) and its button, on desktop.
  Vec2? mouse;
  bool mouseDown = false;

  /// Mouse wheel notches since the last frame: positive = next weapon, negative = previous.
  int wheel = 0;

  /// A weapon slot tapped in the weapon bar, taken by the next frame.
  int? weaponSlot;
}
