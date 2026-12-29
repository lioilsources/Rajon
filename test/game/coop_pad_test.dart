import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/camera_rig.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';

/// Two players on one device (plan Z6a): two controllers, one shared camera.
void main() {
  late FakePadSource source;
  late PadReader first, second;
  setUp(() {
    source = FakePadSource();
    first = PadReader(source);
    second = PadReader(source);
    first.partner = second;
    second.partner = first;
    first.start();
    second.start();
  });
  tearDown(() {
    first.dispose();
    second.dispose();
  });

  test('each reader takes its own controller and reads only it', () async {
    source.connect('a', 'Pad A');
    source.connect('b', 'Pad B');
    expect(first.id, 'a');
    expect(second.id, 'b');
    source.send('b', 'a.circle', 1);
    expect(second.buttons[0], 1000);
    expect(first.buttons[0], 0);
    source.disconnect('a');
    await first.refresh();
    expect(first.id, isNull, reason: 'B stays with the second player');
  });

  test('a single controller moves to the second player and back', () {
    source.connect('a', 'Pad A');
    expect((first.id, second.id), ('a', null));
    first.release();
    second.take('a', 'Pad A');
    expect((first.id, second.id), (null, 'a'));
    source.send('a', 'a.circle', 1);
    expect(first.id, isNull, reason: 'the first reader does not take it back by itself');
    second.release();
    first.take('a', 'Pad A');
    expect((first.id, second.id), ('a', null));
  });

  test('the shared camera widens to keep both players in view, up to a limit', () {
    const aspect = 2.0;
    expect(CameraRig.fitWidth(Vec2.zero, aspect, 30), 0);
    final near = CameraRig.fitWidth(const Vec2(10, 4), aspect, 30);
    expect(near, closeTo(10 + 2 * Balance.coopFrameMargin, 1e-9));
    expect(CameraRig.fitWidth(const Vec2(500, 500), aspect, 30), 30 * Balance.coopZoomMax);
    final rig = CameraRig(Vec2.zero);
    for (var i = 0; i < 300; i++) {
      rig.update(1 / 60, Vec2.zero, aspect: aspect, frame: const Vec2(60, 0));
    }
    expect(rig.width, greaterThan(Balance.viewWidthOnFoot));
  });
}
