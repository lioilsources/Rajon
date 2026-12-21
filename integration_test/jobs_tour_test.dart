import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// A dispatch for screenshots: its panel with three jobs, then the marker and the arrow.
///
/// TOUR_HOLD (seconds, default 1) keeps each scene still for external screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('jobs tour', (tester) async {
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

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final dispatch = sim.world!.sites.firstWhere((s) => s.role == SiteRole.dispatch);
    sim.players.first.pos = dispatch.door;
    await run(1.5);
    await tester.tap(find.byKey(const Key('placeButton')));
    await run(0.6);
    expect(find.byKey(const Key('job_0')), findsOneWidget);
    await tester.pump(Duration(seconds: hold)); // scene 1: three offers
    await tester.tap(find.descendant(of: find.byKey(const Key('job_0')), matching: find.byType(FilledButton)));
    await run(1);
    expect(sim.jobs.active, isNotNull);
    expect(find.byKey(const Key('jobObjective')), findsOneWidget);
    await run(hold.toDouble()); // scene 2: the objective and the arrow to the marker
    sim.players.first.pos = sim.jobs.active!.target + const Vec2(6, 6);
    await run(1);
    await run(hold.toDouble()); // scene 3: at the marker
  });
}
