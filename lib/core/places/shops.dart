import 'dart:math' as math;

import '../balance.dart';
import '../combat/combat.dart';
import '../combat/weapons.dart';
import '../map/world_data.dart';
import '../sim.dart';
import '../vec2.dart';
import '../vehicle.dart';
import 'base.dart';
import '../dmath.dart';

/// What can be bought at a place (plan §8.6, prices from the prototype).
enum ShopItem {
  food,
  vest,
  ammo,
  refuel,
  repair,
  plate,
  wash,
  paint,
  recruit,
  train,
  arm,
  dismiss,
  rejoin,
  upgrade,

  /// The base (M9b): buy it, the ammunition stash, the garage, upgrades, guards.
  buyBase,
  stash,
  unstash,
  park,
  fetch,
  build,
  guard,
  recall,

  /// A jerrycan of fuel to carry (plan Z1).
  jerrycan,

  /// The law (plan Z3): new number plates at the workshop, paying up at the police station.
  newPlates,
  payFine,

  /// Magazines (plan Z5): a bigger magazine and a faster reload, per hand weapon.
  magazine,
  fastReload,
}

/// One purchase, carried in a [PlayerIntent] so it runs inside the fixed step.
class ShopOrder {
  const ShopOrder(this.item, [this.arg = 0]);

  final ShopItem item;

  /// The weapon for ammunition and upgrades, the colour for paint, the crew
  /// member (index in [Combat.crew]) for training, arming and dismissing, the
  /// record (index in [Combat.records]) for taking a member back.
  final int arg;
}

/// Why a purchase did not go through.
enum ShopRefusal { notHere, noMoney, notNeeded, needVehicle, cannot }

/// The role that sells [item].
SiteRole sellerOf(ShopItem item) => switch (item) {
  ShopItem.food => SiteRole.bistro,
  ShopItem.vest || ShopItem.ammo || ShopItem.upgrade || ShopItem.magazine || ShopItem.fastReload => SiteRole.armory,
  ShopItem.refuel || ShopItem.jerrycan => SiteRole.fuel,
  ShopItem.repair || ShopItem.plate || ShopItem.wash || ShopItem.paint || ShopItem.newPlates => SiteRole.workshop,
  ShopItem.payFine => SiteRole.police,
  ShopItem.recruit || ShopItem.train || ShopItem.arm || ShopItem.dismiss || ShopItem.rejoin => SiteRole.bar,
  ShopItem.buyBase ||
  ShopItem.stash ||
  ShopItem.unstash ||
  ShopItem.park ||
  ShopItem.fetch ||
  ShopItem.build ||
  ShopItem.guard ||
  ShopItem.recall => SiteRole.base,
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
    if (sim.spy != null) return null;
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
    final base = _basePrice(p, order);
    if (base == null || !_discounted.contains(order.item)) return base;
    final at = sim.vehicleById(p.vehicleId)?.pos ?? p.pos;
    return (base * sim.influence.priceFactor(at)).ceilToDouble();
  }

  /// What the pump, the workshop and the bistro sell cheaper in the player's districts (M9a).
  static const _discounted = {
    ShopItem.food,
    ShopItem.refuel,
    ShopItem.repair,
    ShopItem.plate,
    ShopItem.wash,
    ShopItem.paint,
  };

  double? _basePrice(PlayerState p, ShopOrder order) {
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
      ShopItem.recruit => sim.combat.crew.length >= p.crewSlots ? null : Balance.priceRecruit,
      ShopItem.train => switch (_member(order.arg)) {
        final a? when a.level < Balance.crewLevelMax => Balance.priceTrain * a.level,
        _ => null,
      },
      ShopItem.arm => _member(order.arg)?.weapon == WeaponKind.pistol ? Balance.priceArm : null,
      ShopItem.dismiss => _member(order.arg) == null ? null : 0,
      ShopItem.rejoin => switch (_record(order.arg)) {
        final r? when r.back && sim.combat.crew.length < p.crewSlots => Balance.priceRejoin,
        _ => null,
      },
      ShopItem.upgrade => _upgradePrice(p, order.arg),
      ShopItem.magazine => _tierPrice(p, order.arg, p.magTier, Balance.priceMagazine),
      ShopItem.fastReload => _tierPrice(p, order.arg, p.reloadTier, Balance.priceReload),
      ShopItem.buyBase => sim.base.site == null ? Balance.basePrice : null,
      ShopItem.stash => p.ammo.values.any((n) => n > 0) ? 0 : null,
      ShopItem.unstash =>
        sim.base.stash.entries.any((e) => (p.ammo[e.key] ?? 0) < Balance.weapons[e.key]!.ammoCap) ? 0 : null,
      ShopItem.park =>
        v == null || v.spec.boat || v.spec.rail || v.wreck || sim.base.garage.length >= sim.base.stalls ? null : 0,
      ShopItem.fetch => order.arg >= 0 && order.arg < sim.base.garage.length ? 0 : null,
      ShopItem.build =>
        order.arg >= 0 &&
                order.arg < BaseUpgrade.values.length &&
                !sim.base.built.contains(BaseUpgrade.values[order.arg])
            ? Balance.baseUpgradePrice[order.arg]
            : null,
      ShopItem.guard => switch (_member(order.arg)) {
        final a? when !a.guard && sim.combat.crew.where((c) => c.guard).length < Balance.guardMax => 0,
        _ => null,
      },
      ShopItem.recall => _member(order.arg)?.guard == true ? 0 : null,
      ShopItem.jerrycan => p.jerrycan ? null : Balance.priceJerrycan,
      ShopItem.newPlates =>
        v == null || v.spec.boat || v.spec.rail || sim.law.wanted == 0 ? null : Balance.priceNewPlates,
      ShopItem.payFine => sim.law.wanted == 0 ? null : sim.law.fine(),
    };
  }

  /// The reputation [order] waits for, when that is all that stops it.
  double? reputationNeeded(PlayerState p, ShopOrder order) {
    switch (order.item) {
      case ShopItem.upgrade:
        if (order.arg < 0 || order.arg >= handWeapons.length) return null;
        final t = p.tierOf(handWeapons[order.arg]);
        return t + 1 == Balance.weaponTierMax && p.reputation < Balance.repTopTier ? Balance.repTopTier : null;
      case ShopItem.magazine || ShopItem.fastReload:
        if (order.arg < 0 || order.arg >= handWeapons.length) return null;
        final tiers = order.item == ShopItem.magazine ? p.magTier : p.reloadTier;
        final t = tiers[handWeapons[order.arg]] ?? 0;
        return t + 1 == Balance.weaponTierMax && p.reputation < Balance.repTopTier ? Balance.repTopTier : null;
      case ShopItem.recruit:
        final n = sim.combat.crew.length;
        if (n >= Balance.crewMax || n < p.crewSlots) return null;
        return Balance.repCrewSlot[n];
      default:
        return null;
    }
  }

  Actor? _member(int i) {
    final crew = sim.combat.crew;
    return i >= 0 && i < crew.length ? crew[i] : null;
  }

  CrewRecord? _record(int i) {
    final r = sim.combat.records;
    return i >= 0 && i < r.length ? r[i] : null;
  }

  /// The next tier of hand weapon [i]; the last one needs [Balance.repTopTier].
  static double? _upgradePrice(PlayerState p, int i) {
    if (i < 0 || i >= handWeapons.length) return null;
    final t = p.tierOf(handWeapons[i]);
    if (t >= Balance.weaponTierMax) return null;
    if (t + 1 == Balance.weaponTierMax && p.reputation < Balance.repTopTier) return null;
    return (Balance.priceUpgrade[i] * DMath.powInt(Balance.tierPriceGrowth, t)).roundToDouble();
  }

  /// The next magazine or reload tier of hand weapon [i] (plan Z5), on the same terms as
  /// [_upgradePrice]; a weapon without a magazine has none.
  static double? _tierPrice(PlayerState p, int i, Map<WeaponKind, int> tiers, List<double> prices) {
    if (i < 0 || i >= handWeapons.length || prices[i] <= 0) return null;
    final t = tiers[handWeapons[i]] ?? 0;
    if (t >= Balance.weaponTierMax) return null;
    if (t + 1 == Balance.weaponTierMax && p.reputation < Balance.repTopTier) return null;
    return (prices[i] * DMath.powInt(Balance.tierPriceGrowth, t)).roundToDouble();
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
      case ShopItem.jerrycan:
        p.jerrycan = true;
      case ShopItem.repair:
        sim.combat.repair(v!);
      case ShopItem.plate:
        sim.combat.armor(v!);
      case ShopItem.wash:
        v!.dirt = 0;
      case ShopItem.paint:
        v!.paint = order.arg.clamp(0, Balance.paints.length - 1);
        // A new colour and the police no longer knows the car (plan Z3).
        _clearWanted();
      case ShopItem.newPlates || ShopItem.payFine:
        _clearWanted();
      case ShopItem.recruit:
        sim.combat.addCrew(sim.combat.freeName());
      case ShopItem.train:
        final a = _member(order.arg)!;
        sim.combat.setLevel(a, a.level + 1);
        a.hp = a.maxHp;
      case ShopItem.arm:
        _member(order.arg)!.weapon = WeaponKind.smg;
      case ShopItem.dismiss:
        sim.combat.actors.remove(_member(order.arg));
      case ShopItem.rejoin:
        final r = sim.combat.records.removeAt(order.arg);
        sim.combat.addCrew(r.name, level: r.level, weapon: r.weapon);
      case ShopItem.upgrade:
        final w = handWeapons[order.arg];
        p.tier[w] = p.tierOf(w) + 1;
      case ShopItem.magazine:
        final w = handWeapons[order.arg];
        p.magTier[w] = (p.magTier[w] ?? 0) + 1;
      case ShopItem.fastReload:
        final w = handWeapons[order.arg];
        p.reloadTier[w] = (p.reloadTier[w] ?? 0) + 1;
      case ShopItem.buyBase:
        sim.base.buy(sites.indexOf(siteAt(p)!));
      case ShopItem.stash:
        sim.base.storeAmmo(p);
      case ShopItem.unstash:
        sim.base.takeAmmo(p);
      case ShopItem.park:
        sim.base.park(p, v!);
      case ShopItem.fetch:
        sim.base.fetch(order.arg);
      case ShopItem.build:
        sim.base.built.add(BaseUpgrade.values[order.arg]);
      case ShopItem.guard:
        final a = _member(order.arg)!..guard = true;
        if (a.vehicleId != null) a.vehicleId = null;
      case ShopItem.recall:
        _member(order.arg)!.guard = false;
    }
    sim.events.add(SimEvent(SimEventKind.paid, item: order.item, amount: cost));
  }

  void _clearWanted() {
    if (sim.law.wanted == 0) return;
    sim.law.clear();
    sim.events.add(const SimEvent(SimEventKind.wantedCleared));
  }

  ShopRefusal? _check(PlayerState p, ShopOrder order) {
    final site = siteAt(p);
    if (site == null || site.role != sellerOf(order.item)) return ShopRefusal.notHere;
    // Only the player's own base serves them, once bought.
    if (site.role == SiteRole.base && order.item != ShopItem.buyBase && sites.indexOf(site) != sim.base.site) {
      return ShopRefusal.notHere;
    }
    final needsVehicle = switch (order.item) {
      ShopItem.refuel ||
      ShopItem.repair ||
      ShopItem.plate ||
      ShopItem.wash ||
      ShopItem.paint ||
      ShopItem.park ||
      ShopItem.newPlates => true,
      _ => false,
    };
    final v = sim.vehicleById(p.vehicleId);
    if (needsVehicle && v == null) return ShopRefusal.needVehicle;
    if (order.item == ShopItem.plate && v != null && (v.spec.tank || v.spec.boat)) return ShopRefusal.cannot;
    if (price(p, order) == null) return ShopRefusal.notNeeded;
    return null;
  }

  /// After dying: the base door if there is one (M9b), else the nearest bistro's; and the fine (plan M5).
  (Vec2, double) wake(PlayerState p) {
    final fine = math.min(p.money, math.max(Balance.deathFineMin, p.money * Balance.deathFineShare)).floorToDouble();
    final home = sim.base.place;
    if (home != null) return (home.door, fine);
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
