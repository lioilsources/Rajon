import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/base.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// The rival gang (plan M9c): a raid warning, the raid at the base beaten off
/// by the turret and the guards, the gang's seat and its defenders, the seat on the map.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('gang tour', (tester) async {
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
    final sites = sim.world!.sites;
    final baseIndex = sites.indexWhere((s) => s.role == SiteRole.base);
    final door = sites[baseIndex].door;
    sim.base
      ..buy(baseIndex)
      ..built.addAll(BaseUpgrade.values);
    for (var i = 0; i < 2; i++) {
      sim.combat.addCrew(i).guard = true;
    }
    p
      ..pos = door + const Vec2(-5, 3)
      ..hp = 1e6;
    // Day 1, the raid hour just passed: the warning comes.
    sim.clock = (1 + Balance.raidHourMax / 24) * Balance.dayLength + 1;
    for (var i = 0; i < 300 && sim.gang.raid == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sim.gang.raid, isNotNull);
    await run(0.3);
    await shot('najezd-varovani');
    // Skip most of the minute.
    sim.gang.raid!.warning = 1;
    for (var i = 0; i < 300 && !(sim.gang.raid?.started ?? true); i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await run(2);
    await shot('najezd-auta');
    await run(2);
    await shot('najezd-boj');
    for (var i = 0; i < 60 * 90 && sim.gang.raid != null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(sim.gang.raid, isNull);
    await shot('najezd-konec');

    // The gang's seat: its defenders wake as we come near.
    // The medic at the base keeps health at the maximum; top it up again for the seat.
    p
      ..hp = 1e6
      ..pos = sim.gang.hq! + const Vec2(0, 12);
    await run(4);
    expect(sim.gang.defenders, isNotEmpty);
    await shot('sidlo-gangu');
    // The dispatch offers to drive the gang out of its district.
    p
      ..hp = 1e6
      ..pos = sites.firstWhere((s) => s.role == SiteRole.dispatch).door;
    await run(1.5);
    await tester.tap(find.byKey(const Key('placeButton')));
    await run(0.8);
    expect(find.textContaining('Vyhnat gang'), findsOneWidget);
    await shot('dispecink-vyhnat');
    await tester.tap(find.byKey(const Key('placeClose')));
    await run(0.5);
    p.pos = door;
    await run(1);
    await tester.tap(find.byKey(const Key('minimap')));
    await run(1);
    await shot('mapa-sidlo');
    debugPrint('SHOT done');
  });
}
