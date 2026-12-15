import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Regression: the debug overlay used to be notified from render, which
  // schedules a build during paint and throws.
  testWidgets('game loads the map and runs frames with the debug overlay', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    // Map loading uses real isolates and asset reads, which fake time does not drive.
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.byKey(const Key('game')), findsOneWidget);
    expect(find.byKey(const Key('minimap')), findsOneWidget);
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Let tile loads finish, then draw again with real tiles.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
  });

}
