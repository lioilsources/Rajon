import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/net/net_session.dart';

/// The whole way over the network (plan Z6b): two games through the real relay from
/// server/relay in the local Workers runtime, and again through the one inside the
/// host's app (a game over Wi-Fi). The first is skipped without `npm ci` there.
void main() {
  const wrangler = 'node_modules/wrangler/bin/wrangler.js';
  final ready = File('server/relay/$wrangler').existsSync();
  late Process relay;
  late String url;

  setUpAll(() async {
    if (!ready) return;
    relay = await Process.start(
      'node',
      [wrangler, 'dev', '--ip', '127.0.0.1', '--port', '0', '--inspector-port', '0'],
      workingDirectory: 'server/relay',
      environment: {'WRANGLER_SEND_METRICS': 'false', 'WRANGLER_HIDE_BANNER': 'true', 'CI': 'true'},
    );
    final log = StringBuffer();
    relay.stdout.transform(utf8.decoder).listen(log.write);
    relay.stderr.transform(utf8.decoder).listen(log.write);
    // The relay picks a free port and tells it.
    final told = RegExp(r'Ready on http://127\.0\.0\.1:(\d+)');
    for (var i = 0; !told.hasMatch('$log'); i++) {
      if (i > 300) fail('the relay did not start: $log');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    url = 'ws://127.0.0.1:${told.firstMatch('$log')![1]}/ws';
  });
  tearDownAll(() async {
    if (!ready) return;
    relay.kill();
    await relay.exitCode;
  });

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

  for (final lan in [false, true]) {
    final over = lan ? ' (over Wi-Fi)' : '';
    NetSession host({String face = ''}) => lan
        ? NetSession(name: 'Anna', face: face, lan: true, lanAddresses: [InternetAddress.loopbackIPv4])
        : NetSession(name: 'Anna', face: face, url: url);

    test('two devices meet in a room, play the same game, and one leaves$over', () async {
      final a = host(face: 'bara');
      addTearDown(a.dispose);
      await until(() => a.phase == NetPhase.lobby, 'the room');
      expect(a.canStart, isFalse);
      final b = NetSession(name: 'Bob', url: url, room: a.code.toLowerCase(), face: 'own');
      addTearDown(b.dispose);
      await until(() => a.players.length == 2 && b.players.length == 2, 'both in the room');
      expect([a.isHost, b.isHost, a.me, b.me], [true, false, 0, 1]);
      // An own face stays on its device.
      expect([for (final p in a.players) (p.name, p.face)], [('Anna', 'bara'), ('Bob', '')]);

      a.startGame(const NetStart(seed: 9, dayNight: false, weather: true));
      await until(() => a.phase == NetPhase.playing && b.phase == NetPhase.playing, 'the start');
      // One loads longer than the other: what comes meanwhile must wait.
      final ga = a.begin(newSim(a.start!.seed));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final gb = b.begin(newSim(b.start!.seed));
      expect(ga.delay, gb.delay);
      expect(ga.sim.dayNight, isFalse);
      expect([ga.myIndex, gb.myIndex], [0, 1]);

      final left = <(int, String)>[];
      a.onLeft = (i, name) => left.add((i, name));
      Future<void> play(Map<Lockstep, Random> hands, int to) => until(() {
        for (final MapEntry(key: g, value: r) in hands.entries) {
          for (var i = 0; i < 10 && g.tick < to; i++) {
            final press = PlayerIntent(
              move: Vec2(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1).clampedToUnit(),
              fire: r.nextInt(5) == 0,
              vehicle: r.nextInt(100) == 0,
            );
            if (!g.step(press)) break;
          }
        }
        return hands.keys.every((g) => g.tick == to);
      }, 'tick $to');
      final ra = Random(1), rb = Random(2);
      await play({ga: ra, gb: rb}, 300);
      expect(ga.sim.fingerprint(), gb.sim.fingerprint());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect([a.drifted, b.drifted], [isEmpty, isEmpty]);

      b.leave();
      // A few ticks may still run after leaving; they must not throw.
      for (var i = 0; i < 6; i++) {
        gb.step(PlayerIntent.idle);
      }
      await play({ga: ra}, 400);
      expect(left, [(1, 'Bob')]);
      expect(ga.sim.players, hasLength(1));
      expect(b.error, isNull);
    }, skip: lan || ready ? false : 'no relay here (npm ci in server/relay)');

    test('"Na špiona" starts alike for everybody and stays so$over', () async {
      final a = host();
      addTearDown(a.dispose);
      await until(() => a.phase == NetPhase.lobby, 'the room');
      final b = NetSession(name: 'Bob', url: url, room: a.code);
      addTearDown(b.dispose);
      await until(() => a.players.length == 2, 'both in the room');
      a.startGame(const NetStart(seed: 4, dayNight: true, weather: true, spy: 'baba'));
      await until(() => a.phase == NetPhase.playing && b.phase == NetPhase.playing, 'the start');
      final games = [
        for (final s in [a, b]) s.begin(newSim(s.start!.seed)),
      ];
      expect([for (final g in games) g.sim.spy!.district], ['baba', 'baba']);
      final hands = [Random(1), Random(2)];
      await until(() {
        for (final (i, g) in games.indexed) {
          for (var k = 0; k < 10 && g.tick < 600; k++) {
            final r = hands[i];
            final press = PlayerIntent(
              move: g.tick % 200 < 100
                  ? Vec2(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1).clampedToUnit()
                  : Vec2.zero,
              fire: r.nextInt(9) == 0,
              interact: r.nextInt(60) == 0,
            );
            if (!g.step(press)) break;
          }
        }
        return games.every((g) => g.tick == 600);
      }, 'the end');
      expect(games[0].sim.fingerprint(), games[1].sim.fingerprint());
      expect([a.drifted, b.drifted], [isEmpty, isEmpty]);
    }, skip: lan || ready ? false : 'no relay here (npm ci in server/relay)');
  }

  test('refusals come with their reason', () async {
    final none = NetSession(name: 'Anna', url: url, room: 'ZZZZZ');
    addTearDown(none.dispose);
    await until(() => none.phase == NetPhase.closed, 'the refusal');
    expect(none.error, 'notFound');

    final a = NetSession(name: 'Anna', url: url);
    addTearDown(a.dispose);
    await until(() => a.phase == NetPhase.lobby, 'the room');
    final old = NetSession(name: 'Bob', url: url, room: a.code, rules: 'older');
    addTearDown(old.dispose);
    await until(() => old.phase == NetPhase.closed, 'the refusal');
    expect(old.error, 'version');

    final off = NetSession(name: 'Anna', url: 'ws://127.0.0.1:1/ws');
    addTearDown(off.dispose);
    await until(() => off.phase == NetPhase.closed, 'giving up');
    expect(off.error, 'offline');
  }, skip: ready ? false : 'no relay here (npm ci in server/relay)');

  test('the input delay follows the two slowest lines', () {
    expect(NetSession.delayFor([0, 0]), 6);
    expect(NetSession.delayFor([20, 60, 100]), 11);
    expect(NetSession.delayFor([2000, 2000]), 30);
  });
}
