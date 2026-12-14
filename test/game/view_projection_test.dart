import 'package:rajon/game/view_projection.dart';
import 'package:test/test.dart';

/// Square house, outer ring counter-clockwise in x-east/y-south numbers.
const house = [(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)];

int visibleWalls(double cx, double cy) {
  final v = ViewProjection(cx: cx, cy: cy, scale: 20, anchorX: 200, anchorY: 300, height: 28);
  var n = 0;
  for (var i = 0; i < house.length; i++) {
    final a = house[i], b = house[(i + 1) % house.length];
    if (v.wallFacesCamera(a.$1, a.$2, b.$1, b.$2)) n++;
  }
  return n;
}

void main() {
  test('walking up to one side shows that wall only', () {
    expect(visibleWalls(5, 20), 1); // south of the house
    expect(visibleWalls(-8, 5), 1); // west
  });

  test('at a corner two walls are visible', () {
    expect(visibleWalls(15, 15), 2);
    expect(visibleWalls(-5, -5), 2);
  });

  test('roofs spread out from the anchor, ground stays put', () {
    final v = ViewProjection(cx: 0, cy: 0, scale: 10, anchorX: 100, anchorY: 100, height: 28);
    expect(v.sx(5, 0), 150);
    expect(v.sx(5, 14), 200); // k = 2 at half the camera height
    expect(v.sx(0, 14), 100);
    final (x, y) = v.groundAt(150, 80);
    expect(x, 5);
    expect(y, -2);
  });
}
