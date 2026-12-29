import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/game/gamepad/pad.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Two players on one device (plan Z6a): a second controller joins with ≡, walks off while the
/// camera widens to keep both in view, then rides beside the first player at the wheel.
/// Fake controllers stand in for real ones. `SHOT <name>` marks screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('coop tour', (tester) async {
    final source = FakePadSource();
    Pad.reader = PadReader(source);
    Pad.second = PadReader(source);
    app.main();
    for (var i = 0; i < 200 && find.byKey(const Key('newGame')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('newGame')));
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    // Two controllers: the first player's and a second one, which joins with ≡.
    source
      ..connect('1', 'Pad 1')
      ..connect('2', 'Pad 2');
    await run(0.3);
    expect(Pad.second.id, '2');
    source.send('2', 'buttonMenu', 1);
    await run(0.1);
    source.send('2', 'buttonMenu', 0);
    await run(0.5);
    expect(game.coop, isTrue);
    expect(find.byKey(const Key('playerHud1')), findsOneWidget);

    // The second player walks east on the left stick; the camera widens.
    final width = game.viewWidth;
    source.send('2', 'l.joystick - xAxis', 1);
    await run(2.5);
    source.send('2', 'l.joystick - xAxis', 0);
    await run(1.5);
    final p1 = sim.players[0], p2 = sim.players[1];
    expect((p2.pos - p1.pos).length, greaterThan(8));
    expect(game.viewWidth, greaterThan(width));
    debugPrint('SHOT dva-hraci');
    await run(hold.toDouble());

    // Both in one car: the first at the wheel, the second beside them.
    final car = sim.addVehicle(VehicleKind.sedan, p1.pos + const Vec2(0, -4), 0, fuel: 100);
    p1
      ..vehicleId = car.id
      ..atHelm = true
      ..pos = car.pos;
    p2.pos = car.pos + const Vec2(-2.4, 0);
    source.send('2', 'y.circle', 1);
    await run(0.1);
    source.send('2', 'y.circle', 0);
    await run(0.5);
    expect(p2.vehicleId, car.id);
    expect(p2.atHelm, isFalse);
    debugPrint('SHOT spolujezdec');
    await run(hold.toDouble());

    Settings.sound.value = false;
    await run(0.7);
  });
}
