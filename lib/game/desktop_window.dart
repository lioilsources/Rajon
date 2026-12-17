import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import 'input_scheme.dart';

/// The desktop window (macOS, Windows, Linux): fullscreen from the start unless turned off in
/// the settings; F11 or Alt+Enter toggles it.
class DesktopWindow {
  DesktopWindow._();

  static bool get isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  static Future<void> start() async {
    if (!isDesktop) return;
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(title: 'Rajón', minimumSize: Size(640, 400)),
      () async {
        await windowManager.show();
        await windowManager.focus();
        await _apply();
      },
    );
    Settings.fullscreen.addListener(_apply);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  static Future<void> _apply() async {
    if (await windowManager.isFullScreen() != Settings.fullscreen.value) {
      await windowManager.setFullScreen(Settings.fullscreen.value);
    }
  }

  static bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    final altEnter = e.logicalKey == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed;
    if (e.logicalKey != LogicalKeyboardKey.f11 && !altEnter) return false;
    Settings.setFullscreen(!Settings.fullscreen.value);
    return true;
  }
}
