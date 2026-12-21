import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';
import 'package:test/test.dart';

/// Engines (plan Z5b): a worn engine, the rattler that dies, the sports car on a wet road.
void main() {
  /// Drives [kind] straight north for [seconds] at full throttle; returns the car and the sim.
  (VehicleState, Sim) drive(VehicleKind kind, double seconds, {double hpShare = 1, double grip = 1}) {
    final sim = Sim(spawn: const Vec2(3, 0));
    final car = sim.addVehicle(kind, Vec2.zero, 0, fuel: 100);
    car.hp = car.spec.hp * hpShare;
    sim.step([const PlayerIntent(vehicle: true)]);
    for (var i = 0; i < seconds * Balance.ticksPerSecond; i++) {
      sim.physics.grip = grip;
      sim.step([const PlayerIntent(throttle: 1, steer: 0.4)]);
    }
    return (car, sim);
  }

  test('a worn engine loses top speed and a repair mends it', () {
    final sedan = Balance.vehicles[VehicleKind.sedan]!;
    final (sound, _) = drive(VehicleKind.sedan, 4);
    final (worn, _) = drive(VehicleKind.sedan, 4, hpShare: 0.1);
    expect(worn.engineWeak, isTrue);
    expect(sound.engineWeak, isFalse);
    expect(worn.speedFactor, closeTo(Balance.engineWeakSpeed + (1 - Balance.engineWeakSpeed) * 0.25, 1e-9));
    expect(worn.speed, lessThan(sound.speed * 0.9));
    expect(worn.speed, lessThanOrEqualTo(sedan.maxSpeed * worn.speedFactor + 1e-9));
    worn.repair();
    expect(worn.engineWeak, isFalse);
    expect(worn.speedFactor, 1);
  });

  test('boats and tanks have no worn engine', () {
    final sim = Sim(spawn: Vec2.zero);
    for (final k in [VehicleKind.tankSmall, VehicleKind.boat, VehicleKind.tram]) {
      final v = sim.addVehicle(k, const Vec2(50, 50), 0)..hp = 1;
      expect(v.engineWeak, isFalse, reason: k.name);
    }
  });

  test('a rattler stalls now and then; other cars never', () {
    var stalls = 0;
    final (_, sim) = drive(VehicleKind.rattler, 0);
    final car = sim.vehicles.first;
    for (var i = 0; i < 120 * Balance.ticksPerSecond; i++) {
      final before = car.stall;
      sim.events.clear();
      sim.step([const PlayerIntent(throttle: 1, steer: 0.4)]);
      if (sim.events.any((e) => e.kind == SimEventKind.stall)) {
        stalls++;
        expect(before, 0);
      }
      expect(car.stall, lessThanOrEqualTo(Balance.stallTime));
    }
    expect(stalls, greaterThan(2));
    expect(stalls, lessThan(30));
    final (sedan, other) = drive(VehicleKind.sedan, 30);
    expect(sedan.stall, 0);
    expect(other.events.where((e) => e.kind == SimEventKind.stall), isEmpty, reason: 'events kept since the start');
  });

  test('the sports car is the fastest car but loses more grip on a wet road', () {
    final top = Balance.vehicles[VehicleKind.sports]!.maxSpeed;
    for (final e in Balance.vehicles.entries.where((e) => !e.value.boat && !e.value.rail && !e.value.tank)) {
      if (e.key != VehicleKind.sports) expect(e.value.maxSpeed, lessThan(top), reason: e.key.name);
    }
    // On a wet road the sports car's travel drifts further off its heading than a sedan's.
    final (sports, _) = drive(VehicleKind.sports, 3, grip: 0.7);
    final (sedan, _) = drive(VehicleKind.sedan, 3, grip: 0.7);
    expect(sports.slide.abs(), greaterThan(sedan.slide.abs()));
  });

  test('both new kinds come with the traffic and park at the kerb', () {
    for (final k in [VehicleKind.rattler, VehicleKind.sports]) {
      expect(Balance.trafficMix[k], greaterThan(0));
      expect(Balance.parkedMix[k], greaterThan(0));
    }
  });
}
