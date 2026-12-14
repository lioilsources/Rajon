import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Touch control schemes (plan §7). Both produce the same [PlayerIntent]s.
enum InputScheme { a, b }

/// Player settings kept between runs.
class Settings {
  Settings._();

  static final ValueNotifier<InputScheme> scheme = ValueNotifier(InputScheme.a);
  static const _schemeKey = 'input_scheme';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    scheme.value = InputScheme.values.asNameMap()[prefs.getString(_schemeKey)] ?? InputScheme.a;
  }

  static Future<void> setScheme(InputScheme s) async {
    scheme.value = s;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_schemeKey, s.name);
  }
}
