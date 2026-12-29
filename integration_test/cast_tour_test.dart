import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';
import 'package:rajon/ui/wardrobe_screen.dart';

/// The cast (plan Z4b): picking a face in the wardrobe, the portrait in subtitles and on
/// the "Wanted" poster, the rival gang's tags and jackets, then the player's own tag and
/// flag once the district is theirs.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('cast tour', (tester) async {
    Future<void> frames([int n = 12]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    app.main();
    for (var i = 0; i < 200 && find.byKey(const Key('newGame')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('newGame')));
    await frames(20);
    expect(find.byType(WardrobeScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('face_kofi')));
    await frames(20);
    debugPrint('SHOT satna-tvar');
    await tester.pump(Duration(seconds: hold));

    await tester.tap(find.byKey(const Key('wardrobeTabGang')));
    await frames(12);
    await tester.tap(find.byKey(const Key('gangA_9')));
    await tester.tap(find.byKey(const Key('gangEmblem_0')));
    await frames(4);
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;
    expect(sim.wardrobe.face(0), 'kofi');
    final p = sim.players.first..hp = 1e6;

    // The nearest place that carries a tag: the player stands across the street from it.
    final sites = sim.world!.sites;
    var best = -1;
    for (var i = 0; i < sites.length; i++) {
      final s = sites[i];
      if ((s.pos.x * 7.3 + s.pos.y * 3.1).floor().isOdd) continue;
      if (best < 0 || (s.door - p.pos).length < (sites[best].door - p.pos).length) best = i;
    }
    final site = sites[best];
    final out = site.door - site.pos;
    final n = out * (1 / math.max(0.1, out.length));
    p.pos = site.door + n * 6;
    p.heading = math.atan2(-n.x, n.y);
    await frames(40);

    // Two of the rival gang (kept quiet, so no shout covers the subtitle), a poster with
    // the player's portrait and a subtitle with it.
    sim.law.posters.add(sim.influence.at(site.pos));
    for (var k = 0; k < 2; k++) {
      sim.combat.actors.add(
        Actor(980 + k, ActorKind.hostile, p.pos + Vec2(-3 + 6.0 * k, -2), Balance.hostileHp, WeaponKind.pistol)
          ..heading = math.pi
          ..shoutCool = 1e9,
      );
    }
    await frames(20);
    game.sound.quip.value = 'quipCarjack1';
    await frames(4);
    expect(find.byKey(const Key('quipPortrait')), findsOneWidget);
    debugPrint('SHOT ulice-ruka');
    await tester.pump(Duration(seconds: hold));

    // The district is the player's now, and the base stands by the place.
    sim.influence.values[sim.influence.at(site.pos)] = Balance.influenceMax;
    sim.base.site = best;
    sim.law.posters.clear();
    sim.combat.actors.removeWhere((a) => a.id >= 980);
    for (final k in [0, 1]) {
      sim.combat.addCrew(k).pos = p.pos + Vec2(-1.5 + 3.0 * k, 1.5);
    }
    await frames(20);
    debugPrint('SHOT ulice-gang');
    await tester.pump(Duration(seconds: hold));
    Settings.sound.value = false;
    await frames(40);
  });
}
