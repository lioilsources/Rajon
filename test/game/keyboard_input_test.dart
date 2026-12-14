import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/keyboard_input.dart';

void main() {
  test('in a vehicle W is throttle and A steers left', () {
    final k = keyboardFrom({LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyA});
    final i = k.intent(driving: true);
    expect(i.throttle, 1);
    expect(i.steer, -1);
  });

  test('Shift with keys looks around and the player stands', () {
    final k = keyboardFrom({LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.keyD});
    expect(k.intent(driving: false).move.length, 0);
    expect(k.dir.x, 1);
    expect(k.intent(driving: true).throttle, isNull);
  });

  test('R is the deck key, E the vehicle key', () {
    final i = keyboardFrom({LogicalKeyboardKey.keyR, LogicalKeyboardKey.keyE}).intent(driving: false);
    expect(i.deck, isTrue);
    expect(i.vehicle, isTrue);
  });
}
