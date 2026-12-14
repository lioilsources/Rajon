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
  };

  static Color groundColour(int kind) => groundColours[kind] ?? const Color(0xFFFF00FF);

  /// Roof colours by building kind.
  static Color roof(BuildingData b) {
    if (b.has(BuildingKind.flagBaba)) return const Color(0xFFD9D4C8);
    return switch (b.kind) {
      BuildingKind.house => const Color(0xFF6A4A3A),
      BuildingKind.terrace => const Color(0xFF64463A),
      BuildingKind.block => const Color(0xFF55504A),
      BuildingKind.highrise => const Color(0xFF4A4C50),
      BuildingKind.industrial => const Color(0xFF4A4640),
      BuildingKind.special => const Color(0xFF5E5648),
      BuildingKind.garage => const Color(0xFF3E3A35),
      BuildingKind.roof => const Color(0xCC3A3631),
      _ => const Color(0xFF55504A),
    };
  }

  /// Wall colour for a building, before shading by facing.
  static Color wall(BuildingData b) {
    if (b.has(BuildingKind.flagBaba)) return const Color(0xFFBDB7AA);
    return switch (b.kind) {
      BuildingKind.house || BuildingKind.terrace => const Color(0xFF8A7860),
      BuildingKind.highrise => const Color(0xFF6A6C70),
      BuildingKind.industrial || BuildingKind.garage => const Color(0xFF5E5850),
      _ => const Color(0xFF7A6E60),
    };
  }

  static const Color window = Color(0xFFF0C36A);
  static const Color windowDark = Color(0xFF2A2622);
  static const Color treeCrown = Color(0xCC20381F);
  static const Color treeCrownLight = Color(0x5530502C);
  static const Color bench = Color(0xFF6A5640);
  static const Color bin = Color(0xFF3F4A40);
  static const Color signal = Color(0xFF222222);
}
