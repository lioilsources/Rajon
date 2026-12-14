import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/balance.dart';
import '../game/debug_stats.dart';
import '../game/map_assets.dart';
import '../game/palette.dart';
import '../game/rajon_game.dart';
import '../game/touch_input.dart';
import '../l10n/app_localizations.dart';
import 'map_view.dart';
import 'stick.dart';

/// Map data is loaded once per app run and shared by later games.
Future<MapAssets>? _mapLoad;

/// The running game, for integration tests that drive it.
@visibleForTesting
final ValueNotifier<RajonGame?> debugCurrentGame = ValueNotifier(null);

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Future<MapAssets> _map = _mapLoad ??= MapAssets.load();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.night,
      body: FutureBuilder<MapAssets>(
        future: _map,
        builder: (context, snap) {
          if (snap.hasError) {
            _mapLoad = null;
            return Center(child: Text('${snap.error}', style: const TextStyle(color: Palette.muted)));
          }
          if (!snap.hasData) {
            return Center(
              key: const Key('loading'),
              child: Text(AppLocalizations.of(context).loadingMap, style: const TextStyle(color: Palette.muted)),
            );
          }
          return _GameView(map: snap.data!);
        },
      ),
    );
  }
}

class _GameView extends StatefulWidget {
  const _GameView({required this.map});

  final MapAssets map;

  @override
  State<_GameView> createState() => _GameViewState();
}

class _GameViewState extends State<_GameView> {
  final DebugStats _stats = DebugStats();
  final TouchInput _touch = TouchInput();
  late final RajonGame _game = RajonGame(map: widget.map, stats: _stats, touch: _touch);

  @override
  void initState() {
    super.initState();
    debugCurrentGame.value = _game;
  }

  @override
  void dispose() {
    if (debugCurrentGame.value == _game) debugCurrentGame.value = null;
    _stats.dispose();
    super.dispose();
  }

  Future<void> _openMap() async {
    _game.pauseEngine();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MapScreen(map: widget.map, player: _game.sim.players.first.pos)),
    );
    if (mounted) _game.resumeEngine();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Stack(
      key: const Key('game'),
      children: [
        Positioned.fill(child: GameWidget(game: _game, autofocus: true)),
        // Scheme A: the stick lives in the left part of the bottom third.
        Positioned(
          left: 0,
          bottom: 0,
          child: LayoutBuilder(
            builder: (context, _) {
              final size = MediaQuery.sizeOf(context);
              return SizedBox(
                width: size.width * 0.62,
                height: size.height * (1 - 2 / 3),
                child: FloatingStick(key: const Key('stick'), input: _touch),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton.filledTonal(
                      tooltip: l.backButton,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    // Debug and profile builds only.
                    if (!kReleaseMode) _DebugOverlay(stats: _stats, game: _game),
                  ],
                ),
                const Spacer(),
                Minimap(
                  key: const Key('minimap'),
                  map: widget.map,
                  position: _game.cameraPos,
                  span: Balance.minimapSpan,
                  onTap: _openMap,
                ),
              ],
            ),
          ),
        ),
      ],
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
      decoration: BoxDecoration(
        color: Palette.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
      ),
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
              ],
            ),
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
