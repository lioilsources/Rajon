import 'dart:math' as math;

import '../balance.dart';
import '../combat/weapons.dart';
import '../map/world_data.dart';
import '../sim.dart';
import '../vec2.dart';
import '../vehicle.dart';

/// What can be bought at a place (plan §8.6, prices from the prototype).
enum ShopItem { food, vest, ammo, refuel, repair, plate, wash, paint, recruit }

/// One purchase, carried in a [PlayerIntent] so it runs inside the fixed step.
class ShopOrder {
  const ShopOrder(this.item, [this.arg = 0]);

  final ShopItem item;

  /// The weapon for ammunition, the colour for paint.
  final int arg;
}

/// Why a purchase did not go through.
enum ShopRefusal { notHere, noMoney, notNeeded, needVehicle, cannot }

/// The role that sells [item].
SiteRole sellerOf(ShopItem item) => switch (item) {
  ShopItem.food => SiteRole.bistro,
  ShopItem.vest || ShopItem.ammo => SiteRole.armory,
  ShopItem.refuel => SiteRole.fuel,
  ShopItem.repair || ShopItem.plate || ShopItem.wash || ShopItem.paint => SiteRole.workshop,
  ShopItem.recruit => SiteRole.bar,
};

/// State of a place: who owns it (nobody yet; plan §8.6 keeps the slot).
class SiteState {
  int? owner;
}

/// Places, purchases and waking up after death.
class Shops {
  Shops(this.sim) : states = [for (final _ in sim.world?.sites ?? const <Site>[]) SiteState()];

  final Sim sim;
  final List<SiteState> states;

  List<Site> get sites => sim.world?.sites ?? const [];

  /// Where the player is: on foot or in a vehicle that has stopped.
  Vec2? _standing(PlayerState p) {
    if (p.roof != null) return null;
    final v = sim.vehicleById(p.vehicleId);
    if (v == null) return p.pos;
    if (v.speed.abs() > Balance.siteStopSpeed) return null;
    return v.pos;
  }

  /// The place whose door the player is at, if any.
  Site? siteAt(PlayerState p) {
    final at = _standing(p);
    if (at == null) return null;
    Site? best;
    var bestD = Balance.siteDoorRadius + (p.vehicleId != null ? 3 : 0);
    for (final s in sites) {
      final d = (s.door - at).length;
      if (d < bestD) {
        best = s;
        bestD = d;
      }
    }
    return best;
  }

  /// The price of [order] for the player now, or null when it cannot be bought.
  double? price(PlayerState p, ShopOrder order) {
    final v = sim.vehicleById(p.vehicleId);
    return switch (order.item) {
      ShopItem.food => p.hp >= Balance.playerMaxHp ? null : Balance.priceFood,
      ShopItem.vest => p.armor >= Balance.vestMax ? null : Balance.priceVest,
      ShopItem.ammo => Balance.priceAmmo,
      ShopItem.refuel =>
        v == null || Balance.fuelTank - v.fuel < 1
            ? null
            : ((Balance.fuelTank - v.fuel) * Balance.priceFuel).ceilToDouble(),
      ShopItem.repair => v == null || v.wreck || !_damaged(v) ? null : _repairCost(v),
      ShopItem.plate => v == null || v.armored || v.spec.tank || v.spec.boat ? null : Balance.pricePlate,
      ShopItem.wash => v == null || v.dirt < Balance.dirtWash ? null : Balance.priceWash,
      ShopItem.paint => v == null || v.spec.boat ? null : Balance.pricePaint,
      ShopItem.recruit => sim.combat.crew.length >= Balance.crewMax ? null : Balance.priceRecruit,
    };
  }

  static bool _damaged(VehicleState v) => v.hp < v.spec.hp || v.burning || v.wear.any((w) => w > 0);

  static double _repairCost(VehicleState v) => math.max(10, ((v.spec.hp - v.hp) * Balance.priceRepair).ceilToDouble());

  /// Runs a purchase; emits [SimEventKind.paid] or [SimEventKind.refused].
  void buy(PlayerState p, ShopOrder order) {
    final refusal = _check(p, order);
    if (refusal != null) {
      sim.events.add(SimEvent(SimEventKind.refused, refusal: refusal, item: order.item));
      return;
    }
    final cost = price(p, order)!;
    if (p.money < cost) {
      sim.events.add(
        SimEvent(SimEventKind.refused, refusal: ShopRefusal.noMoney, item: order.item, amount: cost - p.money),
      );
      return;
    }
    p.money -= cost;
    final v = sim.vehicleById(p.vehicleId);
    switch (order.item) {
      case ShopItem.food:
        p.hp = math.min(Balance.playerMaxHp, p.hp + Balance.foodHp);
      case ShopItem.vest:
        p.armor = math.min(Balance.vestMax, p.armor + Balance.pickupVest);
      case ShopItem.ammo:
        final w = handWeapons[order.arg.clamp(0, handWeapons.length - 1)];
        final spec = Balance.weapons[w]!;
        p.ammo[w] = math.min(spec.ammoCap, (p.ammo[w] ?? 0) + spec.pack);
      case ShopItem.refuel:
        v!.fuel = Balance.fuelTank;
      case ShopItem.repair:
        sim.combat.repair(v!);
      case ShopItem.plate:
        sim.combat.armor(v!);
      case ShopItem.wash:
        v!.dirt = 0;
      case ShopItem.paint:
        v!.paint = order.arg.clamp(0, Balance.paints.length - 1);
      case ShopItem.recruit:
        sim.combat.addCrew(sim.combat.crew.length);
    }
    sim.events.add(SimEvent(SimEventKind.paid, item: order.item, amount: cost));
  }

  ShopRefusal? _check(PlayerState p, ShopOrder order) {
    final site = siteAt(p);
    if (site == null || site.role != sellerOf(order.item)) return ShopRefusal.notHere;
    final needsVehicle = switch (order.item) {
      ShopItem.refuel || ShopItem.repair || ShopItem.plate || ShopItem.wash || ShopItem.paint => true,
      _ => false,
    };
    final v = sim.vehicleById(p.vehicleId);
    if (needsVehicle && v == null) return ShopRefusal.needVehicle;
    if (order.item == ShopItem.plate && v != null && (v.spec.tank || v.spec.boat)) return ShopRefusal.cannot;
    if (price(p, order) == null) return ShopRefusal.notNeeded;
    return null;
  }

  /// After dying: the nearest bistro's door, and the fine (plan M5).
  (Vec2, double) wake(PlayerState p) {
    Vec2? best;
    var bestD = double.infinity;
    for (final s in sites) {
      if (s.role != SiteRole.bistro) continue;
      final d = (s.door - p.pos).length;
      if (d < bestD) {
        best = s.door;
        bestD = d;
      }
    }
    final fine = math.min(p.money, math.max(Balance.deathFineMin, p.money * Balance.deathFineShare)).floorToDouble();
    return (best ?? sim.spawnPoint, fine);
  }

  List<Object?> toJson() => [for (final s in states) s.owner];

  void loadJson(List<Object?>? json) {
    if (json == null) return;
    for (var i = 0; i < json.length && i < states.length; i++) {
      states[i].owner = json[i] as int?;
    }
  }
}
