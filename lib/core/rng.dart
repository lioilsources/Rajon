/// Deterministic 32-bit PRNG (mulberry32). The only source of randomness in the core.
///
/// Its whole state is one integer, so it saves, restores and fingerprints trivially.
class Rng {
  Rng(int seed) : state = seed & _mask;

  static const int _mask = 0xFFFFFFFF;

  int state;

  /// Next unsigned 32-bit value.
  int nextUint32() {
    state = (state + 0x6D2B79F5) & _mask;
    var t = state;
    t = _imul(t ^ (t >> 15), t | 1);
    t ^= (t + _imul(t ^ (t >> 7), t | 61)) & _mask;
    return (t ^ (t >> 14)) & _mask;
  }

  /// Uniform double in [0, 1).
  double nextDouble() => nextUint32() / 4294967296.0;

  /// Uniform integer in [0, max).
  int nextInt(int max) {
    assert(max > 0);
    return (nextDouble() * max).floor();
  }

  static int _imul(int a, int b) {
    // 32-bit multiply without relying on 64-bit overflow behaviour.
    final lo = (a & 0xFFFF) * b;
    final hi = ((a >> 16) & 0xFFFF) * b;
    return (lo + ((hi & 0xFFFF) << 16)) & _mask;
  }
}
