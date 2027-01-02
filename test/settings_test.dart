import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/game/input_scheme.dart';
import 'package:rajon/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Separate file: the map load is cached per process and bound to the first test's zone.
void main() {
  testWidgets('scheme switch is saved and scheme B shows two sticks', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Settings.load();
    await tester.pumpWidget(const RajonApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B: two sticks'));
    await tester.pumpAndSettle();
    expect(Settings.scheme.value, InputScheme.b);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('input_scheme'), 'b');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    for (var i = 0; i < 100 && find.byKey(const Key('game')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.byKey(const Key('game')), findsOneWidget);
    expect(find.byKey(const Key('stick')), findsWidgets);
    expect(find.byKey(const Key('aimStick')), findsOneWidget);
    expect(find.byKey(const Key('btnVehicle')), findsOneWidget);
    await Settings.setScheme(InputScheme.a);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byKey(const Key('aimStick')), findsNothing);
  });

  test('camera zoom clamps, persists and steps round', () async {
    SharedPreferences.setMockInitialValues({});
    await Settings.load();
    expect(Settings.zoom.value, Balance.zoomDefault);
    await Settings.setZoom(9);
    expect(Settings.zoom.value, Balance.zoomMax);
    await Settings.nextZoomStep();
    expect(Settings.zoom.value, Balance.zoomSteps.first);
    await Settings.nextZoomStep();
    await Settings.load();
    expect(Settings.zoom.value, Balance.zoomSteps[1], reason: 'kept');
    await Settings.setZoom(Balance.zoomDefault);
  });

  test('building height setting defaults, clamps and persists', () async {
    SharedPreferences.setMockInitialValues({});
    await Settings.load();
    expect(Settings.buildingHeight.value, Balance.maxDrawHeightFactor);
    await Settings.setBuildingHeight(5);
    expect(Settings.buildingHeight.value, Balance.maxDrawHeightFactorMax);
    SharedPreferences.setMockInitialValues({'building_height': 0.35});
    await Settings.load();
    expect(Settings.buildingHeight.value, 0.35);
    await Settings.setBuildingHeight(Balance.maxDrawHeightFactor);
  });
}
