import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/gamepad/pad_controls.dart';
import 'package:rajon/game/gamepad/pad_keys.dart';

/// Controller state in per mille: axes lx, ly, rx, ry (up positive) and pressed buttons.
(List<int>, List<int>) pad({int lx = 0, int ly = 0, int rx = 0, int ry = 0, Map<int, int> b = const {}}) {
  final buttons = List.filled(PadIdx.count, 0);
  b.forEach((i, v) => buttons[i] = v);
  return ([lx, ly, rx, ry], buttons);
}

PadFrame read(PadControls c, (List<int>, List<int>) s, [PadMode m = PadMode.foot]) => c.read(s.$1, s.$2, m);

void main() {
  test('sticks: a round dead zone, then 0..1; up on the stick is north (−y)', () {
    expect(PadControls.stick(100, 100), Vec2.zero);
    final up = PadControls.stick(0, 1000);
    expect(up.y, closeTo(-1, 1e-9));
    expect(up.x, 0);
    final half = PadControls.stick(575, 0);
    expect(half.x, closeTo(0.5, 1e-9));
  });

  test('on foot: left stick walks, right stick aims, R2 fires past the threshold with hysteresis', () {
    final c = PadControls();
    var f = read(c, pad(lx: 1000, rx: 0, ry: 1000, b: {PadIdx.r2: 300}));
    expect(f.move.x, closeTo(1, 1e-9));
    expect(f.aim!.y, closeTo(-1, 1e-9));
    expect(f.fire, isFalse, reason: 'below the on threshold');
    expect(f.throttle, isNull);
    f = read(c, pad(b: {PadIdx.r2: 400}));
    expect(f.fire, isTrue);
    f = read(c, pad(b: {PadIdx.r2: 300}));
    expect(f.fire, isTrue, reason: 'above the off threshold stays on');
    f = read(c, pad(b: {PadIdx.r2: 200}));
    expect(f.fire, isFalse);
  });

  test('R3 steps the camera zoom once per press', () {
    final c = PadControls();
    expect(read(c, pad(b: {PadIdx.r3: 1000})).zoom, isTrue);
    expect(read(c, pad(b: {PadIdx.r3: 1000})).zoom, isFalse, reason: 'still held');
    read(c, pad());
    expect(read(c, pad(b: {PadIdx.r3: 1000}), PadMode.car).zoom, isTrue);
  });

  test('on foot: A acts, B jumps, Y boards, R1 and the d-pad switch weapons, L2 does nothing', () {
    final c = PadControls();
    final f = read(
      c,
      pad(b: {PadIdx.a: 1000, PadIdx.b: 1000, PadIdx.y: 1000, PadIdx.r1: 1000, PadIdx.left: 1000, PadIdx.l2: 1000}),
    );
    expect([f.interact, f.jump, f.vehicle, f.nextWeapon, f.prevWeapon], everyElement(isTrue));
    expect([f.deck, f.handbrake, f.fire], everyElement(isFalse));
  });

  test('in a car: R2 throttle, L2 brake, no trigger stands, left stick steers, down is the handbrake', () {
    final c = PadControls();
    var f = read(c, pad(lx: -1000, b: {PadIdx.r2: 1000}), PadMode.car);
    expect(f.throttle, closeTo(1, 1e-9));
    expect(f.steer, closeTo(-1, 1e-9));
    expect(f.move, Vec2.zero);
    f = read(c, pad(b: {PadIdx.l2: 1000}), PadMode.car);
    expect(f.throttle, closeTo(-1, 1e-9));
    f = read(c, pad(), PadMode.car);
    expect(f.throttle, 0, reason: 'no trigger: the car coasts and does not start on its own');
    f = read(c, pad(lx: 300, ly: -700), PadMode.car);
    expect(f.handbrake, isTrue);
    f = read(c, pad(lx: 300, ly: -500), PadMode.car);
    expect(f.handbrake, isTrue, reason: 'hysteresis');
    f = read(c, pad(lx: 300, ly: -300), PadMode.car);
    expect(f.handbrake, isFalse);
  });

  test('in a car: R1 fires the forward gun, the right stick looks around, B is no jump; on a boat B is the deck', () {
    final c = PadControls();
    var f = read(c, pad(rx: 1000, b: {PadIdx.r1: 1000, PadIdx.b: 1000}), PadMode.car);
    expect(f.fire, isTrue);
    expect(f.nextWeapon, isFalse);
    expect(f.look.x, closeTo(1, 1e-9));
    expect(f.aim, isNull);
    expect([f.jump, f.deck], everyElement(isFalse));
    f = read(c, pad(b: {PadIdx.b: 1000}), PadMode.boat);
    expect(f.deck, isTrue);
    f = read(c, pad(b: {PadIdx.b: 1000}), PadMode.deck);
    expect((f.deck, f.jump), (true, false));
  });

  test('in a car: B is the horn, d-pad left and right step the radio on the press', () {
    final c = PadControls();
    var f = read(c, pad(b: {PadIdx.b: 1000, PadIdx.right: 1000}), PadMode.car);
    expect((f.horn, f.radio), (true, 1));
    f = read(c, pad(b: {PadIdx.b: 1000, PadIdx.right: 1000}), PadMode.car);
    expect((f.horn, f.radio), (true, 0));
    f = read(c, pad(b: {PadIdx.left: 1000}), PadMode.car);
    expect(f.radio, -1);
    f = read(c, pad(b: {PadIdx.b: 1000, PadIdx.right: 1000}));
    expect((f.horn, f.radio, f.jump), (false, 0, true));
  });

  test('screen buttons count on the press only: ≡ pause, ⋯ and d-pad up the map, d-pad down Info', () {
    final c = PadControls();
    var f = read(c, pad(b: {PadIdx.menu: 1000, PadIdx.down: 1000}));
    expect((f.pause, f.info, f.map), (true, true, false));
    f = read(c, pad(b: {PadIdx.menu: 1000, PadIdx.down: 1000}));
    expect((f.pause, f.info), (false, false));
    f = read(c, pad(b: {PadIdx.options: 1000}));
    expect(f.map, isTrue);
  });

  test('a button held when a panel closes does nothing until released', () {
    final c = PadControls();
    final held = pad(b: {PadIdx.a: 1000, PadIdx.r2: 1000});
    c.block(held.$2);
    var f = read(c, held);
    expect((f.interact, f.fire), (false, false));
    read(c, pad());
    f = read(c, pad(b: {PadIdx.a: 1000}));
    expect(f.interact, isTrue);
  });

  test('inverted aim flips the right stick y', () {
    final c = PadControls()..invertAim = true;
    expect(read(c, pad(ry: 1000)).aim!.y, closeTo(1, 1e-9));
  });

  test('active: any stick or button', () {
    final c = PadControls();
    expect(read(c, pad()).active, isFalse);
    expect(read(c, pad(lx: 50)).active, isFalse, reason: 'inside the dead zone');
    expect(read(c, pad(b: {PadIdx.x: 1000})).active, isTrue);
  });
}
