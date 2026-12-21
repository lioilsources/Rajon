import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/figure_lab_screen.dart';
import 'package:rajon/ui/game_screen.dart';

/// The figure (plan Z2b): a crowd of different walkers, the player walking with a gun, a jump,
/// a kick, someone lying, and the figure lab.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('movement tour', (tester) async {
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
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;
    final p = sim.players.first;
    final touch = game.touch;

    Future<void> frame() => tester.pump(const Duration(milliseconds: 16));
    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await frame();
      }
    }

    Future<void> shot(String name) async {
      game.pauseEngine();
      await tester.pump(const Duration(milliseconds: 100));
      debugPrint('SHOT $name');
      await tester.pump(Duration(seconds: hold));
      game.resumeEngine();
      await frame();
    }

    // Walkers around the player, each its own look, the player walking with an SMG.
    await run(1);
    for (var k = 0; k < 8; k++) {
      sim.pedestrians.addRunner(
        p.pos + Vec2(-6 + k * 1.6, k.isEven ? -4 : 4),
        p.pos + Vec2(-6 + k * 1.6, -30),
        sim.collision,
      );
    }
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.smg);
    touch.move = const Vec2(0.6, -0.8);
    await run(0.6);
    expect(game.renderer.drawnFigures, greaterThan(8));
    await shot('dav');

    // A jump: one leg ahead, one behind, arms out.
    touch.move = Vec2.zero;
    await run(0.5);
    p
      ..jumpLeft = Balance.jumpTime
      ..jumpVel = Vec2.zero
      ..jumpFrom = p.pos;
    for (var i = 0; i < 60 && p.jumpLeft > Balance.jumpTime * 0.5; i++) {
      await frame();
    }
    expect(p.jumping, isTrue);
    await shot('skok');
    await run(1);

    // A kick, and the one kicked lying on the ground.
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.fists);
    p.heading = 0;
    final foe = sim.combat.spawnActor(ActorKind.hostile, p.pos + const Vec2(0, -1.3), hp: 500)
      ..heading = 3.14159
      ..alert = Balance.alertTime;
    touch.fire = true;
    for (var i = 0; i < 240 && !(p.strike == Strike.kick && p.strikeAge > 0.1); i++) {
      await frame();
    }
    await shot('kop');
    for (var i = 0; i < 60 && !foe.down; i++) {
      await frame();
    }
    touch.fire = false;
    await run(0.3);
    expect(foe.down, isTrue);
    await shot('na-zemi');
    sim.combat.actors.remove(foe);

    // The figure lab.
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const FigureLabScreen())));
    for (var i = 0; i < 40; i++) {
      await frame();
    }
    expect(find.byType(FigureLabScreen), findsOneWidget);
    expect(find.byKey(const Key('lab_stand')), findsOneWidget);
    debugPrint('SHOT dilna');
    await tester.pump(Duration(seconds: hold));
    nav.pop();
    await tester.pump(const Duration(milliseconds: 400));

    Settings.sound.value = false;
    await run(1);
  });
}

void unawaited(Future<void> f) {}
