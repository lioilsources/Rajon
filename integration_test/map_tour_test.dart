import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Maps and doors (plan 07, K8): an arrow to a door around the corner, people on the
/// minimap, the big map with doors and a tapped place's name.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('map tour', (tester) async {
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
    // The place whose door lies farthest from its sign: the door is off screen by the sign.
    final sites = sim.world!.sites;
    final far = sites.reduce((a, b) => (a.door - a.pos).length >= (b.door - b.pos).length ? a : b);
    final away = far.pos - far.door;
    p
      ..pos = far.pos + away * (6 / away.length)
      ..hp = 1e6;
    await run(1);
    await shot('sipka-vchod');

    // People around: hostiles, the crew and a fare on the minimap.
    for (var i = 0; i < 3; i++) {
      sim.combat.spawnActor(ActorKind.hostile, p.pos + Vec2(60.0 + i * 8, -40));
    }
    sim.combat.addCrew(0);
    sim.combat.spawnActor(ActorKind.fare, p.pos + const Vec2(-50, 50));
    await run(0.5);
    await shot('minimapa');

    await tester.tap(find.byKey(const Key('minimap')));
    await run(1);
    final map = find.byKey(const Key('bigMap'));
    expect(map, findsOneWidget);
    // Tap the place's badge: the map opens at scale 1.5 around the player.
    final world = sim.world!;
    final at = Offset(
      (far.pos.x - world.minX) / world.overviewMetresPerPixel,
      (far.pos.y - world.minY) / world.overviewMetresPerPixel,
    );
    await tester.tapAt(tester.getTopLeft(map) + at * 1.5);
    await run(0.5);
    await shot('mapa-misto');
    debugPrint('SHOT done');
  });
}
