/// What a figure looks like from above (plan Z2b, §5.1): the subset of the avatar recipe that
/// reads from above. Crowds get a look made from their id, so no two neighbours match.
library;

import 'dart:ui';

/// Six hair silhouettes that read from above.
enum Hair { bald, short, long, ponytail, mohawk, afro }

/// The top: sleeves of skin (T-shirt, vest) or of cloth (jacket, uniform).
enum Top { tshirt, jacket, vest }

enum Hat { none, cap, beanie, hood }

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
  });

  /// Body: 0.85 slight … 1.2 broad; the shoulders follow.
  final double build;
  final Color skin, hairColour, topColour, trousers, hatColour;
  final Hair hair;
  final Top top;
  final Hat hat;

  /// Shoulder width in body radii.
  double get shoulder => 1.7 * build;

  FigureLook copyWith({Color? topColour, Top? top, Hat? hat, Color? hatColour}) => FigureLook(
    build: build,
    skin: skin,
    hair: hair,
    hairColour: hairColour,
    top: top ?? this.top,
    topColour: topColour ?? this.topColour,
    trousers: trousers,
    hat: hat ?? this.hat,
    hatColour: hatColour ?? this.hatColour,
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
}
