import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// A roof for screenshots: the stairs, the player on top, a grenade thrown down.
///
/// TOUR_HOLD (seconds, default 1) keeps each scene still for external screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('roofs tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    // A new game starts in the wardrobe (plan Z4).
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim;
    final p = sim.players.first;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final roof = sim.world!.roofs.first;
    p.pos = roof.foot;
    await run(1.5);
    await run(hold.toDouble()); // scene 1: at the foot of the stairs
    game.touch.interact = true;
    await run(0.2);
    game.touch.interact = false;
    expect(p.roof, 0);
    await run(hold.toDouble()); // scene 2: on the roof
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.grenade);
    final down = roof.foot + (roof.foot - roof.top) * 4;
    sim.step([PlayerIntent(fire: true, aimPoint: down)]);
    await run(1.2); // scene 3: the grenade lands below
    await run(hold.toDouble());
  });
}
