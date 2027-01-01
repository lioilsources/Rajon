import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/law/law.dart';
import 'package:rajon/core/look/recipe.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/game/map_assets.dart';
import 'package:rajon/game/net/net_session.dart';
import 'package:rajon/game/rajon_game.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';
import 'package:rajon/ui/hud.dart';

/// A network game (plan Z6b): the app opens a room, a second player (played by this test
/// in the same process) enters its code, both walk the streets and the second one leaves.
/// The room is one over Wi-Fi, so no relay is needed; the second player comes in through
/// this device's own address in the network.
/// `SHOT <name>` marks screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('network tour', timeout: const Timeout(Duration(minutes: 5)), (tester) async {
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
    debugPrint('SHOT titul');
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
    debugPrint('SHOT zalozeni');
    for (var i = 0; i < hold * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.ensureVisible(find.byKey(const Key('netCreateLan')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('netCreateLan')));
    await until(() => find.byKey(const Key('netRoomCode')).evaluate().isNotEmpty, 'the room');
    FocusManager.instance.primaryFocus?.unfocus();

    final code = tester.widget<SelectableText>(find.byKey(const Key('netRoomCode'))).data!;
    final bot = NetSession(name: 'Bob', room: code, face: 'kofi', look: Recipe.random(3));
    await until(() => find.byKey(const Key('netPlayer1')).evaluate().isNotEmpty, 'the second player');
    debugPrint('SHOT mistnost');
    for (var i = 0; i < hold * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final map = await MapAssets.load();
    // On its side the button is below the edge.
    await tester.ensureVisible(find.byKey(const Key('netStart')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('netStart')));
    await until(() => bot.phase == NetPhase.playing, 'the start');
    final Lockstep other = bot.begin(RajonGame.newSim(map, seed: bot.start!.seed));
    await until(() => debugCurrentGame.value != null, 'the game');
    final game = debugCurrentGame.value!;

    var press = const PlayerIntent(move: Vec2(1, 0));
    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        while (other.tick <= game.net!.tick && other.step(press)) {}
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await run(3);
    expect(game.net!.tick, greaterThan(100));
    press = const PlayerIntent(aimDir: Vec2(-1, 0));
    await run(1);
    expect(find.byKey(const Key('netPlayers')), findsOneWidget);
    debugPrint('SHOT hra-po-siti');
    await run(hold.toDouble());

    // Caught by the police: the same officer in both worlds, at the same tick.
    Future<void> inBoth(void Function(Sim sim) change) async {
      for (var i = 0; other.tick != game.net!.tick; i++) {
        if (i > 600) fail('the worlds never stood at the same tick');
        while (other.tick < game.net!.tick && other.step(press)) {}
        if (other.tick != game.net!.tick) await tester.pump(const Duration(milliseconds: 16));
      }
      change(game.sim);
      change(other.sim);
    }

    void officerBy(Sim sim, int player) {
      final p = sim.players[player];
      sim.law.crime(Crime.walkerKilled, p.pos, seen: true);
      sim.combat.spawnActor(ActorKind.cop, p.pos + const Vec2(1, 0), hp: Balance.copHp);
    }

    // The second player is held: the level shows here too, the panel does not.
    press = PlayerIntent.idle;
    await inBoth((sim) => officerBy(sim, 1));
    for (var i = 0; game.sim.law.arrest == null; i++) {
      if (i > 60) fail('the second player was not caught');
      await run(0.1);
    }
    expect(game.sim.law.arrest!.player, same(game.sim.players[1]));
    await run(0.5);
    expect(find.byType(WantedStars), findsOneWidget);
    expect(find.byKey(const Key('arrestPanel')), findsNothing);
    debugPrint('SHOT chycen-druhy');
    await run(hold.toDouble());
    press = const PlayerIntent(arrest: ArrestChoice.surrender);
    await run(0.1);
    press = PlayerIntent.idle;
    await run(1);
    expect(game.sim.law.wanted, 0);

    // Now this device's player: the panel, and the answer reaches both worlds.
    await inBoth((sim) => officerBy(sim, 0));
    for (var i = 0; find.byKey(const Key('arrestPanel')).evaluate().isEmpty; i++) {
      if (i > 60) fail('no arrest panel');
      await run(0.1);
    }
    await run(0.5);
    debugPrint('SHOT chycen');
    await run(hold.toDouble());
    await tester.tap(find.byKey(const Key('arrestSurrender')));
    await run(1.5);
    expect(find.byKey(const Key('arrestPanel')), findsNothing);
    expect((game.sim.law.wanted, other.sim.law.wanted), (0, 0));
    expect(bot.drifted, isEmpty);

    // The pause panel does not stop the others.
    final before = game.net!.tick;
    await tester.tap(find.byKey(const Key('pause')));
    await run(1.5);
    expect(game.net!.tick, greaterThan(before + 30));
    debugPrint('SHOT pauza');
    await run(hold.toDouble());
    // On its side the panel scrolls; the button may be below the edge.
    await tester.ensureVisible(find.byKey(const Key('resume')));
    await run(0.3);
    await tester.tap(find.byKey(const Key('resume')));
    await run(1);
    expect(bot.drifted, isEmpty);

    // Nothing from the second player: the game stands and says for whom.
    await until(() => find.byKey(const Key('netWait')).evaluate().isNotEmpty, 'the waiting note');
    debugPrint('SHOT ceka-se');
    for (var i = 0; i < hold * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    bot.dispose();
    await until(() => game.sim.players.length == 1, 'the second player to go');
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Bob left').evaluate().length + find.text('Bob: odchod ze hry').evaluate().length, 1);
    debugPrint('SHOT odchod');
    for (var i = 0; i < hold * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  });
}
