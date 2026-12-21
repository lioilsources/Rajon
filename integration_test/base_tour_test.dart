import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/base.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// The base (plan M9b): walk up to a base building, buy it, build the turret
/// and the medic, leave a guard, then watch the turret meet a hostile.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('base tour', (tester) async {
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
    final sim = debugCurrentGame.value!.sim;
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

    await run(2);
    sim.clock = 14 / 24 * Balance.dayLength;
    final site = sim.world!.sites.firstWhere((s) => s.role == SiteRole.base);
    p
      ..money = 5000
      ..pos = site.door;
    sim.combat.addCrew(0);
    await run(1.5);
    expect(find.byKey(const Key('placeButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('placeButton')));
    await run(0.8);
    await shot('zakladna-nabidka');
    await tester.tap(find.byKey(const Key('buy_buyBase_0')));
    await run(0.5);
    expect(sim.base.site, isNotNull);
    await tester.tap(find.byKey(Key('buy_build_${BaseUpgrade.turret.index}')));
    await run(0.3);
    await tester.tap(find.byKey(Key('buy_build_${BaseUpgrade.medic.index}')));
    await run(0.3);
    await tester.tap(find.byKey(const Key('buy_guard_0')));
    await run(0.5);
    expect(sim.base.built, containsAll([BaseUpgrade.turret, BaseUpgrade.medic]));
    await shot('zakladna-panel');
    await tester.tap(find.byKey(const Key('placeClose')));
    await run(0.5);

    // A hostile comes to the door: the turret and the guard answer.
    p.pos = site.door + const Vec2(-6, 4);
    final foe = sim.combat.spawnActor(ActorKind.hostile, site.door + const Vec2(14, -2));
    await run(0.6);
    await shot('zakladna-obrana');
    await run(3);
    expect(foe.dead || foe.hp < Balance.hostileHp, isTrue);
    debugPrint('SHOT done');
  });
}
