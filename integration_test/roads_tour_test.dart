import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Wider roads, the higher camera and street names (dogfood 17. 12.): on foot at the start,
/// then driving along Evropská (two lanes each way) and a side street.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('roads tour', (tester) async {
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

    await run(3);
    debugPrint('SHOT pesky');
    await run(hold.toDouble());

    Future<void> driveOn(String street, String shot) async {
      final roads = sim.world!.roads;
      final e = roads.edges.where((e) => e.name == street).reduce((a, b) => a.points.length >= b.points.length ? a : b);
      final at = e.points[e.points.length ~/ 2];
      final dir = e.points.last - e.points.first;
      final car = sim.addVehicle(VehicleKind.sedan, at, Sim.headingOf(dir));
      p
        ..vehicleId = car.id
        ..atHelm = true
        ..pos = car.pos;
      await run(4);
      expect(game.renderer.streetLabels.where((l) => l.current).map((l) => l.name), [street]);
      debugPrint('SHOT $shot');
      await run(hold.toDouble());
    }

    await driveOn('Evropská', 'evropska');
    await driveOn('Na Hanspaulce', 'na-hanspaulce');
  });
}
