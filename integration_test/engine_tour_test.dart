import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Engines (plan Z5b): the sports car and the rattler, a worn engine smoking.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('engine tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;
    final p = sim.players.first;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> shot(String name) async {
      game.pauseEngine();
      await tester.pump(const Duration(milliseconds: 100));
      debugPrint('SHOT $name');
      await tester.pump(Duration(seconds: hold));
      game.resumeEngine();
      await tester.pump(const Duration(milliseconds: 16));
    }

    // The two new kinds side by side, and a sedan with a worn, smoking engine.
    final at = p.pos;
    sim.addVehicle(VehicleKind.sports, at + const Vec2(-5, -2.5), 0, fuel: 80);
    sim.addVehicle(VehicleKind.rattler, at + const Vec2(0, -2.5), 0, fuel: 80);
    final worn = sim.addVehicle(VehicleKind.sedan, at + const Vec2(5, -2.5), 0, fuel: 80);
    worn.hp = worn.spec.hp * 0.15;
    await run(1.5);
    expect(worn.engineWeak, isTrue);
    await shot('auta');
    Settings.sound.value = false;
    await run(1);
  });
}
