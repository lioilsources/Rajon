import 'dart:math' as math;

import 'balance.dart';
import 'map/collision_map.dart';
import 'vec2.dart';
import 'dmath.dart';

/// Being thrown back and stunned (plan Z2a): players, hostiles, crew, the police and walkers.
/// A stunned body slides with its push, which dies out, and does nothing else.
mixin Knock {
  Vec2 get pos;
  set pos(Vec2 v);

  /// Sliding velocity from a hit, m/s.
  Vec2 push = Vec2.zero;

  /// Seconds left of being stunned.
  double stunLeft = 0;

  /// Knocked off the feet (a kick): lies until the stun is over.
  bool down = false;

  bool get stunned => stunLeft > 0;

  /// Throws the body along [dir] (a unit vector) at [speed] and stuns it for [stun] seconds.
  void knock(Vec2 dir, double speed, double stun, {bool fall = false}) {
    push = dir * speed;
    stunLeft = math.max(stunLeft, stun);
    down = down || fall;
  }

  /// One step of being stunned; false (and nothing done) when not stunned.
  bool stepStun(CollisionMap collision, double dt, {bool slide = true}) {
    if (stunLeft <= 0) return false;
    stunLeft = math.max(0, stunLeft - dt);
    if (slide && push.length > 0.05) pos = collision.move(pos, pos + push * dt, Balance.personRadius);
    push = push * DMath.exp(-Balance.pushDecay * dt);
    if (stunLeft == 0) {
      push = Vec2.zero;
      down = false;
    }
    return true;
  }
}
