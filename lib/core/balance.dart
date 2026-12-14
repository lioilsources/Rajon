/// Every tunable game number lives here. A gameplay constant anywhere else is a bug.
///
/// Units: metres, seconds, radians.
import 'vehicle_kind.dart';

export 'vehicle_kind.dart';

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
  /// Default of the player setting; the slider runs between min and max.
  static const double maxDrawHeightFactor = 0.6;
  static const double maxDrawHeightFactorMin = 0.3;
  static const double maxDrawHeightFactorMax = 0.9;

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

  // ---------------------------------------------------------------- player

  static const double playerMaxHp = 100;
  static const double startMoney = 500;

  /// Jump: duration, distance, pause after landing (plan §8.1).
  static const double jumpTime = 0.45;
  static const double jumpDistance = 3;
  static const double jumpCooldown = 0.8;

  /// Reach for getting into a vehicle or onto a boat, from the hull edge.
  static const double boardReach = 2.5;

  /// How far from the hull the player may step off a boat onto land.
  static const double stepOffReach = 3.5;

  /// Walking speed on a boat deck.
  static const double deckWalkSpeed = 3;

  // ---------------------------------------------------------------- vehicles

  /// Speed lost per second to drag, as a fraction (prototype 1.15).
  static const double vehicleDrag = 1.15;

  /// Reverse is limited to this fraction of top speed.
  static const double reverseFraction = 0.42;

  /// Steering authority grows with speed up to this speed (m/s).
  static const double steerFullSpeed = 7;
  static const double steerMinFactor = 0.42;

  /// Off paved ground: acceleration and top speed factors (tanks lose less).
  static const double offRoadAccel = 0.62;
  static const double offRoadMax = 0.5;
  static const double offRoadMaxTank = 0.82;

  /// Hitting a wall above this speed bleeds speed hard.
  static const double crashSpeed = 7;
  static const double crashKeep = 0.42;

  /// Scheme A in a vehicle: stick angle error for full steering, and the
  /// angle beyond which the stick brakes and reverses.
  static const double stickSteerAngle = 0.6;
  static const double stickReverseAngle = 1.75;

  /// A boat with nobody at the helm coasts and loses speed (per second).
  static const double boatCoastDecay = 0.45;

  /// Ferry: cruising speed and wait at each bank.
  static const double ferrySpeed = 3;
  static const double ferryWait = 20;

  /// Share of kerbside slots that get a parked car (by world seed).
  static const double parkedFill = 0.12;

  /// Camera in a vehicle: widest view (m) and look-ahead along the way of travel.
  static const double viewWidthMaxInVehicle = 34;
  static const double cameraLeadMax = 0.3;

  /// The vehicle stays between these screen heights (fractions from the top)
  /// however far the camera leads; the top holds the HUD, the bottom the controls.
  static const double leadScreenTop = 0.16;
  static const double leadScreenBottom = 0.6;
  static const double cameraEase = 2.5;

  /// Look-around: drag threshold (logical px) that tells a drag from a tap,
  /// and the camera offset limit as a fraction of the view height.
  static const double lookDragThreshold = 14;
  static const double lookMaxFraction = 1;

  /// Vehicle table (plan §8.2; prototype sizes and speeds divided by ten).
  static const Map<VehicleKind, VehicleSpec> vehicles = {
    VehicleKind.compact: VehicleSpec(length: 3.6, width: 1.8, height: 1.4, accel: 46, maxSpeed: 37, turn: 2.5, hp: 300, fuelUse: 0.32, seats: 2),
    VehicleKind.sedan: VehicleSpec(length: 4.4, width: 2.0, height: 1.5, accel: 34, maxSpeed: 31, turn: 2.2, hp: 450, fuelUse: 0.35, seats: 4),
    VehicleKind.taxi: VehicleSpec(length: 4.4, width: 2.0, height: 1.5, accel: 32, maxSpeed: 29, turn: 2.15, hp: 420, fuelUse: 0.34, seats: 4),
    VehicleKind.van: VehicleSpec(length: 5.2, width: 2.1, height: 2.3, accel: 26, maxSpeed: 24, turn: 1.6, hp: 700, fuelUse: 0.42, seats: 3),
    VehicleKind.bus: VehicleSpec(length: 7.4, width: 2.6, height: 3.0, accel: 17, maxSpeed: 17.5, turn: 1.15, hp: 1000, fuelUse: 0.52, seats: 8),
    VehicleKind.truck: VehicleSpec(length: 6.4, width: 2.4, height: 2.6, accel: 15.5, maxSpeed: 16.5, turn: 1.2, hp: 1200, fuelUse: 0.5, seats: 2),
    VehicleKind.lorry: VehicleSpec(length: 9.5, width: 2.5, height: 3.6, accel: 12, maxSpeed: 18, turn: 0.85, hp: 1600, fuelUse: 0.7, seats: 2),
    VehicleKind.tankSmall: VehicleSpec(length: 4.2, width: 2.8, height: 1.8, accel: 15, maxSpeed: 15, turn: 1.4, hp: 3000, fuelUse: 0.65, seats: 2, tank: true),
    VehicleKind.tankLarge: VehicleSpec(length: 6.0, width: 3.6, height: 2.6, accel: 10, maxSpeed: 11.5, turn: 0.9, hp: 6000, fuelUse: 0.8, seats: 2, tank: true),
    VehicleKind.boat: VehicleSpec(length: 8.0, width: 3.0, height: 1.4, accel: 24, maxSpeed: 25, turn: 1.55, hp: 600, fuelUse: 0.4, seats: 6, boat: true),
    VehicleKind.ferry: VehicleSpec(length: 12, width: 4.5, height: 1.2, accel: 3, maxSpeed: 3, turn: 0.6, hp: 2000, fuelUse: 0, seats: 20, boat: true),
  };

  /// Kinds a world seed parks at the kerb, with weights.
  static const Map<VehicleKind, int> parkedMix = {
    VehicleKind.compact: 35,
    VehicleKind.sedan: 35,
    VehicleKind.taxi: 8,
    VehicleKind.van: 15,
    VehicleKind.truck: 5,
    VehicleKind.lorry: 2,
  };

  /// Showcase near the start, so testers can try every kind (nearest free slots).
  static const List<VehicleKind> showcase = [
    VehicleKind.sedan,
    VehicleKind.compact,
    VehicleKind.taxi,
    VehicleKind.van,
    VehicleKind.bus,
    VehicleKind.truck,
    VehicleKind.lorry,
    VehicleKind.tankSmall,
    VehicleKind.tankLarge,
  ];

  // ---------------------------------------------------------------- traffic (plan §8.4)

  /// Traffic and pedestrians live only within this distance of a player.
  static const double bubbleRadius = 180;

  /// New cars and walkers appear at least this far from every player (out of view).
  static const double spawnMinDistance = 75;
  static const double pedSpawnMinDistance = 45;

  /// A car that has not moved for [stuckRemoveAfter] s is removed when no player
  /// is within [outOfView] metres.
  static const double stuckRemoveAfter = 30;
  static const double outOfView = 60;

  /// Speed limit per class rank (1 living street … 6 trunk), m/s.
  static const Map<int, double> trafficSpeed = {1: 5, 2: 8.5, 3: 11, 4: 12.5, 5: 13.9, 6: 16};

  /// Cars per metre of lane, by class rank.
  static const Map<int, double> trafficDensity = {1: 1 / 400, 2: 1 / 220, 3: 1 / 70, 4: 1 / 45, 5: 1 / 35, 6: 1 / 35};
  static const int trafficMax = 70;

  /// Kinds that drive around, with weights.
  static const Map<VehicleKind, int> trafficMix = {
    VehicleKind.compact: 34,
    VehicleKind.sedan: 34,
    VehicleKind.taxi: 10,
    VehicleKind.van: 16,
    VehicleKind.truck: 6,
  };

  /// Speeds through a junction: straight, turning, turning back.
  static const double connectorSpeedStraight = 10, connectorSpeedTurn = 6, connectorSpeedUturn = 3;

  /// Turn classification thresholds (radians of heading change).
  static const double straightAngle = 0.6, uturnAngle = 2.6;

  /// A still vehicle is in a car's way when it reaches this far into its width.
  static const double obstacleOverlap = 0.5;

  /// Two junction paths closer than this conflict.
  static const double connectorClearance = 2.2;

  /// Car following (intelligent driver model): acceleration, comfortable and
  /// hardest braking, standstill gap, time gap.
  static const double carAccel = 2.2, carBrake = 3.5, carBrakeMax = 9, carGap = 2.0, carTimeGap = 1.2;

  /// A car looks ahead this far plus [lookAheadTime] seconds of travel.
  static const double lookAhead = 30, lookAheadTime = 2.5;

  /// Cars ask to enter a junction from where a gentle stop (this deceleration) would end at the line.
  static const double decisionBrake = 1.5;

  /// Cars treat others as coming when within this many seconds of the stop line.
  static const double yieldHorizon = 4.5;

  /// Waiting cars locked in a right-of-way circle: the longest waiting goes after this.
  static const double deadlockWait = 2;

  /// Signal cycle (plan §8.4): green, yellow, all red, seconds.
  static const double signalGreen = 12, signalYellow = 2, signalAllRed = 1;

  /// Holdups (plan §8.4): honk after, overtake after (seconds standing behind something still).
  static const double honkAfter = 3, overtakeAfter = 7;

  /// Overtaking: speed, sideways speed and the free stretch kept beyond the obstacle.
  static const double overtakeSpeed = 6, overtakeShiftSpeed = 1.6, overtakeMargin = 4;

  /// Reaction to gunfire: share of drivers who drive off (the rest stop and run).
  static const double driveOffShare = 0.5;
  static const double fleeSpeedFactor = 1.4;

  // ---------------------------------------------------------------- pedestrians (plan §8.5)

  /// Walkers per metre of sidewalk, by class rank of the street.
  static const Map<int, double> pedDensity = {1: 1 / 80, 2: 1 / 110, 3: 1 / 35, 4: 1 / 22, 5: 1 / 18, 6: 1 / 30};
  static const int pedMin = 20, pedMax = 70;

  /// Walking speeds, m/s.
  static const double pedSpeedMin = 1.1, pedSpeedMax = 1.7;

  /// Chance to cross at a crossing passed by, and at a corner to go on round it.
  static const double pedCrossChance = 0.35, pedCornerChance = 0.9;

  /// A walker gives up waiting at a crossing after this long.
  static const double pedCrossPatience = 25;

  /// Running away from gunfire: speed and how long.
  static const double pedFleeSpeed = 4.5, pedFleeTime = 7;
}
