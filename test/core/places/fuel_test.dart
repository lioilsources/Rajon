import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle_kind.dart';

import 'shops_test.dart' show world, siteOf, quiet, order, kinds;

/// Fuel (plan Z1): pumps within reach of every district, a quarter less use, the jerrycan
/// and the low-fuel warning.
void main() {
  test('every district centre has a pump within 1.2 km', () {
    final pumps = [
      for (final s in world.sites)
        if (s.role == SiteRole.fuel) s.door,
    ];
    expect(pumps.length, greaterThanOrEqualTo(6));
    for (final d in world.districts.districts) {
      final nearest = pumps.map((p) => (p - d.center).length).reduce((a, b) => a < b ? a : b);
      expect(nearest, lessThanOrEqualTo(1200), reason: 'district ${d.id}');
    }
  });

  test('the pump sells one jerrycan; it is poured into a car low on fuel on getting in', () {
    final sim = quiet();
    final p = sim.players.first..money = 500;
    p.pos = siteOf(SiteRole.fuel).door;
    order(sim, const ShopOrder(ShopItem.jerrycan));
    expect(kinds(sim), contains(SimEventKind.paid));
    expect(p.jerrycan, isTrue);
    expect(sim.shops.price(p, const ShopOrder(ShopItem.jerrycan)), isNull, reason: 'one can at a time');

    // A car with plenty of fuel leaves the can full.
    p.pos = p.pos + const Vec2(40, 0);
    final full = sim.addVehicle(VehicleKind.sedan, p.pos + const Vec2(2, 0), 0, fuel: 80);
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, full.id);
    expect((full.fuel, p.jerrycan), (80, true));
    sim.step(const [PlayerIntent()]);
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, isNull);

    // A thirsty one gets it.
    sim.vehicles.remove(full);
    final dry = sim.addVehicle(VehicleKind.sedan, p.pos + const Vec2(2, 0), 0, fuel: 10);
    sim.step(const [PlayerIntent()]);
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, dry.id);
    expect(dry.fuel, 10 + Balance.jerrycanFuel);
    expect(p.jerrycan, isFalse);
    expect(kinds(sim), contains(SimEventKind.jerrycan));
  });

  test('the jerrycan survives saving', () {
    final sim = quiet();
    sim.players.first.jerrycan = true;
    final back = Sim.fromJson(sim.toJson(), world: world);
    expect(back.players.first.jerrycan, isTrue);
  });

  test('crossing the low-fuel line at the wheel warns once', () {
    final sim = quiet();
    final p = sim.players.first;
    final car = sim.addVehicle(VehicleKind.sedan, p.pos + const Vec2(2, 0), 0, fuel: Balance.lowFuel + 0.05);
    sim.step(const [PlayerIntent(vehicle: true)]);
    expect(p.vehicleId, car.id);
    for (var i = 0; i < 60 * 20 && car.fuel > Balance.lowFuel - 1; i++) {
      sim.step(const [PlayerIntent(throttle: 1, steer: 0)]);
    }
    final warnings = kinds(sim).where((k) => k == SimEventKind.lowFuel).length;
    expect(car.fuel, lessThan(Balance.lowFuel));
    expect(warnings, 1);
  });

  test('a number key or a tap picks the weapon slot directly', () {
    final sim = quiet();
    final p = sim.players.first;
    sim.step(const [PlayerIntent(weaponSlot: 3)]);
    expect(p.weaponSlot, 3);
    sim.step(const [PlayerIntent(weaponSlot: 99)]);
    expect(p.weaponSlot, 3, reason: 'out of range is ignored');
  });
}
