import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/tile_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Day and night (plan M7 §3): the same street at noon, dusk, night and dawn;
/// then the setting off holds the endless dusk.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('day and night tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await Settings.setDayNight(true);
    await tester.tap(find.byKey(const Key('newGame')));
    // A new game starts in the wardrobe (plan Z4).
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final sim = debugCurrentGame.value!.sim;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await run(2);
    // Stand by the street lamp nearest the start.
    final game = debugCurrentGame.value!;
    final p = sim.players.first;
    final lamps = [
      for (final t in game.renderer.tiles.tiles.values) ...t.data.props.where((q) => q.kind == PropKind.lamp),
    ];
    lamps.sort((a, b) => (Vec2(a.x, a.y) - p.pos).length.compareTo((Vec2(b.x, b.y) - p.pos).length));
    p.pos = Vec2(lamps.first.x + 3, lamps.first.y - 6);
    await run(2);
    for (final (name, hour) in [('poledne', 12.0), ('soumrak', 19.0), ('noc', 23.0), ('svitani', 6.5)]) {
      sim.clock = hour / 24 * Balance.dayLength;
      await run(1);
      expect(sim.hour, closeTo(hour, 0.1));
      if (hour == 23) expect(game.renderer.drawnLamps, greaterThan(0));
      debugPrint('SHOT $name');
      await run(hold.toDouble());
    }
    await Settings.setDayNight(false);
    await run(1);
    expect(sim.dayNight, isFalse);
    expect(sim.darkness, Balance.duskDarkness);
    debugPrint('SHOT vypnuto');
    await run(hold.toDouble());
    await Settings.setDayNight(true);
  });
}
