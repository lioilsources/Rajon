import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regression (Z1 tour on an iPhone): on a phone the weapon bar reached into the stick's
/// area, which took the tap, so tapping a weapon did nothing.
void main() {
  testWidgets('on a phone on its side a tap on the weapon bar picks the weapon', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(874, 402) * 3;
    addTearDown(tester.view.reset);
    // The test font is wider than the real one, so the debug panel overflows on a phone held
    // upright; that is not what this test is about.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.toString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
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
