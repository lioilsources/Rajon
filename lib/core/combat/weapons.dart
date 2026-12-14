/// Weapons and damage rules (plan §8.2, §8.3). Numbers live in [Balance].
library;

import '../balance.dart';

enum DamageKind { bullet, blast, fire, impact }

/// How a target takes damage.
enum Toughness { normal, armored, tank }

/// Hand weapons first (in cycling order), then vehicle guns.
enum WeaponKind { pistol, smg, grenade, rocket, flamer, mg, cannon }

/// Fixed properties of a weapon.
class WeaponSpec {
  const WeaponSpec({
    required this.damageKind,
    required this.damage,
    required this.rate,
    required this.speed,
    required this.range,
    this.radius = 0,
    this.ammoStart = 0,
    this.ammoCap = 0,
    this.spread = 0,
    this.pack = 0,
  });

  final DamageKind damageKind;

  /// Per hit, or at the centre of a blast.
  final double damage;

  /// Shots per second.
  final double rate;

  /// Projectile speed (m/s) and reach (m).
  final double speed, range;

  /// Blast radius, metres (0 = no blast).
  final double radius;

  /// Ammunition at the start and the most one can carry; 0 cap = unlimited.
  final int ammoStart, ammoCap;

  /// Random spread, radians either side.
  final double spread;

  /// Ammunition in a pickup.
  final int pack;

  bool get unlimited => ammoCap == 0;
}

/// Hand weapons in cycling order.
const List<WeaponKind> handWeapons = [
  WeaponKind.pistol,
  WeaponKind.smg,
  WeaponKind.grenade,
  WeaponKind.rocket,
  WeaponKind.flamer,
];

/// Damage multiplier for [kind] against [t] (plan §8.2). Fire against armour
/// counts only after [exposure] seconds of continuous flame.
double damageFactor(DamageKind kind, Toughness t, {double exposure = 0}) => switch (kind) {
  DamageKind.bullet => t == Toughness.normal ? 1 : 0,
  DamageKind.blast => switch (t) {
    Toughness.normal => 1,
    Toughness.armored => Balance.blastArmored,
    Toughness.tank => Balance.blastTank,
  },
  DamageKind.fire => switch (t) {
    Toughness.normal => 1,
    Toughness.armored => exposure >= Balance.fireArmoredAfter ? Balance.fireArmored : 0,
    Toughness.tank => exposure >= Balance.fireTankAfter ? Balance.fireTank : 0,
  },
  DamageKind.impact => switch (t) {
    Toughness.normal => 1,
    Toughness.armored => Balance.impactArmored,
    Toughness.tank => Balance.impactTank,
  },
};
