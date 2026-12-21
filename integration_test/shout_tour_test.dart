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

/// Shouts (plan Z5c): a hostile spots the player and calls out; the line shows as a subtitle.
///
/// TOUR_HOLD (seconds, default 1) keeps each view still for screenshots; `SHOT <name>` marks each.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const hold = int.fromEnvironment('TOUR_HOLD', defaultValue: 1);

  testWidgets('shout tour', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 200 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim..clock = 13 / 24 * Balance.dayLength;
    final p = sim.players.first;
    await tester.pump(const Duration(seconds: 1));

    // A hostile a few metres off, facing the player: it shouts as it spots them.
    sim.combat.actors.add(
      Actor(990, ActorKind.hostile, p.pos + const Vec2(2, -7), Balance.hostileHp, WeaponKind.pistol)..heading = math.pi,
    );
    p.hp = 1e6;
    for (var i = 0; i < 300 && find.byKey(const Key('quipSubtitle')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byKey(const Key('quipSubtitle')), findsOneWidget);
    game.pauseEngine();
    await tester.pump(const Duration(milliseconds: 100));
    debugPrint('SHOT pokrik');
    await tester.pump(Duration(seconds: hold));
    game.resumeEngine();
    Settings.sound.value = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  });
}
