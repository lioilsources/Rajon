import 'balance.dart';

/// Turns variable frame time into whole fixed steps.
///
/// At most [Balance.maxStepsPerFrame] steps per frame; any longer stall is
/// dropped so the game slows down instead of spiralling.
class FixedStepper {
  double _acc = 0;

  /// How far between the last and the next step we are, 0..1 (for interpolation).
  double get alpha => _acc / Balance.tickDt;

  /// Returns how many steps to run for a frame that took [frameDt] seconds.
  int advance(double frameDt) {
    if (frameDt <= 0) return 0;
    _acc += frameDt;
    var steps = (_acc / Balance.tickDt).floor();
    if (steps > Balance.maxStepsPerFrame) {
      steps = Balance.maxStepsPerFrame;
      _acc = 0;
    } else {
      _acc -= steps * Balance.tickDt;
    }
    return steps;
  }
}
