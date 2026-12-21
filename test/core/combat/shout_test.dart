import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/combat/combat.dart';
import 'package:rajon/core/combat/weapons.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/feedback.dart';

/// Shouts (plan Z5c): hostiles call out on sight, while shooting and when they run.
void main() {
  Sim bare() => Sim(populate: false);

  /// A hostile [d] m north of the player, facing it.
  Actor foe(Sim sim, [double d = 12]) {
    final a = Actor(999, ActorKind.hostile, Vec2(0, -d), Balance.hostileHp, WeaponKind.smg)..heading = math.pi;
    sim.combat.actors.add(a);
    return a;
  }

  List<Shout> shouts(Sim sim, double seconds, [PlayerIntent intent = PlayerIntent.idle]) {
    final out = <Shout>[];
    for (var i = 0; i < (seconds / Balance.tickDt).round(); i++) {
      sim.events.clear();
      sim.step([intent]);
      out.addAll([for (final e in sim.events) ?e.shout]);
    }
    return out;
  }

  test('a hostile shouts on seeing the player, then only now and then', () {
    final sim = bare();
    foe(sim);
    final heard = shouts(sim, 6);
    expect(heard.first, Shout.spot);
    expect(heard.length, lessThanOrEqualTo(6 ~/ Balance.shoutEvery + 1));
    expect(heard.skip(1), everyElement(Shout.fire));
  });

  test('an angry hostile has sharper lines', () {
    final sim = bare();
    foe(sim).hits = Balance.shoutAngryHits;
    final heard = shouts(sim, 30);
    expect(heard.first, Shout.spotAngry);
    expect(heard.skip(1), everyElement(Shout.fireAngry));
    expect(heard.length, greaterThan(1));
  });

  test('badly hurt, a hostile runs for a while, once, and says so', () {
    final sim = bare();
    final a = foe(sim, 6);
    final p = sim.players.first;
    final damage = Balance.weapons[WeaponKind.pistol]!.damage;
    a.hp = a.maxHp * Balance.hostileFleeHp + damage * 0.6;
    final heard = <Shout>[];
    for (var i = 0; i < 120 && !a.fled; i++) {
      sim.events.clear();
      sim.step([PlayerIntent(fire: true, aimPoint: a.pos)]);
      heard.addAll([for (final e in sim.events) ?e.shout]);
    }
    expect(a.fled, isTrue);
    expect(a.dead, isFalse);
    expect(heard, contains(Shout.flee));
    expect(a.angry, isFalse, reason: 'one hit');
    final from = (a.pos - p.pos).length;
    shouts(sim, Balance.hostileFleeTime * 0.8);
    expect((a.pos - p.pos).length, greaterThan(from + 3));
  });

  test('a shout plays the nearest line once in a while, quietly far off', () {
    final sim = bare();
    final ear = sim.players.first.pos;
    final w = FeedbackWatcher();
    SimEvent e(Shout s, double d) => SimEvent(SimEventKind.shout, shout: s, at: ear + Vec2(d, 0));
    final near = w.frame(sim, [e(Shout.fireAngry, 5)], 1 / 60).shout;
    expect(near?.$1, startsWith('shoutFireAngry'));
    expect(near!.$2, greaterThan(0.8));
    expect(w.frame(sim, [e(Shout.spot, 5)], 1 / 60).shout, isNull, reason: 'one at a time');
    for (var i = 0; i < Balance.shoutGap * 60 + 1; i++) {
      w.frame(sim, const [], 1 / 60);
    }
    expect(w.frame(sim, [e(Shout.spot, Balance.shoutHearing + 5)], 1 / 60).shout, isNull, reason: 'too far');
    expect(w.frame(sim, [e(Shout.flee, 10)], 1 / 60).shout?.$1, startsWith('shoutFlee'));
    for (final s in Shout.values) {
      for (var k = 0; k < FeedbackWatcher.shoutVariants; k++) {
        expect(FeedbackWatcher.shoutKey(s, k), matches(RegExp(r'^shout[A-Z][A-Za-z]+[1-3]$')));
      }
    }
  });
}
