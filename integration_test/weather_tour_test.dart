import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/tile_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/weather.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Seasons and weather (plan M8): the same street at noon in each season,
/// then rain at night, a storm, fog and snowfall with snow on the ground.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('weather tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await Settings.setDayNight(true);
    await Settings.setWeather(true);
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
    final w = sim.weather;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    void at(Season season, double hour) {
      final seasons = (season.index - Balance.newGameSeason.index) % Season.values.length;
      sim.clock = (seasons * Balance.seasonDays + 2 + hour / 24) * Balance.dayLength;
    }

    void sky(Sky s, {double snow = 0}) {
      w
        ..sky = s
        ..next = s
        ..amount = s == Sky.clear ? 0 : 1
        ..left = 1e9
        ..snow = snow;
    }

    Future<void> shot(String name) async {
      debugPrint('SHOT $name');
      await run(hold.toDouble());
    }

    await run(2);
    // Stand among the most trees in sight, where the season shows.
    final p = sim.players.first;
    for (var round = 0; round < 3; round++) {
      final trees = [
        for (final t in game.renderer.tiles.tiles.values) ...t.data.props.where((q) => q.kind == PropKind.tree),
      ];
      if (trees.isEmpty) break;
      int around(PropData a) => trees.where((b) => (Vec2(a.x - b.x, a.y - b.y)).length < 14).length;
      trees.sort((a, b) => around(b).compareTo(around(a)));
      p.pos = Vec2(trees.first.x, trees.first.y + 4);
      await run(2);
    }
    for (final s in Season.values) {
      at(s, 12);
      sky(Sky.clear);
      await run(1);
      expect(sim.season, s);
      expect(game.renderer.look.season, s);
      await shot('obdobi-${s.name}');
    }

    // Rain at night by the nearest street lamp: it mirrors in the wet road.
    final lamps = [
      for (final t in game.renderer.tiles.tiles.values) ...t.data.props.where((q) => q.kind == PropKind.lamp),
    ];
    lamps.sort((a, b) => (Vec2(a.x, a.y) - p.pos).length.compareTo((Vec2(b.x, b.y) - p.pos).length));
    final park = p.pos;
    p.pos = Vec2(lamps.first.x + 3, lamps.first.y - 6);
    at(Season.autumn, 22);
    sky(Sky.rain);
    await run(2);
    expect(game.renderer.weatherPainter.drops, greaterThan(100));
    expect(game.renderer.drawnReflections, greaterThan(0));
    await shot('dest-noc');

    p.pos = park;
    await run(1);
    at(Season.summer, 16);
    sky(Sky.storm);
    w.flash = 1;
    await run(0.1);
    game.pauseEngine();
    debugPrint('SHOT bourka');
    await tester.pump(const Duration(seconds: hold));
    game.resumeEngine();

    at(Season.autumn, 7.5);
    sky(Sky.fog);
    await run(1);
    await shot('mlha');

    at(Season.winter, 11);
    sky(Sky.snow, snow: 0.8);
    await run(1);
    expect(game.renderer.weatherPainter.flakes, greaterThan(100));
    expect(game.renderer.look.snow, closeTo(0.8, 0.01));
    expect(sim.physics.grip, lessThan(0.6));
    await shot('snih');

    await Settings.setWeather(false);
    await run(1);
    expect(game.renderer.weatherPainter.flakes, 0);
    await shot('vypnuto');
    await Settings.setWeather(true);
  });
}
