import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/camera_rig.dart';

void main() {
  test('on foot the camera sits on the player at the walking width', () {
    final rig = CameraRig(Vec2.zero);
    for (var i = 0; i < 120; i++) {
      rig.update(1 / 60, const Vec2(5, 5), aspect: 2);
    }
    expect(rig.width, closeTo(Balance.viewWidthOnFoot, 1e-6));
    expect((rig.pos - const Vec2(5, 5)).length, lessThan(1e-6));
  });

  test('at top speed the view widens to 34 m and leads ahead within the screen band', () {
    final rig = CameraRig(Vec2.zero);
    for (var i = 0; i < 600; i++) {
      rig.update(1 / 60, Vec2.zero, velocity: const Vec2(0, -30), maxSpeed: 30, aspect: 2);
    }
    expect(rig.width, closeTo(Balance.viewWidthMaxInVehicle, 0.01));
    final lead = Balance.leadScreenBottom - Balance.playerScreenY;
    expect(rig.pos.y, closeTo(-lead * rig.width * 2, 0.05));
    expect(rig.pos.x, closeTo(0, 1e-9));
  });

  test('leading south keeps the car below the HUD', () {
    final rig = CameraRig(Vec2.zero);
    for (var i = 0; i < 600; i++) {
      rig.update(1 / 60, Vec2.zero, velocity: const Vec2(0, 30), maxSpeed: 30, aspect: 2);
    }
    final viewH = rig.width * 2;
    final carScreenY = Balance.playerScreenY - rig.pos.y / viewH;
    expect(carScreenY, closeTo(Balance.leadScreenTop, 0.01));
  });

  test('the zoom widens the view, up to a limit at speed', () {
    double widthAt(double zoom, double speed) {
      final rig = CameraRig(Vec2.zero);
      for (var i = 0; i < 600; i++) {
        rig.update(1 / 60, Vec2.zero, velocity: Vec2(0, speed), maxSpeed: 30, aspect: 2, zoom: zoom);
      }
      return rig.width;
    }

    expect(widthAt(1.5, 0), closeTo(Balance.viewWidthOnFoot * 1.5, 0.01));
    expect(widthAt(Balance.zoomMin, 0), closeTo(Balance.viewWidthOnFoot * Balance.zoomMin, 0.01));
    expect(widthAt(Balance.zoomMax, 30), closeTo(Balance.viewWidthZoomMax, 0.01));
  });

  test('look-around adds its offset', () {
    final rig = CameraRig(Vec2.zero);
    rig.update(1 / 60, Vec2.zero, aspect: 2, look: const Vec2(10, 0));
    expect(rig.pos.x, closeTo(10, 1e-9));
  });
}
