import 'dart:math' as math;

import '../core/balance.dart';
import '../core/vec2.dart';

/// Where the camera looks and how wide: follows the player, zooms out and
/// leads ahead with vehicle speed, and adds the look-around offset (plan §6, §7).
///
/// Pure math so it can be tested without Flutter.
class CameraRig {
  CameraRig(this.pos);

  /// World point under the camera.
  Vec2 pos;

  /// View width in metres.
  double width = Balance.viewWidthOnFoot;

  Vec2 _lead = Vec2.zero;

  /// Eases towards the target. [velocity] is the vehicle's (zero on foot),
  /// [maxSpeed] its top speed; [aspect] is screen height / width; [look] is
  /// the look-around offset in metres.
  void update(double dt, Vec2 target, {Vec2 velocity = Vec2.zero, double maxSpeed = 0, required double aspect, Vec2 look = Vec2.zero}) {
    final f = maxSpeed > 0 ? math.min(1.0, velocity.length / maxSpeed) : 0.0;
    final wantWidth = Balance.viewWidthOnFoot + (Balance.viewWidthMaxInVehicle - Balance.viewWidthOnFoot) * f;
    final ease = 1 - math.exp(-Balance.cameraEase * dt);
    width += (wantWidth - width) * ease;
    final viewH = width * aspect;
    final dir = velocity.length > 0 ? velocity * (1 / velocity.length) : Vec2.zero;
    // Leading south moves the player up the screen, north moves it down.
    final ly = (dir.y * f * Balance.cameraLeadMax * viewH).clamp(
      -(Balance.leadScreenBottom - Balance.playerScreenY) * viewH,
      (Balance.playerScreenY - Balance.leadScreenTop) * viewH,
    );
    final wantLead = Vec2(dir.x * f * Balance.cameraLeadMax * width, ly);
    _lead = _lead + (wantLead - _lead) * ease;
    pos = target + _lead + look;
  }

  /// Largest look-around offset for the current view, metres.
  double maxLook(double aspect) => width * aspect * Balance.lookMaxFraction;
}
