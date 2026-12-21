import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Combat scenes for screenshots and a smoke test of the combat drawing:
/// crew and hostiles fighting, a burning car, a mine, a flamethrower.
///
/// TOUR_HOLD (seconds, default 1) keeps each scene still for external screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('combat tour', (tester) async {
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
    final player = sim.players.first;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await run(1);
    // Scene 1: crew and hostiles trading fire.
    game.debugAddCrew();
    game.debugAddCrew();
    final ahead = player.pos + const Vec2(0, -14);
    for (var k = 0; k < 3; k++) {
      sim.combat.actors.add(
        Actor(900 + k, ActorKind.hostile, ahead + Vec2(k * 1.5 - 1.5, 0), Balance.hostileHp, WeaponKind.smg),
      );
    }
    await run(0.8);
    await run(hold.toDouble());
    // Scene 2: a burning car and the safe circle.
    final car = sim.vehicles
        .where((v) => !v.spec.boat && !v.spec.tank)
        .reduce((a, b) => (a.pos - player.pos).length < (b.pos - player.pos).length ? a : b);
    sim.combat.damageVehicle(car, car.spec.hp * 0.85, DamageKind.bullet, car.local(car.spec.length / 2, -1));
    player.pos = car.pos + const Vec2(4, 4);
    await run(1);
    await run(hold.toDouble());
    // Scene 3: flamethrower on another car.
    player.weaponSlot = weaponSlots.indexOf(WeaponKind.flamer);
    game.touch.fire = true;
    await run(1.5);
    await run(hold.toDouble());
    game.touch.fire = false;
    // Scene 4: the burnt-out wreck.
    await run(14);
    await run(hold.toDouble());
    expect(car.wreck, isTrue);
  });
}
