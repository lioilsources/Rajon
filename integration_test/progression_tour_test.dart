import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Progression (plan M7 §2): train a crew member at the bar, upgrade the
/// pistol at the armoury.
///
/// TOUR_HOLD (seconds, default 1) keeps each panel still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('progression tour', (tester) async {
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
    final p = sim.players.first..money = 3000;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> open(SiteRole role) async {
      p.pos = sim.world!.sites.firstWhere((s) => s.role == role).door;
      await run(1.5);
      await tester.tap(find.byKey(const Key('placeButton')));
      await run(0.6);
      expect(find.byKey(const Key('placePanel')), findsOneWidget);
    }

    Future<void> close() async {
      await tester.tap(find.byKey(const Key('placeClose')));
      await run(0.6);
    }

    // The bar: hire two, train the first.
    await open(SiteRole.bar);
    await tester.tap(find.byKey(const Key('buy_recruit_0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('buy_recruit_0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('buy_train_0')));
    await tester.pump();
    expect(sim.combat.crew.first.level, 2);
    expect(find.byKey(const Key('reputation')), findsOneWidget);
    debugPrint('SHOT bar');
    await tester.pump(Duration(seconds: hold));
    await close();

    // The armoury: upgrade the pistol once; the HUD shows its tier.
    await open(SiteRole.armory);
    final pistol = handWeapons.indexOf(WeaponKind.pistol);
    await tester.scrollUntilVisible(find.byKey(Key('buy_upgrade_$pistol')), 100);
    await tester.tap(find.byKey(Key('buy_upgrade_$pistol')));
    await tester.pump();
    expect(p.tierOf(WeaponKind.pistol), 1);
    debugPrint('SHOT zbrojnice');
    await tester.pump(Duration(seconds: hold));
    await close();
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.pistol);
    await run(0.5);
    expect(tester.widget<Text>(find.byKey(const Key('weapon'))).data, contains(' II'));
    debugPrint('SHOT hud');
    await run(hold.toDouble());
  });
}
