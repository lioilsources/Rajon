import 'dart:math' as math;

import '../../core/balance.dart';
import '../../core/vec2.dart';
import 'pad_keys.dart';

/// Where the player is, for the mapping (Prompts/07-PLAN-gamepad.md §2).
enum PadMode {
  /// On foot.
  foot,

  /// Walking on a boat's deck: as on foot, but B goes back to the helm.
  deck,

  /// At the controls of a land vehicle.
  car,

  /// At a boat's helm.
  boat,
}

/// What the controller asks for in one frame. World directions: x right, y down (north is −y).
class PadFrame {
  const PadFrame({
    this.move = Vec2.zero,
    this.aim,
    this.look = Vec2.zero,
    this.fire = false,
    this.throttle,
    this.steer,
    this.handbrake = false,
    this.interact = false,
    this.jump = false,
    this.vehicle = false,
    this.deck = false,
    this.reload = false,
    this.mine = false,
    this.nextWeapon = false,
    this.prevWeapon = false,
    this.dropCrew = false,
    this.horn = false,
    this.sprint = false,
    this.lock = false,
    this.radio = 0,
    this.pause = false,
    this.map = false,
    this.info = false,
    this.zoom = false,
    this.active = false,
  });

  static const PadFrame none = PadFrame();

  /// Walking direction, length 0..1.
  final Vec2 move;

  /// Twin-stick aim (the core snaps it onto a hostile in the aim cone).
  final Vec2? aim;

  /// Look-around in a vehicle, length 0..1 of the camera's reach.
  final Vec2 look;

  /// Held states (the core acts on presses where it needs to).
  final bool fire, handbrake, interact, jump, vehicle, deck, mine, nextWeapon, prevWeapon, dropCrew;

  /// Held horn (B at the controls of a car).
  final bool horn;

  /// On foot (plan Z2a): L3 held sprints, L2 held locks onto the nearest foe.
  final bool sprint, lock;

  /// X on foot: reload (plan Z5).
  final bool reload;

  /// Radio station step pressed this frame (d-pad ← −1, → +1 in a car), else 0.
  final int radio;

  /// Throttle −1..1 (brake and reverse negative) and steer −1..1 at the controls; null on foot.
  final double? throttle, steer;

  /// Presses for the screen: pause (≡), the big map (⋯ or d-pad up), place names (d-pad down).
  final bool pause, map, info;

  /// R3 pressed this frame: the next camera zoom step.
  final bool zoom;

  /// Any element moved or pressed this frame (the controller is the active device).
  final bool active;
}

/// Turns the controller's state into a [PadFrame]: dead zones, trigger thresholds with
/// hysteresis, the mapping per [PadMode], and buttons held over a closed panel ignored until
/// released. Pure: no Flutter, no clock.
class PadControls {
  /// Aim stick y axis flipped (setting).
  bool invertAim = false;

  final List<int> _prev = List.filled(PadIdx.count, 0);
  final Set<int> _blocked = {};
  bool _fireOn = false, _handbrakeOn = false;

  /// Ignores every button held now until it is released (a panel closed with A must not fire
  /// or open the place again).
  void block(List<int> buttons) {
    for (var i = 0; i < buttons.length; i++) {
      if (buttons[i] > 0) _blocked.add(i);
    }
    _fireOn = false;
  }

  /// Forgets the held state (a controller disconnected).
  void reset() {
    _prev.fillRange(0, _prev.length, 0);
    _blocked.clear();
    _fireOn = _handbrakeOn = false;
  }

  /// A stick in per mille to a world vector (y down) with a round dead zone, rescaled to 0..1.
  static Vec2 stick(int x, int y) {
    final v = Vec2(x / 1000, -y / 1000);
    final len = v.length;
    if (len <= Balance.padDeadZone) return Vec2.zero;
    final k = math.min(1.0, (len - Balance.padDeadZone) / (1 - Balance.padDeadZone)) / len;
    return v * k;
  }

  /// A trigger in per mille to 0..1 past a small dead zone.
  static double trigger(int v) {
    final t = v / 1000;
    return t <= Balance.padTriggerDeadZone ? 0 : (t - Balance.padTriggerDeadZone) / (1 - Balance.padTriggerDeadZone);
  }

  PadFrame read(List<int> axes, List<int> raw, PadMode mode) {
    _blocked.removeWhere((i) => raw[i] == 0);
    int b(int i) => _blocked.contains(i) ? 0 : raw[i];
    bool held(int i) => b(i) > 0;
    bool pressed(int i) => b(i) > 0 && _prev[i] == 0;

    final left = stick(axes[0], axes[1]);
    var right = stick(axes[2], axes[3]);
    if (invertAim) right = Vec2(right.x, -right.y);
    final l2 = trigger(b(PadIdx.l2)), r2 = b(PadIdx.r2) / 1000;
    final active = left.length > 0 || right.length > 0 || raw.any((v) => v > 0);
    final walking = mode == PadMode.foot || mode == PadMode.deck;

    // R2 fires past a threshold, with hysteresis so a half-held trigger does not flicker.
    if (walking) {
      _fireOn = _fireOn ? r2 > Balance.padTriggerOff : r2 >= Balance.padTriggerOn;
    } else {
      _fireOn = false;
    }
    // Left stick pulled down: the handbrake (as GTT), with hysteresis against plain steering.
    final down = -axes[1] / 1000;
    _handbrakeOn = mode == PadMode.car && (_handbrakeOn ? down > Balance.padStickYOff : down >= Balance.padStickYOn);

    final frame = PadFrame(
      move: walking ? left : Vec2.zero,
      aim: walking && right.length > 0 ? right : null,
      look: walking ? Vec2.zero : right,
      fire: walking ? _fireOn : (mode == PadMode.car && held(PadIdx.r1)),
      throttle: walking ? null : trigger(b(PadIdx.r2)) - l2,
      steer: walking ? null : left.x.clamp(-1.0, 1.0),
      handbrake: _handbrakeOn,
      interact: held(PadIdx.a),
      jump: mode == PadMode.foot && held(PadIdx.b),
      deck: (mode == PadMode.boat || mode == PadMode.deck) && held(PadIdx.b),
      vehicle: held(PadIdx.y),
      mine: mode == PadMode.car && held(PadIdx.x),
      reload: walking && held(PadIdx.x),
      nextWeapon: mode != PadMode.car && (held(PadIdx.r1) || (walking && held(PadIdx.right))),
      prevWeapon: walking && held(PadIdx.left),
      dropCrew: held(PadIdx.l1),
      horn: mode == PadMode.car && held(PadIdx.b),
      sprint: walking && held(PadIdx.l3),
      lock: walking && l2 > 0.5,
      radio: mode != PadMode.car ? 0 : (pressed(PadIdx.right) ? 1 : (pressed(PadIdx.left) ? -1 : 0)),
      pause: pressed(PadIdx.menu),
      map: pressed(PadIdx.options) || pressed(PadIdx.up),
      info: pressed(PadIdx.down),
      zoom: pressed(PadIdx.r3),
      active: active,
    );
    for (var i = 0; i < raw.length; i++) {
      _prev[i] = b(i);
    }
    return frame;
  }
}
