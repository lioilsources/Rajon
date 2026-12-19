import 'package:flutter/material.dart';

import '../core/map/world_data.dart';

/// Icon and map colour of each place role (plan §8.6). The world, the minimap,
/// the big map and its legend all draw from this one table.
abstract final class SiteStyle {
  static const Map<SiteRole, (IconData, Color)> roles = {
    SiteRole.dispatch: (Icons.cell_tower, Color(0xFFE2802A)),
    SiteRole.fuel: (Icons.local_gas_station, Color(0xFFE8C53A)),
    SiteRole.workshop: (Icons.build, Color(0xFF4F8FD9)),
    SiteRole.bistro: (Icons.restaurant, Color(0xFF5DBB63)),
    SiteRole.bar: (Icons.local_bar, Color(0xFFA05FD0)),
    SiteRole.armory: (Icons.shield, Color(0xFFD9443A)),
    SiteRole.harbour: (Icons.anchor, Color(0xFF7FC4E8)),
    SiteRole.base: (Icons.home_work, Color(0xFFD8B78A)),
    SiteRole.police: (Icons.local_police, Color(0xFF3F6FE0)),
  };

  static IconData icon(SiteRole r) => roles[r]!.$1;
  static Color colour(SiteRole r) => roles[r]!.$2;

  /// Draws a round badge with the role's icon centred at [c].
  static void paintBadge(Canvas canvas, Offset c, double radius, SiteRole role) {
    final (icon, colour) = roles[role]!;
    canvas
      ..drawCircle(c, radius * 1.12, Paint()..color = const Color(0xCC000000))
      ..drawCircle(c, radius, Paint()..color = colour);
    final size = (radius * 1.3).roundToDouble();
    final tp = _glyphs.putIfAbsent(
      (role, size),
      () => TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            color: const Color(0xFF15120F),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    if (_glyphs.length > 200) _glyphs.clear();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  static final Map<(SiteRole, double), TextPainter> _glyphs = {};
}
