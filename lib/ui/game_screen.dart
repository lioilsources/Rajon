import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';

import '../core/balance.dart';
import '../core/look/wardrobe.dart';
import '../core/sim.dart';
import '../core/map/world_data.dart';
import '../core/vec2.dart';
import '../core/law/law.dart';
import '../game/debug_stats.dart';
import '../game/desktop_window.dart';
import '../game/feedback.dart';
import '../game/gamepad/pad.dart';
import '../game/input_scheme.dart';
import '../game/map_assets.dart';
import '../game/measure.dart';
import '../game/net/net_session.dart';
import '../game/palette.dart';
import '../game/radio.dart';
import '../game/rajon_game.dart';
import '../game/save_store.dart';
import '../game/touch_input.dart';
import '../l10n/app_localizations.dart';
import 'arrest_panel.dart';
import 'hud.dart';
import 'map_marks.dart';
import 'map_view.dart';
import 'net_screen.dart';
import 'place_panel.dart';
import 'site_names.dart';
import 'stick.dart';

/// Map data is loaded once per app run and shared by later games.
Future<MapAssets>? _mapLoad;

/// The running game, for integration tests that drive it.
@visibleForTesting
final ValueNotifier<RajonGame?> debugCurrentGame = ValueNotifier(null);

/// Store screenshots and videos (docs Prompts/02, 03): no debug panel in a debug build.
const bool _storeShots = bool.fromEnvironment('STORE_SHOTS');

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.fresh = false, this.wardrobe, this.net});

  /// A game over the network that has just been started (plan Z6b); this screen ends it.
  final NetSession? net;

  /// Start a new game instead of the saved one.
  final bool fresh;

  /// The looks chosen for the new game (plan Z4).
  final Wardrobe? wardrobe;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Future<(MapAssets, Sim?)> _map = _load();

  Future<(MapAssets, Sim?)> _load() async {
    final map = await (_mapLoad ??= MapAssets.load());
    // A network game is always new and leaves the saved one alone.
    if (widget.net != null) return (map, null);
    if (widget.fresh) {
      await SaveStore.clear();
      return (map, null);
    }
    return (map, await SaveStore.load(map.world, map.collision));
  }

  @override
  void initState() {
    super.initState();
    // A network game replaces the room's screen, so the title screen does not see it start.
    if (widget.net != null) TitleMusic.stop();
  }

  @override
  void dispose() {
    if (widget.net case final net?) {
      net.dispose();
      TitleMusic.start();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.night,
      body: FutureBuilder<(MapAssets, Sim?)>(
        future: _map,
        builder: (context, snap) {
          if (snap.hasError) {
            _mapLoad = null;
            return Center(
              child: Text('${snap.error}', style: const TextStyle(color: Palette.muted)),
            );
          }
          if (!snap.hasData) {
            return Center(
              key: const Key('loading'),
              child: Text(AppLocalizations.of(context).loadingMap, style: const TextStyle(color: Palette.muted)),
            );
          }
          final (map, saved) = snap.data!;
          return _GameView(map: map, saved: saved, wardrobe: widget.wardrobe, net: widget.net);
        },
      ),
    );
  }
}

class _GameView extends StatefulWidget {
  const _GameView({required this.map, this.saved, this.wardrobe, this.net});

  final NetSession? net;

  final Wardrobe? wardrobe;

  final MapAssets map;

  /// The saved game to go on with, if any.
  final Sim? saved;

  @override
  State<_GameView> createState() => _GameViewState();
}

class _GameViewState extends State<_GameView> {
  /// The district the player stands in and their influence there (M9a).
  String? _districtLine(AppLocalizations l) {
    final sim = _game.sim;
    if (sim.spy != null) return null;
    final i = sim.influence.at(_game.self.pos);
    if (i < 0) return null;
    final v = sim.influence.values[i];
    final name = districtName(l, sim.influence.map.districts[i].id);
    return l.districtInfluence(name, '${v.round()}') + (sim.influence.owned(i) ? ' · ${l.districtOwned}' : '');
  }

  final DebugStats _stats = DebugStats();
  final TouchInput _touch = TouchInput();
  late final RajonGame _game = _makeGame();

  RajonGame _makeGame() {
    final net = widget.net;
    if (net == null) return RajonGame(map: widget.map, sim: widget.saved, stats: _stats, touch: _touch);
    final sim = RajonGame.newSim(widget.map, seed: net.start!.seed);
    return RajonGame(map: widget.map, sim: sim, net: net.begin(sim), stats: _stats, touch: _touch)
      ..netNames = [for (final p in net.players) p.name];
  }

  /// Somebody left the network game, the line broke, or a world drifted away from ours.
  void _onNet() {
    final net = widget.net!;
    final l = AppLocalizations.of(context);
    if (net.drifted.isNotEmpty) _game.note.value = l.netDrifted;
    if (net.phase != NetPhase.closed || net.error == null || _netOver) return;
    _netOver = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          key: const Key('netOver'),
          title: Text(l.netOverTitle),
          content: Text(netErrorText(l, net.error!)),
          actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l.netLeave))],
        ),
      ).then((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      }),
    );
  }

  bool _netOver = false;
  Timer? _autosave;
  AppLifecycleListener? _life;

  @override
  void initState() {
    super.initState();
    if (widget.wardrobe case final w?) _game.sim.wardrobe.copyFrom(w);
    debugCurrentGame.value = _game;
    Measure.gameStart(
      widget.net != null ? 'network' : (widget.saved == null ? 'new' : 'saved'),
      _game.sim.players.length,
    );
    if (widget.net != null) Telemetry.feature('network');
    if (_game.pad.connected) Telemetry.feature('gamepad');
    if (widget.net case final net?) {
      net
        ..addListener(_onNet)
        ..onLeft = (index, name) {
          _game.netNames = [..._game.netNames]..removeAt(index);
          _game.note.value = AppLocalizations.of(context).netPlayerLeft(name);
        };
    }
    // Saved every 30 s, when the app goes to the background and on leaving (plan §8.8).
    _autosave = Timer.periodic(const Duration(seconds: Balance.autosaveSeconds), (_) => _save());
    _life = AppLifecycleListener(onInactive: _save, onHide: _save, onPause: _save);
    _game
      ..onPadPause = _pause
      ..onPadMap = _openMap
      ..onPadInfo = (() => unawaited(Settings.setInfo(!Settings.info.value)))
      ..onPadPlace = _openPlace
      ..onArrest = (() => unawaited(_openArrest()));
    _game.radio.onTuned = (s) {
      final l = AppLocalizations.of(context);
      _game.note.value = switch (s) {
        1 => l.radioStation1,
        2 => l.radioStation2,
        3 => l.radioStation3,
        _ => l.radioOff,
      };
    };
    _padWasConnected = _game.pad.connected;
    _game.pad.addListener(_onPad);
  }

  bool _padWasConnected = false;
  Timer? _padGrace;

  /// Controller connected: a hint. Disconnected for longer than a Bluetooth drop: pause.
  void _onPad() {
    final now = _game.pad.connected;
    if (now == _padWasConnected) return;
    _padWasConnected = now;
    final l = AppLocalizations.of(context);
    if (now) {
      _padGrace?.cancel();
      _game.note
        ..value = null
        ..value = l.padConnected;
      return;
    }
    _game.padControls.reset();
    _game.padActive.value = false;
    _padGrace?.cancel();
    _padGrace = Timer(Duration(milliseconds: (Balance.padDropGrace * 1000).round()), () {
      if (!mounted || _game.pad.connected) return;
      _game.note
        ..value = null
        ..value = l.padDisconnected;
      if (!_game.paused) unawaited(_pause());
    });
  }

  void _save() {
    if (widget.net == null) unawaited(SaveStore.save(_game.sim));
  }

  @override
  void dispose() {
    if (widget.net case final net?) {
      Measure.netEnd(net.error != null ? 'lost' : (net.drifted.isNotEmpty ? 'drifted' : 'left'));
    }
    widget.net?.removeListener(_onNet);
    _save();
    _autosave?.cancel();
    _life?.dispose();
    _padGrace?.cancel();
    _game.pad.removeListener(_onPad);
    if (debugCurrentGame.value == _game) debugCurrentGame.value = null;
    _stats.dispose();
    super.dispose();
  }

  Future<void> _openMap() async {
    _game.openPanel();
    _save();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/map'),
        builder: (_) => MapScreen(
          map: widget.map,
          player: MapMarks.self(_game.sim, _game.myIndex).pos,
          heading: MapMarks.self(_game.sim, _game.myIndex).heading,
          marks: MapMarks.of(
            _game.sim,
            MapMarks.self(_game.sim, _game.myIndex).pos,
            Balance.minimapSpanMax,
            me: _game.myIndex,
          ),
          influence: _game.sim.spy == null ? List.of(_game.sim.influence.values) : const [],
          gangSeat: _game.sim.spy == null ? _game.sim.gang.hq : null,
          area: MapMarks.area(_game.sim),
        ),
      ),
    );
    if (mounted) _game.closePanel();
  }

  Future<void> _openPlace(Site site) async {
    _game.openPanel();
    // The bell above the door.
    _game.sound.cue(Cue.shopBell, 0.8);
    _save();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.surface,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      builder: (_) => PlacePanel(game: _game, site: site),
    );
    if (mounted) _game.closePanel();
  }

  /// Caught (plan Z3): the game stops until the player answers the police.
  Future<void> _openArrest() async {
    _game.openPanel();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.surface,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      builder: (_) => ArrestPanel(game: _game),
    );
    // Closed some other way (a system back): the player runs.
    // Over the network an answer from the panel is still on its way.
    if (_game.arrestHere != null && !_game.arrestAnswered) _game.answerArrest(ArrestChoice.flee);
    if (mounted) _game.closePanel();
  }

  /// Pause (plan §7): the game stops; Info and leaving are here.
  Future<void> _pause() async {
    _game.openPanel();
    _save();
    final l = AppLocalizations.of(context);
    final leave = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Palette.surface,
      builder: (ctx) => SafeArea(
        // Scrolls on a short landscape screen.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            key: const Key('pausePanel'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.pauseTitle,
                style: const TextStyle(color: Palette.text, fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Text(
                key: const Key('pauseDate'),
                l.seasonDay('${_game.sim.calendar.dayOfSeason}', seasonName(l, _game.sim.season)) +
                    (_game.sim.weatherOn ? ' · ${skyName(l, _game.sim.weather.sky)}' : ''),
                style: const TextStyle(color: Palette.muted),
              ),
              if (_districtLine(l) case final line?)
                Text(
                  line,
                  key: const Key('pauseDistrict'),
                  style: const TextStyle(color: Palette.muted),
                ),
              ValueListenableBuilder<bool>(
                valueListenable: Settings.info,
                builder: (context, info, _) => SwitchListTile(
                  key: const Key('infoSwitch'),
                  title: Text(l.infoToggle, style: const TextStyle(color: Palette.text)),
                  subtitle: Text(l.infoHint, style: const TextStyle(color: Palette.muted)),
                  value: info,
                  onChanged: Settings.setInfo,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: Settings.sound,
                builder: (context, v, _) => SwitchListTile(
                  key: const Key('pauseSound'),
                  title: Text(l.soundToggle, style: const TextStyle(color: Palette.text)),
                  value: v,
                  onChanged: Settings.setSound,
                ),
              ),
              // Two players on this device (plan Z6a).
              if (_game.net != null)
                const SizedBox.shrink()
              else if (_game.coop)
                OutlinedButton.icon(
                  key: const Key('pauseLeave'),
                  icon: const Icon(Icons.person_remove),
                  onPressed: () {
                    _game.leaveSecond();
                    Navigator.of(ctx).pop(false);
                  },
                  label: Text(l.pauseLeave),
                )
              else
                Tooltip(
                  message: l.pauseJoinHint,
                  child: OutlinedButton.icon(
                    key: const Key('pauseJoin'),
                    icon: const Icon(Icons.sports_esports),
                    onPressed: () {
                      final ok = _game.joinSecond();
                      Navigator.of(ctx).pop(false);
                      if (!ok) _game.note.value = l.joinNoPad;
                    },
                    label: Text(l.pauseJoin),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('resume'),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l.resumeButton),
              ),
              TextButton(
                key: const Key('quit'),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(_game.net == null ? l.quitButton : l.netLeave),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (leave ?? false) {
      await Navigator.of(context).maybePop();
    } else {
      _game.closePanel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    _game.renderer.siteLabel = (s) => siteName(l, s);
    _game.renderer.posterText = l.posterWanted;
    _game.sound.lang = _game.radio.lang = l.localeName.startsWith('cs') ? 'cs' : 'en';
    // Landscape (with a controller): messages go up between the pause button and the minimap.
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    // A touch makes the touch controls the active device again.
    return Listener(
      onPointerDown: (_) => _game.padActive.value = false,
      child: Stack(
        fit: StackFit.expand,
        key: const Key('game'),
        children: [
          Positioned.fill(child: GameWidget(game: _game, autofocus: true)),
          // Look around: drag across the world; the camera springs back on release.
          Positioned.fill(child: _LookArea(touch: _touch)),
          // At a place's door: the way in.
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.sizeOf(context).height / 3 + 130,
            child: Center(
              child: PlaceButton(game: _game, onOpen: _openPlace),
            ),
          ),
          // The player's quips as subtitles, above the touch controls.
          Positioned(
            left: 24,
            right: 24,
            bottom: DesktopWindow.isDesktop ? 40 : MediaQuery.sizeOf(context).height / 3 + 190,
            child: Center(child: QuipSubtitle(game: _game)),
          ),
          // Messages under the top edge, below the minimap row.
          Positioned(
            left: wide ? 200 : 24,
            right: wide ? 170 : 24,
            top: MediaQuery.paddingOf(context).top + (wide ? 12 : 150),
            child: Center(child: MessageHud(game: _game)),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Clipped rather than overflowing on a short landscape screen (debug panel).
                  SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton.filledTonal(
                          key: const Key('pause'),
                          tooltip: l.pauseTitle,
                          onPressed: _pause,
                          icon: const Icon(Icons.pause),
                        ),
                        const SizedBox(height: 8),
                        PlayerHud(game: _game),
                        // Debug and profile builds only.
                        if (!kReleaseMode && !_storeShots) _DebugOverlay(stats: _stats, game: _game),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // The second player's panel (plan Z6a): beside the minimap when the screen lies on
                  // its side (clear of the touch controls), under it when it stands.
                  if (wide) ...[PlayerHud(game: _game, index: 1), const SizedBox(width: 8)],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Minimap(
                        key: const Key('minimap'),
                        map: widget.map,
                        position: _game.cameraPos,
                        span: Balance.minimapSpan,
                        onTap: _openMap,
                        target: () => _game.sim.jobs.active?.target ?? _game.sim.gang.target,
                        sim: () => _game.sim,
                        me: () => _game.myIndex,
                      ),
                      if (!wide) ...[const SizedBox(height: 8), PlayerHud(game: _game, index: 1)],
                    ],
                  ),
                ],
              ),
            ),
          ),
          // The touch controls above the top HUD: where a short screen makes them overlap, a tap
          // belongs to the controls (Z1 tour on an iPhone held sideways).
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            // Hidden while the controller is in use (Prompts/07-PLAN-gamepad.md §1.4).
            child: ValueListenableBuilder<bool>(
              valueListenable: _game.padActive,
              // Desktop plays by keyboard and mouse, so the touch buttons stay hidden there.
              builder: (context, pad, _) => pad || DesktopWindow.isDesktop
                  ? const SizedBox.shrink()
                  : ValueListenableBuilder<InputScheme>(
                      valueListenable: Settings.scheme,
                      builder: (context, scheme, _) => _Controls(game: _game, touch: _touch, scheme: scheme),
                    ),
            ),
          ),
          if (widget.net case final net?)
            Center(
              child: ValueListenableBuilder<double>(
                valueListenable: _game.netWait,
                builder: (context, wait, _) {
                  final missing = [for (final s in _game.net!.waitingFor) net.nameOf(s)];
                  return wait < 0.7 || missing.isEmpty
                      ? const SizedBox.shrink()
                      : Card(
                          key: const Key('netWait'),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(l.netWaitingFor(missing.join(', '))),
                          ),
                        );
                },
              ),
            ),
          // The running job's objective, on top of the HUD panels.
          Positioned(
            left: wide ? 200 : 24,
            right: wide ? 170 : 24,
            top: MediaQuery.paddingOf(context).top + (wide ? 58 : 196),
            child: Center(child: JobHud(game: _game)),
          ),
        ],
      ),
    );
  }
}

/// Bottom third: sticks, buttons and the status panel above them.
class _Controls extends StatelessWidget {
  const _Controls({required this.game, required this.touch, required this.scheme});

  final RajonGame game;
  final TouchInput touch;
  final InputScheme scheme;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final band = size.height / 3;
    final b = scheme == InputScheme.b;
    // The weapon bar and the car's dials sit at the bottom edge (dogfood: in the middle of the
    // screen they were in the way). Held upright the sticks and buttons move up above them;
    // on its side the bar fits between them.
    final dock = size.width > size.height ? 0.0 : Balance.hudDock + MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: band + 120 + dock,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            bottom: dock,
            width: size.width * (b ? 0.5 : 0.62),
            height: band,
            child: FloatingStick(key: const Key('stick'), onMove: (v) => touch.move = v),
          ),
          if (b)
            Positioned(
              right: 0,
              bottom: dock,
              width: size.width * 0.5,
              height: band * 0.62,
              child: FloatingStick(key: const Key('aimStick'), onMove: (v) => touch.aim = v),
            ),
          Positioned(
            right: 16,
            bottom: (b ? band * 0.62 : 24) + dock,
            width: size.width * (b ? 0.46 : 0.34),
            child: SafeArea(
              top: false,
              child: ActionButtons(game: game, touch: touch),
            ),
          ),
          // Last, so a tap on the bar is never taken by a stick.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 6),
              child: Center(
                key: const Key('hudDock'),
                child: StatusHud(game: game),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tracks one finger dragging across the world for look-around, and two pinching for the zoom.
class _LookArea extends StatefulWidget {
  const _LookArea({required this.touch});

  final TouchInput touch;

  @override
  State<_LookArea> createState() => _LookAreaState();
}

class _LookAreaState extends State<_LookArea> {
  int? _pointer;
  Offset _start = Offset.zero;

  /// Fingers on the world, and the pinch of two of them: their distance and the zoom at its start.
  final Map<int, Offset> _fingers = {};
  double _pinchFrom = 0, _zoomFrom = 1;

  double get _spread => (_fingers.values.first - _fingers.values.last).distance;

  void _pinchTo(double scale) {
    if (scale > 0) Settings.zoom.value = Settings.clampZoom(_zoomFrom / scale);
  }

  final Stopwatch _held = Stopwatch();
  final Stopwatch _sinceTap = Stopwatch();
  bool _moved = false;

  void _end(int pointer, {bool cancel = false}) {
    if (_fingers.remove(pointer) != null && _fingers.length == 1) Settings.setZoom(Settings.zoom.value);
    if (pointer != _pointer) return;
    _pointer = null;
    widget.touch.look = Vec2.zero;
    final tap = !cancel && !_moved && _held.elapsedMilliseconds < Balance.tapMaxTime * 1000;
    if (!tap) return;
    final double = _sinceTap.isRunning && _sinceTap.elapsedMilliseconds < Balance.doubleTapTime * 1000;
    widget.touch.taps.add((Vec2(_start.dx, _start.dy), double));
    if (double) {
      _sinceTap
        ..stop()
        ..reset();
    } else {
      _sinceTap
        ..reset()
        ..start();
    }
  }

  static bool _isMouse(PointerEvent e) => e.kind == PointerDeviceKind.mouse;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: (e) {
        if (_isMouse(e)) widget.touch.mouse = Vec2(e.localPosition.dx, e.localPosition.dy);
      },
      // Desktop: the wheel switches weapons (down = next), with Ctrl or Cmd it zooms (down = wider).
      onPointerSignal: (e) {
        if (e is! PointerScrollEvent || e.scrollDelta.dy == 0) return;
        final notch = e.scrollDelta.dy > 0 ? 1 : -1;
        final keys = HardwareKeyboard.instance;
        if (keys.isControlPressed || keys.isMetaPressed) {
          Settings.zoomBy(notch);
        } else {
          widget.touch.wheel = notch;
        }
      },
      // Desktop: a pinch on the touchpad.
      onPointerPanZoomStart: (_) => _zoomFrom = Settings.zoom.value,
      onPointerPanZoomUpdate: (e) {
        if (e.scale != 1) _pinchTo(e.scale);
      },
      onPointerPanZoomEnd: (_) => Settings.setZoom(Settings.zoom.value),
      onPointerDown: (e) {
        if (_isMouse(e)) {
          // Desktop: the mouse aims and the left button fires (plan §7).
          widget.touch
            ..mouse = Vec2(e.localPosition.dx, e.localPosition.dy)
            ..mouseDown = e.buttons & kPrimaryMouseButton != 0;
          return;
        }
        if (_fingers.length >= 2) return;
        _fingers[e.pointer] = e.localPosition;
        if (_fingers.length == 2) {
          // A pinch is neither a look around nor a tap.
          _pointer = null;
          widget.touch.look = Vec2.zero;
          _pinchFrom = _spread;
          _zoomFrom = Settings.zoom.value;
          return;
        }
        _pointer = e.pointer;
        _start = e.localPosition;
        _moved = false;
        _held
          ..reset()
          ..start();
      },
      onPointerMove: (e) {
        if (_isMouse(e)) {
          widget.touch.mouse = Vec2(e.localPosition.dx, e.localPosition.dy);
          return;
        }
        if (_fingers.containsKey(e.pointer)) _fingers[e.pointer] = e.localPosition;
        if (_fingers.length == 2 && _pinchFrom > 0) {
          _pinchTo(_spread / _pinchFrom);
          return;
        }
        if (e.pointer != _pointer) return;
        final d = e.localPosition - _start;
        if (d.distance > Balance.lookDragThreshold) _moved = true;
        widget.touch.look = Vec2(d.dx, d.dy);
      },
      onPointerUp: (e) {
        if (_isMouse(e)) {
          widget.touch.mouseDown = false;
          return;
        }
        _end(e.pointer);
      },
      onPointerCancel: (e) {
        if (_isMouse(e)) {
          widget.touch.mouseDown = false;
          return;
        }
        _end(e.pointer, cancel: true);
      },
    );
  }
}

class _DebugOverlay extends StatelessWidget {
  const _DebugOverlay({required this.stats, required this.game});

  final DebugStats stats;
  final RajonGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const style = TextStyle(color: Palette.muted, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Palette.surface.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListenableBuilder(
            listenable: stats,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.debugOverlay(
                    stats.fps.toStringAsFixed(0),
                    stats.stepMs.toStringAsFixed(2),
                    stats.drawMs.toStringAsFixed(2),
                  ),
                  style: style,
                ),
                Text(l.debugMap(stats.tiles, stats.buildings), style: style),
                ListenableBuilder(
                  listenable: Pad.reader,
                  // Long raw keys wrap instead of widening the HUD column.
                  builder: (context, _) => SizedBox(
                    width: 220,
                    child: Text(l.debugPad(Pad.reader.connected ? Pad.reader.describe() : '–'), style: style),
                  ),
                ),
              ],
            ),
          ),
          // Workshop stand-ins until M5 (plan §9, M4).
          Wrap(
            spacing: 4,
            children: [
              for (final (key, label, action) in [
                ('dbgArmor', l.debugArmor, game.debugArmor),
                ('dbgRepair', l.debugRepair, game.debugRepair),
                ('dbgCrew', l.debugCrew, game.debugAddCrew),
              ])
                TextButton(
                  key: Key(key),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(48, 32),
                  ),
                  onPressed: action,
                  child: Text(label, style: style.copyWith(color: Palette.text)),
                ),
            ],
          ),
          ValueListenableBuilder<bool>(
            valueListenable: game.flyMode,
            builder: (context, fly, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.debugFly, style: style),
                Switch(value: fly, onChanged: (v) => game.flyMode.value = v),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
