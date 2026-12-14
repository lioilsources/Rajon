import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/debug_stats.dart';
import '../game/palette.dart';
import '../game/rajon_game.dart';
import '../l10n/app_localizations.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final DebugStats _stats = DebugStats();
  late final RajonGame _game = RajonGame(stats: _stats);

  @override
  void dispose() {
    _stats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: GameWidget(game: _game, autofocus: true)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton.filledTonal(
                    tooltip: l.backButton,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  // Debug and profile builds only.
                  if (!kReleaseMode) _DebugOverlay(stats: _stats),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DebugOverlay extends StatelessWidget {
  const _DebugOverlay({required this.stats});

  final DebugStats stats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: stats,
      builder: (context, _) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Palette.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          l.debugOverlay(
            stats.fps.toStringAsFixed(0),
            stats.stepMs.toStringAsFixed(2),
            stats.drawMs.toStringAsFixed(2),
          ),
          style: const TextStyle(color: Palette.muted, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ),
    );
  }
}
