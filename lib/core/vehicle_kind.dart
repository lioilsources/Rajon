/// Vehicle types (plan §8.2). Names for players come from l10n, keyed by kind.
enum VehicleKind {
  compact,
  sedan,
  police,
  taxi,
  van,
  bus,
  truck,
  lorry,
  tankSmall,
  tankLarge,
  boat,
  ferry,
  tram,
  locomotive,
  carriage,

  /// A cheap old banger: little HP, the engine dies now and then (plan Z5b).
  rattler,

  /// A sports car: fast, loose on a wet road (plan Z5b).
  sports,
}

/// Fixed properties of a vehicle type. Metres, seconds, radians.
class VehicleSpec {
  const VehicleSpec({
    required this.length,
    required this.width,
    required this.height,
    required this.accel,
    required this.maxSpeed,
    required this.turn,
    required this.hp,
    required this.fuelUse,
    required this.seats,
    this.tank = false,
    this.boat = false,
    this.rail = false,
    this.wetSlip = 1,
    this.stalls = false,
  });

  final double length, width, height;

  /// m/s², m/s, rad/s at full steering.
  final double accel, maxSpeed, turn;
  final double hp;

  /// Fuel (0..100) burnt per second at full throttle.
  final double fuelUse;
  final int seats;
  final bool tank, boat;

  /// Runs on rails on its own (M7b): never driven, never burns.
  final bool rail;

  /// How much of the weather's lost grip this car loses: above 1 slides sooner (plan Z5b).
  final double wetSlip;

  /// The engine dies now and then under throttle (plan Z5b).
  final bool stalls;
}
