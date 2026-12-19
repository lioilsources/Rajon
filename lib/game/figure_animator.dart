import '../core/balance.dart';
import '../core/combat/combat.dart';
import '../core/combat/weapons.dart';
import '../core/knock.dart';
import '../core/vec2.dart';
import 'figure/figure_moves.dart';
import 'figure/figure_painter.dart';

/// Turns what the simulation says about a person into a [FigureState] (plan Z2b). It only
/// reads the simulation; what it keeps (ground covered, when a move began) is for drawing.
class FigureAnimator {
  final Map<int, _Gait> _gaits = {};
  double _time = 0;
  int _frame = 0;

  /// Keys: players, actors and walkers each in their own range.
  static int playerKey(int i) => -1 - i;
  static int actorKey(int id) => 1 << 40 | id;
  static int walkerKey(int id) => id;

  /// Starts a frame at simulation time [time]; people not seen for a while are forgotten.
  void begin(double time) {
    _time = time;
    if (++_frame % 120 == 0) _gaits.removeWhere((_, g) => _frame - g.frame > 120);
  }

  /// The state of the person [key] at [pos]. [move] is what it does now, or null to tell from
  /// its speed (stand, walk or run).
  FigureState state(int key, Vec2 pos, FigureMove? move) {
    final g = _gaits[key] ??= _Gait(pos, _time);
    final dt = _time - g.time;
    final step = (pos - g.pos).length;
    // A jump to a new place (a respawn, a vehicle) is no step.
    if (step < 3) g.stride += step;
    final speed = dt > 1e-6 ? step / dt : g.speed;
    if (dt > 1e-6) g.speed = g.speed * 0.7 + speed * 0.3;
    g
      ..pos = pos
      ..time = _time
      ..frame = _frame;
    final now =
        move ??
        (g.speed > Balance.walkSpeed * 1.15 ? FigureMove.run : (g.speed > 0.4 ? FigureMove.walk : FigureMove.stand));
    if (now != g.move) {
      g
        ..prev = g.move
        ..prevSince = _time - g.since
        ..move = now
        ..since = _time;
    }
    return FigureState(g.move, since: _time - g.since, stride: g.stride, prev: g.prev, prevSince: g.prevSince);
  }

  /// A move from being knocked about: lying after a fall, else stunned.
  static FigureMove? knocked(Knock b) => b.down ? FigureMove.fall : (b.stunned ? FigureMove.stunned : null);

  /// A blow being dealt [age] seconds ago.
  static FigureMove? blow(Strike? s, double age) {
    if (s == null) return null;
    return switch (s) {
      Strike.left when age < strikeTime => FigureMove.left,
      Strike.right || Strike.butt when age < strikeTime => FigureMove.right,
      Strike.kick when age < kickTime => FigureMove.kick,
      _ => null,
    };
  }

  /// The shape for a game weapon in hand.
  static Held held(WeaponKind? w) => switch (w) {
    null || WeaponKind.fists => Held.none,
    WeaponKind.pistol => Held.pistol,
    WeaponKind.smg => Held.smg,
    WeaponKind.grenade => Held.grenade,
    WeaponKind.rocket => Held.tube,
    WeaponKind.flamer => Held.flamer,
    WeaponKind.mg || WeaponKind.cannon => Held.gun,
  };
}

class _Gait {
  _Gait(this.pos, this.time) : since = time;

  Vec2 pos;
  double time, since;
  double stride = 0, speed = 0, prevSince = 0;
  int frame = 0;
  FigureMove move = FigureMove.stand;
  FigureMove? prev;
}
