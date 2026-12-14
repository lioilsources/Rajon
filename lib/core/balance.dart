/// Every tunable game number lives here. A gameplay constant anywhere else is a bug.
///
/// Units: metres, seconds, radians.
abstract final class Balance {
  /// Simulation steps per second; the simulation never sees a variable dt.
  static const int ticksPerSecond = 60;

  /// One fixed step, in seconds.
  static const double tickDt = 1 / ticksPerSecond;

  /// At most this many steps run per rendered frame; a longer stall drops time
  /// instead of spiralling.
  static const int maxStepsPerFrame = 3;

  /// Walking speed of the player.
  static const double walkSpeed = 6;

  /// Collision radius of a person.
  static const double personRadius = 0.45;

  /// Seed for a new game's world (parked cars, pickups, offers).
  static const int defaultWorldSeed = 20261214;

  /// Camera: width of the world visible on foot, in metres (portrait screen).
  static const double viewWidthOnFoot = 20;

  /// Camera height above the player's level on foot (plan §6), metres.
  static const double cameraHeightOnFoot = 28;

  /// Buildings are drawn at most this fraction of the camera height tall.
  static const double maxDrawHeightFactor = 0.45;

  /// People and vehicles are drawn this much larger than their collision size.
  static const double spriteScale = 1.4;

  /// Where the player sits on screen, as a fraction of the screen height from
  /// the top: the middle of the upper two thirds; the bottom third is controls.
  static const double playerScreenY = 1 / 3;

  /// Debug camera fly-through speed, metres per second.
  static const double debugFlySpeed = 30;

  /// Map tiles kept loaded beyond the visible ones, in tiles.
  static const int tilePreloadMargin = 1;

  /// Floating stick: full deflection radius in logical pixels, and dead zone.
  static const double stickRadius = 56;
  static const double stickDeadZone = 0.12;

  /// Minimap: metres shown across.
  static const double minimapSpan = 360;
}
