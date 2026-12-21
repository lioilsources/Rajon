import 'dart:math' as math;
import 'dart:ui';

import '../core/balance.dart';
import '../core/vehicle.dart';
import 'view_projection.dart';

/// Draws vehicles from above with the same projection as buildings: body,
/// glass, wheels, four lights; a bed for trucks, a turret for tanks, a deck for boats.
class VehiclePainter {
  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Path _path = Path();

  /// Game time and whether the police is after anyone: the light bars flash (set by the
  /// renderer each frame; plan Z3).
  double time = 0;
  bool siren = false;

  static const Map<VehicleKind, Color> bodyColours = {
    VehicleKind.compact: Color(0xFF6E8FA8),
    VehicleKind.sedan: Color(0xFF8C3B32),
    VehicleKind.police: Color(0xFFE6EAF0),
    VehicleKind.taxi: Color(0xFFE2B33A),
    VehicleKind.van: Color(0xFFCFCAC0),
    VehicleKind.bus: Color(0xFFB8362B),
    VehicleKind.truck: Color(0xFF3F6B4A),
    VehicleKind.lorry: Color(0xFF2E4B73),
    VehicleKind.tankSmall: Color(0xFF55603E),
    VehicleKind.tankLarge: Color(0xFF4A5236),
    VehicleKind.boat: Color(0xFFE8E2D4),
    VehicleKind.ferry: Color(0xFF5E6E78),
    VehicleKind.tram: Color(0xFFB8322B),
    VehicleKind.locomotive: Color(0xFF4F6656),
    VehicleKind.carriage: Color(0xFF66756B),
    VehicleKind.rattler: Color(0xFF8A7A5C),
    VehicleKind.sports: Color(0xFFD9462B),
  };

  /// The cream band of a tram (generic colours, no operator's livery).
  static const Color _cream = Color(0xFFE9DFC6);

  static const Color _glass = Color(0xFF1B2733);
  static const Color _tyre = Color(0xFF0E0D0C);
  static const Color _head = Color(0xFFFFF1C2);
  static const Color _tail = Color(0xFFD8322A);
  static const Color _shadow = Color(0x55000000);
  static const Color _lightOut = Color(0xFF2A2724);
  static const Color _charred = Color(0xFF2B2622);
  static const Color _mud = Color(0xFF5A4A36);
  static const Color _plate = Color(0xFF7D7F7A);

  void paint(Canvas canvas, ViewProjection v, VehicleState car) {
    final s = car.spec;
    final scale = s.boat || s.rail ? 1.0 : Balance.spriteScale;
    final l = s.length * scale / 2, w = s.width * scale / 2;
    final h = math.min(s.height, v.height * 0.4);
    final paint = car.paint;
    var body = car.wreck ? _charred : (paint != null ? Color(Balance.paints[paint]) : bodyColours[car.kind]!);
    // Dirt dulls the paint towards mud.
    if (car.dirt > 0 && !car.wreck) body = Color.lerp(body, _mud, car.dirt * 0.45)!;

    _quad(canvas, v, car, -l + 0.3, l + 0.3, -w + 0.3, w + 0.3, 0, _shadow);
    if (s.boat) {
      _boat(canvas, v, car, l, w, h, body);
      return;
    }
    if (s.rail) {
      _railCar(canvas, v, car, l, w, h, body);
      return;
    }
    // Wheels peek out at the corners.
    final wl = math.min(0.45 * scale, l * 0.2), wx = l * 0.62;
    for (final a in [wx, -wx]) {
      for (final c in [w * 0.92, -w * 0.92]) {
        _quad(canvas, v, car, a - wl, a + wl, c - 0.18 * scale, c + 0.18 * scale, 0.35, _tyre);
      }
    }
    if (s.tank) {
      _quad(canvas, v, car, -l, l, -w, -w * 0.62, h * 0.4, _tyre);
      _quad(canvas, v, car, -l, l, w * 0.62, w, h * 0.4, _tyre);
      _quad(canvas, v, car, -l * 0.9, l * 0.9, -w * 0.66, w * 0.66, h * 0.6, body);
      final c = car.local(-l * 0.1, 0);
      final r = w * 0.55 * v.scale * v.k(h);
      final cs = Offset(v.sx(c.x, h), v.sy(c.y, h));
      final tip = car.local(l * 1.25, 0);
      _stroke
        ..color = _shade(body, 0.75)
        ..strokeWidth = math.max(2, w * 0.22 * v.scale);
      canvas.drawLine(cs, Offset(v.sx(tip.x, h), v.sy(tip.y, h)), _stroke);
      canvas.drawCircle(cs, r, _fill..color = _shade(body, 1.15));
      return;
    }
    final mid = h * 0.6;
    switch (car.kind) {
      case VehicleKind.truck || VehicleKind.lorry:
        final cab = math.min(2.2 * scale, l * 0.6);
        _quad(canvas, v, car, -l, l - cab - 0.15, -w, w, mid, _shade(body, 0.55));
        _quad(canvas, v, car, -l + 0.2, l - cab - 0.35, -w + 0.2, w - 0.2, mid, const Color(0xFF6B5E4C));
        _quad(canvas, v, car, l - cab, l, -w, w, h, body);
        _quad(canvas, v, car, l - cab * 0.35, l - 0.1, -w * 0.85, w * 0.85, h, _glass);
      case VehicleKind.bus:
        _quad(canvas, v, car, -l, l, -w, w, h, body);
        _quad(canvas, v, car, -l + 0.3, l - 0.25, -w + 0.15, -w + 0.4, h, _glass);
        _quad(canvas, v, car, -l + 0.3, l - 0.25, w - 0.4, w - 0.15, h, _glass);
        _quad(canvas, v, car, l - 0.7, l - 0.1, -w * 0.85, w * 0.85, h, _glass);
      default:
        _quad(canvas, v, car, -l, l, -w, w, mid, body);
        final van = car.kind == VehicleKind.van;
        final r0 = van ? -l + 0.1 : -l * 0.42, r1 = van ? l * 0.55 : l * 0.3;
        _quad(canvas, v, car, r0, r1, -w * 0.82, w * 0.82, h, _glass);
        _quad(canvas, v, car, r0 + 0.25, r1 - 0.45, -w * 0.68, w * 0.68, h, _shade(body, 1.12));
        if (car.kind == VehicleKind.sports && !car.wreck) {
          // Twin racing stripes over the bonnet, the roof and the boot.
          _quad(canvas, v, car, -l, l, -w * 0.3, -w * 0.12, mid + 0.01, const Color(0xFFF2EEE4));
          _quad(canvas, v, car, -l, l, w * 0.12, w * 0.3, mid + 0.01, const Color(0xFFF2EEE4));
        }
        if (car.kind == VehicleKind.rattler && !car.wreck) {
          // A primer-grey door and a rust patch on the bonnet.
          _quad(canvas, v, car, -l * 0.2, l * 0.25, -w, -w * 0.55, mid + 0.01, const Color(0xFF8E8F8A));
          _quad(canvas, v, car, l * 0.45, l * 0.8, w * 0.1, w * 0.6, mid + 0.01, const Color(0xFF7A4A2A));
        }
        if (car.kind == VehicleKind.taxi) {
          _quad(canvas, v, car, -0.25, 0.25, -w * 0.3, w * 0.3, h + 0.1, const Color(0xFFFFF6D8));
        }
        if (car.kind == VehicleKind.police && !car.wreck) {
          // A blue band along the sides and a light bar on the roof.
          _quad(canvas, v, car, -l, l, -w, -w + 0.22, mid + 0.01, const Color(0xFF2F57C8));
          _quad(canvas, v, car, -l, l, w - 0.22, w, mid + 0.01, const Color(0xFF2F57C8));
          final on = siren && (time * 4).floor().isEven;
          final blue = on ? const Color(0xFF5AA0FF) : const Color(0xFF203A80);
          final red = siren && !on ? const Color(0xFFFF4A3A) : const Color(0xFF7A2020);
          _quad(canvas, v, car, -0.2, 0.2, -w * 0.6, 0, h + 0.1, blue);
          _quad(canvas, v, car, -0.2, 0.2, 0, w * 0.6, h + 0.1, red);
        }
    }
    if (car.armored) {
      _quad(canvas, v, car, -l, l, -w, -w + 0.14, mid, _plate);
      _quad(canvas, v, car, -l, l, w - 0.14, w, mid, _plate);
    }
    _damage(canvas, v, car, l, w, mid);
    // Four lights; a hit corner's light is out.
    final lw = math.min(0.32 * scale, w * 0.3);
    for (final c in [w - lw, -w + lw]) {
      final right = c > 0;
      final front = car.lightOut(right ? VehicleZone.frontRight : VehicleZone.frontLeft) || car.wreck;
      final rear = car.lightOut(right ? VehicleZone.rearRight : VehicleZone.rearLeft) || car.wreck;
      _quad(canvas, v, car, l - 0.25, l, c - lw * 0.6, c + lw * 0.6, mid, front ? _lightOut : _head);
      _quad(canvas, v, car, -l, -l + 0.2, c - lw * 0.6, c + lw * 0.6, mid, rear ? _lightOut : _tail);
    }
  }

  /// Dark patches on dented and broken zones.
  void _damage(Canvas canvas, ViewProjection v, VehicleState car, double l, double w, double z) {
    for (final zone in VehicleZone.values) {
      final st = car.zone(zone);
      if (st == ZoneState.whole) continue;
      final col = st == ZoneState.broken ? const Color(0xCC1A1715) : const Color(0x66000000);
      final (a0, a1) = switch (zone) {
        VehicleZone.frontLeft || VehicleZone.frontRight => (l * 0.55, l),
        VehicleZone.rearLeft || VehicleZone.rearRight => (-l, -l * 0.55),
        _ => (-l * 0.4, l * 0.4),
      };
      final left = zone == VehicleZone.frontLeft || zone == VehicleZone.rearLeft || zone == VehicleZone.left;
      final (c0, c1) = left ? (-w, -w * 0.35) : (w * 0.35, w);
      _quad(canvas, v, car, a0, a1, c0, c1, z + 0.02, col);
    }
  }

  /// A tram car or a train car: long body, window strips, roof; a tram has a cream band and a pantograph.
  void _railCar(Canvas canvas, ViewProjection v, VehicleState c, double l, double w, double h, Color body) {
    final tram = c.kind == VehicleKind.tram;
    final mid = h * 0.55;
    _quad(canvas, v, c, -l, l, -w, w, mid, _shade(body, 0.7));
    if (tram) {
      _quad(canvas, v, c, -l + 0.1, l - 0.1, -w, w, mid + 0.4, _cream);
    }
    _quad(canvas, v, c, -l + 0.3, l - 0.3, -w + 0.05, w - 0.05, h, body);
    _quad(canvas, v, c, -l + 0.6, l - 0.6, -w + 0.12, -w + 0.4, h + 0.01, _glass);
    _quad(canvas, v, c, -l + 0.6, l - 0.6, w - 0.4, w - 0.12, h + 0.01, _glass);
    if (c.kind == VehicleKind.locomotive) {
      _quad(canvas, v, c, l - 1.6, l - 0.3, -w * 0.8, w * 0.8, h + 0.01, _glass);
      _quad(canvas, v, c, -l + 0.3, -l + 1.6, -w * 0.8, w * 0.8, h + 0.01, _glass);
    } else if (tram) {
      _quad(canvas, v, c, -1.2, 1.2, -0.5, 0.5, h + 0.3, const Color(0xFF2A2A2A));
      _stroke
        ..color = const Color(0xFF1C1C1C)
        ..strokeWidth = math.max(1, 0.08 * v.scale);
      final a = c.local(-1, 0), b = c.local(1.6, 0);
      canvas.drawLine(
        Offset(v.sx(a.x, h + 0.3), v.sy(a.y, h + 0.3)),
        Offset(v.sx(b.x, h + 1.1), v.sy(b.y, h + 1.1)),
        _stroke,
      );
    } else {
      for (var x = -l + 2; x < l - 1; x += 2.5) {
        _quad(canvas, v, c, x, x + 0.15, -w + 0.4, w - 0.4, h + 0.01, _shade(body, 0.85));
      }
    }
    if (c.wreck) _quad(canvas, v, c, -l * 0.5, l * 0.5, -w, w, h + 0.02, const Color(0x99000000));
  }

  void _boat(Canvas canvas, ViewProjection v, VehicleState b, double l, double w, double h, Color body) {
    final ferry = b.kind == VehicleKind.ferry;
    _path.reset();
    final pts = ferry
        ? [(l, -w), (l, w), (-l, w), (-l, -w)]
        : [(l, 0.0), (l * 0.55, w), (-l, w * 0.9), (-l, -w * 0.9), (l * 0.55, -w)];
    for (var i = 0; i < pts.length; i++) {
      final p = b.local(pts[i].$1, pts[i].$2);
      final x = v.sx(p.x, h), y = v.sy(p.y, h);
      i == 0 ? _path.moveTo(x, y) : _path.lineTo(x, y);
    }
    _path.close();
    canvas.drawPath(_path, _fill..color = body);
    _stroke
      ..color = _shade(body, 0.6)
      ..strokeWidth = math.max(1, 0.15 * v.scale);
    canvas.drawPath(_path, _stroke);
    if (ferry) {
      _quad(canvas, v, b, -l + 0.6, l - 0.6, -w + 0.5, w - 0.5, h, const Color(0xFF7A6A55));
      _quad(canvas, v, b, -1.2, 1.2, w - 1.6, w - 0.4, h + 0.8, const Color(0xFFD9D2C3));
    } else {
      _quad(canvas, v, b, -l + 0.5, l * 0.4, -w + 0.35, w - 0.35, h, const Color(0xFF9B7B57));
      _quad(canvas, v, b, -l * 0.15, l * 0.2, -w * 0.55, w * 0.55, h + 0.6, _glass);
    }
  }

  /// A rectangle in the vehicle's frame at height [z].
  void _quad(
    Canvas canvas,
    ViewProjection v,
    VehicleState c,
    double a0,
    double a1,
    double c0,
    double c1,
    double z,
    Color col,
  ) {
    final p0 = c.local(a0, c0), p1 = c.local(a1, c0), p2 = c.local(a1, c1), p3 = c.local(a0, c1);
    _path
      ..reset()
      ..moveTo(v.sx(p0.x, z), v.sy(p0.y, z))
      ..lineTo(v.sx(p1.x, z), v.sy(p1.y, z))
      ..lineTo(v.sx(p2.x, z), v.sy(p2.y, z))
      ..lineTo(v.sx(p3.x, z), v.sy(p3.y, z))
      ..close();
    canvas.drawPath(_path, _fill..color = col);
  }

  static Color _shade(Color c, double f) =>
      Color.from(alpha: c.a, red: (c.r * f).clamp(0, 1), green: (c.g * f).clamp(0, 1), blue: (c.b * f).clamp(0, 1));
}
