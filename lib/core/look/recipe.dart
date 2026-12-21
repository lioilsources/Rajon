import '../rng.dart';
import 'attributes.dart';

/// A look as Avatar describes it (plan Z4 §5.1): attribute keys and option keys of
/// `lookAttributes`. The same recipe draws the figure seen from above and, in Avatar,
/// the portrait. Unknown keys and options are dropped; a missing one is the default.
class Recipe {
  Recipe([Map<String, String> attrs = const {}])
    : attrs = Map.unmodifiable({
        for (final e in attrs.entries)
          if (lookAttributes[e.key]?.contains(e.value) ?? false) e.key: e.value,
      });

  final Map<String, String> attrs;

  /// The option chosen for [key], or its default.
  String operator [](String key) => attrs[key] ?? lookAttributes[key]!.first;

  /// The whole look, every attribute filled in.
  Map<String, String> get full => {for (final k in lookAttributes.keys) k: this[k]};

  /// This look with [key] set to [option].
  Recipe withAttr(String key, String option) => Recipe({...attrs, key: option});

  /// A look made by chance; the same [seed] gives the same look.
  factory Recipe.random(int seed) {
    final rng = Rng(seed * 0x9E3779B1 + 0x51ED27);
    return Recipe({
      for (final e in lookAttributes.entries)
        e.key: switch (e.key) {
          // Most people go bareheaded and without glasses.
          'headwear' || 'glasses' when rng.nextDouble() < 0.6 => e.value.first,
          'beard' when rng.nextDouble() < 0.5 => e.value.first,
          _ => e.value[rng.nextInt(e.value.length)],
        },
    });
  }

  /// The game's part of a recipe file: `{"v": 2, "attrs": {…}}`.
  Map<String, Object> toJson() => {'v': lookAttrsVersion, 'attrs': attrs};

  /// Reads [toJson], or the `attrs` of an Avatar game pack (`rajon.json`). Anything
  /// unreadable gives the default look.
  static Recipe fromJson(Object? json) {
    if (json is! Map) return Recipe();
    final a = json['attrs'];
    if (a is! Map) return Recipe();
    return Recipe({
      for (final e in a.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
    });
  }

  @override
  bool operator ==(Object other) =>
      other is Recipe &&
      other.attrs.length == attrs.length &&
      attrs.entries.every((e) => other.attrs[e.key] == e.value);

  @override
  int get hashCode => Object.hashAllUnordered(attrs.entries.map((e) => Object.hash(e.key, e.value)));
}
