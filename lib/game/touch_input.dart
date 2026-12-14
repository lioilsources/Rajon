import '../core/vec2.dart';

/// Shared state between the touch widgets and the game: the stick's vector
/// (length 0..1, north is -y). Scheme A from plan §7; buttons come in M2.
class TouchInput {
  Vec2 move = Vec2.zero;
}
