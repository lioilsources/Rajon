import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/net/net_session.dart';

/// Two games in real time through a deployed relay, with how smoothly it went:
///
///   LIVE_RELAY=wss://HOST/ws flutter test test/net/live_relay_test.dart
void main() {
  final url = Platform.environment['LIVE_RELAY'];

  test(
    'a minute through the deployed relay',
    () async {
      Future<void> until(bool Function() ok, String what) async {
        for (var i = 0; !ok(); i++) {
          if (i > 1500) fail('waited too long for $what');
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      Sim newSim(int seed) {
        final w = WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));
        return Sim(seed: seed, world: w, collision: CollisionMap.fromBarriers(w.barriers), spawn: w.places['spawn']!);
      }

      final a = NetSession(name: 'Test A', url: url);
      addTearDown(a.dispose);
      await until(() => a.phase == NetPhase.lobby, 'the room (${a.error})');
      final b = NetSession(name: 'Test B', url: url, room: a.code);
      addTearDown(b.dispose);
      await until(() => a.canStart, 'both in the room');
      await Future<void>.delayed(const Duration(seconds: 5)); // the round trips settle
      a.startGame(const NetStart(seed: 3, dayNight: true, weather: true));
      await until(() => a.phase == NetPhase.playing && b.phase == NetPhase.playing, 'the start');

      final games = <Lockstep, Random>{a.begin(newSim(3)): Random(1), b.begin(newSim(3)): Random(2)};
      final stalls = {for (final g in games.keys) g: 0};
      var longest = 0, run = 0;
      final clock = Stopwatch()..start();
      const seconds = 60;
      for (var due = 0; due < seconds * Balance.ticksPerSecond; due++) {
        for (final MapEntry(key: g, value: r) in games.entries) {
          final went = g.step(
            PlayerIntent(
              move: Vec2(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1).clampedToUnit(),
              fire: r.nextInt(5) == 0,
              vehicle: r.nextInt(300) == 0,
            ),
          );
          if (!went) stalls[g] = stalls[g]! + 1;
          if (g.me == 0) run = went ? 0 : run + 1;
          longest = max(longest, run);
        }
        final wait = Duration(microseconds: (due + 1) * 1000000 ~/ Balance.ticksPerSecond) - clock.elapsed;
        await Future<void>.delayed(wait.isNegative ? Duration.zero : wait);
      }
      // ignore: avoid_print
      print(
        'rtt ${[for (final p in a.players) p.rtt]} ms, delay ${games.keys.first.delay} ticks, '
        'ticks ${[for (final g in games.keys) g.tick]} of ${seconds * Balance.ticksPerSecond}, '
        'stalled ${stalls.values.toList()}, longest $longest ticks',
      );
      expect([a.error, b.error, a.drifted.length, b.drifted.length], [null, null, 0, 0]);
      expect(games.keys.first.tick, greaterThan(seconds * Balance.ticksPerSecond * 0.9));
    },
    skip: url == null ? 'set LIVE_RELAY' : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
