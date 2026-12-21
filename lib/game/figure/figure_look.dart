/// What a figure looks like from above (plan Z2b, §5.1): the subset of the avatar recipe that
/// reads from above. Crowds get a look made from their id, so no two neighbours match.
library;

import 'dart:ui';

/// Hair silhouettes that read from above.
enum Hair { bald, short, long, ponytail, mohawk, afro, buzz, bun }

/// The top: sleeves of skin (T-shirt, vest) or of cloth (jacket, uniform).
enum Top { tshirt, jacket, vest }

enum Hat { none, cap, beanie, hood, hat, beret, scarf }

/// Beards show as a rim at the front of the head.
enum Beard { none, stubble, short, full, goatee, moustache }

enum Glasses { none, plain, round, sun }

class FigureLook {
  const FigureLook({
    this.build = 1,
    this.skin = const Color(0xFFE0B48F),
    this.hair = Hair.short,
    this.hairColour = const Color(0xFF3B2A20),
    this.top = Top.tshirt,
    this.topColour = const Color(0xFF5B7DB1),
    this.trousers = const Color(0xFF3A3F4A),
    this.hat = Hat.none,
    this.hatColour = const Color(0xFF2B2B2E),
    this.beard = Beard.none,
    this.glasses = Glasses.none,
    this.size = 1,
  });

  /// Body: 0.85 slight … 1.2 broad; the shoulders follow.
  final double build;
  final Color skin, hairColour, topColour, trousers, hatColour;
  final Hair hair;
  final Top top;
  final Hat hat;
  final Beard beard;
  final Glasses glasses;

  /// Height: the whole figure scales by it (0.92 petite … 1.08 tall).
  final double size;

  /// Shoulder width in body radii.
  double get shoulder => 1.7 * build;

  FigureLook copyWith({Color? topColour, Top? top, Hat? hat, Color? hatColour, Color? trousers}) => FigureLook(
    build: build,
    skin: skin,
    hair: hair,
    hairColour: hairColour,
    top: top ?? this.top,
    topColour: topColour ?? this.topColour,
    trousers: trousers ?? this.trousers,
    hat: hat ?? this.hat,
    hatColour: hatColour ?? this.hatColour,
    beard: beard,
    glasses: glasses,
    size: size,
  );

  static const List<Color> skins = [
    Color(0xFFF1CBA8),
    Color(0xFFE0B48F),
    Color(0xFFC98E62),
    Color(0xFFA56B43),
    Color(0xFF7A4A2C),
    Color(0xFF5A3620),
  ];
  static const List<Color> hairs = [
    Color(0xFF1E1A18),
    Color(0xFF3B2A20),
    Color(0xFF6B4A2E),
    Color(0xFFB08A4E),
    Color(0xFFD9C79A),
    Color(0xFF9A9A9A),
    Color(0xFF8E3B2A),
  ];
  static const List<Color> clothes = [
    Color(0xFF5B7DB1),
    Color(0xFF8A6FB0),
    Color(0xFF6F9E7A),
    Color(0xFFB98A54),
    Color(0xFF9C5C5C),
    Color(0xFF4E8F96),
    Color(0xFFA7A08F),
    Color(0xFF6B6B7A),
    Color(0xFFD8D2C4),
    Color(0xFF2F3440),
    Color(0xFFC9A23A),
    Color(0xFF7D8F3A),
  ];
  static const List<Color> legs = [
    Color(0xFF2F3440),
    Color(0xFF3A3F4A),
    Color(0xFF4A5A7A),
    Color(0xFF5B4A3A),
    Color(0xFF6E6A60),
    Color(0xFF1E2228),
  ];

  /// A look made from [id]: the same id always gives the same look.
  factory FigureLook.forId(int id) {
    var h = (id * 0x9E3779B1 + 0x7F4A7C15) & 0xFFFFFFFF;
    int pick(int n) {
      h = (h ^ (h >> 15)) * 0x2C1B3C6D & 0xFFFFFFFF;
      h = (h ^ (h >> 12)) * 0x297A2D39 & 0xFFFFFFFF;
      h ^= h >> 15;
      return h % n;
    }

    final hat = pick(10);
    return FigureLook(
      build: 0.85 + pick(8) * 0.05,
      skin: skins[pick(skins.length)],
      hair: Hair.values[pick(Hair.values.length)],
      hairColour: hairs[pick(hairs.length)],
      top: Top.values[pick(Top.values.length)],
      topColour: clothes[pick(clothes.length)],
      trousers: legs[pick(legs.length)],
      hat: hat < 7 ? Hat.none : Hat.values[hat - 6],
      hatColour: clothes[pick(clothes.length)],
    );
  }

  /// The look of an Avatar recipe (plan Z4 §5.1): attribute key → option key. Unknown or
  /// missing options take the first look of each table.
  factory FigureLook.fromAttrs(Map<String, String> a) {
    T of<T>(String key, Map<String, T> table) => table[a[key]] ?? table.values.first;
    final colour = of('outfit_color', _outfitColours);
    final (top, trousers) = of('outfit', _outfits);
    final hat = of('headwear', _hats);
    return FigureLook(
      build: of('build', _builds) * (a['gender'] == 'woman' ? 0.92 : 1),
      skin: of('ethnicity', _skins),
      hair: of('hair_style', _hairStyles),
      hairColour: of('hair_color', _hairColours),
      top: top,
      topColour: colour,
      trousers: trousers ?? _darkerOf(colour),
      hat: hat,
      // A hat a shade off the clothes, so it reads against them.
      hatColour: Color.lerp(colour, const Color(0xFF000000), 0.35)!,
      beard: of('beard', _beards),
      glasses: of('glasses', _glasses),
      size: of('height', _sizes),
    );
  }

  static Color _darkerOf(Color c) => Color.lerp(c, const Color(0xFF15161A), 0.55)!;

  static const Map<String, double> _builds = {
    'average': 1,
    'slim': 0.88,
    'athletic': 1.06,
    'muscular': 1.15,
    'plus_size': 1.18,
  };
  static const Map<String, double> _sizes = {'average': 1, 'petite': 0.92, 'tall': 1.08};
  static const Map<String, Color> _skins = {
    'mediterranean': Color(0xFFE0B48F),
    'nordic': Color(0xFFF1CBA8),
    'latin_american': Color(0xFFC98E62),
    'middle_eastern': Color(0xFFC08A60),
    'south_asian': Color(0xFFA56B43),
    'east_asian': Color(0xFFE8C39A),
    'southeast_asian': Color(0xFFB57D52),
    'african': Color(0xFF5A3620),
  };
  static const Map<String, Hair> _hairStyles = {
    'short': Hair.short,
    'buzz': Hair.buzz,
    'bald': Hair.bald,
    'undercut': Hair.buzz,
    'mohawk': Hair.mohawk,
    'bob': Hair.long,
    'long_straight': Hair.long,
    'curly': Hair.afro,
    'afro': Hair.afro,
    'dreadlocks': Hair.long,
    'ponytail': Hair.ponytail,
    'bun': Hair.bun,
  };
  static const Map<String, Color> _hairColours = {
    'dark_brown': Color(0xFF3B2A20),
    'black': Color(0xFF1E1A18),
    'brown': Color(0xFF6B4A2E),
    'blonde': Color(0xFFD9C79A),
    'platinum': Color(0xFFEDE6D6),
    'red': Color(0xFF8E3B2A),
    'grey': Color(0xFF9A9A9A),
    'white': Color(0xFFE4E4E4),
    'blue': Color(0xFF3F6FC4),
    'pink': Color(0xFFD9779E),
    'green': Color(0xFF4E9A5A),
  };
  static const Map<String, Beard> _beards = {
    'none': Beard.none,
    'stubble': Beard.stubble,
    'short_beard': Beard.short,
    'full_beard': Beard.full,
    'goatee': Beard.goatee,
    'moustache': Beard.moustache,
  };
  static const Color _jeans = Color(0xFF4A5A7A);
  static const Color _black = Color(0xFF1E2228);

  /// The top, and trousers of their own colour (null: a darker shade of the top).
  static const Map<String, (Top, Color?)> _outfits = {
    'streetwear': (Top.jacket, Color(0xFF3A3F4A)),
    'casual': (Top.tshirt, _jeans),
    'shirt_jeans': (Top.jacket, _jeans),
    'tank_top': (Top.vest, Color(0xFF6E6A60)),
    'leather': (Top.jacket, _black),
    'business': (Top.jacket, null),
    'knitwear': (Top.jacket, Color(0xFF5B4A3A)),
    'sportswear': (Top.tshirt, null),
    'punk': (Top.vest, _black),
    'gangsta': (Top.jacket, _jeans),
  };
  static const Map<String, Color> _outfitColours = {
    'grey': Color(0xFF6B6B7A),
    'black': Color(0xFF2F3440),
    'white': Color(0xFFD8D2C4),
    'red': Color(0xFFC0452F),
    'blue': Color(0xFF4A6FB0),
    'green': Color(0xFF5E8E5A),
    'pink': Color(0xFFD27A9A),
    'purple': Color(0xFF7D5FA8),
    'gold': Color(0xFFC9A23A),
    'beige': Color(0xFFB9A586),
  };
  static const Map<String, Hat> _hats = {
    'none': Hat.none,
    'cap': Hat.cap,
    'beanie': Hat.beanie,
    'hat': Hat.hat,
    'beret': Hat.beret,
    'headscarf': Hat.scarf,
  };
  static const Map<String, Glasses> _glasses = {
    'none': Glasses.none,
    'glasses': Glasses.plain,
    'round': Glasses.round,
    'sunglasses': Glasses.sun,
  };
}
