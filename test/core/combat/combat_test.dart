import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';

import '../map/map_assets_test.dart' show loadWorld;

/// A sim with no map: the player at the origin, nothing else.
Sim bare() => Sim(populate: false);

void run(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
  final n = (seconds / Balance.tickDt).round();
  for (var i = 0; i < n; i++) {
    sim.step([intent]);
  }
}

PlayerIntent fireAt(Vec2 p) => PlayerIntent(fire: true, aimPoint: p);

void arm(Sim sim, WeaponKind w) => sim.players.first.weaponSlot = weaponSlots.indexOf(w);

void main() {
  test('an SMG does nothing to a tank or an armoured car', () {
    final sim = bare();
    final tank = sim.addVehicle(VehicleKind.tankSmall, const Vec2(0, -12), 0);
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(8, -12), 0);
    sim.combat.armor(car);
    arm(sim, WeaponKind.smg);
    run(sim, 3, fireAt(tank.pos));
    run(sim, 3, fireAt(car.pos));
    expect(tank.hp, tank.spec.hp);
    expect(car.hp, car.spec.hp);
    expect(sim.players.first.ammo[WeaponKind.smg], lessThan(Balance.weapons[WeaponKind.smg]!.ammoStart - 40));
  });

  test('the same SMG wrecks a plain car', () {
    final sim = bare();
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(0, -10), 0);
    arm(sim, WeaponKind.smg);
    run(sim, 2, fireAt(car.pos));
    expect(car.hp, lessThan(car.spec.hp * 0.7));
  });

  for (final w in [WeaponKind.rocket, WeaponKind.grenade]) {
    test('a ${w.name} hurts a tank', () {
      final sim = bare();
      final tank = sim.addVehicle(VehicleKind.tankSmall, const Vec2(0, -14), 0);
      arm(sim, w);
      run(sim, 0.1, fireAt(tank.pos));
      run(sim, 3);
      expect(tank.hp, lessThan(tank.spec.hp));
    });
  }

  test('a mine hurts a tank that drives over it', () {
    final sim = bare();
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    sim.players.first
      ..vehicleId = car.id
      ..atHelm = true;
    run(sim, 0.1, const PlayerIntent(mine: true));
    expect(sim.combat.mines, hasLength(1));
    final mine = sim.combat.mines.first.pos;
    sim.players.first
      ..vehicleId = null
      ..pos = const Vec2(40, 40);
    car.pos = const Vec2(-30, 0);
    run(sim, 2);
    final tank = sim.addVehicle(VehicleKind.tankSmall, mine + const Vec2(0, 1), 0);
    run(sim, 0.2);
    expect(sim.combat.mines, isEmpty);
    expect(tank.hp, lessThan(tank.spec.hp));
  });

  test('a flamethrower hurts a tank only after 4 s of flame', () {
    final sim = bare();
    final tank = sim.addVehicle(VehicleKind.tankSmall, const Vec2(0, -6), 0);
    arm(sim, WeaponKind.flamer);
    run(sim, 3.5, fireAt(tank.pos));
    expect(tank.hp, tank.spec.hp);
    run(sim, 2.5, fireAt(tank.pos));
    expect(tank.hp, lessThan(tank.spec.hp));
    // Flame on a plain car hurts at once.
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(-6, 0), 0);
    run(sim, 0.8, fireAt(car.pos));
    expect(car.hp, lessThan(car.spec.hp));
  });

  test('a hit on a corner dents it and its light goes out', () {
    final sim = bare();
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    // Heading north: the front left corner faces north-west.
    final corner = car.local(car.spec.length / 2 * 0.8, -car.spec.width / 2 * 0.8);
    sim.players.first.pos = corner + const Vec2(-6, 0);
    arm(sim, WeaponKind.pistol);
    run(sim, 0.1, fireAt(corner));
    run(sim, 0.5);
    expect(car.lightOut(VehicleZone.frontLeft), isTrue);
    expect(car.lightOut(VehicleZone.frontRight), isFalse);
    expect(car.lightOut(VehicleZone.rearLeft), isFalse);
    // More hits there dent it, then break it.
    run(sim, 1.5, fireAt(corner));
    expect(car.zone(VehicleZone.frontLeft), isNot(ZoneState.whole));
    sim.combat.repair(car);
    expect(car.hp, car.spec.hp);
    for (final z in VehicleZone.values) {
      expect(car.zone(z), ZoneState.whole);
      expect(car.lightOut(z), isFalse);
    }
  });

  test('crashing a corner into another car puts its light out', () {
    final sim = bare();
    final car = sim.addVehicle(VehicleKind.sedan, Vec2.zero, 0);
    // A parked car ahead and a little to the left: our front left corner hits it.
    final other = sim.addVehicle(VehicleKind.sedan, Vec2(-car.spec.width * 0.6, -car.spec.length - 4), 0);
    sim.players.first
      ..vehicleId = car.id
      ..atHelm = true;
    car.speed = 12;
    run(sim, 1.5, const PlayerIntent(throttle: 1, steer: 0));
    expect(other.hp, lessThan(other.spec.hp));
    expect(car.lightOut(VehicleZone.frontLeft), isTrue);
    expect(car.lightOut(VehicleZone.frontRight), isFalse);
  });

  test('a car under 20 % burns, blows up after burning out and hurts within 8 m', () {
    final sim = bare();
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(0, -10), 0);
    final near = sim.addVehicle(VehicleKind.sedan, const Vec2(6, -10), 0);
    final far = sim.addVehicle(VehicleKind.sedan, const Vec2(20, -10), 0);
    final p = sim.players.first
      ..vehicleId = car.id
      ..atHelm = true;
    car.hp = car.spec.hp * 0.25;
    sim.combat.damageVehicle(car, car.spec.hp * 0.1, DamageKind.bullet, car.pos);
    expect(car.burning, isTrue);
    expect(sim.events.map((e) => e.kind), contains(SimEventKind.burning));
    // Get out and stand back.
    p
      ..vehicleId = null
      ..pos = const Vec2(0, 20);
    var t = 0.0;
    while (!car.wreck && t < 60) {
      run(sim, 0.5);
      t += 0.5;
    }
    expect(car.wreck, isTrue);
    expect(t, greaterThan(Balance.burnFuse));
    expect(near.hp, lessThan(near.spec.hp));
    expect(far.hp, far.spec.hp);
    expect(p.hp, Balance.playerMaxHp);
    // A wreck cannot be driven away.
    p.pos = car.pos + const Vec2(2.5, 0);
    run(sim, 0.1, const PlayerIntent(vehicle: true));
    expect(p.vehicleId, isNot(car.id));
  });

  test('a vest soaks up half of the damage', () {
    final sim = bare();
    final p = sim.players.first..armor = 20;
    sim.combat.hurtPlayer(p, 30);
    expect(p.armor, 5);
    expect(p.hp, Balance.playerMaxHp - 15);
  });

  test('crew follow the player and shoot hostiles', () {
    final sim = bare();
    final c = sim.combat.addCrew(0);
    final foe = Actor(999, ActorKind.hostile, const Vec2(0, -15), Balance.hostileHp, WeaponKind.smg);
    sim.combat.actors.add(foe);
    run(sim, 8, const PlayerIntent(move: Vec2(0.3, 0)));
    expect(foe.dead, isTrue);
    expect((c.pos - sim.players.first.pos).length, lessThan(5));
    expect(sim.players.first.money, greaterThan(Balance.startMoney));
  });

  test('crew get in and out with the player', () {
    final sim = bare();
    final c = sim.combat.addCrew(0);
    final car = sim.addVehicle(VehicleKind.sedan, const Vec2(2, 0), 0);
    run(sim, 0.1, const PlayerIntent(vehicle: true));
    expect(sim.players.first.vehicleId, car.id);
    run(sim, 0.1);
    expect(c.vehicleId, car.id);
    run(sim, 0.1, const PlayerIntent(vehicle: true));
    run(sim, 0.1);
    expect(c.vehicleId, isNull);
  });

  test('hostiles shoot at a player in sight', () {
    final sim = bare();
    // Facing the player: a hostile not yet alerted sees only ahead (plan Z2a).
    sim.combat.actors.add(
      Actor(999, ActorKind.hostile, const Vec2(0, -12), Balance.hostileHp, WeaponKind.smg)..heading = math.pi,
    );
    run(sim, 4);
    expect(sim.players.first.hp, lessThan(Balance.playerMaxHp));
  });

  test('combat is deterministic', () {
    int once() {
      final sim = bare();
      sim.addVehicle(VehicleKind.sedan, const Vec2(0, -10), 0);
      sim.combat.actors.add(Actor(999, ActorKind.hostile, const Vec2(8, -14), Balance.hostileHp, WeaponKind.smg));
      sim.combat.addCrew(0);
      arm(sim, WeaponKind.smg);
      run(sim, 3, fireAt(const Vec2(0, -10)));
      return sim.fingerprint();
    }

    expect(once(), once());
  });

  group('pickups on the real map', () {
    final WorldData world = loadWorld();

    test('the active share follows plan §8.3 and the world seed', () {
      final a = Sim(world: world, populate: false);
      final b = Sim(world: world, populate: false);
      final c = Sim(seed: 7, world: world, populate: false);
      expect(world.pickupSpots.length, greaterThan(1000));
      expect(a.combat.activePickups.length, (world.pickupSpots.length * Balance.pickupShare).round());
      expect(a.combat.activePickups, b.combat.activePickups);
      expect(a.combat.activePickups, isNot(c.combat.activePickups));
    });

    test('walking onto a pickup takes it; it comes back after ten minutes', () {
      final sim = Sim(world: world, populate: false);
      final p = sim.players.first;
      final i = sim.combat.activePickups.firstWhere((i) => sim.combat.pickupContent(i) != null);
      final w = sim.combat.pickupContent(i)!;
      final before = p.ammo[w]!;
      p.pos = world.pickupSpots[i].pos;
      run(sim, 0.2);
      expect(sim.combat.activePickups, isNot(contains(i)));
      expect(p.ammo[w], before + Balance.weapons[w]!.pack);
      expect(sim.events.map((e) => e.kind), contains(SimEventKind.pickedUp));
      p.pos = p.pos + const Vec2(0, 30);
      sim.combat.takenPickups[i] = 1;
      run(sim, 1.2);
      expect(sim.combat.activePickups, contains(i));
    });
  });
}
