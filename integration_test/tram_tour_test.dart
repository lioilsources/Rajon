import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/rail_graph.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Trams and trains (plan M7 §4): a tram comes to a stop, the player gets on,
/// rides to the next stop and gets off; then a train at night.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('tram tour', (tester) async {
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

    Future<void> press() async {
      game.touch.vehicle = true;
      await run(0.1);
      game.touch.vehicle = false;
      await run(0.1);
    }

    // A tram line and a stop on it; the player waits beside it.
    final li = sim.rail.lines.indexWhere((l) => l.kind == RailKind.tram && l.stops.length > 3);
    final line = sim.rail.lines[li];
    final stop = line.stops[2];
    final d = line.path.dirAt(stop);
    p.pos = line.path.at(stop - 8) + Vec2(-d.y, d.x) * 3.2;
    await run(2);
    final t = sim.rail.addTrain(sim, li, stop - 90);
    for (var i = 0; i < 60 * 30 && t.dwell <= 2; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(t.speed, 0);
    debugPrint('SHOT tram-zastavka');
    await run(hold.toDouble());
    p.pos = t.cars.first.local(0, t.cars.first.spec.width / 2 + 0.8);
    await press();
    expect(sim.rail.trainOf(p.vehicleId), same(t));
    // Ride to the next stop.
    await run(4);
    expect(t.speed, greaterThan(1));
    debugPrint('SHOT tram-jizda');
    await run(hold.toDouble());
    for (var i = 0; i < 60 * 120 && !(t.speed == 0 && t.dwell > 2); i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await press();
    expect(p.vehicleId, isNull);
    debugPrint('SHOT tram-vystup');
    await run(hold.toDouble());

    // A train at night by a level crossing, if the map has one.
    final ti = sim.rail.lines.indexWhere((l) => l.kind == RailKind.train && l.gates.isNotEmpty);
    if (ti >= 0) {
      sim.clock = 23 / 24 * Balance.dayLength;
      final tl = sim.rail.lines[ti];
      final (gs, gid) = tl.gates.first;
      final gd = tl.path.dirAt(gs);
      p.pos = tl.path.at(gs - 12) + Vec2(-gd.y, gd.x) * 9;
      await run(2);
      final train = sim.rail.addTrain(sim, ti, gs - 150);
      train.speed = Balance.trainCruise;
      for (var i = 0; i < 60 * 20 && train.s < gs + 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(sim.gateClosed(gid), isTrue);
      debugPrint(
        'train at ${train.cars.map((c) => (c.pos - p.pos).length.round()).toList()} cam ${(game.cameraPos.value - p.pos).length.round()} p ${p.pos}',
      );
      debugPrint('SHOT vlak-noc');
      await run(hold.toDouble());
    }
  });
}
