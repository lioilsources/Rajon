import 'package:flutter/services.dart';

import '../core/intent.dart';
import '../core/vec2.dart';

/// Keyboard state (desktop): WASD or arrows, north is up on screen.
class KeyboardState {
  const KeyboardState(
    this.dir, {
    this.shift = false,
    this.jump = false,
    this.vehicle = false,
    this.interact = false,
    this.deck = false,
    this.nextWeapon = false,
    this.prevWeapon = false,
    this.mine = false,
    this.dropCrew = false,
    this.horn = false,
    this.sprint = false,
    this.weaponSlot,
  });

  static const KeyboardState none = KeyboardState(Vec2.zero);

  /// Raw direction, x right and y down, each −1..1.
  final Vec2 dir;
  final bool shift, jump, vehicle, interact, deck, nextWeapon, prevWeapon, mine, dropCrew, horn;

  /// Ctrl held: sprint on foot (plan Z2a).
  final bool sprint;

  /// A number key 1–6 held: that weapon slot (1 = fists).
  final int? weaponSlot;

  /// On foot: walk where the keys point. In a vehicle: W/S throttle, A/D steer (A left).
  /// With Shift the keys look around instead and the player stands.
  PlayerIntent intent({required bool driving}) {
    final move = shift ? Vec2.zero : dir.clampedToUnit();
    final hasKeys = dir.x != 0 || dir.y != 0;
    return PlayerIntent(
      move: driving ? Vec2.zero : move,
      throttle: driving && hasKeys && !shift ? -dir.y : null,
      steer: driving && hasKeys && !shift ? dir.x : null,
      jump: jump,
      sprint: sprint && !driving,
      vehicle: vehicle,
      interact: interact,
      deck: deck,
      nextWeapon: nextWeapon,
      prevWeapon: prevWeapon,
      weaponSlot: weaponSlot,
      mine: mine,
      dropCrew: dropCrew,
      horn: horn && driving,
    );
  }
}

/// The camera zoom: Page Down or − wider (1), Page Up or + closer (−1), else 0. The main row's two
/// keys go by position: on a Czech layout the character + is the key of the first weapon slot.
int zoomKey(KeyEvent e) {
  if (e.logicalKey == LogicalKeyboardKey.pageDown ||
      e.logicalKey == LogicalKeyboardKey.numpadSubtract ||
      e.physicalKey == PhysicalKeyboardKey.minus) {
    return 1;
  }
  if (e.logicalKey == LogicalKeyboardKey.pageUp ||
      e.logicalKey == LogicalKeyboardKey.numpadAdd ||
      e.physicalKey == PhysicalKeyboardKey.equal) {
    return -1;
  }
  return 0;
}

KeyboardState keyboardFrom(Set<LogicalKeyboardKey> keys) {
  var x = 0.0;
  var y = 0.0;
  bool down(LogicalKeyboardKey a, LogicalKeyboardKey b) => keys.contains(a) || keys.contains(b);
  if (down(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft)) x -= 1;
  if (down(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight)) x += 1;
  if (down(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp)) y -= 1;
  if (down(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown)) y += 1;
  return KeyboardState(
    Vec2(x, y),
    shift: down(LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftRight),
    jump: keys.contains(LogicalKeyboardKey.space),
    vehicle: keys.contains(LogicalKeyboardKey.keyE),
    interact: keys.contains(LogicalKeyboardKey.keyF),
    deck: keys.contains(LogicalKeyboardKey.keyR),
    nextWeapon: keys.contains(LogicalKeyboardKey.keyQ),
    prevWeapon: keys.contains(LogicalKeyboardKey.keyC),
    mine: keys.contains(LogicalKeyboardKey.keyG),
    dropCrew: keys.contains(LogicalKeyboardKey.keyX),
    horn: keys.contains(LogicalKeyboardKey.keyH),
    sprint: down(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.controlRight),
    weaponSlot: _slotKeys.indexWhere(keys.contains) < 0 ? null : _slotKeys.indexWhere(keys.contains),
  );
}

const _slotKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
];
