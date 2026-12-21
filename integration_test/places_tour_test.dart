import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Places for screenshots: a sign over a workshop, its door, its panel.
///
/// TOUR_HOLD (seconds, default 1) keeps each scene still for external screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('places tour', (tester) async {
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
    final p = sim.players.first;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final shop = sim.world!.sites.firstWhere((s) => s.role == SiteRole.workshop);
    final car = sim.addVehicle(VehicleKind.sedan, shop.door, 0, fuel: 30)..dirt = 0.6;
    car.hp = car.spec.hp * 0.6;
    p
      ..pos = shop.door
      ..vehicleId = car.id
      ..atHelm = true;
    await run(1.5);
    await run(hold.toDouble()); // scene 1: at the workshop door
    expect(find.byKey(const Key('placeButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('placeButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('placePanel')), findsOneWidget);
    await tester.tap(find.byKey(const Key('buy_repair_0')));
    await tester.pump();
    expect(car.hp, car.spec.hp);
    await tester.pump(Duration(seconds: hold)); // scene 2: the panel after a repair
    await tester.tap(find.byKey(const Key('placeClose')));
    // The game runs again: plain frames, it never settles.
    await run(1);
    expect(find.byKey(const Key('placePanel')), findsNothing);
  });
}
