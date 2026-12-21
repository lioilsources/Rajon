import 'law/law.dart';
import 'places/jobs.dart';
import 'places/shops.dart';
import 'vec2.dart';

/// What the player wants during one simulation step.
///
/// The core never knows whether it came from a stick, a keyboard, a test script
/// or (later) a network peer.
class PlayerIntent {
  const PlayerIntent({
    this.move = Vec2.zero,
    this.aimPoint,
    this.aimDir,
    this.fireAt,
    this.fire = false,
    this.interact = false,
    this.vehicle = false,
    this.jump = false,
    this.sprint = false,
    this.reload = false,
    this.nextWeapon = false,
    this.prevWeapon = false,
    this.weaponSlot,
    this.handbrake = false,
    this.mine = false,
    this.deck = false,
    this.dropCrew = false,
    this.horn = false,
    this.throttle,
    this.steer,
    this.order,
    this.job,
    this.arrest,
  });

  static const PlayerIntent idle = PlayerIntent();

  /// Desired movement in world space, length 0..1 (north is -y).
  final Vec2 move;

  /// Locked aim at a world point, if any.
  final Vec2? aimPoint;

  /// Aim direction in world space, if any (used when there is no point).
  final Vec2? aimDir;

  /// Fire once at this world point (a double tap), whatever is held.
  final Vec2? fireAt;

  final bool fire;
  final bool interact;
  final bool vehicle;

  /// The jump button: on the ground a roll, over a low obstacle or onto a boat a jump (plan Z2a).
  final bool jump;

  /// Held sprint on foot.
  final bool sprint;

  /// Reload the weapon in hand (plan Z5).
  final bool reload;
  final bool nextWeapon;
  final bool prevWeapon;

  /// Pick this hand weapon slot directly (the weapon bar, number keys).
  final int? weaponSlot;

  /// Held handbrake at the controls of a car (slows it and swings it into a slide).
  final bool handbrake;
  final bool mine;
  final bool deck;
  final bool dropCrew;

  /// Held horn at the controls of a road vehicle.
  final bool horn;

  /// Direct vehicle control (keyboard): throttle −1..1 and steer −1..1 with
  /// +1 to the right. When null, a vehicle follows [move] as a direction.
  final double? throttle;
  final double? steer;

  /// A purchase at the place the player stands at.
  final ShopOrder? order;

  /// Taking a job at a dispatch, or dropping the running one.
  final JobCommand? job;

  /// The answer to the police when caught (plan Z3).
  final ArrestChoice? arrest;
}
