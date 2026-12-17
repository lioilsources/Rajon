import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/vec2.dart';
import 'package:rajon/game/gamepad/pad.dart';
import 'package:rajon/game/gamepad/pad_reader.dart';
import 'package:rajon/game/gamepad/pad_source.dart';
import 'package:rajon/main.dart';
import 'package:rajon/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Panels with a controller only (Prompts/07-PLAN-gamepad.md G3): each opens, moves its focus
/// and closes without a touch.
void main() {
  testWidgets('place, pause and the big map work with the controller alone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(852, 393) * 3;
    addTearDown(tester.view.reset);
    final source = FakePadSource();
    Pad.reader = PadReader(source)..start();
    source.connect('1', 'Backbone One');

    Future<void> frames([int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> press(String key) async {
      source.send('1', key, 1);
      await frames(3);
      source.send('1', key, 0);
      await frames(20);
    }

    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    // Title screen: A on nothing focuses the first control, A again presses it (Play).
    await press('a.circle');
    await press('a.circle');
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.byKey(const Key('game')), findsOneWidget, reason: 'A started the game');
    await frames();
    final game = debugCurrentGame.value!;
    expect(Pad.gameOwns.value, isTrue);

    // A place: A at the door opens it; the A that opened it does not press inside.
    final p = game.sim.players.first;
    final shop = game.sim.world!.sites.firstWhere((s) => s.role == SiteRole.workshop);
    p.pos = shop.door;
    await frames();
    source.send('1', 'a.circle', 1);
    await frames(10);
    expect(find.byKey(const Key('placePanel')), findsOneWidget);
    expect(Pad.gameOwns.value, isFalse);
    source.send('1', 'a.circle', 0);
    await frames(10);
    expect(find.byKey(const Key('placePanel')), findsOneWidget, reason: 'the opening A did nothing inside');
    // B closes it and the game runs again.
    await press('b.circle');
    await frames(40);
    expect(find.byKey(const Key('placePanel')), findsNothing);
    expect(Pad.gameOwns.value, isTrue);

    // Pause: ≡ opens it, the d-pad moves the focus, B closes it.
    p.pos = shop.door + const Vec2(30, 0);
    await frames();
    await press('buttonMenu');
    await frames(40);
    expect(find.byKey(const Key('pausePanel')), findsOneWidget);
    await press('dpad - yAxis');
    expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    await press('b.circle');
    await frames(40);
    expect(find.byKey(const Key('pausePanel')), findsNothing);

    // The big map: ⋯ opens it, the left stick pans it, B closes it.
    await press('buttonOptions');
    await frames(40);
    expect(find.byKey(const Key('bigMap')), findsOneWidget);
    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final before = viewer.transformationController!.value.clone();
    source.send('1', 'l.joystick - xAxis', 1);
    await frames(20);
    source.send('1', 'l.joystick - xAxis', 0);
    await frames();
    expect(viewer.transformationController!.value, isNot(before), reason: 'the stick panned the map');
    await press('b.circle');
    await frames(40);
    expect(find.byKey(const Key('bigMap')), findsNothing);
    expect(Pad.gameOwns.value, isTrue);
  });
}
