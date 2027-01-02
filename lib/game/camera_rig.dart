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
  /// the look-around offset in metres; [frame] is the extent (width, height in metres) that
  /// must stay in view round [target], for two players (plan Z6a); [zoom] is the player's own
  /// widening of the view.
  void update(
    double dt,
    Vec2 target, {
    Vec2 velocity = Vec2.zero,
    double maxSpeed = 0,
    required double aspect,
    Vec2 look = Vec2.zero,
    Vec2 frame = Vec2.zero,
    double zoom = 1,
  }) {
    final f = maxSpeed > 0 ? math.min(1.0, velocity.length / maxSpeed) : 0.0;
    var wantWidth = Balance.viewWidthOnFoot + (Balance.viewWidthMaxInVehicle - Balance.viewWidthOnFoot) * f;
    final zoomed = math.min(wantWidth * zoom, Balance.viewWidthZoomMax);
    wantWidth = math.max(zoomed, fitWidth(frame, aspect, wantWidth));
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

  /// The width that keeps [frame] (metres) in view with a margin, at most
  /// [Balance.coopZoomMax] times [base].
  static double fitWidth(Vec2 frame, double aspect, double base) {
    if (frame.x <= 0 && frame.y <= 0) return 0;
    final m = 2 * Balance.coopFrameMargin;
    final need = math.max(frame.x + m, aspect > 0 ? (frame.y + m) / aspect : 0.0);
    return math.min(need, base * Balance.coopZoomMax);
  }

  /// Largest look-around offset for the current view, metres.
  double maxLook(double aspect) => width * aspect * Balance.lookMaxFraction;
}
