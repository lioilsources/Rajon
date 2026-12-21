import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';
import 'package:rajon/ui/wardrobe_screen.dart';

/// The wardrobe (plan Z4): a look and a gang before the first game, the crew in the gang's
/// colours on the street, and dressing one of them.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('wardrobe tour', (tester) async {
    Future<void> frames([int n = 12]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> tapKey(String key) async {
      final f = find.byKey(Key(key));
      await tester.ensureVisible(f.last);
      await frames(4);
      await tester.tap(f.last);
      await frames(4);
    }

    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    await frames(20);
    expect(find.byType(WardrobeScreen), findsOneWidget);

    for (final k in [
      'look_hair_style_mohawk',
      'look_hair_color_blue',
      'look_outfit_leather',
      'look_glasses_sunglasses',
    ]) {
      await tapKey(k);
    }
    debugPrint('SHOT satna-postava');
    await tester.pump(Duration(seconds: hold));

    await tapKey('wardrobeTabGang');
    await tester.enterText(find.byKey(const Key('gangName')), 'Dejvičtí');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
    await frames(10);
    await tapKey('gangA_3');
    await tapKey('gangB_2');
    await tapKey('gangEmblem_1');
    FocusManager.instance.primaryFocus?.unfocus();
    await frames(10);
    debugPrint('SHOT satna-gang');
    await tester.pump(Duration(seconds: hold));

    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;
    expect(sim.wardrobe.gang.name, 'Dejvičtí');
    expect(sim.wardrobe.player(0)['hair_style'], 'mohawk');

    // Three of the crew beside the player, in the gang's colours.
    await frames(20);
    final p = sim.players.first;
    final crew = [
      for (final n in [0, 1, 2]) sim.combat.addCrew(n),
    ];
    await frames(10);
    for (final (k, a) in crew.indexed) {
      a
        ..pos = p.pos + Vec2(-2.2 + k * 2.2, 2)
        ..heading = 0;
    }
    await tester.pump(const Duration(milliseconds: 16));
    game.pauseEngine();
    await frames(2);
    debugPrint('SHOT parta');
    await tester.pump(Duration(seconds: hold));
    game.resumeEngine();

    // Dressing one of them, as from the bar.
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    game.pauseEngine();
    nav.push(
      MaterialPageRoute<bool>(
        builder: (_) => WardrobeScreen(wardrobe: sim.wardrobe, crew: [for (final a in sim.combat.crew) a.name], tab: 2),
      ),
    );
    await frames(20);
    await tapKey('crewMember_1');
    await tapKey('look_headwear_beanie');
    expect(sim.wardrobe.crewMember(1)['headwear'], 'beanie');
    debugPrint('SHOT satna-parta');
    await tester.pump(Duration(seconds: hold));
    await tapKey('wardrobeDone');
    game.resumeEngine();
    Settings.sound.value = false;
    await frames(40);
  });
}
