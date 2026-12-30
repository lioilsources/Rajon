import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/look/wardrobe.dart';
import '../core/map/collision_map.dart';
import '../core/map/world_data.dart';
import '../core/sim.dart';

/// The saved game (plan §8.8): one versioned JSON in the app's preferences.
class SaveStore {
  static const String key = 'save';

  /// Writes [sim]; returns once it is on disk.
  static Future<void> save(Sim sim) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(sim.toJson()));
  }

  /// The saved game, or null when there is none or it is of another version.
  static Future<Sim?> load(WorldData world, CollisionMap collision) async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(key);
    if (text == null) return null;
    try {
      final json = (jsonDecode(text) as Map).cast<String, Object?>();
      return Sim.fromJson(json, collision: collision, world: world);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// The looks in the saved game; the default ones without a save.
  static Future<Wardrobe> wardrobe() async {
    final out = Wardrobe();
    final text = (await SharedPreferences.getInstance()).getString(key);
    if (text == null) return out;
    try {
      if (jsonDecode(text) case final Map<String, Object?> json) out.load(json['look']);
    } on FormatException {
      return Wardrobe();
    }
    return out;
  }

  static Future<bool> exists() async => (await SharedPreferences.getInstance()).containsKey(key);

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(key);
}
