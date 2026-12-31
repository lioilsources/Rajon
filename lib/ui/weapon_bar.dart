import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/balance.dart';
import '../core/combat/weapons.dart';
import '../core/sim.dart';
import '../game/palette.dart';
import '../game/rajon_game.dart';

/// The hand weapons as a row of slots with a drawn silhouette, ammunition and tier
/// (plan Z1). A tap picks the weapon; at the controls of a car the car's gun shows instead.
class WeaponBar extends StatelessWidget {
  const WeaponBar({super.key, required this.game, required this.player, this.vehicleGun});

  final RajonGame game;
  final PlayerState player;

  /// The gun of the vehicle the player drives, if any.
  final WeaponKind? vehicleGun;

  @override
  Widget build(BuildContext context) {
    final gun = vehicleGun;
    if (gun != null) return _Slot(kind: gun, ammo: null, tier: 0, selected: true);
    return Row(
      key: const Key('weaponBar'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < (game.sim.spy == null ? weaponSlots.length : spySlots); i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: GestureDetector(
              key: Key('weaponSlot$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => player.weaponSlot == i ? game.touch.reload = true : game.touch.weaponSlot = i,
              child: _Slot(
                kind: weaponSlots[i],
                ammo: weaponSlots[i] == WeaponKind.fists
                    ? null
                    : switch (player.roundsOf(weaponSlots[i])) {
                        (final l, final r) => l + r,
                      },
                tier: player.tierOf(weaponSlots[i]),
                selected: player.weaponSlot == i,
                reload: player.reloading == weaponSlots[i]
                    ? 1 - player.reloadLeft / player.reloadTimeOf(weaponSlots[i])
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.kind, required this.ammo, required this.tier, required this.selected, this.reload});

  final WeaponKind kind;

  /// Rounds left, null for fists and an unlimited vehicle gun.
  final int? ammo;
  final int tier;
  final bool selected;

  /// A reload under way, 0..1 (plan Z5).
  final double? reload;

  @override
  Widget build(BuildContext context) {
    final empty = ammo == 0;
    final colour = empty ? Palette.muted.withValues(alpha: 0.5) : Palette.text;
    return Container(
      width: 46,
      padding: const EdgeInsets.fromLTRB(3, 3, 3, 2),
      decoration: BoxDecoration(
        color: selected ? Palette.accent.withValues(alpha: 0.28) : const Color(0x33000000),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: selected ? Palette.accent : Palette.border, width: selected ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 38, height: 18, child: CustomPaint(painter: WeaponIconPainter(kind, colour))),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                ammo == null ? '∞' : '$ammo',
                style: TextStyle(
                  color: colour,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              for (var k = 0; k < math.min(tier, Balance.weaponTierMax); k++)
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.only(left: 2),
                  decoration: const BoxDecoration(color: Palette.warm, shape: BoxShape.circle),
                ),
            ],
          ),
          if (reload case final r?)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: LinearProgressIndicator(
                key: const Key('reloadBar'),
                value: r.clamp(0.0, 1.0),
                minHeight: 3,
                color: Palette.warm,
                backgroundColor: const Color(0x33000000),
              ),
            ),
        ],
      ),
    );
  }
}

/// A side view of a weapon, drawn from simple shapes into a box about twice as wide as tall.
class WeaponIconPainter extends CustomPainter {
  const WeaponIconPainter(this.kind, this.colour);

  final WeaponKind kind;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final fill = Paint()..color = colour;
    RRect box(double l, double t, double r, double b) =>
        RRect.fromLTRBR(l * w, t * h, r * w, b * h, Radius.circular(h * 0.08));
    switch (kind) {
      case WeaponKind.fists:
        // A fist from the side: the knuckles and the thumb.
        canvas
          ..drawRRect(box(0.32, 0.22, 0.7, 0.8), fill)
          ..drawRRect(box(0.62, 0.3, 0.76, 0.72), fill)
          ..drawRRect(box(0.24, 0.5, 0.5, 0.68), fill);
      case WeaponKind.pistol:
        canvas
          ..drawRRect(box(0.25, 0.2, 0.75, 0.45), fill)
          ..drawRRect(box(0.27, 0.4, 0.42, 0.85), fill);
      case WeaponKind.smg:
        canvas
          ..drawRRect(box(0.08, 0.25, 0.92, 0.5), fill)
          ..drawRRect(box(0.3, 0.45, 0.42, 0.85), fill)
          ..drawRRect(box(0.52, 0.45, 0.6, 0.95), fill);
      case WeaponKind.grenade:
        canvas
          ..drawCircle(Offset(w * 0.5, h * 0.58), h * 0.36, fill)
          ..drawRRect(box(0.44, 0.1, 0.58, 0.28), fill);
      case WeaponKind.rocket:
        canvas
          ..drawRRect(box(0.02, 0.3, 0.98, 0.6), fill)
          ..drawRRect(box(0.0, 0.2, 0.12, 0.7), fill)
          ..drawRRect(box(0.45, 0.55, 0.55, 0.9), fill);
      case WeaponKind.flamer:
        canvas
          ..drawRRect(box(0.3, 0.3, 0.95, 0.5), fill)
          ..drawCircle(Offset(w * 0.18, h * 0.55), h * 0.32, fill)
          ..drawRRect(box(0.5, 0.45, 0.6, 0.85), fill);
      case WeaponKind.mg:
        canvas
          ..drawRRect(box(0.0, 0.3, 1.0, 0.5), fill)
          ..drawRRect(box(0.15, 0.2, 0.5, 0.65), fill)
          ..drawRRect(box(0.25, 0.6, 0.35, 0.95), fill);
      case WeaponKind.cannon:
        canvas
          ..drawRRect(box(0.0, 0.3, 0.62, 0.95), fill)
          ..drawRRect(box(0.55, 0.45, 1.0, 0.6), fill);
    }
  }

  @override
  bool shouldRepaint(WeaponIconPainter old) => old.kind != kind || old.colour != colour;
}

/// Speed in km/h on an arc that turns red above [limit] (plan Z1).
class Speedometer extends StatelessWidget {
  const Speedometer({super.key, required this.kmh, required this.limit, required this.unit});

  final double kmh;
  final int? limit;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final over = limit != null && kmh > limit! + 2;
    return SizedBox(
      key: const Key('speedometer'),
      width: 72,
      height: 44,
      child: CustomPaint(
        painter: _SpeedPainter(kmh / Balance.speedoMax, limit == null ? null : limit! / Balance.speedoMax, over),
        child: Align(
          alignment: const Alignment(0, 0.75),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: kmh.round().toString(),
                  style: TextStyle(
                    color: over ? Palette.accent : Palette.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(color: Palette.muted, fontSize: 10),
                ),
              ],
            ),
            style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ),
      ),
    );
  }
}

class _SpeedPainter extends CustomPainter {
  _SpeedPainter(this.value, this.limit, this.over);

  final double value;
  final double? limit;
  final bool over;

  static const double _start = math.pi * 0.85, _sweep = math.pi * 1.3;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: Offset(size.width / 2, size.height * 0.78), radius: size.width * 0.42);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Palette.border;
    canvas.drawArc(r, _start, _sweep, false, track);
    canvas.drawArc(
      r,
      _start,
      _sweep * value.clamp(0.0, 1.0),
      false,
      track..color = over ? Palette.accent : Palette.warm,
    );
    final l = limit;
    if (l != null) {
      final a = _start + _sweep * l.clamp(0.0, 1.0);
      final c = r.center;
      final rad = r.width / 2;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (rad - 5),
        c + Offset(math.cos(a), math.sin(a)) * (rad + 5),
        Paint()
          ..strokeWidth = 2
          ..color = Palette.text,
      );
    }
  }

  @override
  bool shouldRepaint(_SpeedPainter old) => old.value != value || old.limit != limit || old.over != over;
}
