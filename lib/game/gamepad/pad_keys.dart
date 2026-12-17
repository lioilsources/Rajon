/// Raw element keys of the `gamepads` package to controller elements: buttons 0..15 in W3C
/// standard order (a b x y l1 r1 l2 r2 options menu l3 r3 up down left right) and the stick axes
/// lx, ly, rx, ry with up positive (Prompts/07-PLAN-gamepad.md §3).
///
/// iOS / macOS send SF Symbol names of GCController elements (`a.circle`, `l.joystick - xAxis`);
/// analog face buttons are kept (the package's normaliser drops them). Android sends `KeyEvent`
/// and `MotionEvent` names (`KEYCODE_BUTTON_A`, `AXIS_X`) with y axes pointing down.
library;

/// What one raw key drives.
sealed class PadKey {
  const PadKey();
}

/// Button [index] 0..15; the value 0..1 goes to per mille.
class PadButtonKey extends PadKey {
  const PadButtonKey(this.index);
  final int index;
  @override
  bool operator ==(Object other) => other is PadButtonKey && other.index == index;
  @override
  int get hashCode => index;
  @override
  String toString() => 'button($index)';
}

/// Stick axis 0..3 (lx, ly, rx, ry); right and up positive, −1..1. [flip] turns a down-positive
/// raw axis (Android) up-positive.
class PadAxisKey extends PadKey {
  const PadAxisKey(this.axis, {this.flip = false});
  final int axis;
  final bool flip;
  @override
  bool operator ==(Object other) => other is PadAxisKey && other.axis == axis && other.flip == flip;
  @override
  int get hashCode => 16 + axis + (flip ? 8 : 0);
  @override
  String toString() => 'axis($axis${flip ? ', flip' : ''})';
}

/// One axis of the d-pad ([x]: left / right, else down / up), split into two buttons; [flip] for
/// a down-positive raw axis (Android hat).
class PadDpadKey extends PadKey {
  const PadDpadKey({required this.x, this.flip = false});
  final bool x;
  final bool flip;
  @override
  bool operator ==(Object other) => other is PadDpadKey && other.x == x && other.flip == flip;
  @override
  int get hashCode => (x ? 32 : 33) + (flip ? 2 : 0);
  @override
  String toString() => 'dpad(${x ? 'x' : 'y'}${flip ? ', flip' : ''})';
}

/// Button indices.
abstract final class PadIdx {
  static const a = 0, b = 1, x = 2, y = 3, l1 = 4, r1 = 5, l2 = 6, r2 = 7;
  static const options = 8, menu = 9, l3 = 10, r3 = 11, up = 12, down = 13, left = 14, right = 15;
  static const count = 16;
}

// Apple: longest pattern wins ('circle.circle' must beat shorter ones). Home ('buttonHome',
// 'house') and Capture / Share are never read: they belong to the system.
const _applePatterns = <String, int>{
  'buttonMenu': PadIdx.menu,
  'buttonOptions': PadIdx.options,
  'a.circle': PadIdx.a,
  'b.circle': PadIdx.b,
  'x.circle': PadIdx.x,
  'y.circle': PadIdx.y,
  'xmark.circle': PadIdx.a,
  'circle.circle': PadIdx.b,
  'square.circle': PadIdx.x,
  'triangle.circle': PadIdx.y,
  'l1.rectangle': PadIdx.l1,
  'r1.rectangle': PadIdx.r1,
  'lb.rectangle': PadIdx.l1,
  'rb.rectangle': PadIdx.r1,
  'l.rectangle.roundedbottom': PadIdx.l1,
  'r.rectangle.roundedbottom': PadIdx.r1,
  'l2.rectangle': PadIdx.l2,
  'r2.rectangle': PadIdx.r2,
  'lt.rectangle': PadIdx.l2,
  'rt.rectangle': PadIdx.r2,
  'zl.rectangle': PadIdx.l2,
  'zr.rectangle': PadIdx.r2,
  'line.3.horizontal': PadIdx.menu,
  'line.horizontal.3': PadIdx.menu,
  'plus.circle': PadIdx.menu,
  'capsule.portrait': PadIdx.options,
  'minus.circle': PadIdx.options,
  'l.joystick.press': PadIdx.l3,
  'r.joystick.press': PadIdx.r3,
  'l.joystick.down': PadIdx.l3,
  'r.joystick.down': PadIdx.r3,
};

const _appleIgnored = ['buttonHome', 'house', 'rectangle.fill.on.rectangle.fill', 'square.and.arrow.up'];

// Android: exact names.
const _androidButtons = <String, int>{
  'KEYCODE_BUTTON_A': PadIdx.a,
  'KEYCODE_BUTTON_B': PadIdx.b,
  'KEYCODE_BUTTON_X': PadIdx.x,
  'KEYCODE_BUTTON_Y': PadIdx.y,
  'KEYCODE_BUTTON_L1': PadIdx.l1,
  'KEYCODE_BUTTON_R1': PadIdx.r1,
  'KEYCODE_BUTTON_L2': PadIdx.l2,
  'KEYCODE_BUTTON_R2': PadIdx.r2,
  'KEYCODE_BUTTON_SELECT': PadIdx.options,
  'KEYCODE_BUTTON_START': PadIdx.menu,
  'KEYCODE_MENU': PadIdx.menu,
  'KEYCODE_BUTTON_THUMBL': PadIdx.l3,
  'KEYCODE_BUTTON_THUMBR': PadIdx.r3,
  'KEYCODE_DPAD_UP': PadIdx.up,
  'KEYCODE_DPAD_DOWN': PadIdx.down,
  'KEYCODE_DPAD_LEFT': PadIdx.left,
  'KEYCODE_DPAD_RIGHT': PadIdx.right,
  // Analog triggers come as axes too; either reaches the same button.
  'AXIS_LTRIGGER': PadIdx.l2,
  'AXIS_BRAKE': PadIdx.l2,
  'AXIS_RTRIGGER': PadIdx.r2,
  'AXIS_GAS': PadIdx.r2,
};

const _androidAxes = <String, PadKey>{
  'AXIS_X': PadAxisKey(0),
  'AXIS_Y': PadAxisKey(1, flip: true),
  'AXIS_Z': PadAxisKey(2),
  'AXIS_RZ': PadAxisKey(3, flip: true),
  'AXIS_HAT_X': PadDpadKey(x: true),
  'AXIS_HAT_Y': PadDpadKey(x: false, flip: true),
};

/// The element of raw key [key], null for an unknown or never-read key (Home, Capture).
PadKey? padKey(String key) {
  final android = _androidAxes[key];
  if (android != null) return android;
  final button = _androidButtons[key];
  if (button != null) return PadButtonKey(button);
  if (key.startsWith('KEYCODE_') || key.startsWith('AXIS_')) return null;

  final xAxis = key.endsWith('xAxis'), yAxis = key.endsWith('yAxis');
  if (xAxis || yAxis) {
    if (key.contains('dpad')) return PadDpadKey(x: xAxis);
    if (key.contains('l.joystick')) return PadAxisKey(xAxis ? 0 : 1);
    if (key.contains('r.joystick')) return PadAxisKey(xAxis ? 2 : 3);
    return null;
  }
  for (final i in _appleIgnored) {
    if (key.contains(i)) return null;
  }
  int? best;
  var bestLength = 0;
  for (final e in _applePatterns.entries) {
    if (e.key.length > bestLength && key.contains(e.key)) {
      best = e.value;
      bestLength = e.key.length;
    }
  }
  return best == null ? null : PadButtonKey(best);
}

/// Per mille of a raw value: `round(v · 1000)` clipped to [lo] .. 1000.
int perMille(double v, {int lo = -1000}) {
  if (v.isNaN) return 0;
  final r = (v * 1000).round();
  return r < lo ? lo : (r > 1000 ? 1000 : r);
}
