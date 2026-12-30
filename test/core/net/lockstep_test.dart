import 'dart:collection';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:rajon/core/intent.dart';
import 'package:rajon/core/law/law.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/net/intent_codec.dart';
import 'package:rajon/core/net/lockstep.dart';
import 'package:rajon/core/places/jobs.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

Uint8List bytesOf(PlayerIntent it) {
  final b = BytesBuilder();
  IntentCodec.encode(it, b);
  return b.takeBytes();
}

PlayerIntent back(Uint8List b) {
  final (it, end) = IntentCodec.decode(ByteData.sublistView(b), 0);
  expect(end, b.length);
  return it;
}

/// Presses that look like play, different on every device.
PlayerIntent presses(Random r) => PlayerIntent(
  move: Vec2(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1).clampedToUnit(),
  aimDir: r.nextBool() ? Vec2(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1).clampedToUnit() : null,
  fire: r.nextInt(4) == 0,
  vehicle: r.nextInt(200) == 0,
  jump: r.nextInt(90) == 0,
  nextWeapon: r.nextInt(120) == 0,
  sprint: r.nextBool(),
);

/// A stand-in for the relay: keeps each sender's order, delivers late and unevenly.
class Wire {
  final Map<int, Lockstep> games = {};
  final Map<(int, int), Queue<void Function(Lockstep)>> _lines = {};
  final Map<int, int> sent = {};
  final Random r = Random(4);

  void post(int from, void Function(Lockstep) m) {
    for (final to in games.keys) {
      if (to != from) (_lines[(from, to)] ??= Queue()).add(m);
    }
  }

  void frame(int from, Uint8List f) {
    sent[from] = ByteData.sublistView(f).getUint32(0) + f[4];
    post(from, (g) => g.receive(Uint8List.fromList([from, ...f])));
  }

  void deliver() {
    for (final MapEntry(key: (_, to), value: line) in _lines.entries) {
      for (var n = r.nextInt(3); n > 0 && line.isNotEmpty; n--) {
        final m = line.removeFirst();
        if (games[to] case final g?) m(g);
      }
    }
  }
}

void main() {
  test('an intent survives the way there and back', () {
    const it = PlayerIntent(
      move: Vec2(1, -1),
      aimPoint: Vec2(12.5, -1000.25),
      aimDir: Vec2(0, 1),
      fireAt: Vec2(3, 4),
      fire: true,
      vehicle: true,
      horn: true,
      throttle: -1,
      steer: 1,
      weaponSlot: 3,
      order: ShopOrder(ShopItem.paint, 7),
      job: JobCommand.take(2),
      arrest: ArrestChoice.flee,
    );
    final got = back(bytesOf(it));
    expect(got.move, it.move);
    expect(got.aimPoint, it.aimPoint);
    expect(got.aimDir, it.aimDir);
    expect(got.fireAt, it.fireAt);
    expect([got.fire, got.vehicle, got.horn, got.jump, got.interact], [true, true, true, false, false]);
    expect([got.throttle, got.steer, got.weaponSlot], [-1, 1, 3]);
    expect([got.order!.item, got.order!.arg], [ShopItem.paint, 7]);
    expect([got.job!.take, got.job!.cancel, got.arrest], [2, false, ArrestChoice.flee]);
    expect(back(bytesOf(const PlayerIntent(job: JobCommand.cancel()))).job!.cancel, isTrue);
    expect(bytesOf(PlayerIntent.idle), [0, 0, 0]);
  });

  test('a second trip changes nothing: both sides play the same rounded input', () {
    final r = Random(1);
    for (var i = 0; i < 500; i++) {
      final once = bytesOf(back(bytesOf(presses(r))));
      expect(bytesOf(back(once)), once);
    }
  });

  test('broken input is refused, not played', () {
    final short = bytesOf(const PlayerIntent(aimPoint: Vec2(1, 2)));
    expect(() => back(Uint8List.sublistView(short, 0, 6)), throwsFormatException);
    expect(() => back(bytesOf(const PlayerIntent(aimPoint: Vec2(double.nan, 2)))), throwsFormatException);
    expect(() => back(Uint8List.fromList([0x80, 0, 0])), throwsFormatException);
    expect(() => back(Uint8List.fromList([0x40, 0, 0, 99])), throwsFormatException);
  });

  WorldData world() => WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));

  Wire connect(int players, {void Function(int, int)? onDesync}) {
    final wire = Wire();
    // The first frames go out while the games are being made: hold them until all exist.
    final early = <(int, Uint8List)>[];
    var open = false;
    for (var me = 0; me < players; me++) {
      final w = world();
      wire.games[me] = Lockstep(
        sim: Sim(seed: 5, world: w, collision: CollisionMap.fromBarriers(w.barriers), spawn: w.places['spawn']!),
        slots: [for (var i = 0; i < players; i++) i],
        me: me,
        delay: 6,
        send: (f) => open ? wire.frame(me, f) : early.add((me, f)),
        sendHash: (tick, fp) => wire.post(me, (g) => g.checkHash(me, tick, fp)),
        onDesync: onDesync,
      );
    }
    open = true;
    for (final (from, f) in early) {
      wire.frame(from, f);
    }
    return wire;
  }

  test('three devices on a jittery line keep one world, also after one drops', () {
    final desyncs = <(int, int)>[];
    final wire = connect(3, onDesync: (s, t) => desyncs.add((s, t)));
    final hands = {for (var i = 0; i < 3; i++) i: Random(100 + i)};
    var waits = 0;
    void play(int until) {
      for (var guard = 0; wire.games.values.any((g) => g.tick < until); guard++) {
        expect(
          guard,
          lessThan(until * 40),
          reason:
              'stuck: ${[for (final g in wire.games.values) (g.me, g.tick, g.slots, g.waitingFor)]} sent ${wire.sent}',
        );
        wire.deliver();
        for (final MapEntry(key: me, value: g) in wire.games.entries) {
          if (g.tick < until && !g.step(presses(hands[me]!))) waits++;
        }
      }
    }

    play(600);
    expect(waits, greaterThan(0), reason: 'the line must be slow enough to matter');
    expect({for (final g in wire.games.values) g.sim.fingerprint()}, hasLength(1));

    wire.games.remove(1);
    final gone = wire.sent[1]!;
    wire.post(1, (g) => g.playerLeft(1, gone));
    play(1200);
    for (final g in wire.games.values) {
      expect(g.slots, [0, 2]);
      expect(g.sim.players, hasLength(2));
    }
    expect(wire.games[2]!.myIndex, 1);
    expect({for (final g in wire.games.values) g.sim.fingerprint()}, hasLength(1));
    expect(desyncs, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a world that drifted is noticed within a second', () {
    final desyncs = <(int, int)>[];
    final wire = connect(2, onDesync: (s, t) => desyncs.add((s, t)));
    wire.games[1]!.sim.players.first.pos += const Vec2(0.5, 0);
    for (var i = 0; i < 2000 && wire.games.values.any((g) => g.tick < 70); i++) {
      wire.deliver();
      for (final g in wire.games.values) {
        if (g.tick < 70) g.step(PlayerIntent.idle);
      }
    }
    for (var i = 0; i < 50; i++) {
      wire.deliver();
    }
    expect(desyncs, containsAll([(0, 60), (1, 60)]));
  });
}
