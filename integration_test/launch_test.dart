import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/main.dart' as app;

/// Smoke test on a real device: the app reaches the title screen and the game starts.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('launches to the title screen and into the game', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byKey(const Key('title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('title')), findsNothing);
  });
}
