import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:test/test.dart';

/// Two players on one device (plan Z6a).
void main() {
  List<PlayerIntent> both([PlayerIntent a = PlayerIntent.idle, PlayerIntent b = PlayerIntent.idle]) => [a, b];

  test('a second player joins beside the first, once, and leaves again', () {
    final sim = Sim(spawn: Vec2.zero);
    final p2 = sim.join();
    expect(p2, isNotNull);
    expect(sim.players.length, 2);
    expect((p2!.pos - sim.players.first.pos).length, lessThan(4));
    expect(sim.join(), isNull);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.playerJoined));
    sim.step(both(const PlayerIntent(move: Vec2(1, 0)), const PlayerIntent(move: Vec2(-1, 0))));
    sim.leave();
    sim.leave();
    expect(sim.players.length, 1);
    sim.step([PlayerIntent.idle]);
  });

  test('the second player rides beside the driver and gets out while the car rolls on', () {
    final sim = Sim(spawn: const Vec2(3, 0));
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0, fuel: 100);
    sim.step([const PlayerIntent(vehicle: true)]);
    expect(sim.players.first.atHelm, isTrue);
    final p2 = sim.join()!..pos = const Vec2(-3, 0);
    sim.events.clear();
    sim.step(both(PlayerIntent.idle, const PlayerIntent(vehicle: true)));
    expect(p2.vehicleId, car.id);
    expect(p2.atHelm, isFalse);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.passenger));
    for (var i = 0; i < 60; i++) {
      sim.step(both(const PlayerIntent(throttle: 1)));
    }
    expect(p2.pos, car.pos);
    expect(car.speed, greaterThan(3));
    sim.step(both(const PlayerIntent(throttle: 1), const PlayerIntent(vehicle: true)));
    expect(p2.vehicleId, isNull);
    expect(car.speed, greaterThan(3));
    expect(sim.players.first.vehicleId, car.id);
  });

  test('a passenger shoots from the car without hitting it', () {
    final sim = Sim(spawn: const Vec2(3, 0));
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0, fuel: 100);
    sim.step([const PlayerIntent(vehicle: true)]);
    final p2 = sim.join()!..pos = const Vec2(-3, 0);
    sim.step(both(PlayerIntent.idle, const PlayerIntent(vehicle: true)));
    final hp = car.hp;
    for (var i = 0; i < 30; i++) {
      sim.step(both(PlayerIntent.idle, const PlayerIntent(fire: true, aimDir: Vec2(1, 0))));
    }
    expect(sim.combat.shots.isNotEmpty || p2.loadedOf(p2.weapon) < p2.magazineOf(p2.weapon), isTrue);
    expect(car.hp, hp);
  });

  test('a second player too far away is pulled back after a while', () {
    final sim = Sim(spawn: Vec2.zero);
    final p2 = sim.join()!..pos = const Vec2(Balance.coopLeash + 20, 0);
    final steps = (Balance.coopLeashTime * Balance.ticksPerSecond).round();
    for (var i = 0; i < steps - 2; i++) {
      sim.step(both());
    }
    expect((p2.pos - sim.players.first.pos).length, greaterThan(Balance.coopLeash));
    sim.events.clear();
    for (var i = 0; i < 4; i++) {
      sim.step(both());
    }
    expect((p2.pos - sim.players.first.pos).length, lessThan(5));
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.regrouped));
  });

  test('two players are deterministic and a save keeps only the first', () {
    Sim run() {
      final sim = Sim(seed: 4, spawn: Vec2.zero)..join();
      for (var i = 0; i < 200; i++) {
        sim.step(both(const PlayerIntent(move: Vec2(0.4, -1), fire: true), const PlayerIntent(move: Vec2(-1, 0.2))));
      }
      return sim;
    }

    final a = run(), b = run();
    expect(a.fingerprint(), b.fingerprint());
    final back = Sim.fromJson(a.toJson());
    expect(back.players.length, 1);
    expect(back.players.first.pos, a.players.first.pos);
  });
}
