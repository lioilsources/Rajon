import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/gamepad/pad_keys.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';

void main() {
  group('raw keys', () {
    test('Apple SF Symbol names, Xbox and DualSense faces alike', () {
      expect(padKey('a.circle'), const PadButtonKey(PadIdx.a));
      expect(padKey('xmark.circle'), const PadButtonKey(PadIdx.a));
      expect(padKey('circle.circle'), const PadButtonKey(PadIdx.b));
      expect(padKey('lt.rectangle.roundedtop'), const PadButtonKey(PadIdx.l2));
      expect(padKey('rb.rectangle.roundedbottom'), const PadButtonKey(PadIdx.r1));
      expect(padKey('buttonMenu'), const PadButtonKey(PadIdx.menu));
      expect(padKey('buttonOptions'), const PadButtonKey(PadIdx.options));
      expect(padKey('l.joystick - xAxis'), const PadAxisKey(0));
      expect(padKey('r.joystick - yAxis'), const PadAxisKey(3));
      expect(padKey('dpad - yAxis'), const PadDpadKey(x: false));
    });

    test('Home and Capture are never read, unknown keys are ignored', () {
      expect(padKey('buttonHome'), isNull);
      expect(padKey('house.circle'), isNull);
      expect(padKey('square.and.arrow.up'), isNull);
      expect(padKey('something.new'), isNull);
      expect(padKey('KEYCODE_BUTTON_MODE'), isNull);
    });

    test('Android key and axis names, y axes flipped up-positive', () {
      expect(padKey('KEYCODE_BUTTON_A'), const PadButtonKey(PadIdx.a));
      expect(padKey('KEYCODE_BUTTON_L2'), const PadButtonKey(PadIdx.l2));
      expect(padKey('KEYCODE_BUTTON_START'), const PadButtonKey(PadIdx.menu));
      expect(padKey('KEYCODE_DPAD_LEFT'), const PadButtonKey(PadIdx.left));
      expect(padKey('AXIS_RTRIGGER'), const PadButtonKey(PadIdx.r2));
      expect(padKey('AXIS_X'), const PadAxisKey(0));
      expect(padKey('AXIS_Y'), const PadAxisKey(1, flip: true));
      expect(padKey('AXIS_RZ'), const PadAxisKey(3, flip: true));
      expect(padKey('AXIS_HAT_Y'), const PadDpadKey(x: false, flip: true));
    });
  });

  group('reader', () {
    late FakePadSource source;
    late PadReader pad;
    setUp(() {
      source = FakePadSource();
      pad = PadReader(source)..start();
    });
    tearDown(() => pad.dispose());

    test('a controller connected before start is found by refresh', () async {
      source.connect('1', 'Backbone One', event: false);
      expect(pad.connected, isFalse);
      await pad.refresh();
      expect((pad.connected, pad.name), (true, 'Backbone One'));
    });

    test('values go to per mille, the analog trigger stays analog, up is positive', () {
      source
        ..connect('1', 'Pad')
        ..send('1', 'rt.rectangle.roundedtop', 0.42)
        ..send('1', 'l.joystick - yAxis', 1.0)
        ..send('1', 'a.circle', 1);
      expect(pad.buttons[PadIdx.r2], 420);
      expect(pad.axes[1], 1000);
      expect(pad.buttons[PadIdx.a], 1000);
      source.send('1', 'a.circle', 0);
      expect(pad.buttons[PadIdx.a], 0);
    });

    test('Android: stick pushed up reads up, the hat splits into d-pad buttons', () {
      source
        ..connect('7', 'Xbox')
        ..send('7', 'AXIS_Y', -1)
        ..send('7', 'AXIS_HAT_Y', 1)
        ..send('7', 'AXIS_HAT_X', -1);
      expect(pad.axes[1], 1000);
      expect((pad.buttons[PadIdx.down], pad.buttons[PadIdx.up]), (1000, 0));
      expect((pad.buttons[PadIdx.left], pad.buttons[PadIdx.right]), (1000, 0));
    });

    test('a second controller is ignored; disconnect zeroes and falls back to the other', () async {
      final seen = <bool>[];
      pad.onConnection = seen.add;
      source
        ..connect('1', 'One')
        ..connect('2', 'Two')
        ..send('2', 'a.circle', 1)
        ..send('1', 'b.circle', 1);
      expect(pad.buttons[PadIdx.a], 0);
      expect(pad.buttons[PadIdx.b], 1000);
      source.disconnect('1');
      await pumpEventQueue();
      expect((pad.id, pad.buttons[PadIdx.b]), ('2', 0));
      expect(seen, [true, false, true]);
    });

    test('the debug line names the pad, the pressed buttons and the last raw key', () {
      source
        ..connect('1', 'Backbone One')
        ..send('1', 'mystery.button', 1)
        ..send('1', 'lt.rectangle.roundedtop', 0.5);
      final line = pad.describe();
      expect(line, contains('Backbone One'));
      expect(line, contains('L2:500'));
      expect(line, contains('mystery.button=1.00'));
    });
  });
}
