import 'dart:math' as math;

/// Immutable 2D vector in world metres. The core keeps its own type so it
/// does not depend on Flame or Flutter.
class Vec2 {
  const Vec2(this.x, this.y);

  static const Vec2 zero = Vec2(0, 0);

  final double x;
  final double y;

  Vec2 operator +(Vec2 o) => Vec2(x + o.x, y + o.y);
  Vec2 operator -(Vec2 o) => Vec2(x - o.x, y - o.y);
  Vec2 operator *(double s) => Vec2(x * s, y * s);

  double get length => math.sqrt(x * x + y * y);

  /// Same direction, length at most 1.
  Vec2 clampedToUnit() {
    final l = length;
    return l > 1 ? Vec2(x / l, y / l) : this;
  }

  @override
  bool operator ==(Object other) => other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec2($x, $y)';
}
