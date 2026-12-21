import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/main.dart' as app;
import 'package:rajon/ui/game_screen.dart';

/// M6 soak: plays on its own for SOAK_MINUTES (default 2; the plan asks for 30
/// on each reference phone) and reports frame times and memory once a minute.
///
/// Passes when nothing threw and the memory at the end is within
/// SOAK_GROWTH_MB (default 60) of the memory after the first minute.
///
///   flutter drive --profile -d PHONE --driver=test_driver/integration_test.dart \
///     --target=integration_test/soak_test.dart --dart-define=SOAK_MINUTES=30
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const minutes = int.fromEnvironment('SOAK_MINUTES', defaultValue: 2);
  const growthMb = int.fromEnvironment('SOAK_GROWTH_MB', defaultValue: 60);

  testWidgets('soak', timeout: const Timeout(Duration(minutes: minutes + 5)), (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('newGame')));
    // A new game starts in the wardrobe (plan Z4).
    for (var i = 0; i < 40 && find.byKey(const Key('wardrobeStart')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('wardrobeStart')));
    for (var i = 0; i < 400 && debugCurrentGame.value == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final game = debugCurrentGame.value!;
    final sim = game.sim;
    final t = game.touch;
    final p = sim.players.first;

    double rssMb() => ProcessInfo.currentRss / (1024 * 1024);
    final report = <Map<String, Object>>[];
    double? baseline;

    // One "second" of scripted play: a pattern that walks, boards, drives,
    // turns, shoots and switches weapons, so every system gets exercised.
    var second = 0;
    Future<void> playSecond() async {
      final phase = second % 40;
      t
        ..move = _dir(second)
        ..fire = phase % 5 == 0
        ..vehicle = phase == 10 || phase == 30
        ..nextWeapon = phase == 20
        ..jump = phase == 35;
      for (var f = 0; f < 60; f++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (f == 2) {
          t
            ..vehicle = false
            ..nextWeapon = false
            ..jump = false;
        }
      }
      // Keep ammunition and health topped up so play goes on.
      p.hp = p.hp < 60 ? 200 : p.hp;
      for (final w in handWeapons) {
        p.ammo[w] = (p.ammo[w] ?? 0) < 5 ? 50 : p.ammo[w]!;
      }
      second++;
    }

    for (var m = 0; m < minutes; m++) {
      game.stats.resetPeaks();
      for (var s = 0; s < 60; s++) {
        await playSecond();
      }
      final rss = rssMb();
      baseline ??= rss;
      report.add({
        'minute': m + 1,
        'rssMb': rss.round(),
        'stepMs': double.parse(game.stats.stepMs.toStringAsFixed(2)),
        'drawMs': double.parse(game.stats.drawMs.toStringAsFixed(2)),
        'peakStepMs': double.parse(game.stats.peakStepMs.toStringAsFixed(2)),
        'peakDrawMs': double.parse(game.stats.peakDrawMs.toStringAsFixed(2)),
        'vehicles': sim.vehicles.length,
        'shots': sim.combat.shots.length,
        'figures': game.renderer.drawnFigures,
      });
      // ignore: avoid_print
      print('soak ${report.last}');
      expect(tester.takeException(), isNull);
    }
    binding.reportData = {'soak': report};
    // Leave to the title, which stops the engine sound and frees the game.
    await tester.tap(find.byKey(const Key('pause')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('quit')));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final grew = rssMb() - baseline!;
    expect(grew, lessThan(growthMb), reason: 'memory grew by ${grew.round()} MB');
  });
}

/// Steering pattern: changes direction every 7 seconds.
Vec2 _dir(int second) {
  const dirs = [Vec2(1, 0), Vec2(0, 1), Vec2(-1, 0), Vec2(0, -1), Vec2(0.7, 0.7)];
  return dirs[(second ~/ 7) % dirs.length];
}
