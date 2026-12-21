import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/map/rail_graph.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Store screenshots (Prompts/02-SCREENSHOTS_HANDOFF.md). Prints `SHOT <name>`
/// and holds the scene for TOUR_HOLD seconds; a script outside takes the picture.
///
///   flutter test integration_test/store_shots_test.dart -d SIM --dart-define=STORE_SHOTS=true --dart-define=TOUR_HOLD=4
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('store shots', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    debugPrint('SHOT 00-title');
    await tester.pump(const Duration(seconds: hold));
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

    // Pictures, not a fight: the player and the crew are never hurt, and the
    // burning car keeps burning instead of blowing up.
    VehicleState? burningCar;
    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
        p.hp = Balance.playerMaxHp;
        for (final c in sim.combat.crew) {
          c.hp = c.maxHp;
        }
        final b = burningCar;
        if (b != null && !b.wreck) b.hp = math.max(b.hp, b.spec.hp * 0.1);
      }
    }

    Future<void> shot(String name) async {
      debugPrint('SHOT $name');
      await run(hold.toDouble());
    }

    Future<void> press(void Function(bool) set) async {
      set(true);
      await tester.pump(const Duration(milliseconds: 50));
      set(false);
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 1: driving down a street, wider view.
    await run(1);
    final car =
        (sim.vehicles.where((v) => !v.spec.boat && !v.spec.tank).toList()
              ..sort((a, b) => (a.pos - p.pos).length.compareTo((b.pos - p.pos).length)))
            .first;
    p.pos = car.local(0, car.spec.width / 2 + 0.8);
    await press((v) => game.touch.vehicle = v);
    game.touch.move = car.forward;
    await run(3.5);
    game.touch.move = Vec2.zero;
    await shot('01-jizda');
    await press((v) => game.touch.vehicle = v);
    await run(0.5);

    // 2: a firefight with the crew next to a burning car. The car just driven
    // stands on a street, so the scene is not hidden under a roof; a fresh
    // sedan takes its place, whatever the drive did to it.
    sim.removeVehicle(car.id);
    final burning = sim.addVehicle(VehicleKind.sedan, car.pos, car.heading);
    p.money = Balance.startMoney;
    burningCar = burning;
    sim.combat.damageVehicle(
      burning,
      burning.spec.hp * 0.85,
      DamageKind.bullet,
      burning.local(burning.spec.length / 2, -1),
    );
    // Beside the car, so a grenade thrown ahead flies past it, not into it.
    p.pos = burning.local(-burning.spec.length / 2 - 1, burning.spec.width / 2 + 3);
    game.debugAddCrew();
    game.debugAddCrew();
    await run(0.6);
    final side = Vec2(-burning.forward.y, burning.forward.x);
    final ahead = p.pos + burning.forward * 7;
    for (var k = 0; k < 3; k++) {
      sim.combat.actors.add(
        Actor(900 + k, ActorKind.hostile, ahead + side * (k * 2.0 - 2), Balance.hostileHp * 4, WeaponKind.smg),
      );
    }
    await run(0.7);
    await shot('02-boj');

    // 3: a grenade bursts among them; the frame is frozen on the blast.
    // The blast is placed among them, harmless: a real throw in this street
    // tends to hit the car and hurt the crew.
    p.weaponSlot = weaponSlots.indexOf(WeaponKind.grenade);
    sim.combat.blast(ahead, Balance.weapons[WeaponKind.grenade]!.radius, 0);
    await run(0.1);
    game.pauseEngine();
    debugPrint('SHOT 03-granat');
    await tester.pump(const Duration(seconds: hold));
    game.resumeEngine();
    sim.combat.actors.removeWhere((a) => a.kind == ActorKind.hostile);

    // 4: the dispatch with three offers.
    final dispatch = sim.world!.sites.firstWhere((s) => s.role == SiteRole.dispatch);
    p.pos = dispatch.door;
    await run(1.5);
    await tester.tap(find.byKey(const Key('placeButton')));
    await run(0.6);
    await shot('04-dispecink');

    // 5: the job's objective and the arrow to it.
    await tester.tap(find.descendant(of: find.byKey(const Key('job_0')), matching: find.byType(FilledButton)));
    await run(1.5);
    await shot('05-zakazka');

    // 6: the workshop panel.
    final shop = sim.world!.sites.firstWhere((s) => s.role == SiteRole.workshop);
    final van = sim.addVehicle(VehicleKind.van, shop.door, 0, fuel: 30)..dirt = 0.6;
    van.hp = van.spec.hp * 0.6;
    p
      ..pos = shop.door
      ..vehicleId = van.id
      ..atHelm = true;
    await run(1.5);
    await tester.tap(find.byKey(const Key('placeButton')));
    await run(0.6);
    await shot('06-dilna');
    await tester.tap(find.byKey(const Key('placeClose')));
    await run(0.6);
    p
      ..vehicleId = null
      ..atHelm = false;

    // 7: on a roof.
    final roof = sim.world!.roofs.first;
    p.pos = roof.foot;
    await run(0.5);
    await press((v) => game.touch.interact = v);
    await run(1);
    await shot('07-strecha');

    // 8: the ferry.
    p.roof = null;
    final ferry = sim.vehicles.firstWhere((v) => v.kind == VehicleKind.ferry);
    p
      ..vehicleId = ferry.id
      ..atHelm = false
      ..deckAlong = 0
      ..deckAcross = 0;
    await run(1.5);
    await shot('08-privoz');

    // 9: riding a tram between stops (M7b).
    p
      ..vehicleId = null
      ..atHelm = false;
    final li = sim.rail.lines.indexWhere((l) => l.kind == RailKind.tram && l.stops.length > 3);
    final line = sim.rail.lines[li];
    final stop = line.stops[2];
    sim.clock = 14 / 24 * Balance.dayLength;
    final tram = sim.rail.addTrain(sim, li, stop - 70);
    p.pos = line.path.at(stop - 60);
    for (var i = 0; i < 60 * 30 && tram.dwell <= 1; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    p.pos = tram.cars.first.local(0, tram.cars.first.spec.width / 2 + 0.8);
    await press((v) => game.touch.vehicle = v);
    for (var i = 0; i < 60 * 20 && tram.speed < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shot('09-tramvaj');
    for (var i = 0; i < 60 * 120 && !(tram.speed == 0 && tram.dwell > 1); i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await press((v) => game.touch.vehicle = v);
    await run(0.5);

    // 10: night: a tram with its lights comes to a stop under the street lamps (M7a.2).
    sim.clock = 22.5 / 24 * Balance.dayLength;
    final stop2 = line.stops[4 < line.stops.length ? 4 : line.stops.length - 1];
    final d2 = line.path.dirAt(stop2);
    p.pos = line.path.at(stop2 - 14) + Vec2(-d2.y, d2.x) * 3.4;
    await run(1.5);
    final night = sim.rail.addTrain(sim, li, stop2 - 60);
    night.speed = Balance.tramCruise * 0.6;
    for (var i = 0; i < 60 * 30 && night.dwell <= 2; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await shot('10-noc');
    sim.clock = 13 / 24 * Balance.dayLength;

    // 11: the big map with the legend.
    await tester.tap(find.byKey(const Key('minimap')));
    await run(1);
    await shot('11-mapa');
    debugPrint('SHOT done');
  });
}
