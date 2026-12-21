import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/figure/figure_look.dart';
import '../game/figure/figure_moves.dart';
import '../game/figure/figure_painter.dart';
import '../game/palette.dart';
import '../core/look/wardrobe.dart';
import '../l10n/app_localizations.dart';

/// The figure lab (plan Z2b): every move side by side, looping, with slow motion, another
/// look and another weapon in hand. Like the puppet mode of Mutants; for tuning, not for play.
/// In Settings (not in release builds) or straight away with `--dart-define=FIGURE_LAB=true`.
class FigureLabScreen extends StatefulWidget {
  const FigureLabScreen({super.key});

  @override
  State<FigureLabScreen> createState() => _FigureLabScreenState();
}

class _FigureLabScreenState extends State<FigureLabScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _t = 0;
  bool _slow = false;
  int _look = -1;
  int _held = 1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      setState(() => _t += dt * (_slow ? 0.2 : 1));
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final look = _look < 0 ? FigureLook.fromAttrs(Wardrobe.defaultPlayer.full) : FigureLook.forId(_look);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.figureLabTitle),
        actions: [
          TextButton(
            key: const Key('labSlow'),
            onPressed: () => setState(() => _slow = !_slow),
            child: Text(_slow ? '${l.figureLabSlow} ✓' : l.figureLabSlow),
          ),
          TextButton(key: const Key('labLook'), onPressed: () => setState(() => _look++), child: Text(l.figureLabLook)),
          TextButton(
            key: const Key('labWeapon'),
            onPressed: () => setState(() => _held = (_held + 1) % Held.values.length),
            child: Text(l.figureLabWeapon),
          ),
        ],
      ),
      body: GridView.count(
        crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 7 : 4,
        padding: const EdgeInsets.all(8),
        children: [
          for (final m in FigureMove.values)
            Column(
              children: [
                Expanded(
                  child: CustomPaint(
                    key: Key('lab_${m.name}'),
                    painter: LabPainter(m, _t, look, Held.values[_held]),
                    size: Size.infinite,
                  ),
                ),
                Text(m.name, style: const TextStyle(color: Palette.muted, fontSize: 12)),
              ],
            ),
        ],
      ),
    );
  }
}

/// One move looping at [t] seconds: moves that play once restart after a short pause.
class LabPainter extends CustomPainter {
  const LabPainter(this.move, this.t, this.look, this.held, {this.scale = 0.16});

  final FigureMove move;
  final double t;
  final FigureLook look;
  final Held held;

  /// Body radius as a share of the box's shorter side.
  final double scale;

  /// The time into [move] for a loop clock [t].
  static double loopTime(FigureMove move, double t) {
    final length = switch (move) {
      FigureMove.left || FigureMove.right => strikeTime,
      FigureMove.kick => kickTime,
      FigureMove.recoil => recoilTime,
      FigureMove.roll => rollTime,
      FigureMove.jump => jumpTime,
      FigureMove.fall => fallTime,
      _ => 0.0,
    };
    return length == 0 ? t : t % (length + 0.5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF6E6A60));
    final speed = move == FigureMove.run ? 9.0 : 6.0;
    final state = FigureState(move, stride: t * speed);
    final pose = poseFor(state, loopTime(move, t));
    final aimed = move == FigureMove.aim || move == FigureMove.recoil;
    paintFigure(
      canvas,
      size.center(Offset.zero),
      size.shortestSide * scale,
      0,
      pose,
      look,
      held: aimed || move == FigureMove.walk || move == FigureMove.stand ? held : Held.none,
    );
  }

  @override
  bool shouldRepaint(LabPainter old) => old.t != t || old.look != look || old.held != held || old.move != move;
}
