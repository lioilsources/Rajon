import 'cast.dart';
import 'recipe.dart';

/// Number of gang colours and emblems the wardrobe offers; the game draws them.
const int gangColourCount = 10;
const int gangEmblemCount = 8;

/// The player's gang (plan Z4 §5.2): a name, two colours its people wear and an emblem.
class GangStyle {
  const GangStyle({this.name = '', this.colourA = 0, this.colourB = 1, this.emblem = 0});

  /// Empty for the default name in the player's language.
  final String name;
  final int colourA, colourB, emblem;

  static const int nameMax = 24;

  GangStyle copyWith({String? name, int? colourA, int? colourB, int? emblem}) => GangStyle(
    name: name ?? this.name,
    colourA: colourA ?? this.colourA,
    colourB: colourB ?? this.colourB,
    emblem: emblem ?? this.emblem,
  );

  Map<String, Object> toJson() => {'name': name, 'a': colourA, 'b': colourB, 'e': emblem};

  static GangStyle fromJson(Object? json) {
    if (json is! Map) return const GangStyle();
    int pick(Object? v, int count, int fallback) => v is int && v >= 0 && v < count ? v : fallback;
    final name = json['name'];
    return GangStyle(
      name: name is String ? name.substring(0, name.length.clamp(0, nameMax)) : '',
      colourA: pick(json['a'], gangColourCount, 0),
      colourB: pick(json['b'], gangColourCount, 1),
      emblem: pick(json['e'], gangEmblemCount, 0),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GangStyle &&
      other.name == name &&
      other.colourA == colourA &&
      other.colourB == colourB &&
      other.emblem == emblem;

  @override
  int get hashCode => Object.hash(name, colourA, colourB, emblem);
}

/// How the player, the gang and its crew look (plan Z4). Only drawn, never read by
/// the simulation: changing it changes nothing in the game's course.
class Wardrobe {
  /// The look of each player, by index; past the list, a look by chance.
  final List<Recipe> players = [defaultPlayer];

  /// The portrait of each player, by index: a [cast] slug, [ownFace] or empty for none.
  final List<String> faces = [''];

  /// Crew members dressed by the player, by their name index; the rest look as their
  /// cast member was painted.
  final Map<int, Recipe> crew = {};

  GangStyle gang = const GangStyle();

  static final Recipe defaultPlayer = Recipe(const {
    'hair_style': 'short',
    'outfit': 'leather',
    'outfit_color': 'red',
    'build': 'athletic',
  });

  /// The face the player imported from an Avatar game pack; the picture stays on the device.
  static const String ownFace = 'own';

  /// The cast member behind crew name index [name]: their name, portrait and first look.
  static CastMember castFor(int name) => cast[name % cast.length];

  /// The portrait of player [i], or empty for none.
  String face(int i) => i < faces.length ? faces[i] : '';

  void setFace(int i, String id) {
    while (faces.length <= i) {
      faces.add('');
    }
    faces[i] = id;
  }

  /// The portrait of the crew member called by name index [name].
  String crewFace(int name) => castFor(name).slug;

  Recipe player(int i) => i < players.length ? players[i] : Recipe.random(1000 + i);

  void setPlayer(int i, Recipe r) {
    while (players.length <= i) {
      players.add(Recipe.random(1000 + players.length));
    }
    players[i] = r;
  }

  /// Player [i] left; the ones after them move up, as in the simulation.
  void removePlayer(int i) {
    if (i < players.length) players.removeAt(i);
    if (i < faces.length) faces.removeAt(i);
  }

  /// The look of the crew member called by name index [name].
  Recipe crewMember(int name) => crew[name] ?? Recipe(castFor(name).attrs);

  /// Takes everything from [other] (the wardrobe chosen before a new game).
  void copyFrom(Wardrobe other) {
    players
      ..clear()
      ..addAll(other.players);
    faces
      ..clear()
      ..addAll(other.faces);
    crew
      ..clear()
      ..addAll(other.crew);
    gang = other.gang;
  }

  Map<String, Object> toJson() => {
    'players': [for (final r in players) r.toJson()],
    'faces': faces,
    'crew': {for (final e in crew.entries) '${e.key}': e.value.toJson()},
    'gang': gang.toJson(),
  };

  /// Restores [toJson]; a save without it (before version 9) keeps the defaults.
  void load(Object? json) {
    if (json is! Map) return;
    final p = json['players'];
    if (p is List && p.isNotEmpty) {
      players
        ..clear()
        ..addAll(p.map(Recipe.fromJson));
    }
    final f = json['faces'];
    faces
      ..clear()
      ..addAll(f is List ? [for (final x in f) x is String && _knownFace(x) ? x : ''] : const ['']);
    if (faces.isEmpty) faces.add('');
    final c = json['crew'];
    crew.clear();
    if (c is Map) {
      for (final e in c.entries) {
        final k = int.tryParse('${e.key}');
        if (k != null) crew[k] = Recipe.fromJson(e.value);
      }
    }
    gang = GangStyle.fromJson(json['gang']);
  }

  static bool _knownFace(String id) => id.isEmpty || id == ownFace || cast.any((m) => m.slug == id);
}
