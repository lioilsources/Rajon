/// Central projection from a camera straight above the player (plan §6).
///
/// A world point (x, y) at height z is drawn at
/// `anchor + (p − c) · scale · H / (H − z)`, where c is the point under the
/// camera. Ground level is a plain scale; roofs spread out from the anchor.
/// Pure math so it can be tested without Flutter. The camera does not rotate
/// yet; the screen axes are the world axes (north up).
class ViewProjection {
  ViewProjection({
    required this.cx,
    required this.cy,
    required this.scale,
    required this.anchorX,
    required this.anchorY,
    required this.height,
  });

  /// World point under the camera.
  final double cx, cy;

  /// Screen pixels per metre at ground level.
  final double scale;

  /// Screen position of [cx], [cy].
  final double anchorX, anchorY;

  /// Camera height above the ground level, metres.
  final double height;

  /// Factor a point at height [z] is spread out by.
  double k(double z) => height / (height - z);

  double sx(double x, double z) => anchorX + (x - cx) * scale * k(z);
  double sy(double y, double z) => anchorY + (y - cy) * scale * k(z);

  /// A wall from (x0, y0) to (x1, y1) of a ring whose material is on its left
  /// (counter-clockwise outer ring in x-east/y-south numbers) faces the camera
  /// when its outward normal points towards the point under the camera.
  bool wallFacesCamera(double x0, double y0, double x1, double y1) {
    final nx = y1 - y0, ny = -(x1 - x0);
    final mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
    return nx * (cx - mx) + ny * (cy - my) > 0;
  }

  /// Screen to world at ground level (for taps; rotation is zero for now).
  (double, double) groundAt(double screenX, double screenY) =>
      (cx + (screenX - anchorX) / scale, cy + (screenY - anchorY) / scale);
}
