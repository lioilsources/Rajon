import 'dart:async';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:flutter/widgets.dart';

import '../core/net/lockstep.dart';
import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/fixed_step.dart';
import '../core/intent.dart';
import '../core/law/law.dart';
import '../core/map/collision_map.dart';
import '../core/map/world_data.dart';
import '../core/places/jobs.dart';
import '../core/places/shops.dart';
import '../core/sim.dart';
import '../core/vec2.dart';
import 'camera_rig.dart';
import 'feedback.dart';
import 'feedback_out.dart';
import 'radio.dart';
import 'gamepad/pad.dart';
import 'gamepad/pad_controls.dart';
import 'gamepad/pad_reader.dart';
import 'debug_stats.dart';
import 'input_scheme.dart';
import 'keyboard_input.dart';
import 'map_assets.dart';
import 'measure.dart';
import 'palette.dart';
import 'street_labels.dart';
import 'tile_cache.dart';
import 'touch_input.dart';
import 'world_renderer.dart';

/// Flame shell around the pure [Sim]: turns input into intents, runs fixed
/// steps and draws. It reads the simulation and never changes it directly.
/// Events that bring no message to the screen.
const Set<SimEventKind> _silentEvents = {
  SimEventKind.shout,
  SimEventKind.tramBell,
  SimEventKind.thunder,
  SimEventKind.horn,
  SimEventKind.punch,
  SimEventKind.swing,
  SimEventKind.roll,
  SimEventKind.reload,
  SimEventKind.reloaded,
};

class RajonGame extends FlameGame with KeyboardEvents {
  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(_out.load());
  }

  /// A panel closed: buttons still held from it do nothing until released.
  @override
  void resumeEngine() {
    padResumed();
    super.resumeEngine();
    Pad.gameOwns.value = true;
  }

  @override
  void onMount() {
    super.onMount();
    Pad.gameOwns.value = true;
  }

  @override
  void pauseEngine() {
    Pad.gameOwns.value = false;
    _out.stop();
    radio.stop();
    super.pauseEngine();
  }

  /// Opens a panel over the game: it stops, except over the network, where the others
  /// play on and only this player stands still.
  void openPanel() {
    if (net == null) return pauseEngine();
    _panelOpen = true;
    Pad.gameOwns.value = false;
  }

  void closePanel() {
    if (net == null) return resumeEngine();
    _panelOpen = false;
    padResumed();
    Pad.gameOwns.value = true;
  }

  bool _panelOpen = false;

  RajonGame({
    required this.map,
    this.net,
    Sim? sim,
    DebugStats? stats,
    TouchInput? touch,
    PadReader? pad,
    PadReader? pad2,
  }) : sim = sim ?? newSim(map),
       stats = stats ?? DebugStats(),
       touch = touch ?? TouchInput(),
       pad = pad ?? Pad.reader,
       pad2 = pad2 ?? Pad.second {
    tiles = TileCache(map);
    renderer = WorldRenderer(tiles);
    _rig = CameraRig(self.pos);
    cameraPos.value = _rig.pos;
  }

  final MapAssets map;
  final Sim sim;

  /// The game over the network (plan Z6b), or null when it runs on this device alone.
  final Lockstep? net;

  /// This device's own player and their index in [Sim.players].
  int get myIndex => net?.myIndex ?? 0;
  PlayerState get self => sim.players[myIndex];

  /// Names of the players over the network, by index in [Sim.players].
  List<String> netNames = const [];

  /// How long the others' input has been missing, in seconds (the game stands still).
  final ValueNotifier<double> netWait = ValueNotifier(0);

  /// Purchases, jobs and answers for the next tick over the network.
  ShopOrder? _netOrder;
  JobCommand? _netJob;
  ArrestChoice? _netArrest;

  /// An answer to the police has been given and not played yet (over the network).
  bool arrestAnswered = false;
  Completer<SimEvent?>? _netBuy;
  final DebugStats stats;
  final TouchInput touch;

  /// The game controller (Prompts/07-PLAN-gamepad.md, G1) and its mapping.
  final PadReader pad;
  final PadControls padControls = PadControls();
  PadFrame _padFrame = PadFrame.none;

  /// The second player's controller and mapping (plan Z6a).
  final PadReader pad2;
  final PadControls padControls2 = PadControls();
  PadFrame _pad2Frame = PadFrame.none;

  /// Two players on this device (plan Z6a).
  bool get coop => net == null && sim.players.length > 1;

  /// A second player joins with the second controller; with only one controller, it moves from
  /// the first player (who keeps touch, keyboard and mouse). False when there is none.
  bool joinSecond() {
    if (net != null) return false;
    if (coop) return true;
    if (!pad2.connected && pad.connected) {
      final (id, name) = (pad.id!, pad.name);
      pad.release();
      pad2.take(id, name);
    }
    if (!pad2.connected) return false;
    sim.join();
    Telemetry.feature('coop');
    padControls2.block(pad2.buttons);
    return true;
  }

  /// The second player leaves; their controller goes back to the first player if they have none.
  void leaveSecond() {
    if (!coop) return;
    sim.leave();
    _pad2Frame = PadFrame.none;
    if (!pad.connected && pad2.connected) {
      final (id, name) = (pad2.id!, pad2.name);
      pad2.release();
      pad.take(id, name);
      padResumed();
    }
  }

  /// Controller presses for the screen: pause, the big map, place names, and A at a place's door.
  VoidCallback? onPadPause, onPadMap, onPadInfo;
  ValueChanged<Site>? onPadPlace;

  /// The police has caught the player (plan Z3): the screen opens the arrest panel.
  VoidCallback? onArrest;
  bool _arrestOpen = false;

  /// The controller was used last (true) or touch / keyboard (false): touch controls and button
  /// letters follow it.
  final ValueNotifier<bool> padActive = ValueNotifier(false);

  /// A line for the message bar from the screen (controller connected, …); null hides it.
  final ValueNotifier<String?> note = ValueNotifier(null);
  late final TileCache tiles;
  late final WorldRenderer renderer;

  /// Where the camera looks, for the minimap and the big map.
  final ValueNotifier<Vec2> cameraPos = ValueNotifier(Vec2.zero);

  /// Debug fly-through: the camera moves freely at [Balance.debugFlySpeed] and the player stands.
  final ValueNotifier<bool> flyMode = ValueNotifier(false);

  /// Events from the simulation for the HUD to show; replaced on each new one.
  final ValueNotifier<SimEvent?> lastEvent = ValueNotifier(null);

  /// Bumped every frame so the HUD can refresh its numbers.
  final ValueNotifier<int> hudTick = ValueNotifier(0);

  final FeedbackWatcher _feel = FeedbackWatcher();
  final FeedbackOut _out = FeedbackOut();

  /// Sounds out (the screen sets the voice language, plays the shop bell, shows quips).
  FeedbackOut get sound => _out;

  /// The car radio (sound plan Z3).
  final CarRadio radio = CarRadio();

  late CameraRig _rig;
  Vec2 _flyCam = Vec2.zero;
  Vec2 _keyLook = Vec2.zero;
  final FixedStepper _stepper = FixedStepper();
  final Stopwatch _watch = Stopwatch();
  KeyboardState _keys = KeyboardState.none;
  int _stepsRun = 0;
  double _drawMicros = 0;

  /// A blow that hit (plan Z2a): frames the game stands still, and seconds the camera shakes.
  int _hitStop = 0;
  double _shake = 0;

  /// L2 held on a controller locks onto the nearest foe (plan Z2a).
  bool _padLocked = false;

  /// Aim lock (plan §7): on a hostile while it lives, or on a point.
  Actor? _lockActor;
  Vec2? _lockPoint;
  Vec2? _fireAt;

  /// Where the aim is locked, if anywhere.
  Vec2? get aimLock => _lockActor?.pos ?? _lockPoint;

  /// Debug fly-through: puts the camera somewhere (turns fly mode on).
  void debugLookAt(Vec2 p) {
    flyMode.value = true;
    _flyCam = p;
  }

  /// Debug stand-ins for the workshop and the bar (M5): plate, repair, hire.
  void debugArmor() {
    final v = sim.vehicleById(self.vehicleId);
    if (v != null) sim.combat.armor(v);
  }

  void debugRepair() {
    final v = sim.vehicleById(self.vehicleId);
    if (v != null) sim.combat.repair(v);
  }

  void debugAddCrew() {
    if (sim.combat.crew.length < Balance.crewMax) sim.combat.addCrew(sim.combat.crew.length);
  }

  /// Buys at the place the player stands at: one fixed step with the order
  /// (the game is paused while a panel is open). Returns the outcome.
  /// Over the network the order goes with the next tick and the outcome comes later.
  Future<SimEvent?> buy(ShopOrder order) {
    if (net == null) return SynchronousFuture(_buyNow(order));
    _netBuy?.complete(null);
    _netOrder = order;
    return (_netBuy = Completer()).future;
  }

  /// One fixed step in which only [by] (by default this device's player) does something.
  void _stepOne(PlayerIntent it, {PlayerState? by}) =>
      sim.step([for (final p in sim.players) identical(p, by ?? self) ? it : PlayerIntent.idle]);

  /// The police wait for an answer given on this device: over the network only its own player's,
  /// else also the second player's.
  Arrest? get arrestHere {
    final a = sim.law.arrest;
    return a != null && (net == null || identical(a.player, self)) ? a : null;
  }

  SimEvent? _buyNow(ShopOrder order) {
    sim.events.clear();
    _stepOne(PlayerIntent(order: order));
    SimEvent? out;
    for (final e in sim.events) {
      if (e.kind == SimEventKind.paid || e.kind == SimEventKind.refused) out = e;
    }
    _out.play(_feel.frame(sim, sim.events, 0));
    sim.events.clear();
    hudTick.value++;
    return out;
  }

  /// Answers the police (one fixed step, like [buy]); returns what came of it.
  SimEvent? answerArrest(ArrestChoice choice) {
    if (net != null) {
      _netArrest = choice;
      arrestAnswered = true;
      return null;
    }
    sim.events.clear();
    _stepOne(PlayerIntent(arrest: choice), by: sim.law.arrest?.player);
    SimEvent? out;
    for (final e in sim.events) {
      if (const {
        SimEventKind.surrendered,
        SimEventKind.bribed,
        SimEventKind.bribeFailed,
        SimEventKind.fled,
      }.contains(e.kind)) {
        out = e;
      }
    }
    _out.play(_feel.frame(sim, sim.events, 0));
    if (out != null) lastEvent.value = out;
    sim.events.clear();
    _arrestOpen = arrestHere != null;
    hudTick.value++;
    return out;
  }

  /// Takes or drops a job at a dispatch (one fixed step, like [buy]).
  void jobCommand(JobCommand c) {
    if (net != null) {
      _netJob = c;
      return;
    }
    sim.events.clear();
    _stepOne(PlayerIntent(job: c));
    _out.play(_feel.frame(sim, sim.events, 0));
    if (sim.events.isNotEmpty) lastEvent.value = sim.events.last;
    sim.events.clear();
    hudTick.value++;
  }

  /// Current view width in metres (grows with vehicle speed).
  double get viewWidth => _rig.width * _wide;

  /// Landscape (with a controller): the camera keeps its metres on the shorter side, so the
  /// view reaches further to the sides (Prompts/07-PLAN-gamepad.md K4).
  double get _wide => size.y > 0 && size.x > size.y ? size.x / size.y : 1;

  /// Screen height / width as the camera rig sees it (its width is the shorter side's).
  double get _rigAspect => size.x > 0 ? size.y / size.x * _wide : 2.0;

  /// A new game on [map].
  static Sim newSim(MapAssets map, {int seed = Balance.defaultWorldSeed}) =>
      Sim(seed: seed, collision: map.collision, spawn: _spawn(map), world: map.world);

  static Vec2 _spawn(MapAssets map) =>
      nearestFree(map.collision, map.world.places['spawn'] ?? Vec2.zero, Balance.personRadius + 0.1);

  @override
  Color backgroundColor() => Palette.night;

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keyboardFrom(keysPressed);
    padActive.value = false;
    if (event is KeyDownEvent) _keyPress(event.logicalKey);
    // Held keys repeat, so the zoom goes on.
    final zoom = event is KeyUpEvent ? 0 : zoomKey(event);
    if (zoom != 0) Settings.zoomBy(zoom);
    if (!kReleaseMode && event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyV) {
      if (!flyMode.value) _flyCam = _rig.pos;
      flyMode.value = !flyMode.value;
    }
    return KeyEventResult.handled;
  }

  /// One-shot keys: Esc or P pause, M or Tab the big map, I place names, F at a door the place,
  /// N the next radio station in a car.
  void _keyPress(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) onPadPause?.call();
    if (key == LogicalKeyboardKey.keyM || key == LogicalKeyboardKey.tab) onPadMap?.call();
    if (key == LogicalKeyboardKey.keyI) onPadInfo?.call();
    if (key == LogicalKeyboardKey.keyN && _driving) radio.step(1);
    if (key == LogicalKeyboardKey.keyF) {
      final site = sim.shops.siteAt(self);
      if (site != null) onPadPlace?.call(site);
    }
  }

  bool get _driving {
    final p = self;
    return p.vehicleId != null && p.atHelm;
  }

  late final StreetLabels _streets = StreetLabels(map.world.roads);
  int _streetTick = 0;

  /// Street names while driving a road vehicle, refreshed a few times a second.
  void _streetNames() {
    final p = self;
    final car = sim.vehicleById(p.vehicleId);
    if (car == null || !p.atHelm || car.spec.boat || car.spec.rail) {
      renderer
        ..streetLabels = const []
        ..fuelTarget = null;
      speedLimit = null;
      _streetTick = 0;
      return;
    }
    if (_streetTick++ % 10 == 0) {
      renderer
        ..streetLabels = _streets.near(car.pos, car.forward)
        ..fuelTarget = car.fuel < Balance.lowFuel ? _nearestPump(car.pos) : null;
      speedLimit = _streets.limitAt(car.pos);
    }
  }

  /// The speed limit of the street the player drives on, km/h (plan Z1).
  int? speedLimit;

  Vec2? _nearestPump(Vec2 at) {
    Vec2? best;
    for (final s in map.world.sites) {
      if (s.role != SiteRole.fuel) continue;
      if (best == null || (s.door - at).length < (best - at).length) best = s.door;
    }
    return best;
  }

  /// Screen pixels to world metres at ground level.
  Vec2 _toWorld(Vec2 px) {
    final v = WorldRenderer.projection(Size(size.x, size.y), _rig.pos.x, _rig.pos.y, viewWidth);
    final (x, y) = v.groundAt(px.x, px.y);
    return Vec2(x, y);
  }

  /// Taps lock the aim or clear it; a double tap fires there once.
  void _readTaps() {
    final player = self;
    if (_lockActor != null && (_lockActor!.dead || !sim.combat.actors.contains(_lockActor))) _lockActor = null;
    if (_lockPoint != null && (_lockPoint! - player.pos).length > Balance.aimReach * 1.6) _lockPoint = null;
    if (size.x <= 0) {
      touch.taps.clear();
      return;
    }
    for (final (px, double) in touch.taps) {
      final at = _toWorld(px);
      if (double) {
        _fireAt = at;
        continue;
      }
      final lock = aimLock;
      if (lock != null && (lock - at).length < Balance.aimLockReach) {
        _lockActor = null;
        _lockPoint = null;
        continue;
      }
      _lockActor = sim.combat.hostileNear(at);
      _lockPoint = _lockActor == null ? at : null;
    }
    touch.taps.clear();
  }

  /// Ignores controller buttons held now until released (call when a panel closes).
  void padResumed() => padControls.block(pad.buttons);

  PadMode get _padMode => _padModeOf(self);

  PadMode _padModeOf(PlayerState p) {
    final v = sim.vehicleById(p.vehicleId);
    if (v == null) return PadMode.foot;
    if (!p.atHelm) return v.spec.boat ? PadMode.deck : PadMode.foot;
    return v.spec.boat ? PadMode.boat : PadMode.car;
  }

  /// Reads the controller once a frame; its screen presses go to the callbacks.
  void _readPad() {
    if (!pad.connected) {
      _padFrame = PadFrame.none;
      return;
    }
    padControls.invertAim = Settings.padInvertAim.value;
    final f = padControls.read(pad.axes, pad.buttons, _padMode);
    if (f.active && !padActive.value) padActive.value = true;
    final atDoor = f.interact && !_padFrame.interact ? sim.shops.siteAt(self) : null;
    _padFrame = f;
    // L2 locks onto the nearest foe while held, and lets go on release.
    if (f.lock && !_padLocked) {
      _lockActor = sim.combat.foeNear(self.pos, Balance.padLockReach);
      _lockPoint = null;
    } else if (!f.lock && _padLocked) {
      _lockActor = null;
    }
    _padLocked = f.lock;
    if (f.pause) onPadPause?.call();
    if (f.map) onPadMap?.call();
    if (f.info) onPadInfo?.call();
    if (f.radio != 0) radio.step(f.radio);
    if (f.zoom) Settings.nextZoomStep();
    if (atDoor != null) onPadPlace?.call(atDoor);
  }

  /// Reads the second controller: Start joins a second player; in the game it plays them.
  void _readPad2() {
    if (!pad2.connected) {
      _pad2Frame = PadFrame.none;
      if (coop) leaveSecond();
      return;
    }
    padControls2.invertAim = Settings.padInvertAim.value;
    final f = padControls2.read(pad2.axes, pad2.buttons, coop ? _padModeOf(sim.players[1]) : PadMode.foot);
    _pad2Frame = coop ? f : PadFrame.none;
    if (f.pause) coop || net != null ? onPadPause?.call() : joinSecond();
  }

  /// The second player's intent, from their controller only. Places' panels stay the first's.
  PlayerIntent _intent2() {
    final g = _pad2Frame;
    final atDoor = sim.shops.siteAt(sim.players[1]) != null;
    return PlayerIntent(
      move: g.move,
      throttle: g.throttle,
      steer: g.steer,
      handbrake: g.handbrake,
      aimDir: g.aim,
      fire: g.fire,
      jump: g.jump,
      reload: g.reload,
      sprint: g.sprint,
      vehicle: g.vehicle,
      deck: g.deck,
      interact: g.interact && !atDoor,
      nextWeapon: g.nextWeapon,
      prevWeapon: g.prevWeapon,
      mine: g.mine,
      dropCrew: g.dropCrew,
      horn: g.horn,
    );
  }

  /// What goes out over the network: the controls (none while a panel is open) and
  /// whatever was decided in a panel.
  PlayerIntent _netIntent() {
    final it = _panelOpen ? PlayerIntent.idle : _intent();
    final out = _netOrder == null && _netJob == null && _netArrest == null
        ? it
        : PlayerIntent(order: _netOrder, job: _netJob, arrest: _netArrest);
    _netOrder = null;
    _netJob = null;
    _netArrest = null;
    return out;
  }

  /// Runs up to [steps] ticks with the others; stops where somebody's input is missing.
  int _stepNet(Lockstep net, int steps, double dt) {
    var ran = 0;
    while (ran < steps && net.waitingFor.isEmpty) {
      net.step(_netIntent());
      _fireAt = null;
      ran++;
    }
    netWait.value = steps > 0 && ran == 0 ? netWait.value + dt : (ran > 0 ? 0 : netWait.value);
    for (final e in sim.events.of(myIndex)) {
      if (e.kind != SimEventKind.paid && e.kind != SimEventKind.refused) continue;
      _netBuy?.complete(e);
      _netBuy = null;
    }
    return ran;
  }

  PlayerIntent _intent() {
    final k = _keys.intent(driving: _driving);
    final g = _padFrame;
    final keyMove = k.move.length > 0 || k.throttle != null;
    final lookingByTouch = touch.look.length > Balance.lookDragThreshold;
    var move = keyMove ? k.move : (lookingByTouch ? Vec2.zero : touch.move);
    if (g.move.length > move.length) move = g.move;
    final mouse = touch.mouse;
    final aimPoint = mouse != null && size.x > 0 ? _toWorld(mouse) : aimLock;
    final stickFire = touch.aim.length > Balance.aimStickFire;
    final aimDir = touch.aim.length > 0 ? touch.aim : g.aim;
    // Keyboard keys win at the controls; else the controller's triggers, else the touch stick.
    final padDrives = k.throttle == null && g.throttle != null && touch.move.length == 0;
    // A at a place's door opens the panel instead of acting in the world.
    final atDoor = sim.shops.siteAt(self) != null;
    final padInteract = g.interact && !atDoor;
    // The wheel: one notch is one press, held for this frame only.
    final wheel = touch.wheel;
    touch.wheel = 0;
    final slot = touch.weaponSlot ?? k.weaponSlot;
    touch.weaponSlot = null;
    final reload = touch.reload;
    touch.reload = false;
    return PlayerIntent(
      move: move,
      throttle: padDrives ? g.throttle : k.throttle,
      steer: padDrives ? g.steer : k.steer,
      handbrake: (_driving && k.jump) || touch.handbrake || g.handbrake,
      aimDir: aimDir,
      aimPoint: aimDir != null ? null : aimPoint,
      fire: touch.fire || touch.mouseDown || stickFire || g.fire,
      fireAt: _fireAt,
      jump: (k.jump && !_driving) || touch.jump || g.jump,
      // R is the deck on a boat and a reload on foot (plan Z5).
      reload: (k.deck && !_driving) || reload || g.reload,
      sprint: k.sprint || g.sprint || (!keyMove && touch.move.length >= Balance.sprintDeflection),
      vehicle: k.vehicle || touch.vehicle || g.vehicle,
      deck: k.deck || touch.deck || g.deck,
      interact: (k.interact && !atDoor) || touch.interact || padInteract,
      nextWeapon: k.nextWeapon || touch.nextWeapon || g.nextWeapon || wheel > 0,
      prevWeapon: k.prevWeapon || g.prevWeapon || wheel < 0,
      weaponSlot: slot,
      mine: k.mine || touch.mine || g.mine,
      dropCrew: k.dropCrew || touch.dropCrew || g.dropCrew,
      horn: k.horn || touch.horn || g.horn,
    );
  }

  /// Look-around offset in metres, from a touch drag or Shift + keys.
  Vec2 _look(double dt) {
    final max = _rig.maxLook(_rigAspect);
    if (_keys.shift && (_keys.dir.x != 0 || _keys.dir.y != 0)) {
      _keyLook = _keyLook + _keys.dir.clampedToUnit() * (max * 1.5 * dt);
    } else {
      _keyLook = _keyLook * math.exp(-6 * dt);
    }
    final pxToM = size.x > 0 ? viewWidth / size.x : 0.0;
    // Dragging the world moves the camera the other way, like a map.
    var look = _keyLook + (touch.look.length > Balance.lookDragThreshold ? touch.look * -pxToM : Vec2.zero);
    look = look + _padFrame.look * max;
    // Locked on with L2: the camera keeps the player and the foe in view.
    final foe = _lockActor;
    if (_padLocked && foe != null && !_driving) look = look + (foe.pos - self.pos) * 0.5;
    if (look.length > max) look = look * (max / look.length);
    if (_keyLook.length > max) _keyLook = _keyLook * (max / _keyLook.length);
    return look;
  }

  @override
  void update(double dt) {
    super.update(dt);
    // Flame calls update(0) from its layout on a resize (a rotation to landscape): notifying the
    // HUD there would mark widgets dirty during build, and a zero step changes nothing anyway.
    if (dt == 0) return;
    _watch
      ..reset()
      ..start();
    _readTaps();
    _readPad();
    _readPad2();
    var intent = net == null ? _intent() : PlayerIntent.idle;
    final fly = flyMode.value;
    // Hit stop: a few frames frozen after a blow lands; that time is not made up for.
    if (_hitStop > 0) {
      _hitStop--;
      _stepsRun = 0;
    } else {
      _stepsRun = _stepper.advance(dt);
    }
    if (net case final net?) _stepsRun = _stepNet(net, _stepsRun, dt);
    for (var i = 0; i < _stepsRun && net == null; i++) {
      sim.dayNight = Settings.dayNight.value;
      sim.weatherOn = Settings.weather.value;
      sim.step([fly ? PlayerIntent.idle : intent, if (coop) fly ? PlayerIntent.idle : _intent2()]);
      if (_fireAt != null) {
        // A double tap fires once.
        _fireAt = null;
        intent = _intent();
      }
    }
    // Over the network only what this player did or everyone can see.
    final events = net == null ? sim.events : sim.events.of(myIndex);
    for (final e in events) {
      if (e.kind == SimEventKind.punch || e.kind == SimEventKind.takedown) {
        // Standing still for a blow would hold up the others.
        if (net == null) _hitStop = Balance.hitStopFrames;
        _shake = Balance.shakeTime;
      }
    }
    if (_shake > 0) _shake = math.max(0, _shake - dt);
    renderer
      ..aimMark = aimLock
      ..me = myIndex;
    _streetNames();
    renderer.jobTarget = sim.jobs.active?.target ?? sim.gang.target;
    _watch.stop();
    _out.play(_feel.frame(sim, events, dt, me: myIndex));
    radio.update(driving: _driving && !fly);
    if (events.isNotEmpty) {
      Measure.onEvents(events);
      final shown = events.where(
        (e) =>
            !_silentEvents.contains(e.kind) &&
            // Over the network the leaver is told by name (netPlayerLeft).
            !(net != null && e.kind == SimEventKind.playerLeft),
      );
      if (shown.isNotEmpty) lastEvent.value = shown.last;
    }
    sim.events.clear();
    if (arrestHere == null) _arrestOpen = false;
    if (arrestHere != null && !_arrestOpen) {
      _arrestOpen = true;
      arrestAnswered = false;
      onArrest?.call();
    }
    final p = self;
    final car = sim.vehicleById(p.vehicleId);
    if (fly) {
      _flyCam =
          _flyCam + (intent.move.length > 0 ? intent.move : _keys.dir.clampedToUnit()) * (Balance.debugFlySpeed * dt);
      _rig.pos = _flyCam;
    } else if (coop) {
      // Both players in view (plan Z6a): the camera looks between them and widens to fit.
      final q = sim.players[1].pos;
      final shared = car != null && sim.players[1].vehicleId == car.id;
      _rig.update(
        dt,
        (p.pos + q) * 0.5,
        velocity: shared ? car.forward * car.speed : Vec2.zero,
        maxSpeed: shared ? car.spec.maxSpeed : 0,
        aspect: _rigAspect,
        look: _look(dt),
        zoom: Settings.zoom.value,
        frame: Vec2((p.pos.x - q.x).abs(), (p.pos.y - q.y).abs()),
      );
    } else {
      _rig.update(
        dt,
        p.pos,
        velocity: car != null && p.atHelm ? car.forward * car.speed : Vec2.zero,
        maxSpeed: car?.spec.maxSpeed ?? 0,
        aspect: _rigAspect,
        look: _look(dt),
        zoom: Settings.zoom.value,
      );
    }
    cameraPos.value = _rig.pos;
    hudTick.value++;
    // Published here, not from render: listeners may rebuild widgets, which is
    // not allowed during paint. The draw time is the previous frame's.
    stats.tiles = tiles.tiles.length;
    stats.buildings = renderer.drawnBuildings;
    stats.vehicles = renderer.drawnVehicles;
    stats.frame(dt, _watch.elapsedMicroseconds.toDouble(), _drawMicros, _stepsRun);
  }

  @override
  void render(Canvas canvas) {
    _watch
      ..reset()
      ..start();
    renderer.heightFactor = Settings.buildingHeight.value;
    // The camera shakes a little after a blow (drawing only).
    final k = _shake / Balance.shakeTime * Balance.shakeReach;
    final sx = k * math.sin(sim.time * 97), sy = k * math.cos(sim.time * 83);
    if (size.x > 0) {
      renderer.render(canvas, Size(size.x, size.y), sim, _rig.pos.x + sx, _rig.pos.y + sy, viewWidth: viewWidth);
    }
    super.render(canvas);
    _watch.stop();
    _drawMicros = _watch.elapsedMicroseconds.toDouble();
  }

  @override
  void onRemove() {
    Pad.gameOwns.value = false;
    tiles.dispose();
    _out.dispose();
    radio.dispose();
    super.onRemove();
  }
}
