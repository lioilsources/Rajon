import 'package:flutter/widgets.dart';

import 'pad_reader.dart';
import 'pad_source.dart';

/// The app's controller reader (Prompts/07-PLAN-gamepad.md): started before the first frame,
/// asked again after a return from the background. Tests replace the source with a fake.
class Pad {
  Pad._();

  static PadReader reader = PadReader(GamepadsPadSource());

  /// The second player's controller (plan Z6a): any other one connected.
  static PadReader second = PadReader(reader.source);

  /// True while the game runs and reads the controller itself; screens and panels read it
  /// otherwise (the UI's pad navigator).
  static final ValueNotifier<bool> gameOwns = ValueNotifier(false);
  static AppLifecycleListener? _life;

  /// Starts reading and finds a controller connected before launch.
  static Future<void> start() async {
    reader.partner = second;
    second.partner = reader;
    reader.start();
    second.start();
    _life ??= AppLifecycleListener(
      onResume: () async {
        await reader.refresh();
        await second.refresh();
      },
    );
    await reader.refresh();
    await second.refresh();
  }
}
