import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/game/gamepad/pad.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Playing with a controller only (Prompts/07-PLAN-gamepad.md, G1 acceptance): walk to a place
/// on the stick, open it with A, board a car with Y, drive 200 m on R2, fire, pause with ≡.
/// A fake controller stands in for the real one. `SHOT <name>` marks screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('pad tour', (tester) async {
    final source = FakePadSource();
    Pad.reader = PadReader(source);
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    // A new game starts in the wardrobe (plan Z4).
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim;
    final p = sim.players.first;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> shot(String name) async {
      debugPrint('SHOT $name');
      await run(hold.toDouble());
    }

    void stick(String s, Vec2 v) {
      source
        ..send('1', '$s.joystick - xAxis', v.x)
        ..send('1', '$s.joystick - yAxis', -v.y);
    }

    Future<void> press(String key) async {
      source.send('1', key, 1);
      await run(0.1);
      source.send('1', key, 0);
      await run(0.1);
    }

    await run(1);
    source.connect('1', 'Backbone One');
    await run(0.5);
    expect(find.textContaining('Ovladač připojen'), findsOneWidget);
    await shot('ovladac-pripojen');

    // Walk to the workshop door on the left stick.
    final shop = sim.world!.sites.firstWhere((s) => s.role == SiteRole.workshop);
    p.pos = shop.door + const Vec2(12, 0);
    await run(0.3);
    for (var i = 0; i < 600 && sim.shops.siteAt(p) == null; i++) {
      final d = shop.door - p.pos;
      stick('l', d * (1 / d.length));
      await tester.pump(const Duration(milliseconds: 16));
    }
    stick('l', Vec2.zero);
    expect(sim.shops.siteAt(p), shop);
    await press('a.circle');
    await run(0.5);
    expect(find.byKey(const Key('placePanel')), findsOneWidget, reason: 'A at the door opens the place');
    await shot('ovladac-misto');
    // B closes the place (G3).
    await press('b.circle');
    expect(find.byKey(const Key('placePanel')), findsNothing);
    await run(0.5);

    // Board a car with Y and drive 200 m on R2, steering along a long street on the left stick.
    final lane = sim.net.lanes.reduce((a, b) => a.path.length >= b.path.length ? a : b);
    final road = lane.path;
    final car = sim.addVehicle(VehicleKind.sedan, road.at(5), Sim.headingOf(road.dirAt(5)), fuel: 100);
    p.pos = car.pos + Vec2(-road.dirAt(5).y, road.dirAt(5).x) * 3;
    await run(0.2);
    await press('y.circle');
    expect(p.vehicleId, car.id);
    p.hp = 1e6;
    car.hp = 1e6;
    final start = car.pos;
    var travelled = 0.0;
    var last = car.pos;
    source.send('1', 'rt.rectangle.roundedtop', 0.7);
    for (var i = 0; i < 60 * 40 && travelled < 200; i++) {
      final (s0, _) = road.project(car.pos);
      if (s0 > road.length - 15) break;
      final want = road.at(s0 + 12) - car.pos;
      final diff = math.atan2(want.x, -want.y) - car.heading;
      final turn = math.atan2(math.sin(diff), math.cos(diff));
      source.send('1', 'l.joystick - xAxis', (turn * 2).clamp(-1.0, 1.0));
      await tester.pump(const Duration(milliseconds: 16));
      travelled += (car.pos - last).length;
      last = car.pos;
    }
    source.send('1', 'rt.rectangle.roundedtop', 0);
    debugPrint('drove ${travelled.toStringAsFixed(0)} m on a ${road.length.toStringAsFixed(0)} m street');
    expect(travelled, greaterThan(200));
    expect((car.pos - start).length, greaterThan(100));
    expect(p.vehicleId, car.id, reason: 'still driving');
    // Left stick down: the handbrake.
    stick('l', const Vec2(1, 1));
    await run(0.4);
    await shot('ovladac-smyk');
    stick('l', Vec2.zero);
    await run(2);

    // Out with Y, fire with R2.
    await press('y.circle');
    expect(p.vehicleId, isNull);
    final ammo = Map.of(p.ammo);
    stick('r', const Vec2(0, -1));
    source.send('1', 'rt.rectangle.roundedtop', 1);
    await run(0.6);
    source.send('1', 'rt.rectangle.roundedtop', 0);
    stick('r', Vec2.zero);
    expect(p.ammo[p.weapon], lessThan(ammo[p.weapon]!));

    // ≡ pauses.
    await press('buttonMenu');
    await run(0.5);
    expect(find.byKey(const Key('pausePanel')), findsOneWidget);
    await shot('ovladac-pauza');
    debugPrint('SHOT done');
  });
}
