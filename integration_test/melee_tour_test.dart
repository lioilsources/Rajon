import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Movement and fists (plan Z2a): a roll with its dust, a blow that stuns, a kick that knocks
/// down, and a silent takedown from behind.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
/// The game stands still (its engine paused) while a shot is taken.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('melee tour', (tester) async {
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

    await run(2);

    // A roll: the button on open ground, dust behind.
    touch.move = const Vec2(1, 0);
    touch.jump = true;
    for (var i = 0; i < 30 && !p.rolling; i++) {
      await frame();
    }
    touch.jump = false;
    expect(p.rolling, isTrue);
    for (var i = 0; i < 30 && p.rollLeft > Balance.rollTime * 0.45; i++) {
      await frame();
    }
    await shot('kotoul');
    touch.move = Vec2.zero;
    await run(1);

    // Fists: a hostile in front, facing the player; a blow stuns it.
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.fists);
    p.heading = 0;
    final foe = sim.combat.spawnActor(ActorKind.hostile, p.pos + const Vec2(0, -1.3), hp: 500)
      ..heading = 3.14159
      ..alert = Balance.alertTime;
    touch.fire = true;
    for (var i = 0; i < 120 && !(foe.stunned && p.strike != null && p.strikeAge < 0.06); i++) {
      await frame();
    }
    expect(foe.hp, lessThan(500));
    await shot('rana');

    // Keep at it: the third blow is a kick that knocks it down.
    for (var i = 0; i < 240 && !foe.down; i++) {
      await frame();
    }
    touch.fire = false;
    expect(foe.down, isTrue);
    await shot('kop');
    await run(2);
    sim.combat.actors.remove(foe);

    // A silent takedown: a hostile looking away, the player behind it.
    final back = sim.combat.spawnActor(ActorKind.hostile, p.pos + const Vec2(0, -1.2))
      ..heading = 0
      ..alert = 0;
    p.heading = 0;
    await frame();
    touch.fire = true;
    for (var i = 0; i < 60 && !back.dead; i++) {
      await frame();
    }
    touch.fire = false;
    expect(back.dead, isTrue);
    expect(sim.law.wanted, 0);
    await run(0.3);
    await shot('tichy-zasah');

    Settings.sound.value = false;
    await run(1);
  });
}
