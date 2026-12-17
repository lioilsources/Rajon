import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/balance.dart';

/// Touch control schemes (plan §7). Both produce the same [PlayerIntent]s.
enum InputScheme { a, b }

/// Player settings kept between runs.
class Settings {
  Settings._();

  static final ValueNotifier<InputScheme> scheme = ValueNotifier(InputScheme.a);
  static const _schemeKey = 'input_scheme';

  /// Cap on drawn building height, see [Balance.maxDrawHeightFactor].
  static final ValueNotifier<double> buildingHeight = ValueNotifier(Balance.maxDrawHeightFactor);
  static const _heightKey = 'building_height';

  /// Info (plan §7, Nápověda): place names over the buildings and fuller hints.
  static final ValueNotifier<bool> info = ValueNotifier(false);
  static const _infoKey = 'info';

  static Future<void> setInfo(bool v) async {
    info.value = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_infoKey, v);
  }

  /// Sound effects and vibration (M6), both on by default.
  static final ValueNotifier<bool> sound = ValueNotifier(true), vibration = ValueNotifier(true);
  static const _soundKey = 'sound', _vibrationKey = 'vibration';

  /// Day and night (M7a.2), on by default; off keeps the endless dusk.
  static final ValueNotifier<bool> dayNight = ValueNotifier(true);
  static const _dayNightKey = 'day_night';

  static Future<void> setDayNight(bool v) async {
    dayNight.value = v;
    await (await SharedPreferences.getInstance()).setBool(_dayNightKey, v);
  }

  /// Weather (M8), on by default; off keeps a clear sky.
  static final ValueNotifier<bool> weather = ValueNotifier(true);
  static const _weatherKey = 'weather';

  static Future<void> setWeather(bool v) async {
    weather.value = v;
    await (await SharedPreferences.getInstance()).setBool(_weatherKey, v);
  }

  static Future<void> setSound(bool v) async {
    sound.value = v;
    await (await SharedPreferences.getInstance()).setBool(_soundKey, v);
  }

  static Future<void> setVibration(bool v) async {
    vibration.value = v;
    await (await SharedPreferences.getInstance()).setBool(_vibrationKey, v);
  }

  /// Controller: the aim stick's y axis flipped (off by default).
  static final ValueNotifier<bool> padInvertAim = ValueNotifier(false);
  static const _padInvertKey = 'pad_invert_aim';

  /// Controller: turn the phone to landscape while one is connected (on by default).
  static final ValueNotifier<bool> padRotate = ValueNotifier(true);
  static const _padRotateKey = 'pad_rotate';

  /// Desktop: fullscreen window (on by default); F11 toggles it.
  static final ValueNotifier<bool> fullscreen = ValueNotifier(true);
  static const _fullscreenKey = 'fullscreen';

  static Future<void> setFullscreen(bool v) async {
    fullscreen.value = v;
    await (await SharedPreferences.getInstance()).setBool(_fullscreenKey, v);
  }

  static Future<void> setPadRotate(bool v) async {
    padRotate.value = v;
    await (await SharedPreferences.getInstance()).setBool(_padRotateKey, v);
  }

  static Future<void> setPadInvertAim(bool v) async {
    padInvertAim.value = v;
    await (await SharedPreferences.getInstance()).setBool(_padInvertKey, v);
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    padInvertAim.value = prefs.getBool(_padInvertKey) ?? false;
    padRotate.value = prefs.getBool(_padRotateKey) ?? true;
    fullscreen.value = prefs.getBool(_fullscreenKey) ?? true;
    info.value = prefs.getBool(_infoKey) ?? false;
    sound.value = prefs.getBool(_soundKey) ?? true;
    vibration.value = prefs.getBool(_vibrationKey) ?? true;
    dayNight.value = prefs.getBool(_dayNightKey) ?? true;
    weather.value = prefs.getBool(_weatherKey) ?? true;
    scheme.value = InputScheme.values.asNameMap()[prefs.getString(_schemeKey)] ?? InputScheme.a;
    buildingHeight.value = _clampHeight(prefs.getDouble(_heightKey) ?? Balance.maxDrawHeightFactor);
  }

  static double _clampHeight(double v) =>
      v.clamp(Balance.maxDrawHeightFactorMin, Balance.maxDrawHeightFactorMax).toDouble();

  static Future<void> setBuildingHeight(double v) async {
    buildingHeight.value = _clampHeight(v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_heightKey, buildingHeight.value);
  }

  static Future<void> setScheme(InputScheme s) async {
    scheme.value = s;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_schemeKey, s.name);
  }
}
