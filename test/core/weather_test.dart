import 'dart:math' as math;

import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/core/vehicle.dart';
import 'package:rajon/core/vehicle_kind.dart';
import 'package:rajon/core/weather.dart';
import 'package:test/test.dart';

import 'day_night_test.dart' show at, run;
import 'traffic/city_test.dart' show citySim;

/// The clock at [hour] of the first day of [season].
double clockAt(Season season, double hour) {
  final seasons = (season.index - Balance.newGameSeason.index) % Season.values.length;
  return (seasons * Balance.seasonDays + hour / 24) * Balance.dayLength;
}

/// Sets the sky to [sky] at full strength and holds it there.
void setSky(Sim sim, Sky sky) {
  sim.weather
    ..sky = sky
    ..next = sky
    ..amount = sky == Sky.clear ? 0 : 1
    ..left = 1e9;
}

void main() {
  test('calendar: a new game starts on day 1 of autumn; seasons follow every seasonDays days', () {
    final sim = Sim(populate: false);
    expect(sim.season, Season.autumn);
    expect(sim.calendar.dayOfSeason, 1);
    sim.clock = Balance.seasonDays * Balance.dayLength;
    expect(sim.season, Season.winter);
    expect(sim.calendar.dayOfSeason, 1);
    sim.clock += 2.5 * Balance.dayLength;
    expect(sim.calendar.dayOfSeason, 3);
    sim.clock = 2 * Balance.seasonDays * Balance.dayLength;
    expect(sim.season, Season.spring);
    sim.clock = 4 * Balance.seasonDays * Balance.dayLength;
    expect(sim.season, Season.autumn);
  });

  test('winter days are short, summer evenings long; the first day is near the equinox', () {
    final sim = Sim(populate: false);
    at(sim, 19);
    expect(sim.darkness, closeTo(Sim.darknessAt(19), 0.2));
    double dark(Season s, double hour) => (sim..clock = clockAt(s, hour)).darkness;
    expect(dark(Season.winter, 17), greaterThan(0.4));
    expect(dark(Season.winter, 17), greaterThan(dark(Season.autumn, 17) + 0.3));
    expect(dark(Season.winter, 8), greaterThan(0.3));
    expect(dark(Season.summer, 20.5), lessThan(dark(Season.autumn, 20.5) - 0.3));
    expect(dark(Season.summer, 12), 0);
    expect(dark(Season.winter, 12), 0);
    expect(dark(Season.winter, 0), 1);
  });

  test('the sky follows the season: snow only in winter, storms not in autumn or winter', () {
    final seen = {for (final s in Season.values) s: <Sky>{}};
    for (final season in Season.values) {
      final w = Weather(7);
      for (var i = 0; i < 4000; i++) {
        w.step(1, season, 8);
        if (w.amount > 0) seen[season]!.add(w.sky);
      }
    }
    expect(seen[Season.winter], contains(Sky.snow));
    expect(seen[Season.summer], contains(Sky.storm));
    expect(seen[Season.autumn], contains(Sky.rain));
    for (final s in [Season.spring, Season.summer, Season.autumn]) {
      expect(seen[s], isNot(contains(Sky.snow)));
    }
    for (final s in [Season.autumn, Season.winter]) {
      expect(seen[s], isNot(contains(Sky.storm)));
    }
  });

  test('a new sky fades in; snowfall covers the ground and it thaws afterwards', () {
    final w = Weather(1)
      ..next = Sky.snow
      ..left = 1e9;
    w.step(1, Season.winter, 8);
    expect(w.sky, Sky.snow);
    for (var i = 0; i < Balance.weatherFade; i++) {
      w.step(1, Season.winter, 8);
    }
    expect(w.amount, closeTo(1, 1e-9));
    for (var i = 0; i < Balance.snowFill; i++) {
      w.step(1, Season.winter, 8);
    }
    expect(w.snow, closeTo(1, 0.05));
    w.next = Sky.clear;
    for (var i = 0; i < Balance.weatherFade + Balance.snowMelt / 2; i++) {
      w.step(1, Season.winter, 8);
    }
    expect(w.sky, Sky.clear);
    expect(w.snow, inInclusiveRange(0.3, 0.7));
  });

  test('a storm flashes and thunder follows', () {
    final w = Weather(3)
      ..sky = Sky.storm
      ..next = Sky.storm
      ..amount = 1
      ..left = 1e9;
    var flashes = 0, thunders = 0;
    for (var i = 0; i < 60 * 120; i++) {
      if (w.step(1 / 60, Season.summer, 15)) thunders++;
      if (w.flash == 1) flashes++;
    }
    expect(flashes, greaterThan(3));
    expect(thunders, inInclusiveRange(flashes - 2, flashes));
  });

  /// Drives a car flat out on an empty plane, then brakes; returns the braking
  /// distance and how far the travel turned off the heading in a hard turn.
  (double, double) drive(double grip) {
    final physics = VehiclePhysics(CollisionMap.empty(), SurfaceGrid.empty)..grip = grip;
    final v = VehicleState(id: 1, kind: VehicleKind.sedan, pos: Vec2.zero, heading: 0, hp: 100, fuel: 100)..speed = 15;
    final start = v.pos;
    for (var i = 0; i < 600 && v.speed > 0.2; i++) {
      physics.drive(v, -1, 0, const [], 1 / 60);
    }
    final braking = (v.pos - start).length;
    v
      ..speed = 12
      ..heading = 0
      ..slide = 0;
    var slide = 0.0;
    for (var i = 0; i < 30; i++) {
      physics.drive(v, 0.5, 1, const [], 1 / 60);
      slide = math.max(slide, v.slide.abs());
    }
    return (braking, slide);
  }

  test('on snow a car brakes longer and slides; dry it does neither', () {
    final (dryBrake, drySlide) = drive(1);
    final (rainBrake, rainSlide) = drive(Balance.gripRain);
    final (snowBrake, snowSlide) = drive(Balance.gripSnow);
    expect(drySlide, 0);
    expect(rainBrake, greaterThan(dryBrake * 1.08));
    expect(snowBrake, greaterThan(rainBrake * 1.15));
    expect(rainSlide, greaterThan(0.01));
    expect(snowSlide, greaterThan(rainSlide));
  });

  test('fog shortens sight, rain thins walkers, snow slows traffic; off it does nothing', () {
    final sim = Sim(populate: false);
    at(sim, 12);
    setSky(sim, Sky.fog);
    expect(sim.sightScale, closeTo(Balance.fogSight, 1e-9));
    setSky(sim, Sky.rain);
    expect(sim.walkerScale, closeTo(Balance.badWeatherWalkers, 1e-9));
    expect(sim.trafficSpeed, closeTo(Balance.rainTrafficSpeed, 1e-9));
    setSky(sim, Sky.snow);
    expect(sim.trafficSpeed, closeTo(Balance.snowTrafficSpeed, 1e-9));
    run(sim, 0.1);
    expect(sim.physics.grip, closeTo(Balance.gripSnow, 1e-9));
    sim.weatherOn = false;
    run(sim, 0.1);
    expect(sim.sightScale, 1);
    expect(sim.trafficSpeed, 1);
    expect(sim.physics.grip, 1);
  });

  test('traffic drives slower on snow', () {
    double speed(Sky sky) {
      final sim = citySim('spawn')..dayNight = false;
      at(sim, 12);
      setSky(sim, sky);
      run(sim, 20);
      final cars = sim.traffic.cars.where((c) => c.speed > 1).toList();
      return cars.fold(0.0, (a, c) => a + c.speed) / cars.length;
    }

    expect(speed(Sky.snow), lessThan(speed(Sky.clear) * 0.85));
  });

  test('weather is saved and stays deterministic', () {
    final sim = citySim('spawn');
    sim.clock = clockAt(Season.winter, 9);
    run(sim, 200);
    final json = sim.toJson();
    final back = Sim.fromJson(json);
    expect(back.weather.sky, sim.weather.sky);
    expect(back.weather.amount, sim.weather.amount);
    expect(back.weather.snow, sim.weather.snow);
    expect(back.weather.rng.state, sim.weather.rng.state);
    final old = Map<String, Object?>.of(json)..remove('weather');
    expect(Sim.fromJson(old).weather.sky, Sky.clear);

    int once() {
      final s = citySim('spawn')..clock = clockAt(Season.winter, 9);
      run(s, 200);
      return s.fingerprint();
    }

    expect(once(), once());
  });
}
