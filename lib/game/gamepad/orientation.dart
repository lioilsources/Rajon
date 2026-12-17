import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../input_scheme.dart';
import 'pad_reader.dart';

/// Orientation with a controller (Prompts/07-PLAN-gamepad.md K6): on iPhone, iPad and Android
/// landscape while a controller is connected and the setting is on, else portrait. macOS and
/// other desktops keep their window.
List<DeviceOrientation> orientations({
  required TargetPlatform platform,
  required bool connected,
  required bool rotate,
}) {
  final mobile = platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  if (!mobile) return const [];
  return connected && rotate
      ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
      : const [DeviceOrientation.portraitUp];
}

/// Applies [orientations] now and on every change of the controller or the setting.
class OrientationKeeper {
  OrientationKeeper(this.pad);

  final PadReader pad;
  List<DeviceOrientation>? _applied;

  Future<void> start() async {
    pad.addListener(_apply);
    Settings.padRotate.addListener(_apply);
    await _apply();
  }

  Future<void> _apply() async {
    final want = orientations(
      platform: defaultTargetPlatform,
      connected: pad.connected,
      rotate: Settings.padRotate.value,
    );
    if (want.isEmpty || listEquals(want, _applied)) return;
    _applied = want;
    final wide = want.first != DeviceOrientation.portraitUp;
    await SystemChrome.setPreferredOrientations(want);
    // Landscape hides the system bars (swipe to show); portrait keeps them as before.
    await SystemChrome.setEnabledSystemUIMode(wide ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }
}
