import 'dart:ui';

import '../core/map/tile_data.dart';

/// Colours of the map. Ground colours match OVERVIEW_COLOURS in tool/map/build.py.
abstract final class MapStyle {
  static const Color ground = Color(0xFF181613);

  static const Map<int, Color> groundColours = {
    GroundKind.garden: Color(0xFF22261C),
    GroundKind.cemetery: Color(0xFF21281F),
    GroundKind.grass: Color(0xFF232E1E),
    GroundKind.sand: Color(0xFF3C372A),
    GroundKind.forest: Color(0xFF1B281A),
    GroundKind.pitch: Color(0xFF263424),
    GroundKind.railArea: Color(0xFF24201D),
    GroundKind.parking: Color(0xFF282522),
    GroundKind.water: Color(0xFF162A3A),
    GroundKind.pier: Color(0xFF463A2D),
    GroundKind.plaza: Color(0xFF38332D),
    GroundKind.path: Color(0xFF423A30),
    GroundKind.steps: Color(0xFF4A4237),
    GroundKind.sidewalk: Color(0xFF3E3933),
    GroundKind.ballast: Color(0xFF302B27),
    GroundKind.rail: Color(0xFF6E6A63),
    GroundKind.road: Color(0xFF2C2A29),
    GroundKind.marking: Color(0xFF8A847A),
    GroundKind.zebra: Color(0xFFB8B1A4),
    GroundKind.cliff: Color(0xFF50483C),
    GroundKind.hedge: Color(0xFF1E341E),
    GroundKind.fence: Color(0xFF6B6255),
    GroundKind.wall: Color(0xFF5A5148),
    GroundKind.kerb: Color(0xFF7A746A),
  };

  /// Shadow under walls, fences and hedges, cast to the south-east (plan Z1).
  static const Color barrierShadow = Color(0x80000000);
  static const double barrierShadowX = 0.25, barrierShadowY = 0.3;

  /// Dark line round a building's foot, so that a house reads apart from its yard.
  static const Color buildingFoot = Color(0xCC0E0D0B);

  /// The pump arrow while the tank runs low.
  static const Color fuel = Color(0xFFE8C53A);

  static Color groundColour(int kind) => groundColours[kind] ?? const Color(0xFFFF00FF);

  /// Roof colours by building kind.
  static Color roof(BuildingData b) {
    if (b.has(BuildingKind.flagBaba)) return const Color(0xFFD9D4C8);
    return switch (b.kind) {
      BuildingKind.house => const Color(0xFF8C5A44),
      BuildingKind.terrace => const Color(0xFF845646),
      BuildingKind.block => const Color(0xFF6E675E),
      BuildingKind.highrise => const Color(0xFF63666C),
      BuildingKind.industrial => const Color(0xFF5E5951),
      BuildingKind.special => const Color(0xFF7A6E58),
      BuildingKind.garage => const Color(0xFF524C45),
      BuildingKind.roof => const Color(0xCC3A3631),
      _ => const Color(0xFF6E675E),
    };
  }

  /// Wall colour for a building, before shading by facing.
  static Color wall(BuildingData b) {
    if (b.has(BuildingKind.flagBaba)) return const Color(0xFFBDB7AA);
    return switch (b.kind) {
      BuildingKind.house || BuildingKind.terrace => const Color(0xFFA08A6C),
      BuildingKind.highrise => const Color(0xFF6A6C70),
      BuildingKind.industrial || BuildingKind.garage => const Color(0xFF5E5850),
      _ => const Color(0xFF8E8070),
    };
  }

  static const Color window = Color(0xFFF0C36A);
  static const Color windowDark = Color(0xFF3A342D);
  static const Color treeCrown = Color(0xCC20381F);
  static const Color treeCrownLight = Color(0x5530502C);
  static const Color bench = Color(0xFF6A5640);
  static const Color bin = Color(0xFF3F4A40);
  static const Color signal = Color(0xFF222222);

  /// Traffic light lamps and the box behind them.
  static const Color lampRed = Color(0xFFE8412C), lampYellow = Color(0xFFF2B233), lampGreen = Color(0xFF4CD26B);
  static const Color lampBox = Color(0xFF101010);

  /// The foot of a street lamp, seen from above.
  static const Color lampPost = Color(0xFF55524C);

  /// Pedestrians' coats, picked by id.
  static const List<Color> walkers = [
    Color(0xFF5B7DB1), Color(0xFF8A6FB0), Color(0xFF6F9E7A), Color(0xFFB98A54),
    Color(0xFF9C5C5C), Color(0xFF4E8F96), Color(0xFFA7A08F), Color(0xFF6B6B7A),
  ];

  /// Running people stand out.
  static const Color runner = Color(0xFFE8D24A);

  /// Horn waves in front of a honking car.
  static const Color stairs = Color(0xFFD8C9A8);
  static const Color honk = Color(0xCCF4EFE4);
}
