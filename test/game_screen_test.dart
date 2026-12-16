import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/tile_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/weather.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Regression: the debug overlay used to be notified from render, which
  // schedules a build during paint and throws.
  testWidgets('game loads the map and runs frames with the debug overlay', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    // Map loading uses real isolates and asset reads, which fake time does not drive.
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.byKey(const Key('game')), findsOneWidget);
    expect(find.byKey(const Key('minimap')), findsOneWidget);
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Let tile loads finish, then draw again with real tiles.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
    // Night (M7a.2).
    final game = debugCurrentGame.value!;
    game.sim.clock = 23 / 24 * Balance.dayLength;
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.renderer.light.glow, 1);
    // Next to the nearest street lamp from OSM: it shines (M7a.2).
    final p = game.sim.players.first;
    final lamps = [
      for (final t in game.renderer.tiles.tiles.values) ...t.data.props.where((q) => q.kind == PropKind.lamp),
    ];
    lamps.sort((a, b) => (Vec2(a.x, a.y) - p.pos).length.compareTo((Vec2(b.x, b.y) - p.pos).length));
    p.pos = Vec2(lamps.first.x + 2, lamps.first.y);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.renderer.drawnLamps, greaterThan(0));
    expect(tester.takeException(), isNull);
    // Winter snowfall (M8): flakes over the scene, snow on the ground, a sky icon by the clock.
    game.sim.clock = (Balance.seasonDays + 12 / 24) * Balance.dayLength;
    game.sim.weather
      ..sky = Sky.snow
      ..next = Sky.snow
      ..amount = 1
      ..snow = 0.6
      ..left = 1e9;
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.renderer.look.season, Season.winter);
    expect(game.renderer.look.snow, closeTo(0.6, 1e-9));
    expect(game.renderer.weatherPainter.flakes, greaterThan(100));
    expect(find.byKey(const Key('season_winter')), findsOneWidget);
    expect(find.byKey(const Key('sky_snow')), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Pause: Info turns place names on; carrying on closes the panel.
    await tester.tap(find.byKey(const Key('pause')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pausePanel')), findsOneWidget);
    expect(find.byKey(const Key('pauseDate')), findsOneWidget);
    // The district the player stands in, with the influence there (M9a).
    expect(find.byKey(const Key('pauseDistrict')), findsOneWidget);
    expect(find.textContaining('influence 20 %'), findsOneWidget);
    expect(find.textContaining('winter'), findsOneWidget);
    await tester.tap(find.byKey(const Key('infoSwitch')));
    await tester.pump();
    expect(Settings.info.value, isTrue);
    await tester.tap(find.byKey(const Key('resume')));
    // The game runs again and never settles: plain frames.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byKey(const Key('pausePanel')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
