import 'dart:math' as math;
import 'dart:typed_data';

import 'package:rajon/core/dmath.dart';
import 'package:test/test.dart';

String bits(double v) => (ByteData(8)..setFloat64(0, v)).getUint64(0).toRadixString(16).padLeft(16, '0');

/// Close to the platform result: within a few units in the last place.
Matcher near(double want) => closeTo(want, 4e-16 * math.max(1, want.abs()));

void main() {
  final samples = [
    for (var i = -2000; i <= 2000; i++) i * 0.0137,
    for (var i = 0; i < 200; i++) i * 157.3 - 15000,
    0.0,
    -0.0,
    1e-9,
    -1e-9,
    math.pi,
    -math.pi,
    math.pi / 2,
    math.pi / 4,
    1e5,
  ];

  test('sin and cos match dart:math within an ulp or two', () {
    for (final x in samples) {
      expect(DMath.sin(x), near(math.sin(x)), reason: 'sin($x)');
      expect(DMath.cos(x), near(math.cos(x)), reason: 'cos($x)');
    }
  });

  test('atan2 matches dart:math, signed zeros and infinities included', () {
    final vs = [-7.5, -1.0, -0.3, -0.0, 0.0, 0.3, 1.0, 7.5, 1e-12, 1e12, double.infinity, double.negativeInfinity];
    for (final y in vs) {
      for (final x in vs) {
        final want = math.atan2(y, x);
        final got = DMath.atan2(y, x);
        expect(got, near(want), reason: 'atan2($y, $x)');
        if (want == 0) expect(got.isNegative, want.isNegative, reason: 'sign of atan2($y, $x)');
      }
    }
    for (final x in samples) {
      expect(DMath.atan2(x, 1.7), near(math.atan2(x, 1.7)));
      expect(DMath.atan2(-1.3, x), near(math.atan2(-1.3, x)));
    }
  });

  test('exp matches dart:math', () {
    for (final x in [for (var i = -700; i <= 700; i++) i * 1.013, 0.0, 1e-10, -1e-10, -0.016, -745.0, 709.7]) {
      final want = math.exp(x);
      expect(DMath.exp(x), closeTo(want, 4e-16 * want + 1e-320), reason: 'exp($x)');
    }
    expect(DMath.exp(800), double.infinity);
    expect(DMath.exp(-800), 0);
  });

  test('powInt is repeated multiplication', () {
    expect(DMath.powInt(1.35, 0), 1);
    expect(DMath.powInt(1.35, 3), 1.35 * 1.35 * 1.35);
    expect(DMath.powInt(0.5, 4), 0.0625);
    expect(DMath.powInt(2, -2), 0.25);
  });

  // The exact bits, the same on every platform: if one of these changes on a
  // device, the arithmetic itself differs there and lockstep cannot work.
  test('pinned results are bit for bit', () {
    expect(bits(DMath.sin(1)), '3feaed548f090cee');
    expect(bits(DMath.cos(1)), '3fe14a280fb5068c');
    expect(bits(DMath.atan2(0.6, -0.8)), '4003fc176b7a8560');
    expect(bits(DMath.exp(1)), '4005bf0a8b14576a');
  });
}
