import 'dart:async';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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

  RajonGame({required this.map, Sim? sim, DebugStats? stats, TouchInput? touch, PadReader? pad})
    : sim = sim ?? Sim(collision: map.collision, spawn: _spawn(map), world: map.world),
      stats = stats ?? DebugStats(),
      touch = touch ?? TouchInput(),
      pad = pad ?? Pad.reader {
    tiles = TileCache(map);
    renderer = WorldRenderer(tiles);
    _rig = CameraRig(this.sim.players.first.pos);
    cameraPos.value = _rig.pos;
  }

  final MapAssets map;
  final Sim sim;
  final DebugStats stats;
  final TouchInput touch;

  /// The game controller (Prompts/07-PLAN-gamepad.md, G1) and its mapping.
  final PadReader pad;
  final PadControls padControls = PadControls();
  PadFrame _padFrame = PadFrame.none;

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
    final v = sim.vehicleById(sim.players.first.vehicleId);
    if (v != null) sim.combat.armor(v);
  }

  void debugRepair() {
    final v = sim.vehicleById(sim.players.first.vehicleId);
    if (v != null) sim.combat.repair(v);
  }

  void debugAddCrew() {
    if (sim.combat.crew.length < Balance.crewMax) sim.combat.addCrew(sim.combat.crew.length);
  }

  /// Buys at the place the player stands at: one fixed step with the order
  /// (the game is paused while a panel is open). Returns the outcome.
  SimEvent? buy(ShopOrder order) {
    sim.events.clear();
    sim.step([PlayerIntent(order: order)]);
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
    sim.events.clear();
    sim.step([PlayerIntent(arrest: choice)]);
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
    _arrestOpen = sim.law.arrest != null;
    hudTick.value++;
    return out;
  }

  /// Takes or drops a job at a dispatch (one fixed step, like [buy]).
  void jobCommand(JobCommand c) {
    sim.events.clear();
    sim.step([PlayerIntent(job: c)]);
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

  static Vec2 _spawn(MapAssets map) =>
      nearestFree(map.collision, map.world.places['spawn'] ?? Vec2.zero, Balance.personRadius + 0.1);

  @override
  Color backgroundColor() => Palette.night;

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keyboardFrom(keysPressed);
    padActive.value = false;
    if (event is KeyDownEvent) _keyPress(event.logicalKey);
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
      final site = sim.shops.siteAt(sim.players.first);
      if (site != null) onPadPlace?.call(site);
    }
  }

  bool get _driving {
    final p = sim.players.first;
    return p.vehicleId != null && p.atHelm;
  }

  late final StreetLabels _streets = StreetLabels(map.world.roads);
  int _streetTick = 0;

  /// Street names while driving a road vehicle, refreshed a few times a second.
  void _streetNames() {
    final p = sim.players.first;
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
    final player = sim.players.first;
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

  PadMode get _padMode {
    final p = sim.players.first;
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
    final atDoor = f.interact && !_padFrame.interact ? sim.shops.siteAt(sim.players.first) : null;
    _padFrame = f;
    // L2 locks onto the nearest foe while held, and lets go on release.
    if (f.lock && !_padLocked) {
      _lockActor = sim.combat.foeNear(sim.players.first.pos, Balance.padLockReach);
      _lockPoint = null;
    } else if (!f.lock && _padLocked) {
      _lockActor = null;
    }
    _padLocked = f.lock;
    if (f.pause) onPadPause?.call();
    if (f.map) onPadMap?.call();
    if (f.info) onPadInfo?.call();
    if (f.radio != 0) radio.step(f.radio);
    if (atDoor != null) onPadPlace?.call(atDoor);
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
    final atDoor = sim.shops.siteAt(sim.players.first) != null;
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
    if (_padLocked && foe != null && !_driving) look = look + (foe.pos - sim.players.first.pos) * 0.5;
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
    var intent = _intent();
    final fly = flyMode.value;
    // Hit stop: a few frames frozen after a blow lands; that time is not made up for.
    if (_hitStop > 0) {
      _hitStop--;
      _stepsRun = 0;
    } else {
      _stepsRun = _stepper.advance(dt);
    }
    for (var i = 0; i < _stepsRun; i++) {
      sim.dayNight = Settings.dayNight.value;
      sim.weatherOn = Settings.weather.value;
      sim.step([fly ? PlayerIntent.idle : intent]);
      if (_fireAt != null) {
        // A double tap fires once.
        _fireAt = null;
        intent = _intent();
      }
    }
    for (final e in sim.events) {
      if (e.kind == SimEventKind.punch || e.kind == SimEventKind.takedown) {
        _hitStop = Balance.hitStopFrames;
        _shake = Balance.shakeTime;
      }
    }
    if (_shake > 0) _shake = math.max(0, _shake - dt);
    renderer.aimMark = aimLock;
    _streetNames();
    renderer.jobTarget = sim.jobs.active?.target ?? sim.gang.target;
    _watch.stop();
    _out.play(_feel.frame(sim, sim.events, dt));
    radio.update(driving: _driving && !fly);
    if (sim.events.isNotEmpty) {
      final shown = sim.events.where((e) => !_silentEvents.contains(e.kind));
      if (shown.isNotEmpty) lastEvent.value = shown.last;
      sim.events.clear();
    }
    if (sim.law.arrest != null && !_arrestOpen) {
      _arrestOpen = true;
      onArrest?.call();
    }
    final p = sim.players.first;
    final car = sim.vehicleById(p.vehicleId);
    if (fly) {
      _flyCam =
          _flyCam + (intent.move.length > 0 ? intent.move : _keys.dir.clampedToUnit()) * (Balance.debugFlySpeed * dt);
      _rig.pos = _flyCam;
    } else {
      _rig.update(
        dt,
        p.pos,
        velocity: car != null && p.atHelm ? car.forward * car.speed : Vec2.zero,
        maxSpeed: car?.spec.maxSpeed ?? 0,
        aspect: _rigAspect,
        look: _look(dt),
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
