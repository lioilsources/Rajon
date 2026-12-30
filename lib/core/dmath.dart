import 'dart:typed_data';

/// Transcendental functions that give bit-identical results on every platform
/// (plan Z6b, step 0).
///
/// `dart:math` calls the system C library, and Android's differs from glibc,
/// Windows and Apple in the last bit, which is enough to split a lockstep game.
/// These use only `+ - * /` and rounding, which IEEE 754 fixes exactly. The
/// polynomials are the ones of fdlibm (Sun Microsystems, freely distributable).
///
/// The core uses these instead of `math.sin`, `math.cos`, `math.atan2`,
/// `math.exp` and `math.pow`; `test/core/purity_test.dart` checks it.
abstract final class DMath {
  static const double pi = 3.1415926535897931160e+00;
  static const double _piLo = 1.2246467991473531772e-16;
  static const double _halfPi = 1.57079632679489655800e+00;

  // ------------------------------------------------------------------ sin, cos

  static const double _invPio2 = 6.36619772367581382433e-01;
  static const double _pio2Hi = 1.57079632673412561417e+00; // 33 bits: k * hi is exact
  static const double _pio2Lo = 6.07710050650619224932e-11;

  static const double _s1 = -1.66666666666666324348e-01;
  static const double _s2 = 8.33333333332248946124e-03;
  static const double _s3 = -1.98412698298579493134e-04;
  static const double _s4 = 2.75573137070700676789e-06;
  static const double _s5 = -2.50507602534068634195e-08;
  static const double _s6 = 1.58969099521155010221e-10;

  static const double _c1 = 4.16666666666666019037e-02;
  static const double _c2 = -1.38888888888741095749e-03;
  static const double _c3 = 2.48015872894767294178e-05;
  static const double _c4 = -2.75573143513906633035e-07;
  static const double _c5 = 2.08757232129817482790e-09;
  static const double _c6 = -1.13596475577881948265e-11;

  /// sin on |x| <= pi/4.
  static double _kSin(double x) {
    final z = x * x;
    final r = _s2 + z * (_s3 + z * (_s4 + z * (_s5 + z * _s6)));
    return x + z * x * (_s1 + z * r);
  }

  /// cos on |x| <= pi/4.
  static double _kCos(double x) {
    final z = x * x;
    final r = z * (_c1 + z * (_c2 + z * (_c3 + z * (_c4 + z * (_c5 + z * _c6)))));
    final hz = 0.5 * z;
    final w = 1.0 - hz;
    return w + (((1.0 - w) - hz) + z * r);
  }

  /// Quarter turns in x and the rest in [-pi/4, pi/4]. Accurate while
  /// |x| < 2^20 * pi/2, far beyond anything the game turns or counts.
  static (int, double) _reduce(double x) {
    final k = (x * _invPio2).roundToDouble();
    final r = (x - k * _pio2Hi) - k * _pio2Lo;
    return (k.toInt() & 3, r);
  }

  static double sin(double x) {
    if (!x.isFinite) return double.nan;
    final (n, r) = _reduce(x);
    return switch (n) {
      0 => _kSin(r),
      1 => _kCos(r),
      2 => -_kSin(r),
      _ => -_kCos(r),
    };
  }

  static double cos(double x) {
    if (!x.isFinite) return double.nan;
    final (n, r) = _reduce(x);
    return switch (n) {
      0 => _kCos(r),
      1 => -_kSin(r),
      2 => -_kCos(r),
      _ => _kSin(r),
    };
  }

  // ------------------------------------------------------------- atan, atan2

  static const List<double> _atanHi = [
    4.63647609000806093515e-01,
    7.85398163397448278999e-01,
    9.82793723247329054082e-01,
    1.57079632679489655800e+00,
  ];
  static const List<double> _atanLo = [
    2.26987774529616870924e-17,
    3.06161699786838301793e-17,
    1.39033110312309984516e-17,
    6.12323399573676603587e-17,
  ];
  static const List<double> _aT = [
    3.33333333333329318027e-01,
    -1.99999999998764832476e-01,
    1.42857142725034663711e-01,
    -1.11111104054623557880e-01,
    9.09088713343650656196e-02,
    -7.69187620504482999495e-02,
    6.66107313738753120669e-02,
    -5.83357013379057348645e-02,
    4.97687799461593236017e-02,
    -3.65315727442169155270e-02,
    1.62858201153657823623e-02,
  ];

  static double atan(double x) {
    if (x.isNaN) return x;
    final neg = x.isNegative;
    var a = x.abs();
    if (a > 7.378697629483821e19) return neg ? -_halfPi : _halfPi; // 2^66
    int id;
    if (a < 0.4375) {
      id = -1;
    } else if (a < 0.6875) {
      id = 0;
      a = (2.0 * a - 1.0) / (2.0 + a);
    } else if (a < 1.1875) {
      id = 1;
      a = (a - 1.0) / (a + 1.0);
    } else if (a < 2.4375) {
      id = 2;
      a = (a - 1.5) / (1.0 + 1.5 * a);
    } else {
      id = 3;
      a = -1.0 / a;
    }
    final z = a * a;
    final w = z * z;
    final s1 = z * (_aT[0] + w * (_aT[2] + w * (_aT[4] + w * (_aT[6] + w * (_aT[8] + w * _aT[10])))));
    final s2 = w * (_aT[1] + w * (_aT[3] + w * (_aT[5] + w * (_aT[7] + w * _aT[9]))));
    if (id < 0) return x - x * (s1 + s2);
    final r = _atanHi[id] - ((a * (s1 + s2) - _atanLo[id]) - a);
    return neg ? -r : r;
  }

  /// atan2 with the IEEE signed-zero cases, like `math.atan2`.
  static double atan2(double y, double x) {
    if (y.isNaN || x.isNaN) return double.nan;
    if (y == 0) {
      if (x > 0 || (x == 0 && !x.isNegative)) return y;
      return y.isNegative ? -pi : pi;
    }
    if (x == 0) return y > 0 ? _halfPi : -_halfPi;
    if (x.isInfinite || y.isInfinite) return _atan2Inf(y, x);
    final z = atan((y / x).abs());
    if (x > 0) return y > 0 ? z : -z;
    return y > 0 ? pi - (z - _piLo) : (z - _piLo) - pi;
  }

  static double _atan2Inf(double y, double x) {
    if (y.isInfinite && x.isInfinite) {
      final q = x > 0 ? pi / 4 : 3 * pi / 4;
      return y > 0 ? q : -q;
    }
    if (y.isInfinite) return y > 0 ? _halfPi : -_halfPi;
    // x infinite, y finite.
    if (x > 0) return y.isNegative ? -0.0 : 0.0;
    return y.isNegative ? -pi : pi;
  }

  // ---------------------------------------------------------------------- exp

  static const double _ln2Hi = 6.93147180369123816490e-01;
  static const double _ln2Lo = 1.90821492927058770002e-10;
  static const double _invLn2 = 1.44269504088896338700e+00;
  static const double _p1 = 1.66666666666666019037e-01;
  static const double _p2 = -2.77777777770155933842e-03;
  static const double _p3 = 6.61375632143793436117e-05;
  static const double _p4 = -1.65339022054652515390e-06;
  static const double _p5 = 4.13813679705723846039e-08;

  static final ByteData _bits = ByteData(8);

  /// 2^k for a normal exponent.
  static double _pow2(int k) {
    _bits.setInt64(0, (k + 1023) << 52);
    return _bits.getFloat64(0);
  }

  static double exp(double x) {
    if (x.isNaN) return x;
    if (x > 709.78) return double.infinity;
    if (x < -745.13) return 0.0;
    if (x.abs() < 3.725290298461914e-9) return 1.0 + x; // 2^-28
    final k = (x * _invLn2).roundToDouble();
    final hi = x - k * _ln2Hi;
    final lo = k * _ln2Lo;
    final r = hi - lo;
    final t = r * r;
    final c = r - t * (_p1 + t * (_p2 + t * (_p3 + t * (_p4 + t * _p5))));
    final y = 1.0 - ((lo - (r * c) / (2.0 - c)) - hi);
    final n = k.toInt();
    // Split the scale so a subnormal or near-overflow result stays exact.
    if (n < -1021) return y * _pow2(n + 1000) * _pow2(-1000);
    if (n > 1023) return y * _pow2(n - 1) * 2.0;
    return y * _pow2(n);
  }

  /// x to a whole power by repeated squaring: exact steps, the same everywhere.
  static double powInt(double x, int n) {
    if (n < 0) return 1.0 / powInt(x, -n);
    var result = 1.0;
    var b = x;
    var e = n;
    while (e > 0) {
      if (e & 1 == 1) result *= b;
      b *= b;
      e >>= 1;
    }
    return result;
  }
}
