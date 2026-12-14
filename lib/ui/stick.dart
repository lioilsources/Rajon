import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/vec2.dart';
import '../game/palette.dart';

/// Floating stick: appears under the thumb anywhere in its area.
class FloatingStick extends StatefulWidget {
  const FloatingStick({super.key, required this.onMove});

  /// Stick vector, length 0..1, north is -y; zero when released.
  final ValueChanged<Vec2> onMove;

  @override
  State<FloatingStick> createState() => _FloatingStickState();
}

class _FloatingStickState extends State<FloatingStick> {
  int? _pointer;
  Offset? _origin;
  Offset _knob = Offset.zero;

  void _set(Offset local) {
    final d = local - _origin!;
    const r = Balance.stickRadius;
    final len = d.distance;
    final clamped = len > r ? d / len * r : d;
    final v = len / r;
    widget.onMove(v < Balance.stickDeadZone ? Vec2.zero : Vec2(clamped.dx / r, clamped.dy / r).clampedToUnit());
    setState(() => _knob = clamped);
  }

  void _release(int pointer) {
    if (pointer != _pointer) return;
    widget.onMove(Vec2.zero);
    setState(() {
      _pointer = null;
      _origin = null;
      _knob = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _origin = e.localPosition;
        _set(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer) _set(e.localPosition);
      },
      onPointerUp: (e) => _release(e.pointer),
      onPointerCancel: (e) => _release(e.pointer),
      child: CustomPaint(painter: _StickPainter(_origin, _knob), size: Size.infinite),
    );
  }
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.origin, this.knob);

  final Offset? origin;
  final Offset knob;

  @override
  void paint(Canvas canvas, Size size) {
    final o = origin;
    if (o == null) return;
    canvas.drawCircle(o, Balance.stickRadius, Paint()..color = Palette.surface.withValues(alpha: 0.45));
    canvas.drawCircle(
      o,
      Balance.stickRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.border,
    );
    canvas.drawCircle(o + knob, Balance.stickRadius * 0.42, Paint()..color = Palette.accent.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(_StickPainter old) => old.origin != origin || old.knob != knob;
}
