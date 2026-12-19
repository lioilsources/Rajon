/// Moves of the figure as pure functions of state and time (plan Z2b), after the puppet
/// moves of Mutants: a pose is `poseFor(state, t)`, so it can be tested without a screen.
library;

import 'dart:math' as math;

import 'figure_rig.dart';

/// What the figure is doing.
enum FigureMove { stand, walk, run, aim, recoil, left, right, kick, roll, jump, stunned, fall, lying }

/// Lengths of the moves that play once, seconds.
const double strikeTime = 0.25, kickTime = 0.3, recoilTime = 0.1, rollTime = 0.35, jumpTime = 0.45;
const double fallTime = 0.25;

/// A cross-fade between two moves, seconds.
const double blendTime = 0.08;

/// One step of the gait is this long in metres; the phase follows the ground covered, not time.
const double stepLength = 1.4;

/// The figure's state: the move, seconds in it, metres walked so far, and the move before it
/// with the seconds it had run when this one began.
class FigureState {
  const FigureState(this.move, {this.since = 0, this.stride = 0, this.prev, this.prevSince = 0});

  final FigureMove move;
  final double since, stride;
  final FigureMove? prev;
  final double prevSince;
}

/// The pose for [s] at [t] seconds into its move, blended out of the previous move over
/// [blendTime].
FigurePose poseFor(FigureState s, double t) {
  final now = _pose(s.move, t, s.stride);
  final prev = s.prev;
  if (prev == null || prev == s.move || t >= blendTime) return now;
  return FigurePose.lerp(_pose(prev, s.prevSince + t, s.stride), now, t / blendTime);
}

double _ease(double t, double length) {
  final k = (t / length).clamp(0.0, 1.0);
  return math.sin(math.pi * k);
}

FigurePose _pose(FigureMove m, double t, double stride) {
  final phase = stride / stepLength * math.pi;
  switch (m) {
    case FigureMove.stand:
      // Breathing.
      return FigurePose({Joint.torso: JointPose(scale: 1 + 0.03 * math.sin(2 * math.pi * t / 3))});
    case FigureMove.walk || FigureMove.run:
      final run = m == FigureMove.run;
      final foot = (run ? 0.8 : 0.55) * math.sin(phase);
      final hand = (run ? 0.5 : 0.35) * math.sin(phase);
      return FigurePose({
        Joint.legL: JointPose(dy: -foot),
        Joint.legR: JointPose(dy: foot),
        Joint.handL: JointPose(dy: hand, dx: run ? 0.1 : 0),
        Joint.handR: JointPose(dy: -hand, dx: run ? -0.1 : 0),
        Joint.torso: JointPose(rot: (run ? 0.12 : 0.08) * math.sin(phase)),
        Joint.root: JointPose(dy: run ? -0.1 : 0),
      });
    case FigureMove.aim || FigureMove.recoil:
      final back = m == FigureMove.recoil ? 0.3 * (1 - (t / recoilTime).clamp(0.0, 1.0)) : 0.0;
      return FigurePose({
        Joint.handR: JointPose(dx: -0.6, dy: -0.85 + back),
        Joint.handL: JointPose(dx: 0.75, dy: -0.7 + back),
        Joint.torso: JointPose(rot: 0.15),
        Joint.head: JointPose(dy: back * 0.3),
      });
    case FigureMove.left || FigureMove.right:
      final e = _ease(t, strikeTime);
      final side = m == FigureMove.left ? 1.0 : -1.0;
      final hit = m == FigureMove.left ? Joint.handL : Joint.handR;
      final guard = m == FigureMove.left ? Joint.handR : Joint.handL;
      return FigurePose({
        hit: JointPose(dx: side * 0.45 * e, dy: -1.3 * e),
        guard: JointPose(dx: side * 0.3, dy: -0.35),
        Joint.torso: JointPose(rot: side * 0.3 * e),
        Joint.legL: JointPose(dy: m == FigureMove.left ? -0.3 : 0.2),
        Joint.legR: JointPose(dy: m == FigureMove.left ? 0.2 : -0.3),
      });
    case FigureMove.kick:
      final e = _ease(t, kickTime);
      return FigurePose({
        Joint.legR: JointPose(dx: -0.1, dy: -1.6 * e),
        Joint.legL: JointPose(dy: 0.25),
        Joint.handL: JointPose(dx: -0.4 * e, dy: 0.2),
        Joint.handR: JointPose(dx: 0.4 * e, dy: 0.3),
        Joint.torso: JointPose(dy: 0.15 * e, rot: -0.1 * e),
        Joint.head: JointPose(dy: 0.15 * e),
      });
    case FigureMove.roll:
      // Tucked in, small, the head down and over.
      final k = (t / rollTime).clamp(0.0, 1.0);
      final tuck = math.sin(math.pi * k);
      return FigurePose({
        Joint.root: JointPose(scale: 1 - 0.25 * tuck),
        Joint.handL: JointPose(dx: 0.35 * tuck, dy: -0.2 * tuck),
        Joint.handR: JointPose(dx: -0.35 * tuck, dy: -0.2 * tuck),
        Joint.legL: JointPose(dx: 0.1 * tuck, dy: 0.3 * tuck),
        Joint.legR: JointPose(dx: -0.1 * tuck, dy: 0.3 * tuck),
        Joint.head: JointPose(dy: -0.45 * math.sin(2 * math.pi * k)),
      });
    case FigureMove.jump:
      // One leg ahead, the other behind, arms out (plan Z2b).
      final e = _ease(t, jumpTime);
      return FigurePose(
        {
          Joint.legL: JointPose(dy: -0.75 * e),
          Joint.legR: JointPose(dy: 0.75 * e),
          Joint.handL: JointPose(dx: -0.55 * e, dy: 0.25 * e),
          Joint.handR: JointPose(dx: 0.55 * e, dy: 0.25 * e),
        },
        0,
        0.6 * e,
      );
    case FigureMove.stunned:
      final sway = math.sin(t * 8);
      return FigurePose({
        Joint.root: JointPose(rot: 0.15 * sway),
        Joint.head: JointPose(dx: 0.1 * sway),
        Joint.handL: JointPose(dy: 0.3),
        Joint.handR: JointPose(dy: 0.3),
      });
    case FigureMove.fall || FigureMove.lying:
      final k = m == FigureMove.lying ? 1.0 : (t / fallTime).clamp(0.0, 1.0);
      return FigurePose({
        Joint.handL: JointPose(dx: -0.3 * k, dy: -0.4 * k),
        Joint.handR: JointPose(dx: 0.3 * k, dy: -0.4 * k),
      }, k);
  }
}
