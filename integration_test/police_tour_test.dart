import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/law/law.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// The police (plan Z3): the wanted stars, a police car with its lights on, officers on
/// foot, the arrest panel with its three answers, a roadblock and a "Wanted" poster.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('police tour', (tester) async {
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
    final p = sim.players.first..money = 3000;
    final law = sim.law;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    // Wanted 2: a police car next to the player with its lights on, the stars in the HUD.
    // Start at a place inside a district, so the poster has a district to go to.
    final home = sim.world!.sites.firstWhere((s) => sim.influence.at(s.door) >= 0);
    p.pos = home.door;
    await run(2);
    // A deed that does not make the officers shoot (hurting one of them would).
    law.crime(Crime.walkerKilled, p.pos, seen: true);
    expect(law.wanted, 2);
    final car = sim.addVehicle(VehicleKind.police, p.pos + const Vec2(6, 3), 0.4)..fromTraffic = true;
    await run(1.5);
    expect(find.byKey(const Key('wanted')), findsOneWidget);
    expect(car.kind, VehicleKind.police);
    debugPrint('SHOT policejni-auto');
    await run(hold.toDouble());

    // An officer walks up: caught, the panel with three answers.
    sim.combat.spawnActor(ActorKind.cop, p.pos + const Vec2(3, 0), hp: Balance.copHp);
    for (var i = 0; i < 300 && find.byKey(const Key('arrestPanel')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byKey(const Key('arrestPanel')), findsOneWidget);
    expect(find.byKey(const Key('arrestBribe')), findsOneWidget);
    expect(find.byKey(const Key('arrestFlee')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('SHOT dopadeni');
    await tester.pump(Duration(seconds: hold));

    // Run: one level up, roadblocks at the district's exits and a poster.
    await tester.tap(find.byKey(const Key('arrestFlee')));
    await tester.pump(const Duration(milliseconds: 100));
    // A long head start, so the tour is not caught again while it looks around.
    law.grace = 600;
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('arrestPanel')), findsNothing);
    expect(law.wanted, 3);
    await run(2.5);
    expect(law.blocks, isNotEmpty);
    expect(law.posters, isNotEmpty);
    // Next to a roadblock.
    final block = law.exits[law.blocks.first.exit];
    p.pos = block.pos + Vec2(math.sin(block.heading), -math.cos(block.heading)) * 14;
    await run(2);
    final blockCar = sim.vehicleById(law.blocks.first.vehicleId);
    expect(blockCar, isNotNull, reason: 'the roadblock car is still there');
    debugPrint(
      'BLOCK car ${(blockCar!.pos - block.pos).length} m from the exit, player ${(p.pos - blockCar.pos).length} m',
    );
    // Close enough to be on a phone screen held sideways.
    p.pos = blockCar.pos + Vec2(math.sin(block.heading), -math.cos(block.heading)) * 6;
    await run(1);
    debugPrint('SHOT zatarasy');
    await run(hold.toDouble());

    // A poster by a place in the district.
    final d = law.posters.first;
    final site = sim.world!.sites.firstWhere((s) => sim.influence.at(s.pos) == d, orElse: () => sim.world!.sites.first);
    // Next to the poster, which stands beside the door (as WorldRenderer puts it).
    final out = site.door - site.pos;
    final n = out.length > 0.1 ? out * (1 / out.length) : const Vec2(0, 1);
    p.pos = site.door + Vec2(-n.y, n.x) * 6.5 + n * 3;
    await run(2);
    expect(game.renderer.drawnPosters, greaterThan(0));
    debugPrint('SHOT plakat');
    await run(hold.toDouble());

    // The slate is clean: everyone goes home, the sound stops before the tree goes.
    law.clear();
    Settings.sound.value = false;
    await run(1);
    expect(find.byKey(const Key('wanted')), findsNothing);
  });
}
