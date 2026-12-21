import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Readability (plan Z1): the weapon bar and the weapon in hand, house and wall edges,
/// kerbs, the speedometer and the pump arrow when the tank runs low.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('readability tour', (tester) async {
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

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    // On foot with a submachine gun among houses and garden walls.
    p.ammo[WeaponKind.smg] = 60;
    await tester.tap(find.byKey(const Key('weaponSlot1')));
    await run(3);
    expect(p.weaponSlot, 1);
    debugPrint('SHOT pesky-zbran');
    await run(hold.toDouble());

    // Driving on Evropská with little fuel: speedometer and the pump arrow.
    final e = sim.world!.roads.edges
        .where((e) => e.name == 'Evropská')
        .reduce((a, b) => a.points.length >= b.points.length ? a : b);
    final at = e.points[e.points.length ~/ 2];
    final car = sim.addVehicle(
      VehicleKind.sedan,
      at,
      Sim.headingOf(e.points.last - e.points.first),
      fuel: Balance.lowFuel - 2,
    );
    p
      ..vehicleId = car.id
      ..atHelm = true
      ..pos = car.pos;
    car.speed = 14;
    await run(2);
    expect(find.byKey(const Key('speedometer')), findsOneWidget);
    expect(game.renderer.fuelTarget, isNotNull);
    expect(sim.world!.sites.where((s) => s.role == SiteRole.fuel).length, greaterThanOrEqualTo(6));
    debugPrint('SHOT jizda-tachometr');
    await run(hold.toDouble());

    // Out of the car with the sound off, so the radio's player stops before the tree goes.
    Settings.sound.value = false;
    p
      ..vehicleId = null
      ..atHelm = false;
    await run(1);
  });
}
