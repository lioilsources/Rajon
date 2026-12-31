import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/look/recipe.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/traffic/pedestrians.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/game/map_assets.dart';
import 'package:rajon/game/net/net_session.dart';
import 'package:rajon/game/rajon_game.dart';
import 'package:rajon/l10n/app_localizations.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// "Na špiona" (plan Z6c): the host picks the mode and a district, blends in, takes the
/// second player (played by this test) down, kills a walker and sees the round end.
/// Needs a relay on this Mac: `cd server/relay && npm ci && npm run dev`
/// `SHOT <name>` marks screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('spy tour', timeout: const Timeout(Duration(minutes: 5)), (tester) async {
    NetSession.defaultUrl = 'ws://127.0.0.1:8098/ws';
    app.main();
    Future<void> until(bool Function() ok, String what) async {
      for (var i = 0; !ok(); i++) {
        if (i > 1200) {
          final texts = [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data];
          fail('waited too long for $what; on screen: $texts');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await until(() => find.byKey(const Key('netPlay')).evaluate().isNotEmpty, 'the title');
    // The music player's own frame callback would outlive the test.
    Settings.sound.value = false;
    for (var i = 0; i < hold * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(find.byKey(const Key('netPlay')));
    await until(() => find.byKey(const Key('netName')).evaluate().isNotEmpty, 'the network screen');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.enterText(find.byKey(const Key('netName')), 'Anna');
    // The keyboard may lie over the button.
    FocusManager.instance.primaryFocus?.unfocus();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.ensureVisible(find.byKey(const Key('netCreate')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('netCreate')));
    await until(() => find.byKey(const Key('netRoomCode')).evaluate().isNotEmpty, 'the room');
    FocusManager.instance.primaryFocus?.unfocus();

    final code = tester.widget<SelectableText>(find.byKey(const Key('netRoomCode'))).data!;
    final bot = NetSession(name: 'Bob', room: code, face: 'kofi', look: Recipe.random(3));
    await until(() => find.byKey(const Key('netPlayer1')).evaluate().isNotEmpty, 'the second player');

    Future<void> pumps(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await pumps(10);
      await tester.tap(find.byKey(Key(key)));
      await pumps(30);
    }

    final l = AppLocalizations.of(tester.element(find.byKey(const Key('netMode'))));
    await tester.ensureVisible(find.text(l.modeSpy));
    await tester.tap(find.text(l.modeSpy));
    await pumps(30);
    expect(find.text(l.spyRules), findsOneWidget);
    await tap('netDistrict');
    await tester.tap(find.text(l.districtBaba).last);
    await pumps(40);
    debugPrint('SHOT volba-rezimu');
    await pumps(hold * 60);

    final map = await MapAssets.load();
    await tap('netStart');
    await until(() => bot.phase == NetPhase.playing, 'the start');
    final Lockstep other = bot.begin(RajonGame.newSim(map, seed: bot.start!.seed));
    await until(() => debugCurrentGame.value != null, 'the game');
    final game = debugCurrentGame.value!;
    // Upright, as on most phones (a simulator's controller lets it lie on its side).
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    var press = PlayerIntent.idle;
    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        while (other.tick <= game.net!.tick && other.step(press)) {}
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> inBoth(void Function(Sim sim) change) async {
      for (var i = 0; other.tick != game.net!.tick; i++) {
        if (i > 600) fail('the worlds never stood at the same tick');
        while (other.tick < game.net!.tick && other.step(press)) {}
        if (other.tick != game.net!.tick) await tester.pump(const Duration(milliseconds: 16));
      }
      change(game.sim);
      change(other.sim);
    }

    final spy = game.sim.spy!;
    await run(4);
    expect(spy.district, 'baba');
    expect(game.self.guise, isNotNull);
    expect(find.byKey(const Key('spyRules')), findsOneWidget);
    expect(find.byKey(const Key('btnVehicle')), findsNothing);
    debugPrint('SHOT zacatek');
    await run(hold.toDouble());

    // The map shows the area, and the second player only as one of the walkers.
    await tester.tap(find.byKey(const Key('minimap')));
    await run(2);
    debugPrint('SHOT mapa-oblasti');
    await run(hold.toDouble());
    await tester.pageBack();
    await run(10);

    // The second player walks right in front; one blow from behind.
    void behind(Sim sim) {
      sim
        ..dropGuise(sim.players[0])
        ..dropGuise(sim.players[1]);
      sim.players[1].heading = 0;
      sim.players[0]
        ..pos = sim.players[1].pos + const Vec2(0, 1.1)
        ..heading = 0;
    }

    Future<void> press_(String key) async {
      final g = await tester.startGesture(tester.getCenter(find.byKey(Key(key))));
      await run(0.2);
      await g.up();
      await run(0.4);
    }

    await inBoth(behind);
    await run(0.3);
    debugPrint('SHOT zezadu');
    await run(hold.toDouble());
    await inBoth((sim) {
      behind(sim);
      // Nobody else in between.
      sim.pedestrians.walkers.removeWhere((w) => (w.pos - sim.players[0].pos).length < 4);
    });
    await press_('btnFire');
    expect(spy.agents[0].score, Balance.spySilent);
    debugPrint('SHOT slozen');
    await run(hold.toDouble());

    // Blend in with the button.
    await press_('btnBlend');
    expect(game.self.guise, isNotNull);
    await run(2);
    debugPrint('SHOT splynuti');
    await run(hold.toDouble());

    // A walker by mistake.
    await inBoth((sim) {
      sim.dropGuise(sim.players[0]);
      final p = sim.players[0]..heading = 0;
      sim.pedestrians.walkers.removeWhere((w) => (w.pos - p.pos).length < 4);
      sim.pedestrians.addRunner(p.pos + const Vec2(0, -1), p.pos, sim.collision)
        ..mode = WalkerMode.route
        ..hp = 1;
    });
    await press_('btnFire');
    expect(spy.agents[0].score, Balance.spySilent - Balance.spyWrong);
    expect(spy.shown(0), isTrue);
    debugPrint('SHOT prozrazen');
    await run(hold.toDouble());

    await inBoth((sim) => sim.spy!.left = 0.5);
    await run(1.5);
    expect(find.byKey(const Key('spyResults')), findsOneWidget);
    debugPrint('SHOT konec-kola');
    await run(hold.toDouble());
    expect(bot.drifted, isEmpty);
    bot.dispose();
    await until(() => game.sim.players.length == 1, 'the second player to go');
    await pumps(60);
  });
}
