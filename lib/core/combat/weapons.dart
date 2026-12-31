/// Weapons and damage rules (plan §8.2, §8.3). Numbers live in [Balance].
library;

import '../balance.dart';

enum DamageKind { bullet, blast, fire, impact }

/// How a target takes damage.
enum Toughness { normal, armored, tank }

/// Fists, hand weapons (in cycling order), then vehicle guns.
enum WeaponKind { fists, pistol, smg, grenade, rocket, flamer, mg, cannon }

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
    this.magazine = 0,
    this.reload = 0,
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

  /// Rounds in a magazine (0: none, every shot from the reserve) and seconds to reload it (plan Z5).
  final int magazine;
  final double reload;

  bool get unlimited => ammoCap == 0;
}

/// The weapon bar: fists always in slot 0 (plan Z2a), then the hand weapons.
const List<WeaponKind> weaponSlots = [WeaponKind.fists, ...handWeapons];

/// The slot the game starts with (the pistol).
const int startSlot = 1;

/// The one gun of "Na špiona" (plan Z6c), and how many slots of the bar the mode uses.
const WeaponKind weaponOfSpies = WeaponKind.pistol;
const int spySlots = 2;

/// Hand weapons that take ammunition, in cycling order (shops, pickups, upgrades).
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
