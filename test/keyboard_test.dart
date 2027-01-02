import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/game/gamepad/pad.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/game/keyboard_input.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Desktop: the whole game by keyboard and mouse (pause, map, places, weapons).
void main() {
  test('C is the previous weapon, Q the next', () {
    final c = keyboardFrom({LogicalKeyboardKey.keyC}).intent(driving: false);
    final q = keyboardFrom({LogicalKeyboardKey.keyQ}).intent(driving: false);
    expect((c.prevWeapon, c.nextWeapon), (true, false));
    expect((q.prevWeapon, q.nextWeapon), (false, true));
  });

  test('H is the horn, only at the wheel', () {
    expect(keyboardFrom({LogicalKeyboardKey.keyH}).intent(driving: true).horn, isTrue);
    expect(keyboardFrom({LogicalKeyboardKey.keyH}).intent(driving: false).horn, isFalse);
  });

  testWidgets('Esc pauses and goes back, M opens the map, F a place, the wheel and C switch weapons', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = const Size(1280, 800) * 2;
    addTearDown(tester.view.reset);
    Pad.reader = PadReader(FakePadSource())..start();

    Future<void> frames([int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> key(LogicalKeyboardKey k) async {
      await tester.sendKeyDownEvent(k);
      await frames(3);
      await tester.sendKeyUpEvent(k);
      await frames(30);
    }

    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await frames();
    final game = debugCurrentGame.value!;
    final p = game.sim.players.first;

    // Pause: Esc opens it, Esc closes it again.
    await key(LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('pausePanel')), findsOneWidget);
    await key(LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('pausePanel')), findsNothing);
    expect(Pad.gameOwns.value, isTrue);

    // The big map: M, then Esc.
    await key(LogicalKeyboardKey.keyM);
    expect(find.byKey(const Key('bigMap')), findsOneWidget);
    await key(LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('bigMap')), findsNothing);

    // A place: F at its door, Esc closes.
    final shop = game.sim.world!.sites.firstWhere((s) => s.role == SiteRole.workshop);
    p.pos = shop.door;
    await frames();
    await key(LogicalKeyboardKey.keyF);
    expect(find.byKey(const Key('placePanel')), findsOneWidget);
    await key(LogicalKeyboardKey.escape);
    expect(find.byKey(const Key('placePanel')), findsNothing);
    p.pos = shop.door + const Vec2(30, 0);
    await frames();

    // Weapons: a wheel notch down is the next one, C the previous.
    final slot = p.weaponSlot;
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(640, 400)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await frames();
    expect(p.weaponSlot, isNot(slot), reason: 'the wheel switched the weapon');
    await key(LogicalKeyboardKey.keyC);
    expect(p.weaponSlot, slot, reason: 'C went back');

    // The camera zoom: Ctrl + wheel leaves the weapon alone, Page Up goes back closer.
    final zoom = Settings.zoom.value, width = game.viewWidth;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await frames(60);
    expect(Settings.zoom.value, greaterThan(zoom));
    expect(game.viewWidth, greaterThan(width * 1.05), reason: 'more of the city in view');
    expect(p.weaponSlot, slot);
    await key(LogicalKeyboardKey.pageUp);
    expect(Settings.zoom.value, closeTo(zoom, 1e-9));

    // Two fingers coming together: wider, and no tap locks the aim.
    final one = await tester.startGesture(const Offset(500, 300), pointer: 11);
    final two = await tester.startGesture(const Offset(700, 300), pointer: 12);
    await two.moveTo(const Offset(640, 300));
    await one.up();
    await two.up();
    await frames();
    expect(Settings.zoom.value, closeTo(zoom * 200 / 140, 1e-6));
    expect(game.aimLock, isNull);
    await Settings.setZoom(zoom);

    // The weapon bar (plan Z1): 3 picks the third slot, a tap the fifth.
    await key(LogicalKeyboardKey.digit3);
    expect(p.weaponSlot, 2);
    await tester.tap(find.byKey(const Key('weaponSlot4')));
    await frames();
    expect(p.weaponSlot, 4);
    expect(find.byKey(const Key('speedometer')), findsNothing);

    // At the wheel: N steps the radio to the next station and names it.
    final car = game.sim.addVehicle(VehicleKind.sedan, p.pos, 0);
    p
      ..vehicleId = car.id
      ..atHelm = true;
    await frames();
    expect(find.byKey(const Key('speedometer')), findsOneWidget, reason: 'the speedometer at the wheel');
    expect(find.byKey(const Key('weaponBar')), findsNothing, reason: 'the car gun instead of the hand weapons');
    final before = Settings.radio.value;
    await key(LogicalKeyboardKey.keyN);
    expect(Settings.radio.value, (before + 1) % (Settings.radioStations + 1));
    expect(find.text('Podbaba Rock'), findsOneWidget);
  });
}
