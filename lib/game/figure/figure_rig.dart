/// The figure seen from above (plan Z2b): jointed parts with no skinning, posed as offsets
/// from a rest pose. Units are body radii; x to the right, y forward is negative (the figure
/// faces up before the heading turns it). Only `dart:ui`-free maths here, so the module can
/// leave for a package later.
library;

import 'dart:math' as math;

/// The joints, in drawing order from the ground up.
enum Joint { root, legL, legR, armL, armR, handL, handR, torso, head }

/// How far a joint is from its rest place, how it is turned and scaled.
class JointPose {
  const JointPose({this.dx = 0, this.dy = 0, this.rot = 0, this.scale = 1});

  static const JointPose rest = JointPose();

  final double dx, dy, rot, scale;

  JointPose operator +(JointPose o) =>
      JointPose(dx: dx + o.dx, dy: dy + o.dy, rot: rot + o.rot, scale: scale * o.scale);

  static JointPose lerp(JointPose a, JointPose b, double t) => JointPose(
    dx: a.dx + (b.dx - a.dx) * t,
    dy: a.dy + (b.dy - a.dy) * t,
    rot: a.rot + (b.rot - a.rot) * t,
    scale: a.scale + (b.scale - a.scale) * t,
  );

  @override
  bool operator ==(Object other) =>
      other is JointPose && other.dx == dx && other.dy == dy && other.rot == rot && other.scale == scale;

  @override
  int get hashCode => Object.hash(dx, dy, rot, scale);

  @override
  String toString() => 'JointPose(${dx.toStringAsFixed(2)}, ${dy.toStringAsFixed(2)}, r ${rot.toStringAsFixed(2)})';
}

/// A whole pose: one [JointPose] per [Joint], how far the figure lies (0 standing, 1 flat on
/// its back) and how high it is off the ground (a jump, in body radii).
class FigurePose {
  FigurePose([Map<Joint, JointPose> joints = const {}, this.lying = 0, this.lift = 0])
    : joints = List.generate(Joint.values.length, (i) => joints[Joint.values[i]] ?? JointPose.rest);

  final List<JointPose> joints;
  final double lying, lift;

  JointPose operator [](Joint j) => joints[j.index];

  static FigurePose lerp(FigurePose a, FigurePose b, double t) => FigurePose(
    {for (final j in Joint.values) j: JointPose.lerp(a[j], b[j], t)},
    a.lying + (b.lying - a.lying) * t,
    a.lift + (b.lift - a.lift) * t,
  );

  @override
  bool operator ==(Object other) {
    if (other is! FigurePose || other.lying != lying || other.lift != lift) return false;
    for (var i = 0; i < joints.length; i++) {
      if (joints[i] != other.joints[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(Object.hashAll(joints), lying, lift);
}

/// Rest places of the joints in body radii for shoulders [shoulder] wide.
class Rig {
  const Rig(this.shoulder);

  /// Shoulder width in body radii (about 1.7).
  final double shoulder;

  (double, double) restOf(Joint j) => switch (j) {
    Joint.root || Joint.torso => (0, 0),
    Joint.head => (0, -0.05),
    Joint.armL => (-shoulder / 2, 0),
    Joint.armR => (shoulder / 2, 0),
    Joint.handL => (-shoulder / 2 * 0.95, -0.25),
    Joint.handR => (shoulder / 2 * 0.95, -0.25),
    Joint.legL => (-0.3, 0),
    Joint.legR => (0.3, 0),
  };

  /// Where a joint ends up in the figure's frame.
  (double, double) at(FigurePose p, Joint j) {
    final (x, y) = restOf(j);
    final o = p[j];
    return (x + o.dx, y + o.dy);
  }

  /// Rotates a point of the figure's frame by [a] radians.
  static (double, double) turn(double x, double y, double a) {
    final c = math.cos(a), s = math.sin(a);
    return (x * c - y * s, x * s + y * c);
  }
}
