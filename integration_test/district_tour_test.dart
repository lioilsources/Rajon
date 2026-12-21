import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// Districts and influence (plan M9a): win a district, see the message and the
/// pause line, then the big map tinted by influence and with the layer off.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots;
/// `SHOT <name>` marks each one.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('district tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    // A new game starts in the wardrobe (plan Z4).
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final sim = debugCurrentGame.value!.sim;
    final inf = sim.influence;

    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> shot(String name) async {
      debugPrint('SHOT $name');
      await run(hold.toDouble());
    }

    await run(2);
    sim.clock = 13 / 24 * Balance.dayLength;
    // Some districts won, some lost to the gang, the rest in between.
    final ids = [for (final d in inf.map.districts) d.id];
    const set = {'dejvice': 72.0, 'hanspaulka': 45.0, 'podbaba': 5.0, 'lysolaje': 0.0, 'orechovka': 61.0};
    for (final e in set.entries) {
      inf.values[ids.indexOf(e.key)] = e.value;
    }
    // Win the district the player stands in: the message comes up.
    final here = sim.players.first.pos;
    final i = inf.at(here);
    inf.values[i] = Balance.influenceOwned - 1;
    inf.add(here, 5);
    expect(sim.events.any((e) => e.kind == SimEventKind.districtWon), isTrue);
    await tester.pump(const Duration(milliseconds: 16));
    await shot('ctvrt-vyhrana');

    await tester.tap(find.byKey(const Key('pause')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pauseDistrict')), findsOneWidget);
    await shot('pauza-ctvrt');
    await tester.tap(find.byKey(const Key('resume')));
    await run(0.5);

    await tester.tap(find.byKey(const Key('minimap')));
    await run(1);
    expect(find.byKey(const Key('districtsSwitch')), findsOneWidget);
    await shot('mapa-ctvrti');
    await tester.tap(find.byKey(const Key('districtsSwitch')));
    await run(0.5);
    await shot('mapa-bez-ctvrti');
    await tester.tap(find.byKey(const Key('districtsSwitch')));
    await run(0.3);
    debugPrint('SHOT done');
  });
}
