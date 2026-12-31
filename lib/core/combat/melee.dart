part of 'combat.dart';

/// Fists, the butt of a gun, silent takedowns, shoves and slow cars (plan Z2a).
extension _Melee on Combat {
  /// Where the player aims: the fired-at or locked point, the aim stick, or straight ahead.
  Vec2 _aimOf(PlayerState p, PlayerIntent it) {
    final target = it.fireAt ?? it.aimPoint;
    if (target != null && (target - p.pos).length > 0.3) return Combat._unit(target - p.pos);
    final d = it.aimDir;
    return d != null && d.length > 0.2 ? Combat._unit(d) : Vec2(DMath.sin(p.heading), -DMath.cos(p.heading));
  }

  /// [q] lies within [reach] of [from] and [cone] of [dir], with nothing in between.
  bool _ahead(Vec2 from, Vec2 dir, Vec2 q, double reach, double cone) {
    final d = q - from;
    if (!Combat._near(q, from, reach)) return false;
    final len = d.length;
    if (len > reach) return false;
    if (len > 1e-6 && (d.x * dir.x + d.y * dir.y) / len < DMath.cos(cone)) return false;
    return lineOfSight(from, q);
  }

  /// The nearest foe ahead of [from] within [reach] and [cone].
  Actor? _foeAhead(Vec2 from, Vec2 dir, double reach, double cone) {
    Actor? best;
    var bestD = double.infinity;
    for (final a in actors) {
      if (a.dead || a.vehicleId != null || !_foe(a) || !_ahead(from, dir, a.pos, reach, cone)) continue;
      final d = (a.pos - from).length;
      if (d < bestD) {
        best = a;
        bestD = d;
      }
    }
    return best;
  }

  /// A foe close enough in front for the butt of the gun.
  bool _buttTarget(PlayerState p, PlayerIntent it) =>
      _foeAhead(p.pos, _aimOf(p, it), Balance.buttReach + Balance.personRadius, Balance.meleeCone) != null;

  /// The player's blow: the next of the combo, or the butt; it turns to the nearest foe first.
  void _strike(PlayerState p, PlayerIntent it, {required bool butt}) {
    var dir = _aimOf(p, it);
    final foe = sim.spy != null
        ? _personAhead(p, dir, Balance.meleeTurnReach, Balance.meleeTurnCone)
        : _foeAhead(p.pos, dir, Balance.meleeTurnReach, Balance.meleeTurnCone)?.pos;
    if (foe != null) dir = Combat._unit(foe - p.pos);
    p.heading = Sim.headingOf(dir);
    if (p.comboLeft <= 0) p.combo = 0;
    final move = butt ? Strike.butt : Strike.values[p.combo];
    if (!butt) p.combo = (p.combo + 1) % 3;
    final kick = move == Strike.kick;
    p
      ..strike = move
      ..strikeAge = 0
      ..comboLeft = Balance.comboWindow
      ..fireCool = kick ? Balance.kickRecover : Balance.meleeGap;
    if (sim.spy != null) {
      final hit = _spyBlow(p, dir, move);
      // No "taken down" here: whether it was a player is told by the score.
      sim.events.add(SimEvent(hit ? SimEventKind.punch : SimEventKind.swing, at: p.pos));
      return;
    }
    final (hits, silent) = _blowAt(
      p.pos,
      dir,
      Team.player,
      butt ? Balance.buttDamage : Balance.comboDamage[move.index],
      kick ? Balance.kickPush : Balance.meleePush,
      kick ? Balance.kickStun : Balance.stunTime,
      fall: kick,
      reach: butt ? Balance.buttReach : Balance.meleeReach,
    );
    if (silent) {
      sim.events.add(SimEvent(SimEventKind.takedown, at: p.pos));
    } else {
      sim.events.add(SimEvent(hits > 0 ? SimEventKind.punch : SimEventKind.swing, at: p.pos));
    }
  }

  /// The nearest person ahead of [p], walkers and players alike: which one it is does not show.
  Vec2? _personAhead(PlayerState p, Vec2 dir, double reach, double cone) {
    Vec2? best;
    var bestD = double.infinity;
    void look(Vec2 q) {
      final d = (q - p.pos).length;
      if (d < bestD && _ahead(p.pos, dir, q, reach, cone)) {
        best = q;
        bestD = d;
      }
    }

    for (final w in sim.pedestrians.walkers) {
      if (!w.dead) look(w.pos);
    }
    for (final o in sim.players) {
      if (!identical(o, p)) look(o.pos);
    }
    return best;
  }

  /// A blow in "Na špiona" (plan Z6c): only the nearest person ahead takes it, and from behind
  /// it is their last. True if it hit anybody.
  bool _spyBlow(PlayerState p, Vec2 dir, Strike move) {
    final at = _personAhead(p, dir, Balance.meleeReach + Balance.personRadius, Balance.meleeCone);
    if (at == null) return false;
    final kick = move == Strike.kick;
    final damage = Balance.comboDamage[move.index];
    final push = kick ? Balance.kickPush : Balance.meleePush, stun = kick ? Balance.kickStun : Balance.stunTime;
    final away = Combat._unit(at - p.pos);
    for (final o in sim.players) {
      if (identical(o, p) || !identical(o.pos, at)) continue;
      if (o.untouchable) return true;
      final behind = _fromBehind(o.pos, o.heading, p.pos);
      hurtPlayer(o, behind ? Balance.playerMaxHp + o.armor : damage, by: p, silent: behind);
      if (!behind) o.knock(away, push, stun, fall: kick);
      return true;
    }
    for (final w in sim.pedestrians.walkers) {
      if (w.dead || !identical(w.pos, at)) continue;
      final behind = _fromBehind(w.pos, w.heading, p.pos);
      if (!behind) sim.pedestrians.knock(w, p.pos, away, push, stun, fall: kick);
      _hurtWalker(w, behind ? w.hp : damage, byPlayer: true, by: p);
      return true;
    }
    return false;
  }

  /// A blow from [from] along [dir] by [team]: everyone of the other side in the sector is hurt,
  /// thrown back and stunned. The player's blow from behind on someone unaware drops them at
  /// once. Returns how many were hit and whether it was a silent takedown.
  (int, bool) _blowAt(
    Vec2 from,
    Vec2 dir,
    Team team,
    double damage,
    double push,
    double stun, {
    bool fall = false,
    double reach = Balance.meleeReach,
    PlayerState? player,
  }) {
    final r = reach + Balance.personRadius;
    var hits = 0;
    var silent = false;
    if (team == Team.player) {
      for (final a in List.of(actors)) {
        if (a.dead || a.vehicleId != null) continue;
        if (a.kind != ActorKind.hostile && a.kind != ActorKind.cop) continue;
        if (!_ahead(from, dir, a.pos, r, Balance.meleeCone)) continue;
        hits++;
        final away = Combat._unit(a.pos - from);
        if (_unaware(a) && _fromBehind(a.pos, a.heading, from)) {
          silent = true;
          a.knock(away, push, Balance.kickStun, fall: true);
          _hurtActor(a, a.hp, team);
          continue;
        }
        a.knock(away, push, stun, fall: fall);
        _hurtActor(a, damage, team);
      }
      for (final w in sim.pedestrians.walkers) {
        if (w.dead || !_ahead(from, dir, w.pos, r, Balance.meleeCone)) continue;
        hits++;
        if (w.mode != WalkerMode.flee && _fromBehind(w.pos, w.heading, from)) {
          silent = true;
          _hurtWalker(w, w.hp, byPlayer: true);
          continue;
        }
        sim.pedestrians.knock(w, from, Combat._unit(w.pos - from), push, stun, fall: fall);
        _hurtWalker(w, damage, byPlayer: true);
      }
      return (hits, silent && hits == 1);
    }
    for (final p in sim.players) {
      if (p.vehicleId != null || p.roof != null || p.untouchable) continue;
      if (player != null && !identical(p, player)) continue;
      if (!_ahead(from, dir, p.pos, r, Balance.meleeCone)) continue;
      hits++;
      p.knock(Combat._unit(p.pos - from), push, stun, fall: fall);
      hurtPlayer(p, damage);
    }
    for (final c in actors) {
      if (c.dead || c.vehicleId != null || c.team == team || c.kind != ActorKind.crew) continue;
      if (!_ahead(from, dir, c.pos, r, Balance.meleeCone)) continue;
      hits++;
      c.knock(Combat._unit(c.pos - from), push, stun, fall: fall);
      _hurtActor(c, damage, team);
    }
    return (hits, false);
  }

  /// Does not know about the player: a hostile not alerted, an officer not after the player.
  bool _unaware(Actor a) => a.alert <= 0 && !a.stunned && (a.kind != ActorKind.cop || sim.law.wanted == 0);

  /// [from] lies within [Balance.takedownCone] of the back of someone at [pos] facing [heading].
  static bool _fromBehind(Vec2 pos, double heading, Vec2 from) {
    final d = from - pos;
    final len = d.length;
    if (len < 1e-6) return false;
    // The back points against the facing (0 = north, clockwise).
    final bx = -DMath.sin(heading), by = DMath.cos(heading);
    return (d.x * bx + d.y * by) / len >= DMath.cos(Balance.takedownCone);
  }

  /// A hostile sees [q] ahead of it, or anywhere while alerted.
  bool _notices(Actor a, Vec2 q) {
    if (a.alert > 0) return true;
    final d = q - a.pos;
    final len = d.length;
    if (len < 1e-6) return true;
    return (d.x * DMath.sin(a.heading) - d.y * DMath.cos(a.heading)) / len >= DMath.cos(Balance.hostileFront);
  }

  /// Gunfire alerts the hostiles that hear it.
  void _alertNear(Vec2 at, double radius) {
    for (final a in actors) {
      if (!a.dead && a.kind == ActorKind.hostile && Combat._near(a.pos, at, radius)) a.alert = Balance.alertTime;
    }
  }

  /// A player walking into walkers shoves them aside.
  void _shove(PlayerState p) {
    if (p.vel.length < 0.5 || p.roof != null) return;
    // Players blended in stagger like the rest.
    for (final w
        in sim.pedestrians.led.isEmpty
            ? sim.pedestrians.walkers
            : [...sim.pedestrians.walkers, ...sim.pedestrians.led]) {
      if (w.dead || w.stunned || !Combat._near(w.pos, p.pos, Balance.shoveReach)) continue;
      if ((w.pos - p.pos).length > Balance.shoveReach) continue;
      sim.pedestrians.knock(w, p.pos, Combat._unit(w.pos - p.pos), Balance.shovePush, Balance.shoveStun);
    }
  }

  /// A slow car knocks people over without hurting them.
  void _carKnock(VehicleState v) {
    for (final a in actors) {
      if (a.dead || a.stunned || a.vehicleId != null || !Combat._near(a.pos, v.pos, v.spec.length)) continue;
      if (v.hullDistance(a.pos) < 0.4) a.knock(Combat._unit(a.pos - v.pos), Balance.carPush, Balance.stunTime);
    }
    for (final w in sim.pedestrians.walkers) {
      if (w.dead || w.stunned || !Combat._near(w.pos, v.pos, v.spec.length)) continue;
      if (v.hullDistance(w.pos) < 0.4) {
        sim.pedestrians.knock(w, v.pos, Combat._unit(w.pos - v.pos), Balance.carPush, Balance.stunTime);
      }
    }
  }
}
