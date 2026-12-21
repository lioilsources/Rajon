import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// A slow tour for screenshots and a frame-time smoke test: stand at the start,
/// walk, then fly the debug camera at 30 m/s over the map.
///
/// TOUR_HOLD (seconds, default 1) keeps each scene still for external screenshots.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('tour', (tester) async {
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

    Future<void> run(Vec2 move, double seconds) async {
      game.touch.move = move;
      final frames = (seconds * 60).round();
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.touch.move = Vec2.zero;
    }

    Future<void> still() => run(Vec2.zero, hold.toDouble());

    await run(Vec2.zero, 1); // tiles arrive
    await still(); // scene 1: the start
    await run(const Vec2(0, -1), 4); // walk north
    await still(); // scene 2
    // Into the nearest parked car, then drive.
    final sim = game.sim;
    final player = sim.players.first;
    final car = (sim.vehicles.where((v) => !v.spec.boat).toList()
          ..sort((a, b) => (a.pos - player.pos).length.compareTo((b.pos - player.pos).length)))
        .first;
    player.pos = car.local(0, car.spec.width / 2 + 0.8);
    Future<void> press(void Function(bool) set) async {
      set(true);
      await tester.pump(const Duration(milliseconds: 50));
      set(false);
      await tester.pump(const Duration(milliseconds: 50));
    }

    await press((v) => game.touch.vehicle = v);
    await still(); // scene 3: in the car
    await run(car.forward, 4); // drive ahead
    await still(); // scene 4: driving, wider view
    await press((v) => game.touch.vehicle = v);
    // On the ferry deck.
    final ferry = sim.vehicles.firstWhere((v) => v.kind == VehicleKind.ferry);
    player
      ..vehicleId = ferry.id
      ..atHelm = false
      ..deckAlong = 0
      ..deckAcross = 0;
    await still(); // scene 5: the ferry
    final boat = sim.vehicles.firstWhere((v) => v.kind == VehicleKind.boat);
    player
      ..vehicleId = boat.id
      ..atHelm = true;
    await still(); // scene 6: a boat at its berth
    // Frame timings from the engine (works without the VM service, which the
    // macOS sandbox blocks).
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);
    game.flyMode.value = true;
    await run(const Vec2(0.3, -0.95), 10); // fly towards Baba at 30 m/s
    await still(); // scene 3
    game.flyMode.value = false;
    await tester.pump(const Duration(milliseconds: 100));
    SchedulerBinding.instance.removeTimingsCallback(collect);
    binding.reportData = {'fly': summarize(timings)};
    debugPrint('PERF fly ${summarize(timings)}');
    // Streets with typical buildings (Baba villas, Dejvice blocks, Hanspaulka),
    // each held still for screenshots. World metres from tool/map output.
    for (final p in const [
      Vec2(-168.1, -506.7), // Na Ostrohu, Baba
      Vec2(-371.4, -325.9), // Průhledová, Baba
      Vec2(367.5, 1401.8), // Kafkova, Dejvice
      Vec2(357.8, 703.1), // Jugoslávských partyzánů
      Vec2(-725.9, 649.4), // Šárecká, Hanspaulka
    ]) {
      game.debugLookAt(p);
      await still();
    }
    expect(tester.takeException(), isNull);
  });
}

/// Build and raster times in milliseconds: average, 90th percentile, worst, and
/// how many frames missed 16.6 ms.
Map<String, Object> summarize(List<FrameTiming> t) {
  Map<String, Object> stats(List<double> ms) {
    if (ms.isEmpty) return {};
    final s = [...ms]..sort();
    return {
      'avg': (s.reduce((a, b) => a + b) / s.length).toStringAsFixed(2),
      'p90': s[(s.length * 0.9).floor().clamp(0, s.length - 1)].toStringAsFixed(2),
      'max': s.last.toStringAsFixed(2),
      'over16': s.where((v) => v > 16.6).length,
    };
  }

  return {
    'frames': t.length,
    'build': stats([for (final f in t) f.buildDuration.inMicroseconds / 1000]),
    'raster': stats([for (final f in t) f.rasterDuration.inMicroseconds / 1000]),
  };
}
