import 'dart:async';

import 'package:flutter/material.dart';

import '../core/balance.dart';
import '../core/combat/weapons.dart';
import '../core/places/jobs.dart';
import '../core/sim.dart';
import '../core/vehicle.dart';
import '../core/weather.dart';
import '../game/palette.dart';
import '../game/portraits.dart';
import '../game/rajon_game.dart';
import '../game/touch_input.dart';
import '../game/world_renderer.dart';
import '../l10n/app_localizations.dart';
import '../game/input_scheme.dart';
import 'place_panel.dart';
import 'quip_text.dart';
import 'site_names.dart';
import 'weapon_bar.dart';

/// Player-facing name of a vehicle kind (plan §8.2).
String vehicleName(AppLocalizations l, VehicleKind k) => switch (k) {
  VehicleKind.compact => l.vehCompact,
  VehicleKind.rattler => l.vehRattler,
  VehicleKind.sports => l.vehSports,
  VehicleKind.sedan => l.vehSedan,
  VehicleKind.police => l.vehPolice,
  VehicleKind.taxi => l.vehTaxi,
  VehicleKind.van => l.vehVan,
  VehicleKind.bus => l.vehBus,
  VehicleKind.truck => l.vehTruck,
  VehicleKind.lorry => l.vehLorry,
  VehicleKind.tankSmall => l.vehTankSmall,
  VehicleKind.tankLarge => l.vehTankLarge,
  VehicleKind.boat => l.vehBoat,
  VehicleKind.ferry => l.vehFerry,
  VehicleKind.tram => l.vehTram,
  VehicleKind.locomotive => l.vehLocomotive,
  VehicleKind.carriage => l.vehCarriage,
};

/// What the message bar says; [names] are the players' over the network.
String eventText(AppLocalizations l, SimEvent e, [List<String> names = const []]) => switch (e.kind) {
  SimEventKind.spyRound => l.msgSpyRound('${e.amount.round()}'),
  SimEventKind.spyOver => l.spyOver,
  SimEventKind.spyKill when e.player == null => l.msgSpyOut(_nameOf(names, e.other)),
  SimEventKind.spyKill => l.msgSpyKill(_nameOf(names, e.player), _nameOf(names, e.other), '${e.amount.round()}'),
  SimEventKind.spyWrong => l.msgSpyWrong(_nameOf(names, e.player)),
  SimEventKind.spyBlend => l.msgSpyBlend,
  SimEventKind.spyNoWalk => l.msgSpyNoWalk,
  SimEventKind.carjacked => l.msgCarjacked,
  SimEventKind.boarded => l.msgBoarded(vehicleName(l, e.vehicle!)),
  SimEventKind.leftVehicle => l.msgLeft,
  SimEventKind.noVehicle => l.msgNoVehicle,
  SimEventKind.dockFirst => l.msgDockFirst,
  SimEventKind.splash => l.msgSplash,
  SimEventKind.emptyTank => l.msgEmptyTank,
  SimEventKind.stall => l.msgStall,
  SimEventKind.playerJoined => l.msgPlayerJoined,
  SimEventKind.playerLeft => l.msgPlayerLeft,
  SimEventKind.regrouped => l.msgRegrouped,
  SimEventKind.passenger => l.msgPassenger,
  SimEventKind.onDeck => l.msgOnDeck,
  SimEventKind.atHelm => l.msgAtHelm,
  SimEventKind.noAmmo => l.msgNoAmmo(weaponName(l, e.weapon)),
  SimEventKind.burning => l.msgBurning,
  SimEventKind.crewDown => l.msgCrewDown,
  SimEventKind.died => e.amount > 0 ? l.msgDiedFine(e.amount.round().toString()) : l.msgDied,
  SimEventKind.mineLimit => l.msgMineLimit,
  SimEventKind.pickedUp => l.msgPickedUp(weaponName(l, e.weapon)),
  SimEventKind.paid => e.amount > 0 ? l.msgPaid(e.amount.round().toString()) : l.msgDone,
  SimEventKind.refused => refusalText(l, e),
  SimEventKind.jobTaken => l.msgJobTaken(jobName(l, e.job!)),
  SimEventKind.jobDone => l.msgJobDone(e.amount.round().toString()),
  SimEventKind.jobFailed => l.msgJobFailed,
  SimEventKind.noSeat => l.msgNoSeat,
  SimEventKind.fareIn => l.msgFareIn,
  SimEventKind.parcelIn => l.msgParcelIn,
  SimEventKind.guardStart => l.msgGuardStart,
  SimEventKind.bombSet => l.msgBombSet,
  SimEventKind.roofUp => l.msgRoofUp,
  SimEventKind.roofDown => l.msgRoofDown,
  SimEventKind.roofFall => l.msgRoofFall,
  SimEventKind.crewLevelUp => l.msgCrewLevel(crewName(l, e.crewName ?? 0), '${e.amount.round()}'),
  SimEventKind.crewBack => l.msgCrewBack(crewName(l, e.crewName ?? 0)),
  SimEventKind.railWait => l.msgRailWait,
  // A sound only; never shown (see RajonGame.lastEvent).
  SimEventKind.tramBell => '',
  SimEventKind.thunder => '',
  SimEventKind.horn => '',
  SimEventKind.punch || SimEventKind.swing || SimEventKind.roll => '',
  SimEventKind.reload || SimEventKind.reloaded || SimEventKind.shout => '',
  SimEventKind.takedown => l.msgTakedown,
  SimEventKind.districtWon => l.msgDistrictWon(districtName(l, e.district ?? '')),
  SimEventKind.districtLost => l.msgDistrictLost(districtName(l, e.district ?? '')),
  SimEventKind.tribute => l.msgTribute(e.amount.round().toString()),
  SimEventKind.raidWarning =>
    e.atBase ? l.msgRaidOnBase(l.gangName) : l.msgRaidOnDistrict(l.gangName, districtName(l, e.district ?? '')),
  SimEventKind.raidStart => l.msgRaidStart,
  SimEventKind.raidRepelled => l.msgRaidRepelled(e.amount.round().toString()),
  SimEventKind.raidLost => e.atBase ? l.msgRaidLostBase : l.msgRaidLostDistrict(districtName(l, e.district ?? '')),
  SimEventKind.gangBeaten => l.msgGangBeaten(l.gangName, e.amount.round().toString()),
  SimEventKind.lowFuel => l.msgLowFuel,
  SimEventKind.jerrycan => l.msgJerrycan,
  SimEventKind.wantedUp => l.msgWantedUp('${e.amount.round()}'),
  SimEventKind.wantedDown => e.amount > 0 ? l.msgWantedDown('${e.amount.round()}') : l.msgWantedGone,
  SimEventKind.arrested => l.msgArrested,
  SimEventKind.surrendered => l.msgSurrendered(e.amount.round().toString()),
  SimEventKind.bribed => l.msgBribed(e.amount.round().toString()),
  SimEventKind.bribeFailed => l.msgBribeFailed,
  SimEventKind.fled => l.msgFled,
  SimEventKind.speedFine => l.msgSpeedFine(e.amount.round().toString()),
  SimEventKind.compensation => l.msgCompensation(e.amount.round().toString()),
  SimEventKind.districtHated => l.msgDistrictHated(districtName(l, e.district ?? '')),
  SimEventKind.megaphone => e.vehicle != null ? l.msgMegaphoneCar : l.msgMegaphoneFoot,
  SimEventKind.wantedCleared => l.msgWantedCleared,
};

String _nameOf(List<String> names, int? i) => i != null && i < names.length ? names[i] : '?';

String jobName(AppLocalizations l, JobKind k) => switch (k) {
  JobKind.taxi => l.jobTaxi,
  JobKind.deliver => l.jobDeliver,
  JobKind.hit => l.jobHit,
  JobKind.protect => l.jobProtect,
  JobKind.bomb => l.jobBomb,
  JobKind.clear => l.jobClear,
  JobKind.amends => l.jobAmends,
};

/// What to do now for the running job.
String jobObjective(AppLocalizations l, Job j) => switch (j.offer.kind) {
  JobKind.taxi => j.stage == 0 ? l.objTaxiPick : l.objTaxiRide,
  JobKind.deliver => j.stage == 0 ? l.objDeliverGet : l.objDeliverDrop,
  JobKind.hit => l.objHit,
  JobKind.protect => j.stage == 0 ? l.objProtectGo : l.objProtectGuard(j.timer.ceil().toString()),
  JobKind.bomb => j.stage == 0 ? l.objBombGo : l.objBombRun(j.timer.ceil().toString()),
  JobKind.clear => l.objClear,
  JobKind.amends => j.stage == 0 ? l.objAmendsGet : l.objAmendsDrop,
};

/// The running job's objective, under the top edge.
class JobHud extends StatelessWidget {
  const JobHud({super.key, required this.game});

  final RajonGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        if (game.sim.spy != null) return SpyHud(game: game);
        final j = game.sim.jobs.active;
        if (j == null) return const SizedBox.shrink();
        return _Panel(
          child: Text(
            '${jobName(l, j.offer.kind)}: ${jobObjective(l, j)}',
            key: const Key('jobObjective'),
            style: _style.copyWith(color: Palette.warm),
          ),
        );
      },
    );
  }
}

/// Player-facing weapon name; null is the vest.
String weaponName(AppLocalizations l, WeaponKind? w) => switch (w) {
  null => l.weaponVest,
  WeaponKind.fists => l.weaponFists,
  WeaponKind.pistol => l.weaponPistol,
  WeaponKind.smg => l.weaponSmg,
  WeaponKind.grenade => l.weaponGrenade,
  WeaponKind.rocket => l.weaponRocket,
  WeaponKind.flamer => l.weaponFlamer,
  WeaponKind.mg => l.weaponMg,
  WeaponKind.cannon => l.weaponCannon,
};

/// Top left: health, vest and money.
class PlayerHud extends StatelessWidget {
  const PlayerHud({super.key, required this.game, this.index = 0});

  final RajonGame game;

  /// Which player: the second one (plan Z6a) gets a smaller panel with their portrait,
  /// weapon and rounds; the wanted level (shared) and the clock are in the first's.
  final int index;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        if (index > 0 && game.sim.spy != null) return SpyScores(game: game);
        if (index > 0 && game.net != null && game.sim.players.length > 1) return NetPlayersHud(game: game);
        if (index >= game.sim.players.length) return const SizedBox.shrink();
        final p = index == 0 ? game.self : game.sim.players[index];
        if (index > 0) return _secondPanel(l, p);
        return _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Bar(icon: Icons.favorite, value: p.hp / Balance.playerMaxHp, colour: Palette.accent),
              const SizedBox(height: 4),
              _Bar(icon: Icons.shield, value: p.armor / Balance.vestMax, colour: const Color(0xFF6E8FA8)),
              const SizedBox(height: 4),
              if (game.sim.spy == null)
                Text(l.money(p.money.round().toString()), style: _style.copyWith(color: Palette.warm)),
              // One level for everybody.
              if (game.sim.law.wanted > 0) ...[
                const SizedBox(height: 4),
                WantedStars(level: game.sim.law.wanted, seen: game.sim.law.unseen == 0),
              ],
              if (game.sim.spy != null)
                SpyState(game: game)
              else if (game.sim.dayNight) ...[
                const SizedBox(height: 4),
                _Clock(
                  hour: game.sim.hour,
                  night: game.sim.darkness >= Balance.duskDarkness,
                  season: game.sim.season,
                  sky: game.sim.weatherOn && game.sim.weather.amount > 0.3 ? game.sim.weather.sky : Sky.clear,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _secondPanel(AppLocalizations l, PlayerState p) => _Panel(
    child: SizedBox(
      width: 150,
      child: Column(
        key: Key('playerHud$index'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Portrait(game.sim.wardrobe.face(index), size: 28),
              const SizedBox(width: 6),
              Text(l.hudPlayer('${index + 1}'), style: _style.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          _Bar(icon: Icons.favorite, value: p.hp / Balance.playerMaxHp, colour: Palette.accent),
          const SizedBox(height: 4),
          _Bar(icon: Icons.shield, value: p.armor / Balance.vestMax, colour: const Color(0xFF6E8FA8)),
          const SizedBox(height: 4),
          Text(
            _weaponLine(l, p, game.sim.vehicleById(p.vehicleId)),
            style: _style.copyWith(fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(l.money(p.money.round().toString()), style: _style.copyWith(color: Palette.warm, fontSize: 12)),
        ],
      ),
    ),
  );
}

/// Everyone else in a network game (plan Z6b): ring colour, name and health.
class NetPlayersHud extends StatelessWidget {
  const NetPlayersHud({super.key, required this.game});

  final RajonGame game;

  @override
  Widget build(BuildContext context) => _Panel(
    child: SizedBox(
      width: 120,
      child: Column(
        key: const Key('netPlayers'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, p) in game.sim.players.indexed)
            if (i != game.myIndex) ...[
              Text(
                i < game.netNames.length ? game.netNames[i] : '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style.copyWith(
                  fontSize: 12,
                  color: WorldRenderer.playerRing[i % WorldRenderer.playerRing.length],
                ),
              ),
              _Bar(icon: Icons.favorite, value: p.hp / Balance.playerMaxHp, colour: Palette.accent),
            ],
        ],
      ),
    ),
  );
}

/// Everybody's points in "Na špiona" (plan Z6c), the best first.
class SpyScores extends StatelessWidget {
  const SpyScores({super.key, required this.game, this.wins = false});

  final RajonGame game;

  /// Everybody, with the rounds won.
  final bool wins;

  static const int _rows = 3;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final agents = game.sim.spy!.agents;
    final order = [for (var i = 0; i < agents.length; i++) i]
      ..sort((a, b) {
        final c = agents[b].score.compareTo(agents[a].score);
        return c != 0 ? c : a.compareTo(b);
      });
    // During the round only the best and this player: more rows would reach over the messages.
    if (!wins && order.length > _rows) {
      final mine = order.indexOf(game.myIndex);
      order.removeRange(_rows, order.length);
      if (mine >= _rows) order.last = game.myIndex;
    }
    return _Panel(
      child: SizedBox(
        width: wins ? 230 : 120,
        child: Column(
          key: Key(wins ? 'spyResults' : 'spyScores'),
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final i in order)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _nameOf(game.netNames, i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style.copyWith(
                        fontSize: wins ? 14 : 12,
                        color: i == game.myIndex ? Palette.accent : Palette.text,
                      ),
                    ),
                  ),
                  Text('${agents[i].score}', style: _style.copyWith(fontWeight: FontWeight.w800)),
                  if (wins)
                    SizedBox(
                      width: 90,
                      child: Text(l.spyWins('${agents[i].wins}'), textAlign: TextAlign.end, style: _small),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// "Na špiona" (plan Z6c), below the player's figure: the rules at the start and the
/// scores in the break.
class SpyHud extends StatelessWidget {
  const SpyHud({super.key, required this.game});

  final RajonGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final spy = game.sim.spy!;
    final rules = spy.round == 1 && Balance.spyRound - spy.left < Balance.spyRulesShown;
    if (!spy.paused && !rules) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 90),
      child: spy.paused
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Panel(
                  child: Text(l.spyNext('${spy.left.ceil()}'), style: _style.copyWith(color: Palette.warm)),
                ),
                const SizedBox(height: 6),
                SpyScores(game: game, wins: true),
              ],
            )
          : _Panel(
              child: Text(l.spyRules, key: const Key('spyRules'), style: _style),
            ),
    );
  }
}

/// Time left of the round and how well this player is hidden (plan Z6c).
class SpyState extends StatelessWidget {
  const SpyState({super.key, required this.game});

  final RajonGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final spy = game.sim.spy!;
    final me = spy.agents[game.myIndex];
    final s = spy.paused ? 0 : spy.left.ceil();
    final (String state, Color colour) = me.outside > 0
        ? (l.spyOutside, Palette.accent)
        : me.revealed > 0
        ? (l.spySeen('${me.revealed.ceil()}'), Palette.accent)
        : game.self.guise != null
        ? (l.spyHidden, const Color(0xFF8BC34A))
        : (l.spyOpen, Palette.warm);
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
            style: _style.copyWith(fontWeight: FontWeight.w800),
          ),
          if (!spy.paused)
            Text(
              state,
              key: const Key('spyState'),
              style: _style.copyWith(color: colour),
            ),
        ],
      ),
    );
  }
}

/// The wanted level as five badges (plan Z3); they blink while the police sees the player.
class WantedStars extends StatelessWidget {
  const WantedStars({super.key, required this.level, required this.seen});

  final int level;
  final bool seen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final on = !seen || DateTime.now().millisecond < 600;
    return Semantics(
      label: l.wantedLabel('$level'),
      child: Row(
        key: const Key('wanted'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < Balance.wantedMax; i++)
            Icon(
              i < level ? Icons.star : Icons.star_border,
              size: 18,
              color: i < level ? (on ? const Color(0xFF4F8DF5) : const Color(0xFFE5483B)) : Palette.muted,
            ),
        ],
      ),
    );
  }
}

/// Above the control band: weapon and ammo, and the vehicle's name, HP and fuel.
class StatusHud extends StatelessWidget {
  const StatusHud({super.key, required this.game});

  final RajonGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        final p = game.self;
        final car = game.sim.vehicleById(p.vehicleId);
        return _Panel(
          child: Column(
            key: const Key('status'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (car != null) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      vehicleName(l, car.kind),
                      key: const Key('vehicleName'),
                      style: _style.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (p.atHelm && !car.spec.rail) ...[
                      const SizedBox(width: 8),
                      Speedometer(kmh: car.speed.abs() * 3.6, limit: game.speedLimit, unit: l.speedUnit),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                SizedBox(
                  width: 120,
                  child: _Bar(value: car.hp / car.spec.hp, colour: const Color(0xFF7FB069)),
                ),
                Text(
                  car.spec.rail ? l.vehicleHp(car.hp.round()) : l.vehicleStatus(car.hp.round(), car.fuel.round()),
                  style: _small,
                ),
                const SizedBox(height: 4),
              ],
              Text(_weaponLine(l, p, car), key: const Key('weapon'), style: _style),
              const SizedBox(height: 4),
              WeaponBar(game: game, player: p, vehicleGun: _vehicleGun(p, car)),
            ],
          ),
        );
      },
    );
  }
}

/// The gun the player fires at the controls of a road vehicle, if any.
WeaponKind? _vehicleGun(PlayerState p, VehicleState? car) =>
    car != null && p.atHelm && !car.spec.boat ? (car.spec.tank ? WeaponKind.cannon : WeaponKind.mg) : null;

String _weaponLine(AppLocalizations l, PlayerState p, VehicleState? car) {
  final gun = _vehicleGun(p, car);
  if (gun != null) return '${weaponName(l, gun)}  ∞';
  if (p.weapon == WeaponKind.fists) return weaponName(l, p.weapon);
  final tier = p.tierOf(p.weapon);
  final name = tier > 0 ? '${weaponName(l, p.weapon)} ${tierMark(tier)}' : weaponName(l, p.weapon);
  if (p.magazineOf(p.weapon) == 0) return '$name  ${p.ammo[p.weapon] ?? 0}';
  final (loaded, reserve) = p.roundsOf(p.weapon);
  return p.reloading == p.weapon ? '$name  ${l.hudReloading}' : '$name  $loaded / $reserve';
}

/// Short messages under the top edge; each fades after a moment.
class MessageHud extends StatefulWidget {
  const MessageHud({super.key, required this.game});

  final RajonGame game;

  @override
  State<MessageHud> createState() => _MessageHudState();
}

class _MessageHudState extends State<MessageHud> {
  SimEvent? _shown;
  String? _note;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.game.lastEvent.addListener(_onEvent);
    widget.game.note.addListener(_onNote);
  }

  void _show(SimEvent? e, String? note, int ms) {
    _timer?.cancel();
    setState(() {
      _shown = e;
      _note = note;
    });
    _timer = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => _shown = _note = null);
    });
  }

  void _onEvent() => _show(widget.game.lastEvent.value, null, 2200);

  void _onNote() {
    final n = widget.game.note.value;
    if (n != null) _show(null, n, 3500);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.game.lastEvent.removeListener(_onEvent);
    widget.game.note.removeListener(_onNote);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _shown;
    final text = _note ?? (e == null ? null : eventText(AppLocalizations.of(context), e, widget.game.netNames));
    return AnimatedOpacity(
      opacity: text == null ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      child: text == null ? const SizedBox.shrink() : _Panel(child: Text(text, style: _style)),
    );
  }
}

/// The player's last quip as a subtitle (sound plan Z2), for a few seconds.
class QuipSubtitle extends StatefulWidget {
  const QuipSubtitle({super.key, required this.game});

  final RajonGame game;

  @override
  State<QuipSubtitle> createState() => _QuipSubtitleState();
}

class _QuipSubtitleState extends State<QuipSubtitle> {
  String? _key;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.game.sound.quip.addListener(_onQuip);
  }

  void _onQuip() {
    final k = widget.game.sound.quip.value;
    if (k == null) return;
    widget.game.sound.quip.value = null;
    _timer?.cancel();
    setState(() => _key = k);
    _timer = Timer(Duration(milliseconds: Balance.quipShownMs), () {
      if (mounted) setState(() => _key = null);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.game.sound.quip.removeListener(_onQuip);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = _key;
    final text = k == null || !Settings.subtitles.value ? null : quipText(AppLocalizations.of(context), k);
    final face = k == null || k.startsWith('shout') ? '' : widget.game.sim.wardrobe.face(0);
    return AnimatedOpacity(
      opacity: text == null ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      child: text == null
          ? const SizedBox.shrink()
          : _Panel(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The speaker's portrait (plan Z4 §5.3); enemy shouts have none.
                  if (face.isNotEmpty) ...[
                    Portrait(face, key: const Key('quipPortrait'), size: 32),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      '„$text“',
                      key: const Key('quipSubtitle'),
                      textAlign: TextAlign.center,
                      style: _style.copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// A button that reports while it is held (the core acts on the press).
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.label, required this.onHeld, this.size = 64, this.highlight = false});

  final String label;
  final ValueChanged<bool> onHeld;
  final double size;
  final bool highlight;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    widget.onHeld(v);
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                (_down ? Palette.accent : (widget.highlight ? Palette.accent.withValues(alpha: 0.55) : Palette.surface))
                    .withValues(alpha: _down ? 0.95 : 0.75),
            border: Border.all(color: Palette.border, width: 2),
          ),
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(widget.label, maxLines: 1, style: _style.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

/// Action buttons; Paluba shows only on a boat.
class ActionButtons extends StatelessWidget {
  const ActionButtons({super.key, required this.game, required this.touch});

  final RajonGame game;
  final TouchInput touch;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        final p = game.self;
        final car = game.sim.vehicleById(p.vehicleId);
        final onBoat = car != null && car.kind == VehicleKind.boat;
        final driving = car != null && p.atHelm && !onBoat;
        final crewAboard = car != null && game.sim.combat.actors.any((a) => a.vehicleId == car.id);
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            if (onBoat)
              HoldButton(key: const Key('btnDeck'), label: l.btnDeck, size: 56, onHeld: (v) => touch.deck = v),
            if (crewAboard)
              HoldButton(key: const Key('btnDrop'), label: l.btnDrop, size: 56, onHeld: (v) => touch.dropCrew = v),
            if (driving)
              HoldButton(key: const Key('btnMine'), label: l.btnMine, size: 56, onHeld: (v) => touch.mine = v),
            if (driving)
              HoldButton(key: const Key('btnHorn'), label: l.btnHorn, size: 56, onHeld: (v) => touch.horn = v),
            if (driving)
              HoldButton(
                key: const Key('btnRadio'),
                label: l.btnRadio,
                size: 56,
                onHeld: (v) {
                  if (v) game.radio.step(1);
                },
              ),
            if (car == null)
              HoldButton(
                key: const Key('btnWeapon'),
                label: l.btnWeapon,
                size: 56,
                onHeld: (v) => touch.nextWeapon = v,
              ),
            if (game.sim.spy != null)
              HoldButton(
                key: const Key('btnBlend'),
                label: l.btnBlend,
                highlight: p.guise != null,
                onHeld: (v) => touch.interact = v,
              )
            else
              HoldButton(key: const Key('btnAct'), label: l.btnAct, size: 56, onHeld: (v) => touch.interact = v),
            if (driving)
              HoldButton(key: const Key('btnHandbrake'), label: l.btnHandbrake, onHeld: (v) => touch.handbrake = v)
            else
              HoldButton(key: const Key('btnJump'), label: l.btnJump, onHeld: (v) => touch.jump = v),
            if (game.sim.spy == null)
              HoldButton(
                key: const Key('btnVehicle'),
                label: l.btnVehicle,
                size: 64,
                highlight: car != null,
                onHeld: (v) => touch.vehicle = v,
              ),
            HoldButton(
              key: const Key('btnFire'),
              label: l.btnFire,
              size: 84,
              highlight: true,
              onHeld: (v) => touch.fire = v,
            ),
          ],
        );
      },
    );
  }
}

const TextStyle _style = TextStyle(color: Palette.text, fontSize: 14, fontFeatures: [FontFeature.tabularFigures()]);
const TextStyle _small = TextStyle(color: Palette.muted, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]);

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: Palette.surface.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(8)),
    child: child,
  );
}

class _Bar extends StatelessWidget {
  const _Bar({this.icon, required this.value, required this.colour});

  final IconData? icon;
  final double value;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: icon == null ? null : 90,
        height: 7,
        child: LinearProgressIndicator(value: value.clamp(0, 1), color: colour, backgroundColor: Palette.border),
      ),
    );
    if (icon == null) return bar;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colour),
        const SizedBox(width: 6),
        bar,
      ],
    );
  }
}

/// The game hour with a sun or a moon (M7a.2).
class _Clock extends StatelessWidget {
  const _Clock({required this.hour, required this.night, required this.season, required this.sky});

  final double hour;
  final bool night;
  final Season season;
  final Sky sky;

  @override
  Widget build(BuildContext context) {
    final h = hour.floor(), m = ((hour - h) * 60).floor();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(night ? Icons.nightlight_round : Icons.wb_sunny, size: 14, color: night ? Palette.muted : Palette.warm),
        const SizedBox(width: 4),
        Text(
          AppLocalizations.of(context).clock(h.toString().padLeft(2, '0'), m.toString().padLeft(2, '0')),
          style: _style,
        ),
        const SizedBox(width: 6),
        Icon(seasonIcon(season), key: Key('season_${season.name}'), size: 13, color: Palette.muted),
        if (sky != Sky.clear) ...[
          const SizedBox(width: 4),
          Icon(skyIcon(sky), key: Key('sky_${sky.name}'), size: 13, color: Palette.muted),
        ],
      ],
    );
  }
}

IconData seasonIcon(Season s) => switch (s) {
  Season.spring => Icons.local_florist,
  Season.summer => Icons.park,
  Season.autumn => Icons.eco,
  Season.winter => Icons.ac_unit,
};

IconData skyIcon(Sky s) => switch (s) {
  Sky.clear => Icons.wb_sunny,
  Sky.cloudy => Icons.cloud,
  Sky.rain => Icons.water_drop,
  Sky.storm => Icons.thunderstorm,
  Sky.fog => Icons.foggy,
  Sky.snow => Icons.cloudy_snowing,
};

String seasonName(AppLocalizations l, Season s) => switch (s) {
  Season.spring => l.seasonSpring,
  Season.summer => l.seasonSummer,
  Season.autumn => l.seasonAutumn,
  Season.winter => l.seasonWinter,
};

String skyName(AppLocalizations l, Sky s) => switch (s) {
  Sky.clear => l.skyClear,
  Sky.cloudy => l.skyCloudy,
  Sky.rain => l.skyRain,
  Sky.storm => l.skyStorm,
  Sky.fog => l.skyFog,
  Sky.snow => l.skySnow,
};
