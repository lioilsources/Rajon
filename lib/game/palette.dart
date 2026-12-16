import 'dart:ui';

/// Scene and UI colours; dark city with warm windows and orange for the player.
abstract final class Palette {
  static const Color night = Color(0xFF13110E);
  static const Color surface = Color(0xFF221E19);
  static const Color border = Color(0xFF3A332B);
  static const Color grid = Color(0xFF1E1B17);
  static const Color text = Color(0xFFF4EFE4);
  static const Color muted = Color(0xFFA89F92);
  static const Color accent = Color(0xFFE25B2A);
  static const Color warm = Color(0xFFF0C36A);

  /// The rival gang's colour on the map (M9).
  static const Color gang = Color(0xFF6C5BD6);
}
