import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Magazines (plan Z5a): firing a magazine empty, the reload, and the armory's new upgrades.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('magazine tour', (tester) async {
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

    // Fire the pistol until the magazine runs dry and the reload starts.
    await run(1);
    game.touch.fire = true;
    for (var i = 0; i < 600 && p.reloading == null; i++) {
      await frame();
    }
    expect(p.reloading, WeaponKind.pistol);
    for (var i = 0; i < 600 && p.reloadLeft > p.reloadTimeOf(WeaponKind.pistol) * 0.5; i++) {
      await frame();
    }
    game.touch.fire = false;
    expect(find.byKey(const Key('reloadBar')), findsOneWidget);
    await shot('prebijeni');
    for (var i = 0; i < 300 && p.reloading != null; i++) {
      await frame();
    }
    expect(p.loaded[WeaponKind.pistol], Balance.weapons[WeaponKind.pistol]!.magazine);

    // A tap on the weapon in hand reloads it.
    game.touch.fire = true;
    await run(0.6);
    game.touch.fire = false;
    await tester.tap(find.byKey(Key('weaponSlot${p.weaponSlot}')));
    await frame();
    await frame();
    expect(p.reloading, WeaponKind.pistol);
    await run(2);

    // The armory: bigger magazines and faster reloads.
    final armory = sim.world!.sites.firstWhere((s) => s.role == SiteRole.armory);
    p
      ..pos = armory.door + const Vec2(0, 0.1)
      ..money = 3000;
    await run(1);
    await tester.tap(find.byKey(const Key('placeButton')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.scrollUntilVisible(
      find.byKey(const Key('buy_magazine_0')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('placePanel')), matching: find.byType(Scrollable)),
    );
    await tester.tap(find.byKey(const Key('buy_magazine_0')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(p.magTier[WeaponKind.pistol], 1);
    debugPrint('SHOT zbrojnice');
    await tester.pump(Duration(seconds: hold));
    await tester.tap(find.byKey(const Key('placeClose')));
    Settings.sound.value = false;
    await run(1);
  });
}
