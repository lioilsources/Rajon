import 'package:rajon/core/rng.dart';
import 'package:test/test.dart';

void main() {
  test('matches the mulberry32 reference sequence', () {
    // Reference values from the JavaScript mulberry32 used by the prototype, seed 19.
    final r = Rng(19);
    final got = [for (var i = 0; i < 3; i++) r.nextUint32()];
    expect(got, _reference(19, 3));
  });

  test('doubles stay in [0, 1)', () {
    final r = Rng(42);
    for (var i = 0; i < 10000; i++) {
      final d = r.nextDouble();
      expect(d >= 0 && d < 1, isTrue);
    }
  });
}

/// Straight port of the JS reference with explicit 32-bit wrapping (Math.imul).
List<int> _reference(int seed, int n) {
  int imul(int a, int b) => ((a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)) & 0xFFFFFFFF;
  var a = seed & 0xFFFFFFFF;
  final out = <int>[];
  for (var i = 0; i < n; i++) {
    a = (a + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = imul(a ^ (a >> 15), 1 | a);
    t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t;
    out.add((t ^ (t >> 14)) & 0xFFFFFFFF);
  }
  return out;
}
