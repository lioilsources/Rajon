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

  /// Placeholder ground grid spacing until the map arrives (M1).
  static const double debugGridStep = 5;
}
