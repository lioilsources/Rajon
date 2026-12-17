import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/game/gamepad/pad.dart';
import 'package:rajon/game/rajon_game.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Landscape with a controller (Prompts/07-PLAN-gamepad.md G2): iPhone screens on their side
/// with the notch and home bar insets; the HUD must fit and the touch controls hide. One game,
/// turned to each screen in turn (the map loads once per run). Portrait is not checked here:
/// the test font is wider than the real one, so text rows overflow a 393 px wide test screen.
void main() {
  // Logical size, notch side inset, home bar inset.
  const screens = <(String, Size, double, double)>[
    ('iPhone 16 / 15', Size(852, 393), 59, 21),
    ('iPhone 16 Pro Max', Size(932, 430), 62, 21),
    ('iPhone SE', Size(667, 375), 0, 0),
  ];
  const dpr = 3.0;

  testWidgets('on its side: no overflow, touch controls hidden while the controller plays', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..devicePixelRatio = dpr
      ..physicalSize = screens.first.$2 * dpr;
    addTearDown(tester.view.reset);
    final source = FakePadSource();
    Pad.reader = PadReader(source)..start();

    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.byKey(const Key('game')), findsOneWidget);
    final game = debugCurrentGame.value!;
    await tester.pump(const Duration(milliseconds: 16));

    for (final (name, size, side, bottom) in screens) {
      tester.view
        ..physicalSize = size * dpr
        ..padding = FakeViewPadding(left: side * dpr, right: side * dpr, bottom: bottom * dpr)
        ..viewPadding = FakeViewPadding(left: side * dpr, right: side * dpr, bottom: bottom * dpr);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull, reason: '$name: touch layout');
      expect(tester.getSize(find.byKey(const Key('game'))), size, reason: '$name: the game fills the screen');
      expect(tester.getSize(find.byType(GameWidget<RajonGame>)), size, reason: '$name: the world fills the screen');
      expect(find.byKey(const Key('btnFire')), findsOneWidget, reason: name);

      source
        ..connect('1', 'Backbone One')
        ..send('1', 'l.joystick - xAxis', 1);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.padActive.value, isTrue, reason: name);
      expect(find.byKey(const Key('btnFire')), findsNothing, reason: name);
      expect(find.byKey(const Key('minimap')), findsOneWidget, reason: name);
      expect(tester.takeException(), isNull, reason: '$name: controller layout');
      // The camera keeps about the on-foot metres on the shorter side (the height), so it reaches
      // further to the sides.
      expect(game.viewWidth * size.height / size.width, closeTo(Balance.viewWidthOnFoot, 3), reason: name);
      expect(game.viewWidth, greaterThan(Balance.viewWidthOnFoot * 1.6), reason: name);

      // Let go of the stick, then a touch brings the touch controls back.
      source.send('1', 'l.joystick - xAxis', 0);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byKey(const Key('btnFire')), findsOneWidget, reason: name);
      source.disconnect('1');
      await tester.pump(const Duration(milliseconds: 16));
    }
  });
}
