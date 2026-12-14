import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/main.dart';

void main() {
  // Regression: the debug overlay used to be notified from render, which
  // schedules a build during paint and throws.
  testWidgets('game runs frames with the debug overlay without errors', (tester) async {
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('title')), findsNothing);
  });
}
