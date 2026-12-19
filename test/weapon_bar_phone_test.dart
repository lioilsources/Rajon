import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The weapon bar on a phone: docked at the bottom edge, clear of the sticks and the buttons,
/// and a tap on it picks the weapon (Z1 tour on an iPhone; dogfood: it sat mid-screen).
///
/// One phone [name] of [size] with a home bar [bottom] high. One per test file: a second game
/// started in the same file does not come up.
void barTest(String name, Size size, double bottom) {
  testWidgets('a phone $name: the weapon bar sits at the bottom and takes taps', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = size * 3
      ..padding = FakeViewPadding(bottom: bottom * 3)
      ..viewPadding = FakeViewPadding(bottom: bottom * 3);
    addTearDown(tester.view.reset);
    // The test font is wider than the real one, so some panels overflow on a phone;
    // that is not what this test is about.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.toString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    for (var i = 0; i < 300 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final bar = tester.getRect(find.byKey(const Key('weaponBar')));
    expect(bar.bottom, greaterThan(size.height - bottom - 20), reason: 'docked at the bottom edge');
    final panel = tester.getRect(find.byKey(const Key('status')));
    final dock = tester.getRect(find.byKey(const Key('hudDock')));
    expect((panel.center.dx - dock.center.dx).abs(), lessThan(1), reason: 'centred');
    for (final k in ['btnFire', 'btnJump', 'btnVehicle']) {
      final f = find.byKey(Key(k));
      if (f.evaluate().isEmpty) continue;
      expect(tester.getRect(f).overlaps(bar), isFalse, reason: '$k clear of the bar');
    }
    if (size.height > size.width) {
      expect(tester.getRect(find.byKey(const Key('stick'))).bottom, lessThanOrEqualTo(bar.top + 1));
    }
    final p = debugCurrentGame.value!.sim.players.first;
    for (final slot in [3, 1, 4]) {
      await tester.tap(find.byKey(Key('weaponSlot$slot')));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(p.weaponSlot, slot);
    }
  });
}

void main() => barTest('on its side', const Size(874, 402), 21);
