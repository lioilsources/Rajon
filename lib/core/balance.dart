/// Every tunable game number lives here. A gameplay constant anywhere else is a bug.
///
/// Units: metres, seconds, radians.
import 'combat/weapons.dart';
import 'vehicle_kind.dart';
import 'weather.dart';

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
  static const double viewWidthOnFoot = 26;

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

  /// Game controller (Prompts/07-PLAN-gamepad.md §3): round stick dead zone, trigger dead zone,
  /// trigger on / off thresholds for firing, left stick down on / off for the handbrake (fractions
  /// of full travel), and seconds a disconnect may last before the game pauses (Bluetooth drops).
  static const double padDeadZone = 0.15, padTriggerDeadZone = 0.05;
  static const double padTriggerOn = 0.35, padTriggerOff = 0.25;
  static const double padStickYOn = 0.6, padStickYOff = 0.4;
  static const double padDropGrace = 1;

  /// Panels with a controller: a held direction moves the focus again after the first delay, then
  /// every repeat (ms).
  static const int padRepeatFirstMs = 400, padRepeatMs = 120;

  /// Big map with a controller: pan speed (screen px/s at full stick) and zoom factor per second
  /// at a full trigger.
  static const double padMapPan = 700, padMapZoom = 3;

  /// Minimap: metres shown across at the start, and the pinch zoom range.
  static const double minimapSpan = 360;
  static const double minimapSpanMin = 120, minimapSpanMax = 1200;

  // ---------------------------------------------------------------- player

  static const double playerMaxHp = 100;
  static const double startMoney = 500;

  /// Jump: duration, distance, pause after landing (plan §8.1).
  static const double jumpTime = 0.45;
  static const double jumpDistance = 3;
  static const double jumpCooldown = 0.8;

  // ---------------------------------------------------------------- movement (plan Z2a)

  /// On foot: full pace after [walkAccelTime] s, standing after [walkStopTime] s.
  static const double walkAccelTime = 0.12, walkStopTime = 0.08;

  /// Sprint (held): [sprintFactor] times the pace for up to [sprintTime] s, refilled at
  /// [sprintRecover] s per s; run dry, it starts again only with [sprintRestart] s in hand.
  /// On a touch stick pushed past [sprintDeflection] of its reach.
  static const double sprintFactor = 1.5, sprintTime = 4, sprintRecover = 0.5, sprintRestart = 1;
  static const double sprintDeflection = 0.95;

  /// The roll (the jump button on the ground): [rollDistance] m in [rollTime] s, untouchable
  /// for the first [rollSafe] s, then a pause of [rollPause] s.
  static const double rollDistance = 4, rollTime = 0.35, rollSafe = 0.2, rollPause = 0.6;

  /// Fists: left, right, kick. Reach in metres and half the hit sector (50°, radians).
  static const List<double> comboDamage = [12, 12, 22];
  static const double meleeReach = 1.4, meleeCone = 0.8727;

  /// Between two blows, after a kick, and how long the combo waits for the next blow.
  static const double meleeGap = 0.28, kickRecover = 0.55, comboWindow = 0.7;

  /// With a gun in hand a foe this close gets the butt.
  static const double buttReach = 1.2, buttDamage = 14;

  /// A blow turns the player to the nearest foe within this reach and half-sector (30°, radians).
  static const double meleeTurnReach = 3.5, meleeTurnCone = 0.5236;

  /// Stunned after a blow, a blast or a slow car; after a kick longer and on the ground.
  static const double stunTime = 0.5, kickStun = 1.2;

  /// Thrown back at these speeds (m/s); the push dies out at [pushDecay] per s.
  static const double meleePush = 3, kickPush = 8, blastPush = 9, carPush = 5, pushDecay = 9;

  /// A car this slow (m/s, up to [runOverSpeed]) knocks people over without hurting them.
  static const double carKnockMin = 1;

  /// A blow from behind (within [takedownCone], 60°, of the back) on someone who does not know about
  /// the player drops them at once and silently.
  static const double takedownCone = 1.0472;

  /// Hostiles: within [fistsRange] they fight with fists, for [hostilePunch] every [hostilePunchEvery] s.
  static const double fistsRange = 2, hostilePunch = 10, hostilePunchEvery = 0.8;

  /// Hostiles not yet alerted see only ahead (half-angle 70°); alerted, all round for [alertTime] s.
  static const double hostileFront = 1.2217, alertTime = 6;

  /// Shouts (plan Z5c): a hostile shouts at most every [shoutEvery] s, while shooting with
  /// [shoutChance] a shot; [shoutAngryHits] hits make it angry. Badly hurt (below
  /// [hostileFleeHp] of its HP) it runs away for [hostileFleeTime] s, once.
  static const double shoutEvery = 4, shoutChance = 0.12;
  static const int shoutAngryHits = 2;
  static const double hostileFleeHp = 0.3, hostileFleeTime = 3.5;

  /// Shouts are heard this far, and one plays at most every [shoutGap] s (feedback).
  static const double shoutHearing = 40, shoutGap = 2.5;

  /// Walking into a walker shoves them aside.
  static const double shoveReach = 0.8, shovePush = 3, shoveStun = 0.25;

  /// L2 on a controller locks onto the nearest foe this close.
  static const double padLockReach = 20;

  /// A blow that lands freezes the picture for this many frames and shakes the camera this far
  /// (metres) for this long.
  static const int hitStopFrames = 3;
  static const double shakeReach = 0.12, shakeTime = 0.18;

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

  /// Handbrake (as GTT specs/drive.md step 3): slowing (m/s²), tyre grip while held (fraction of
  /// the road's), extra turn with steering (× the vehicle's turn rate, full from [handbrakeYawRef]
  /// m/s, none below [handbrakeMin] m/s), and how fast a slide straightens on a dry road (1/s).
  static const double handbrakeDecel = 6, handbrakeGrip = 0.3, handbrakeYaw = 0.9;
  static const double handbrakeYawRef = 10, handbrakeMin = 3, slideRecoverDry = 4;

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
  static const double viewWidthMaxInVehicle = 48;

  /// The player's zoom (dogfood 2. 1.): the view is this many times wider than the camera would
  /// choose. Desktop starts wider. Past [viewWidthZoomMax] metres people would be seen appearing.
  static const double zoomMin = 0.8, zoomMax = 2, zoomDefault = 1, zoomDefaultDesktop = 1.4;
  static const double viewWidthZoomMax = 62;

  /// One wheel notch or key press, and the steps R3 on a controller goes round.
  static const double zoomNotch = 1.1;
  static const List<double> zoomSteps = [1, 1.4, 2];

  /// Street names while driving (dogfood 17. 12.): the street under the car counts within this
  /// many metres beyond its kerb; its name sits this far ahead; side streets at junctions within
  /// [streetLabelReach] are named this far into them.
  static const double streetLabelSnap = 2, streetLabelAhead = 12;
  static const double streetLabelReach = 70, streetLabelFromJunction = 8;
  static const double cameraLeadMax = 0.3;

  /// The vehicle stays between these screen heights (fractions from the top)
  /// however far the camera leads; the top holds the HUD, the bottom the controls.
  static const double leadScreenTop = 0.16;
  static const double leadScreenBottom = 0.6;
  static const double cameraEase = 2.5;

  /// Look-around: drag threshold (logical px) that tells a drag from a tap,
  /// and the camera offset limit as a fraction of the view height.
  static const double lookDragThreshold = 14;

  /// Touch: a tap is shorter than this (s); a second tap within [doubleTapTime] fires there.
  static const double tapMaxTime = 0.35, doubleTapTime = 0.3;

  /// Scheme B: the aim stick fires past this deflection (plan §7).
  static const double aimStickFire = 0.45;
  static const double lookMaxFraction = 1;

  /// Vehicle table (plan §8.2; prototype sizes and speeds divided by ten).
  static const Map<VehicleKind, VehicleSpec> vehicles = {
    VehicleKind.compact: VehicleSpec(
      length: 3.6,
      width: 1.8,
      height: 1.4,
      accel: 48,
      maxSpeed: 40,
      turn: 2.5,
      hp: 300,
      fuelUse: 0.32,
      seats: 2,
    ),
    VehicleKind.sedan: VehicleSpec(
      length: 4.4,
      width: 2.0,
      height: 1.5,
      accel: 36,
      maxSpeed: 34,
      turn: 2.2,
      hp: 450,
      fuelUse: 0.35,
      seats: 4,
    ),
    VehicleKind.police: VehicleSpec(
      length: 4.6,
      width: 2.0,
      height: 1.5,
      accel: 36,
      maxSpeed: 33,
      turn: 2.3,
      hp: 520,
      fuelUse: 0.35,
      seats: 4,
    ),
    VehicleKind.taxi: VehicleSpec(
      length: 4.4,
      width: 2.0,
      height: 1.5,
      accel: 32,
      maxSpeed: 29,
      turn: 2.15,
      hp: 420,
      fuelUse: 0.34,
      seats: 4,
    ),
    VehicleKind.van: VehicleSpec(
      length: 5.2,
      width: 2.1,
      height: 2.3,
      accel: 26,
      maxSpeed: 24,
      turn: 1.6,
      hp: 700,
      fuelUse: 0.42,
      seats: 3,
    ),
    VehicleKind.bus: VehicleSpec(
      length: 7.4,
      width: 2.6,
      height: 3.0,
      accel: 17,
      maxSpeed: 17.5,
      turn: 1.15,
      hp: 1000,
      fuelUse: 0.52,
      seats: 8,
    ),
    VehicleKind.truck: VehicleSpec(
      length: 6.4,
      width: 2.4,
      height: 2.6,
      accel: 15.5,
      maxSpeed: 16.5,
      turn: 1.2,
      hp: 1200,
      fuelUse: 0.5,
      seats: 2,
    ),
    VehicleKind.lorry: VehicleSpec(
      length: 9.5,
      width: 2.5,
      height: 3.6,
      accel: 12,
      maxSpeed: 18,
      turn: 0.85,
      hp: 1600,
      fuelUse: 0.7,
      seats: 2,
    ),
    VehicleKind.tankSmall: VehicleSpec(
      length: 4.2,
      width: 2.8,
      height: 1.8,
      accel: 15,
      maxSpeed: 15,
      turn: 1.4,
      hp: 3000,
      fuelUse: 0.65,
      seats: 2,
      tank: true,
    ),
    VehicleKind.tankLarge: VehicleSpec(
      length: 6.0,
      width: 3.6,
      height: 2.6,
      accel: 10,
      maxSpeed: 11.5,
      turn: 0.9,
      hp: 6000,
      fuelUse: 0.8,
      seats: 2,
      tank: true,
    ),
    VehicleKind.boat: VehicleSpec(
      length: 8.0,
      width: 3.0,
      height: 1.4,
      accel: 24,
      maxSpeed: 25,
      turn: 1.55,
      hp: 600,
      fuelUse: 0.4,
      seats: 6,
      boat: true,
    ),
    VehicleKind.ferry: VehicleSpec(
      length: 12,
      width: 4.5,
      height: 1.2,
      accel: 3,
      maxSpeed: 3,
      turn: 0.6,
      hp: 2000,
      fuelUse: 0,
      seats: 20,
      boat: true,
    ),
    VehicleKind.tram: VehicleSpec(
      length: 10.5,
      width: 2.5,
      height: 3.4,
      accel: 1.1,
      maxSpeed: 14,
      turn: 0,
      hp: 1500,
      fuelUse: 0,
      seats: 40,
      rail: true,
    ),
    VehicleKind.locomotive: VehicleSpec(
      length: 17,
      width: 3,
      height: 4.2,
      accel: 0.6,
      maxSpeed: 25,
      turn: 0,
      hp: 3000,
      fuelUse: 0,
      seats: 2,
      rail: true,
    ),
    VehicleKind.carriage: VehicleSpec(
      length: 24,
      width: 2.9,
      height: 4,
      accel: 0.6,
      maxSpeed: 25,
      turn: 0,
      hp: 2500,
      fuelUse: 0,
      seats: 80,
      rail: true,
    ),
    VehicleKind.rattler: VehicleSpec(
      length: 3.8,
      width: 1.7,
      height: 1.5,
      accel: 26,
      maxSpeed: 26,
      turn: 2.1,
      hp: 200,
      fuelUse: 0.42,
      seats: 4,
      stalls: true,
    ),
    VehicleKind.sports: VehicleSpec(
      length: 4.3,
      width: 1.9,
      height: 1.2,
      accel: 62,
      maxSpeed: 48,
      turn: 2.6,
      hp: 340,
      fuelUse: 0.5,
      seats: 2,
      wetSlip: 1.7,
    ),
  };

  /// Kinds a world seed parks at the kerb, with weights.
  static const Map<VehicleKind, int> parkedMix = {
    VehicleKind.compact: 35,
    VehicleKind.sedan: 35,
    VehicleKind.taxi: 8,
    VehicleKind.van: 15,
    VehicleKind.truck: 5,
    VehicleKind.lorry: 2,
    VehicleKind.rattler: 8,
    VehicleKind.sports: 3,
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
    VehicleKind.sports,
    VehicleKind.rattler,
  ];

  // ---------------------------------------------------------------- traffic (plan §8.4)

  /// Traffic and pedestrians live only within this distance of a player.
  static const double bubbleRadius = 180;

  /// Abandoned traffic cars go once every player is this much beyond the bubble.
  static const double abandonedMargin = 60;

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
    VehicleKind.rattler: 7,
    VehicleKind.sports: 3,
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

  // ---------------------------------------------------------------- combat (plan §8.2, §8.3)

  /// Weapon table (plan §8.3); speeds and reaches are game choices.
  static const Map<WeaponKind, WeaponSpec> weapons = {
    WeaponKind.fists: WeaponSpec(damageKind: DamageKind.impact, damage: 12, rate: 3.5, speed: 0, range: 1.4),
    WeaponKind.pistol: WeaponSpec(
      damageKind: DamageKind.bullet,
      damage: 18,
      rate: 4,
      speed: 90,
      range: 30,
      ammoStart: 150,
      ammoCap: 400,
      spread: 0.03,
      pack: 30,
      magazine: 12,
      reload: 1.1,
    ),
    WeaponKind.smg: WeaponSpec(
      damageKind: DamageKind.bullet,
      damage: 9,
      rate: 12,
      speed: 90,
      range: 26,
      ammoStart: 400,
      ammoCap: 1200,
      spread: 0.07,
      pack: 70,
      magazine: 30,
      reload: 1.5,
    ),
    WeaponKind.grenade: WeaponSpec(
      damageKind: DamageKind.blast,
      damage: 90,
      rate: 0.85,
      speed: 14,
      range: 22,
      radius: 7,
      ammoStart: 12,
      ammoCap: 30,
      pack: 2,
    ),
    WeaponKind.rocket: WeaponSpec(
      damageKind: DamageKind.blast,
      damage: 160,
      rate: 0.55,
      speed: 32,
      range: 45,
      radius: 8.5,
      ammoStart: 8,
      ammoCap: 20,
      pack: 1,
      magazine: 1,
      reload: 1.6,
    ),
    WeaponKind.flamer: WeaponSpec(
      damageKind: DamageKind.fire,
      damage: 8,
      rate: 16,
      speed: 14,
      range: 11,
      ammoStart: 400,
      ammoCap: 1000,
      spread: 0.12,
      pack: 50,
      magazine: 100,
      reload: 2.0,
    ),
    WeaponKind.mg: WeaponSpec(damageKind: DamageKind.bullet, damage: 9, rate: 12, speed: 95, range: 30, spread: 0.05),
    WeaponKind.cannon: WeaponSpec(damageKind: DamageKind.blast, damage: 60, rate: 1, speed: 40, range: 45, radius: 5),
  };

  /// Damage multipliers (plan §8.2): blast, fire after continuous seconds, impact.
  static const double blastArmored = 0.6, blastTank = 0.35;
  static const double fireArmored = 0.3, fireTank = 0.1;
  static const double fireArmoredAfter = 2, fireTankAfter = 4;
  static const double impactArmored = 0.5, impactTank = 0.1;

  /// A flame contact counts as continuous if the next comes within this gap (s).
  static const double fireGap = 0.4;

  /// Vehicle zones: worn by this fraction of the vehicle's HP a zone is dented, then broken.
  static const double zoneDent = 0.08, zoneBreak = 0.2;

  /// Both front corners broken: top speed falls to this fraction.
  static const double brokenFrontSpeed = 0.8;

  /// A worn engine (plan Z5b): below this share of HP the car loses top speed down to
  /// [engineWeakSpeed] at no HP, coughs (the throttle cuts out for [engineCoughCut] s every
  /// [engineCoughEvery] s) and smokes. The workshop's repair mends it.
  static const double engineWeakHp = 0.4, engineWeakSpeed = 0.6;
  static const double engineCoughEvery = 1.4, engineCoughCut = 0.22;

  /// A rattler's engine dies about this often per second under throttle, for [stallTime] s.
  static const double stallChance = 0.06, stallTime = 1.4;

  /// Armour plating slows acceleration (plan §8.2).
  static const double armoredAccel = 0.85;

  /// Fire (plan §8.2): starts below this HP share or after this long under flame;
  /// burns this share of HP per second; at zero it blows up after a fuse.
  static const double burnBelow = 0.2, igniteAfterFlame = 3, burnRate = 0.02, burnFuse = 3;
  static const double wreckBlastRadius = 8, wreckBlastDamage = 120;

  /// A wreck stays this long, then goes once out of view.
  static const double wreckTime = 60;

  /// Crashes: no damage below this speed, then this much per m/s above it.
  static const double impactMinSpeed = 4, impactDamage = 14;

  /// A vehicle hits people for this much per m/s above [runOverSpeed].
  static const double runOverSpeed = 3, runOverDamage = 9;

  /// Mines (plan §8.3): damage, blast, how many at once, arming time, trigger reach.
  static const double mineDamage = 120, mineRadius = 7, mineArm = 1.2, mineTrigger = 2.2;
  static const int mineMax = 5;

  /// Gunfire is heard this far (walkers and drivers react).
  static const double gunfireHeard = 60, blastHeard = 110;

  /// Aim assist: half-angle of the cone and reach; tap lock grabs an enemy this close.
  static const double aimCone = 0.4, aimReach = 25, aimLockReach = 3;

  /// A vest soaks up this share of damage while it lasts.
  static const double vestShare = 0.5;

  /// People.
  static const double walkerHp = 40, deadBodyTime = 12;

  // ---------------------------------------------------------------- enemies and crew (plan §8.7)

  /// Patrol areas chosen by the world seed, and groups in them.
  static const int patrolAreas = 26;
  static const int patrolGroupMin = 2, patrolGroupMax = 3;

  /// A group appears when a player is within [patrolWake] but not closer than
  /// [patrolMinDistance]; it goes when all players are beyond [patrolSleep].
  static const double patrolWake = 150, patrolMinDistance = 50, patrolSleep = 230, patrolRespawn = 120;

  static const double hostileHp = 55, hostileSpeed = 3, hostileWalk = 1.4;

  /// Hostiles see this far, keep this distance and shoot within [hostileShootRange].
  static const double hostileSight = 25, hostileKeep = 7.8, hostileShootRange = 20, hostileCooldown = 0.42;
  static const double hostileReward = 40;

  static const double crewHp = 60, crewSpeed = 5.5, crewSight = 21, crewCooldown = 0.7, crewPassengerCooldown = 0.85;

  /// Crew follow the player's trail, this far apart; they board within [crewBoardReach].
  static const double crewSpacing = 1.6, crewBoardReach = 20, crewCatchUp = 40;
  static const int crewMax = 5;

  // ---------------------------------------------------------------- pickups (plan §8.3)

  /// Share of pickup spots active at once; a taken one comes back after [pickupRespawn] s.
  static const double pickupShare = 0.05, pickupRespawn = 600, pickupReach = 1.2;

  /// A pickup is a vest this often (else ammunition), and how much vest it gives.
  static const double pickupVestShare = 0.12, pickupVest = 50;
  static const double vestMax = 100;

  // ---------------------------------------------------------------- places (plan §8.6)

  /// A place's panel opens within this distance of its door.
  static const double siteDoorRadius = 5;

  /// An arrow at the screen edge points to a place's door off screen while the place is this near.
  static const double doorArrowReach = 40;

  /// Prices in CZK (prototype data.ts) and what they buy.
  static const double priceFood = 20, foodHp = 40;
  static const double priceVest = 45;
  static const double priceAmmo = 35;
  static const double priceWash = 12, pricePaint = 25, pricePlate = 320;
  static const double priceRecruit = 80;

  // ---------------------------------------------------------------- progression (plan M7 §2)

  /// Crew levels 1..[crewLevelMax]. Experience needed to reach level 2, 3, 4, 5.
  static const int crewLevelMax = 5;
  static const List<int> crewXpLevels = [30, 80, 160, 280];

  /// Experience for a hostile the member downed, and for a job done while in the crew.
  static const int crewXpKill = 6, crewXpJob = 12;

  /// Per level above 1: more HP, a shorter cooldown and a tighter aim (shares).
  static const double crewHpPerLevel = 15, crewFasterPerLevel = 0.08, crewSteadierPerLevel = 0.15;

  /// Training buys the next level at the bar: this times the current level.
  static const double priceTrain = 120;

  /// An SMG for a crew member in place of the pistol.
  static const double priceArm = 220;

  /// A fallen member comes back to the bar after the next job, one level down;
  /// taking them back costs this.
  static const double priceRejoin = 30;

  /// Hand weapon upgrades: tiers 0 (as bought) to [weaponTierMax].
  static const int weaponTierMax = 2;

  /// Per tier: more damage, faster fire, tighter spread, a wider blast (shares).
  static const double tierDamage = 0.2, tierRate = 0.12, tierSteadier = 0.3, tierRadius = 0.15;

  /// Price of the first upgrade per hand weapon (pistol, SMG, grenade, rocket,
  /// flamer); the second costs [tierPriceGrowth] times as much.
  static const List<double> priceUpgrade = [150, 260, 240, 380, 300];

  /// Magazines (plan Z5): each tier holds [magTierGain] more and reloads [reloadTierCut] faster.
  /// Prices of the first tier per hand weapon (0: not sold, the grenade has no magazine).
  static const double magTierGain = 0.25, reloadTierCut = 0.2;

  /// An empty weapon clicks and says so at most this often (seconds).
  static const double emptyClickEvery = 0.6;
  static const List<double> priceMagazine = [120, 200, 0, 260, 220];
  static const List<double> priceReload = [100, 180, 0, 240, 200];
  static const double tierPriceGrowth = 2.2;

  /// Reputation 0..[repMax]: a job done gives [repJob], a failed one costs [repFail].
  static const double repMax = 100, repJob = 8, repFail = 4;

  /// Reputation that unlocks the last weapon tier, and crew slots 4 and 5.
  static const double repTopTier = 40;
  static const List<double> repCrewSlot = [0, 0, 0, 25, 50];

  /// Job rewards and job hostiles grow with reputation: share at [repMax].
  static const double repRewardBonus = 0.5, repHostileBonus = 0.4;

  /// A full tank (every vehicle).
  static const double fuelTank = 100;

  /// Fuel use of every vehicle relative to its spec (plan Z1: a quarter less than before).
  static const double fuelUseFactor = 0.75;

  /// Below this much fuel the HUD warns and points to the nearest pump.
  static const double lowFuel = 15;

  /// A jerrycan from the pump: price, fuel it adds, and the level under which it is poured
  /// in on getting into a car.
  static const double priceJerrycan = 30, jerrycanFuel = 35, jerrycanBelow = 50;

  /// Speed limits on the speedometer, km/h by road class rank (pay attention later, plan Z3).
  static const Map<int, int> speedLimit = {1: 20, 2: 30, 3: 50, 4: 50, 5: 50, 6: 80};

  /// The speedometer's top, km/h.
  static const double speedoMax = 160;

  /// Height of the strip at the bottom of an upright phone that holds the weapon bar and the
  /// car's dials; the sticks and buttons sit above it.
  static const double hudDock = 92;

  /// Fuel per unit, repair per HP lost (zones come with it).
  static const double priceFuel = 0.85, priceRepair = 0.9;

  /// Off-road driving dirties a vehicle by this much per metre.
  static const double dirtPerMetre = 0.002;

  /// Below this dirt a wash is not needed.
  static const double dirtWash = 0.1;

  /// A vehicle counts as stopped at a door below this speed (m/s).
  static const double siteStopSpeed = 1.5;

  /// After dying: wake at the nearest bistro and pay this share of the money, at least [deathFineMin].
  static const double deathFineShare = 0.1, deathFineMin = 50;

  /// Paint colours the workshop offers (ARGB); the painter maps the index.
  static const List<int> paints = [0xFF2E2E30, 0xFFE8E2D4, 0xFF1F5FA8, 0xFF2F7D4A, 0xFFC8372D, 0xFFE2B33A];

  // ---------------------------------------------------------------- jobs (plan §8.7)

  /// Offers per dispatch; where jobs start (from the dispatch) and how long a leg is.
  static const int jobOffers = 3;
  static const double jobNear = 200, jobFar = 900, jobLegMin = 250;

  /// Pay: a base and per metre of the route, by [JobKind] index (taxi, deliver, hit, protect, bomb).
  static const List<double> jobBase = [90, 120, 250, 300, 280];
  static const List<double> jobPerMetre = [0.12, 0.1, 0.05, 0.05, 0.05];

  /// Stop this close to a pickup or drop; reach a VIP this close to start guarding.
  static const double jobReach = 9, jobGuardReach = 12;

  /// A hit target's health; guarding time, waves and how far they come from.
  static const double jobHitHp = 150, jobGuardTime = 28, jobWaveEvery = 6, jobWaveDistance = 22;

  /// The bomb: hold Act this long within reach, the fuse, the blast, and a safe distance.
  static const double jobPlantReach = 4, jobPlantTime = 1.6, jobFuse = 8;
  static const double jobBombRadius = 9, jobBombDamage = 150, jobBombSafe = 15;

  /// Autosave interval, seconds (plan §8.8).
  static const int autosaveSeconds = 30;

  /// Roofs (plan §8.1): take the stairs within this reach; jumping off hurts this much.
  static const double stairsReach = 1.6, roofFallDamage = 25;

  /// Sounds (M6): beyond this many metres from the player nothing is heard.
  static const double hearingRange = 120;

  /// Horn (sound plan Z1): walkers this far ahead of the car, within this radius, step aside.
  static const double hornAhead = 6, hornScare = 5;

  /// Footsteps: metres between steps walking; a step this loud at most.
  static const double stepLength = 0.75, stepVolume = 0.5;

  /// Tyres squeal above this slide angle (radians) and speed (m/s); full at [squealFull].
  static const double squealSlide = 0.18, squealSpeed = 5, squealFull = 0.6;

  /// Car hit hard enough for a crash (lost HP in one frame); glass above [glassHp].
  static const double crashHp = 4, glassHp = 15;

  /// Rail and fire loops are heard within these metres.
  static const double railHearing = 90, fireHearing = 40;

  /// Ambience: a dog or a plane every this many seconds on average; church bells at these hours.
  static const double dogEvery = 45, planeEvery = 150;
  static const List<int> churchHours = [7, 12, 18];

  /// Quips (sound plan Z2): at least this many seconds apart, said with this chance, idle quip after.
  static const double quipCooldown = 25, quipChance = 0.5, quipIdle = 90;
  static const int quipShownMs = 3500;

  /// Radio: seconds of a station's broadcast cycle per track (it plays on while not listened to).
  static const double radioTrack = 120;

  // ---------------------------------------------------------------- day and night (M7a.2)

  /// Seconds of play per game day; a new game starts at this hour.
  static const double dayLength = 24 * 60;
  static const double newGameHour = 18;

  /// Darkness by hour (0 full day, 0.5 dusk, 1 deep night), linear between the points.
  static const List<(double, double)> darknessByHour = [
    (0, 1),
    (4.5, 1),
    (6, 0.5),
    (8, 0),
    (17, 0),
    (19, 0.5),
    (20.5, 1),
    (24, 1),
  ];

  /// With day and night off the scene stays at this darkness (the old endless dusk).
  static const double duskDarkness = 0.5;

  /// In deep night: sight of hostiles and crew, and traffic and walker density, as fractions.
  static const double nightSight = 0.6, nightTraffic = 0.45, nightWalkers = 0.3;

  /// Darkness at which headlights and street lamps come on.
  static const double lightsOn = 0.35;

  /// Street lamps: height of the head and radius of the pool of light, metres.
  static const double lampHeight = 5, lampReach = 11;

  /// Headlights: how far the cone reaches and how much it widens per metre.
  static const double headlightReach = 16, headlightSpread = 0.32;

  // ---------------------------------------------------------------- trams and trains (M7b)

  /// Lines picked from the map's routes; each runs both ways.
  static const int tramLines = 4, trainLines = 1;

  /// A tram is this many articulated cars; a train a locomotive and this many carriages.
  static const int tramCars = 3, trainCarriages = 4;

  /// Gap between coupled cars, metres.
  static const double railCarGap = 0.4;

  /// Departures per line, seconds of play; at night every other one is left out.
  static const double tramInterval = 240, trainInterval = 600;

  /// Cruising speed, acceleration and braking, m/s and m/s².
  static const double tramCruise = 12, trainCruise = 20;
  static const double tramAccel = 1.1, trainAccel = 0.6, tramBrake = 2.2;

  /// Standing at a stop, seconds; a tram looks this far ahead for something in its way.
  static const double tramDwell = 8, tramLook = 45;

  /// Average speed for the timetable (stops and starts), as a share of cruising.
  static const double tramAverage = 0.7;

  /// A tram or train appears no nearer to a player than this (unless at the end of its line).
  static const double railSpawnMin = 70;

  /// Barriers close when a train is this far before the level crossing.
  static const double gateWarn = 220;

  /// Hit by a tram or a train: vehicles and people take this much per m/s.
  static const double railHitVehicle = 18, railHitPerson = 6;

  /// A tram rings its bell at stops this near a player.
  static const double tramBellRange = 60;

  // ---------------------------------------------------------------- seasons and weather (M8)

  /// Game days per season; a new game starts on the first day of this season.
  static const int seasonDays = 6;
  static const Season newGameSeason = Season.autumn;

  /// Hours by which the winter solstice moves sunrise later and sunset earlier
  /// (the summer one the other way); the equinoxes keep [darknessByHour].
  static const double winterDawnShift = 1.5, winterDuskShift = 2.25;

  /// Seconds between draws of the sky, and of a sky fading out or in.
  static const double weatherStep = 90, weatherFade = 30;

  /// Chance that a draw keeps the coming sky.
  static const double weatherKeep = 0.4;

  /// Weights of each sky by season (snow only in winter, storms in spring and summer).
  static const Map<Season, Map<Sky, double>> skyWeights = {
    Season.spring: {Sky.clear: 35, Sky.cloudy: 30, Sky.rain: 25, Sky.storm: 5, Sky.fog: 5},
    Season.summer: {Sky.clear: 50, Sky.cloudy: 20, Sky.rain: 15, Sky.storm: 15},
    Season.autumn: {Sky.clear: 25, Sky.cloudy: 30, Sky.rain: 25, Sky.fog: 20},
    Season.winter: {Sky.clear: 20, Sky.cloudy: 30, Sky.rain: 5, Sky.fog: 15, Sky.snow: 30},
  };

  /// Fog between 10:00 and 21:00 is this much less likely.
  static const double fogDaytime = 0.3;

  /// Seconds of full snowfall to cover the ground, and of thaw to clear it in
  /// winter (four times faster in the other seasons).
  static const double snowFill = 120, snowMelt = 300;

  /// Storm: lightning strikes per second, fade of the flash, thunder delay range.
  static const double lightningPerSecond = 0.08, flashFade = 0.4;
  static const double thunderDelayMin = 1, thunderDelayMax = 3;

  /// Tyre grip in full rain and on snow, as fractions of dry.
  static const double gripRain = 0.75, gripSnow = 0.5;

  /// How fast a slide straightens at grip 0.5 (rad/s per rad); faster with more grip.
  static const double slideRecover = 2.5;

  /// Sight in full fog, snowfall and rain, as fractions of clear.
  static const double fogSight = 0.55, snowSight = 0.75, rainSight = 0.85;

  /// Traffic speed in full rain and on snow, as fractions of dry.
  static const double rainTrafficSpeed = 0.8, snowTrafficSpeed = 0.6;

  /// Volume of the rain loop in full rain and of the wind in snowfall or a storm.
  static const double rainVolume = 0.45, windVolume = 0.35;

  /// Walkers out in full rain or snowfall, as a fraction of dry.
  static const double badWeatherWalkers = 0.5;

  // ---------------------------------------------------------------- districts and influence (M9a)

  /// The player's influence in a district, 0..[influenceMax] (the rival gang holds the rest).
  /// A new game starts every district at [influenceRest]; it drifts back there by
  /// [influenceDrift] points per game day.
  static const double influenceMax = 100, influenceRest = 20, influenceDrift = 6;

  /// From this influence the district is the player's.
  static const double influenceOwned = 60;

  /// Influence for a job done where it ends, lost for a failed one, and per hostile downed.
  static const double influenceJob = 14, influenceFail = 5, influenceKill = 1.5;

  /// In the player's districts: the share off at the pump, the workshop and the bistro,
  /// patrol groups of this size, and this tribute each new game day.
  static const double ownedDiscount = 0.25;
  static const int ownedPatrolGroup = 1;
  static const double tributePerDay = 120;

  // ---------------------------------------------------------------- base (M9b)

  /// A base costs about ten jobs; one per player.
  static const double basePrice = 2000;

  /// Upgrades by [BaseUpgrade] index (turret, medic, garage, wall): price each, one level.
  static const List<double> baseUpgradePrice = [900, 600, 700, 800];

  /// Garage stalls; the garage upgrade adds one.
  static const int garageStalls = 2;

  /// The turret on the roof: reach, time between bursts.
  static const double turretRange = 24, turretCooldown = 0.35;

  /// The medic heals players and crew this close to the door, HP per second.
  static const double medicReach = 14, medicHeal = 6;

  /// Guards stand this far from the door, at most this many.
  static const double guardSpread = 3;
  static const int guardMax = 3;

  /// Dying loses this share of the ammunition carried (the base stash keeps its own).
  static const double deathAmmoLoss = 0.5;

  // ---------------------------------------------------------------- the rival gang (M9c)

  /// At most one raid a game day, from the second day, when the player has a base
  /// or a district; it starts between these hours, after [raidWarning] seconds of warning.
  static const double raidHourMin = 9, raidHourMax = 22, raidWarning = 60;

  /// Raiders: how many (growing by one every [raidGrowthDays], up to [raidMax]),
  /// how far out they appear, and how long they stay before the raid counts as lost.
  static const int raidMin = 4, raidMax = 8, raidGrowthDays = 2;
  static const double raidSpawnDistance = 45, raidDuration = 150;

  /// The player counts as there within this distance; otherwise the defence decides.
  static const double raidNear = 220;

  /// Defence points when the player is away: per guard, turret, wall, medic; a district
  /// gets one per this many influence points above ownership.
  static const double defenceGuard = 2, defenceTurret = 3, defenceWall = 3, defenceMedic = 1;
  static const double defenceInfluenceStep = 8;

  /// A raid beaten off pays this and adds influence; a lost one costs influence in the
  /// district and this share of the base store.
  static const double raidReward = 300, raidWinInfluence = 10, raidLossInfluence = 25, raidStashLoss = 0.5;

  /// The gang's seat: defenders, their health, wake distance and the reward for taking it;
  /// then the gang lies low for [gangRestDays] game days.
  static const int hqDefenders = 8;
  static const double hqHp = 80, hqWake = 140, hqSleep = 320, hqReward = 1500;
  static const int gangRestDays = 3;

  /// Raiders come by car (2–3 cars, up to [raidCarSeats] each) from a road this far out,
  /// no farther than this from a player; they get out at [raidCarStop] metres from the
  /// target, or after [raidCarDrive] seconds, or when the car stands still.
  static const int raidCarSeats = 3;
  static const double raidCarFrom = 80, raidCarTo = 160, raidCarViewer = 165;
  static const double raidCarStop = 22, raidCarDrive = 45, raidCarStill = 4;

  /// A gang car's drive may be at most this many times the straight distance.
  static const double raidCarDetour = 2.2;

  /// "Drive the gang out" (dispatch): a group in the gang's district; pay and influence there.
  static const int clearGroup = 5;
  static const double clearReward = 450, clearInfluence = 20;

  // ---------------------------------------------------------------- the law (plan Z3)

  /// A deed counts only when a walker or the police saw it within this distance with a clear
  /// view; gunfire is heard by anyone within [crimeHeard].
  static const double witnessRange = 40, crimeHeard = 120;

  /// Heat per deed, by [Crime] index: speeding, carjack, gunfire (once per [gunfireEvery] s),
  /// a walker hit, a walker killed, a policeman hit, a policeman killed.
  static const List<double> crimeHeat = [1, 1, 0.6, 1.5, 4, 3, 7];
  static const double gunfireEvery = 2, walkerHitEvery = 1;

  /// Heat needed for each wanted level 1..5.
  static const List<double> wantedHeat = [1, 4, 8, 13, 20];
  static const int wantedMax = 5;

  /// Out of sight of the police for this many seconds (by level 1..5), the level drops by one.
  static const List<double> loseTime = [10, 14, 18, 24, 30];

  /// How far the police see the player (by day; the night and weather shorten it).
  static const double policeSight = 55;

  /// Patrol cars driving about near the player while nobody is wanted; they see speeding.
  static const int patrolCars = 2;

  /// Police cars after the player by level 0..5, and where new ones start: this far from the
  /// player along roads, never closer than [chaseFromMin].
  static const List<int> chaseCars = [0, 1, 1, 2, 3, 4];
  static const double chaseFromMin = 80, chaseFromMax = 170, chaseDetour = 2.5;

  /// A police car stops and lets its two officers out this close to the player on foot or
  /// stopped, or when it has stood still for [chaseStill] s; it picks a new way every
  /// [chaseReroute] s.
  static const int chaseRiders = 2;
  static const double chaseStop = 16, chaseStill = 4, chaseReroute = 1.5, chaseSlowPlayer = 3;

  /// Roadblocks from this level: a car across the road at the nearest district exits.
  static const int roadblockLevel = 3, roadblocks = 3;
  static const double roadblockMin = 60, roadblockMax = 450;

  /// Police officers: health, running speed, give-up distance; they shoot from [armedLevel]
  /// or once the player has hurt one of them.
  static const double copHp = 70, copRun = 5.6, copWalk = 1.4, copLose = 90;
  static const double copShootRange = 22, copCooldown = 0.9;
  static const int armedLevel = 4;

  /// Caught: an officer within [arrestReach] of the player on foot (or of a stopped car) for
  /// [arrestHold] s, or the player down to [arrestHp] with an officer within [arrestWeakReach].
  static const double arrestReach = 1.6, arrestHold = 0.8, arrestStill = 1.2;
  static const double arrestHp = 25, arrestWeakReach = 15;

  /// Giving up: the fine by level; from level 2 the ammunition carried is taken (the pistol
  /// keeps [arrestPistolLeft]) and the player wakes in front of the police station.
  static const List<double> arrestFine = [80, 160, 300, 500, 800];
  static const int arrestPistolLeft = 12;

  /// Seconds to answer the police; then the player gives up. Only counts while the world goes on
  /// around the panel, that is over the network.
  static const double arrestAnswer = 15;

  /// Running from an arrest (or a bribe that failed): one level up and this head start.
  static const double fleeGrace = 4;

  /// A bribe by level; influence in the district makes it cheaper (up to [bribeInfluence] off
  /// at full influence) and likelier to work; the player's own district takes [ownedBribeDiscount] more.
  static const List<double> bribeBase = [60, 140, 280, 480, 750];
  static const List<double> bribeChance = [0.9, 0.8, 0.65, 0.45, 0.3];
  static const double bribeInfluence = 0.5, bribeInfluenceChance = 0.2, ownedBribeDiscount = 0.3;

  /// Speeding: this much over the limit in front of the police; at level 0 a fine of
  /// [speedFineBase] plus [speedFinePerKmh] per km/h over, at most every [speedFineEvery] s.
  static const double speedTolerance = 8, speedFineBase = 40, speedFinePerKmh = 3, speedFineEvery = 20;

  /// A walker killed by the player costs influence in its district and money to the family.
  static const double walkerKillInfluence = 6, compensation = 60;

  /// Below this influence the district hates the player: prices up by [hatedMarkup], deeds
  /// weigh [hatedHeat] times more, and the influence does not come back on its own.
  static const double influenceHated = 10, hatedMarkup = 0.25, hatedHeat = 1.5;

  /// "Make amends" (dispatch): a job for a district that hates the player; done, the district
  /// comes back to [influenceRest].
  static const double amendsReward = 220;

  /// A police siren is heard this far.
  static const double sirenHearing = 160;

  /// The megaphone, at most every [megaphoneEvery] s, when the police is this close.
  static const double megaphoneEvery = 9, megaphoneReach = 35;

  /// The workshop: new number plates drop the wanted level at once.
  static const double priceNewPlates = 90;

  // ---------------------------------------------------------------- two players on one device (plan Z6a)

  /// Players on one device: the first and one who joins with a controller.
  static const int maxPlayers = 2;

  /// Players in one network game (plan Z6b; the relay's limit too) and how many
  /// ticks of input travel in one packet.
  static const int maxNetPlayers = 8;
  static const int netTicksPerPacket = 3;

  /// Input delay over the network: ticks added for an uneven line, and the most
  /// it may ever be (half a second).
  static const int netJitterTicks = 3;
  static const int netDelayMax = 30;

  // ---------------------------------------------------------------- "Na špiona" (plan Z6c)

  /// Districts with enough sidewalks to hide on, by their map ids; the first is the default.
  static const List<String> spyDistricts = [
    'hanspaulka',
    'dejvice',
    'bubenec',
    'old_bubenec',
    'orechovka',
    'baba',
    'podbaba',
    'lysolaje',
    'podhori',
    'sarka',
  ];

  /// A round and the break after it, seconds.
  static const double spyRound = 300, spyBreak = 12;

  /// The rules stay on the screen this long at the start.
  static const double spyRulesShown = 12;

  /// The area's radius and the walkers in it, plus so much for every player.
  static const double spyRadius = 50, spyRadiusPerPlayer = 8;
  static const int spyCrowd = 60, spyCrowdPerPlayer = 8;

  /// Seconds two walkers in each other's way stand before they squeeze past.
  static const double spyJam = 1;

  /// Places looked at for the area, and spots for a player coming in.
  static const int spyAreaTries = 12, spySpotTries = 24;

  /// Points for a player taken down from behind and in any other way, and lost for a walker,
  /// after which everybody sees the player for [spyReveal] s.
  static const int spySilent = 2, spyLoud = 1, spyWrong = 1;
  static const double spyReveal = 10;

  /// Metres beyond the edge still fine, and seconds out there before everybody sees the player.
  static const double spyEdge = 5, spyOutside = 4;

  /// A hit counts for whoever dealt it this long.
  static const double spyHitCounts = 10;

  /// Rounds in the pistol for one life; health coming back while blended in, per second.
  static const int spyRounds = 6;
  static const double spyHeal = 4;

  /// Blending in: a sidewalk this near; the stick pushed this far takes over again.
  static const double spyBlendReach = 15, spyBlendStick = 0.3;

  /// Metres apart before the second player is pulled back, and seconds apart until then.
  static const double coopLeash = 60, coopLeashTime = 4;

  /// The shared camera: metres kept round both players, and how far it may widen.
  static const double coopFrameMargin = 12, coopZoomMax = 1.6;
}
