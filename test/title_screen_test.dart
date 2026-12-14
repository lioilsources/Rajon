import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/main.dart';

void main() {
  testWidgets('title screen shows the name and a play button', (tester) async {
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('title')), findsOneWidget);
    expect(find.byKey(const Key('play')), findsOneWidget);
  });
}
