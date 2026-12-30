import 'dart:math' as math;

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/rng.dart';
import 'package:rajon/core/dmath.dart';

/// Seasons of the game year, in their order (M8).
enum Season { spring, summer, autumn, winter }

/// What the sky does (M8).
enum Sky { clear, cloudy, rain, storm, fog, snow }

/// Calendar of the game: days and seasons from the clock.
///
/// Day 0 is the first day of [Balance.newGameSeason]; a season lasts
/// [Balance.seasonDays] game days.
class Calendar {
  const Calendar(this.clock);

  /// Game seconds since midnight of day 0.
  final double clock;

  /// Days since the new game, counting the fraction of the current one.
  double get days => clock / Balance.dayLength;

  /// Position in the year, 0 at the start of spring, 1 a whole year later.
  double get year {
    final y = (Balance.newGameSeason.index + days / Balance.seasonDays) / Season.values.length;
    return y - y.floorToDouble();
  }

  Season get season => Season.values[(year * Season.values.length).floor() % Season.values.length];

  /// Day of the current season, from 1.
  int get dayOfSeason => (days.floor() % Balance.seasonDays) + 1;

  /// How wintry the daylight is: 1 at the winter solstice (start of winter),
  /// -1 at the summer one, 0 at the equinoxes.
  double get winterness => DMath.cos(2 * math.pi * (year - 0.75));
}

/// Weather: the sky, how strong it is, and snow on the ground (M8).
///
/// The sky changes as a Markov chain every [Balance.weatherStep] seconds by
/// weights for the season; an old sky fades out before the new one fades in.
/// Its own [rng], so a change of weather does not shift other randomness.
class Weather {
  Weather(int seed) : rng = Rng(seed ^ 0x3ea7);

  final Rng rng;

  /// The current sky and how far it has come in, 0..1.
  Sky sky = Sky.clear;
  double amount = 0;

  /// The sky that comes once [sky] has faded out.
  Sky next = Sky.clear;

  /// Seconds to the next draw.
  double left = Balance.weatherStep;

  /// Snow lying on the ground and roofs, 0..1.
  double snow = 0;

  /// Lightning: brightness of the flash, 0..1, and seconds to its thunder (negative: none).
  double flash = 0;
  double thunderIn = -1;

  /// Advances by [dt] in [season] at [hour]; returns true when thunder rolls.
  bool step(double dt, Season season, double hour) {
    left -= dt;
    if (left <= 0) {
      left += Balance.weatherStep;
      next = _draw(season, hour);
    }
    final rate = dt / Balance.weatherFade;
    if (next != sky) {
      amount -= rate;
      if (amount <= 0) {
        amount = 0;
        sky = next;
      }
    } else if (sky != Sky.clear) {
      amount = math.min(1, amount + rate);
    } else {
      amount = 0;
    }

    final snowing = sky == Sky.snow ? amount : 0.0;
    if (snowing > 0) {
      snow = math.min(1, snow + snowing * dt / Balance.snowFill);
    } else {
      final melt = season == Season.winter ? Balance.snowMelt : Balance.snowMelt / 4;
      snow = math.max(0, snow - dt / melt);
    }

    flash = math.max(0, flash - dt / Balance.flashFade);
    if (sky == Sky.storm && amount > 0.5 && rng.nextDouble() < Balance.lightningPerSecond * dt) {
      flash = 1;
      thunderIn = Balance.thunderDelayMin + rng.nextDouble() * (Balance.thunderDelayMax - Balance.thunderDelayMin);
    }
    if (thunderIn >= 0) {
      thunderIn -= dt;
      if (thunderIn < 0) return true;
    }
    return false;
  }

  Sky _draw(Season season, double hour) {
    if (rng.nextDouble() < Balance.weatherKeep) return next;
    final weights = Balance.skyWeights[season]!;
    var total = 0.0;
    final w = <Sky, double>{};
    for (final e in weights.entries) {
      // Fog mostly in the morning and at night.
      final x = e.key == Sky.fog && hour > 10 && hour < 21 ? e.value * Balance.fogDaytime : e.value;
      w[e.key] = x;
      total += x;
    }
    var r = rng.nextDouble() * total;
    for (final e in w.entries) {
      r -= e.value;
      if (r < 0) return e.key;
    }
    return Sky.clear;
  }

  /// Rain on the road, 0..1 (a storm is rain too).
  double get wet => sky == Sky.rain || sky == Sky.storm ? amount : 0;

  /// Snow falling, 0..1.
  double get snowing => sky == Sky.snow ? amount : 0;

  double get fog => sky == Sky.fog ? amount : 0;

  /// Clouds over the scene, 0..1: cloudy, rain, storm and snow.
  double get overcast => sky == Sky.clear || sky == Sky.fog ? 0 : amount;

  /// Grip of the tyres, 1 dry.
  double get grip => math.min(1 - (1 - Balance.gripRain) * wet, 1 - (1 - Balance.gripSnow) * math.max(snowing, snow));

  /// Sight in this weather as a share of the clear one.
  double get sight => math.min(
    1 - (1 - Balance.fogSight) * fog,
    math.min(1 - (1 - Balance.snowSight) * snowing, 1 - (1 - Balance.rainSight) * wet),
  );

  /// Traffic speed as a share of the dry one.
  double get trafficSpeed =>
      math.min(1 - (1 - Balance.rainTrafficSpeed) * wet, 1 - (1 - Balance.snowTrafficSpeed) * math.max(snowing, snow));

  /// Walkers out as a share of the dry day.
  double get walkers => 1 - (1 - Balance.badWeatherWalkers) * math.max(wet, snowing);

  Map<String, Object> toJson() => {
    'sky': sky.name,
    'next': next.name,
    'a': amount,
    'left': left,
    'snow': snow,
    'rng': rng.state,
  };

  void load(Map<String, Object?>? json) {
    if (json == null) return;
    sky = Sky.values.byName(json['sky']! as String);
    next = Sky.values.byName(json['next']! as String);
    amount = (json['a']! as num).toDouble();
    left = (json['left']! as num).toDouble();
    snow = (json['snow']! as num).toDouble();
    rng.state = json['rng']! as int;
  }

  void fingerprint(void Function(int) addInt, void Function(double) addDouble) {
    addInt(sky.index);
    addInt(next.index);
    addDouble(amount);
    addDouble(snow);
    addInt(rng.state);
  }
}
