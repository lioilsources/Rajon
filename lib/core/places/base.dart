import 'dart:math' as math;

import '../balance.dart';
import '../combat/combat.dart';
import '../combat/weapons.dart';
import '../map/world_data.dart';
import '../sim.dart';
import '../vec2.dart';
import '../vehicle.dart';
import '../dmath.dart';

/// What can be built at a base (M9b; the wall with raids in M9c); prices in [Balance.baseUpgradePrice].
enum BaseUpgrade { turret, medic, garage, wall }

/// A vehicle kept in the base garage: it leaves the street and comes back as it was.
class GarageCar {
  GarageCar(this.kind, {this.paint, this.armored = false, this.hp = 1});

  final VehicleKind kind;
  final int? paint;
  final bool armored;

  /// Share of full health when parked.
  final double hp;

  Map<String, Object?> toJson() => {'k': kind.name, 'paint': ?paint, 'arm': armored, 'hp': hp};

  static GarageCar? fromJson(Map<String, Object?> j) {
    final kind = VehicleKind.values.asNameMap()[j['k']];
    if (kind == null) return null;
    return GarageCar(
      kind,
      paint: j['paint'] as int?,
      armored: j['arm'] as bool? ?? false,
      hp: ((j['hp'] as num?)?.toDouble() ?? 1).clamp(0.05, 1),
    );
  }
}

/// The player's base (M9b, plan 06 §3): one of the base sites, bought once.
///
/// It keeps ammunition safe from death, cars in its garage, and has upgrades:
/// a turret on the roof, a medic at the door and a third stall. Crew members
/// may stay there as guards.
class Base {
  Base(this.sim);

  final Sim sim;

  /// Index into the world's sites, or null before one is bought.
  int? site;

  final Set<BaseUpgrade> built = {};
  final Map<WeaponKind, int> stash = {};
  final List<GarageCar> garage = [];
  double _turretCool = 0;

  Site? get place {
    final i = site;
    final sites = sim.world?.sites ?? const <Site>[];
    return i == null || i >= sites.length ? null : sites[i];
  }

  int get stalls => Balance.garageStalls + (built.contains(BaseUpgrade.garage) ? 1 : 0);

  /// Where guard [k] stands: around the door.
  Vec2 guardPost(int k) {
    final door = place!.door;
    final ang = k * 2.1;
    return door + Vec2(DMath.sin(ang), -DMath.cos(ang)) * Balance.guardSpread;
  }

  /// The turret and the medic, once a step.
  void step() {
    final b = place;
    if (b == null) return;
    final dt = Balance.tickDt;
    if (built.contains(BaseUpgrade.medic)) {
      final heal = Balance.medicHeal * dt;
      for (final p in sim.players) {
        if ((p.pos - b.door).length < Balance.medicReach && p.hp > 0) {
          p.hp = math.min(Balance.playerMaxHp, p.hp + heal);
        }
      }
      for (final a in sim.combat.crew) {
        if ((a.pos - b.door).length < Balance.medicReach) a.hp = math.min(a.maxHp, a.hp + heal);
      }
    }
    if (built.contains(BaseUpgrade.turret)) {
      _turretCool -= dt;
      if (_turretCool <= 0) {
        Actor? foe;
        var best = Balance.turretRange;
        for (final h in sim.combat.actors) {
          if (h.dead || h.kind != ActorKind.hostile) continue;
          final d = (h.pos - b.door).length;
          if (d < best) {
            best = d;
            foe = h;
          }
        }
        if (foe != null) {
          final d = foe.pos - b.door;
          sim.combat.fireFrom(WeaponKind.smg, b.door + d * (0.8 / d.length), d * (1 / d.length));
          _turretCool = Balance.turretCooldown;
        }
      }
    }
  }

  // ---------------------------------------------------------------- actions (run by Shops.buy)

  void buy(int siteIndex) => site = siteIndex;

  void storeAmmo(PlayerState p) {
    for (final e in p.ammo.entries) {
      if (e.value > 0) stash[e.key] = (stash[e.key] ?? 0) + e.value;
    }
    p.ammo.updateAll((_, _) => 0);
  }

  void takeAmmo(PlayerState p) {
    for (final w in stash.keys.toList()) {
      final cap = Balance.weapons[w]!.ammoCap;
      final take = math.min(stash[w]!, cap - (p.ammo[w] ?? 0));
      if (take <= 0) continue;
      p.ammo[w] = (p.ammo[w] ?? 0) + take;
      stash[w] = stash[w]! - take;
      if (stash[w] == 0) stash.remove(w);
    }
  }

  /// Puts the player's vehicle in the garage; the player stands at the door.
  void park(PlayerState p, VehicleState v) {
    garage.add(GarageCar(v.kind, paint: v.paint, armored: v.armored, hp: (v.hp / v.spec.hp).clamp(0.05, 1)));
    sim.combat.crewOutOf(v.id);
    p
      ..vehicleId = null
      ..atHelm = false
      ..pos = place!.door;
    sim.removeVehicle(v.id);
  }

  /// Brings car [i] out of the garage at the door, full tank.
  void fetch(int i) {
    final c = garage.removeAt(i);
    final door = place!.door;
    sim.addVehicle(c.kind, door + const Vec2(0, 4), 0, fuel: Balance.fuelTank)
      ..paint = c.paint
      ..armored = c.armored
      ..hp = Balance.vehicles[c.kind]!.hp * c.hp;
  }

  int get stashed => stash.values.fold(0, (a, b) => a + b);

  void fingerprint(void Function(int) addInt) {
    addInt(site ?? -1);
    addInt(built.fold(0, (m, u) => m | 1 << u.index));
    addInt(stashed);
    addInt(garage.length);
  }

  Map<String, Object?> toJson() => {
    'site': ?site,
    'built': [for (final u in built) u.name],
    'stash': {for (final e in stash.entries) e.key.name: e.value},
    'garage': [for (final c in garage) c.toJson()],
  };

  void loadJson(Map<String, Object?>? json) {
    if (json == null) return;
    site = json['site'] as int?;
    for (final n in (json['built'] as List?) ?? const []) {
      final u = BaseUpgrade.values.asNameMap()[n];
      if (u != null) built.add(u);
    }
    for (final e in ((json['stash'] as Map?) ?? const {}).entries) {
      final w = WeaponKind.values.asNameMap()[e.key];
      if (w != null) stash[w] = (e.value as num).toInt();
    }
    for (final c in ((json['garage'] as List?) ?? const []).cast<Map<String, Object?>>()) {
      final g = GarageCar.fromJson(c);
      if (g != null) garage.add(g);
    }
  }
}
