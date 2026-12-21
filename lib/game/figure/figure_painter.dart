/// Draws a posed figure from above (plan Z2b): parts as rounded shapes coloured by its
/// [FigureLook], a shadow and the weapon in hand. A figure small on screen is three shapes.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'figure_look.dart';
import 'figure_rig.dart';

/// What the right hand holds, as a shape (the module knows no game weapons).
enum Held { none, pistol, smg, grenade, tube, flamer, gun }

/// Below this body radius in pixels the figure is drawn with three shapes.
const double smallFigure = 5;

final Paint _fill = Paint();
final Paint _line = Paint()..strokeCap = StrokeCap.round;
const Color _shadow = Color(0x66000000);
const Color _boot = Color(0xFF26221F);
const Color _metal = Color(0xFF2B2B2E);

/// Paints [pose] at [centre] with a body radius of [r] pixels, facing [heading] (radians,
/// 0 up, clockwise).
void paintFigure(
  Canvas canvas,
  Offset centre,
  double r,
  double heading,
  FigurePose pose,
  FigureLook look, {
  Held held = Held.none,
}) {
  r *= look.size;
  final rig = Rig(look.shoulder);
  final root = pose[Joint.root];
  final up = 1 + 0.15 * pose.lift;
  // The shadow stays on the ground; a jump lifts the figure off it.
  final shade = centre.translate(r * (0.15 + 0.25 * pose.lift), r * (0.2 + 0.35 * pose.lift));
  if (r < smallFigure) {
    canvas.drawCircle(shade, r, _fill..color = _shadow);
    canvas
      ..drawCircle(centre, r, _fill..color = look.topColour)
      ..drawCircle(
        centre.translate(math.sin(heading) * r * 0.2, -math.cos(heading) * r * 0.2),
        r * 0.5,
        _fill..color = look.hat == Hat.none ? look.hairColour : look.hatColour,
      );
    return;
  }
  // Turned with the body: a shadow as wide as the shoulders (none while lying, which draws its own).
  if (pose.lying < 0.5) {
    canvas
      ..save()
      ..translate(shade.dx, shade.dy)
      ..rotate(heading)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: look.shoulder * r * 1.1, height: r * 1.3),
        _fill..color = _shadow,
      )
      ..restore();
  }
  canvas
    ..save()
    ..translate(centre.dx, centre.dy)
    ..rotate(heading + root.rot)
    ..scale(root.scale * up)
    ..translate(root.dx * r, root.dy * r);
  if (pose.lying >= 0.5) {
    _lying(canvas, r, rig, pose, look);
    canvas.restore();
    return;
  }
  Offset at(Joint j) {
    final (x, y) = rig.at(pose, j);
    return Offset(x * r, y * r);
  }

  // Legs: a foot shows only where it steps out from under the body.
  for (final j in const [Joint.legL, Joint.legR]) {
    final (hx, hy) = rig.restOf(j);
    final hip = Offset(hx * r, hy * r);
    final foot = at(j);
    if ((foot - hip).distance > r * 0.15) {
      canvas.drawLine(
        hip,
        foot,
        _line
          ..color = look.trousers
          ..strokeWidth = r * 0.46,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: foot.translate(0, -r * 0.1), width: r * 0.36, height: r * 0.5),
      _fill..color = _boot,
    );
  }
  // Arms from the shoulders to the hands; sleeves by the top.
  for (final (arm, hand) in const [(Joint.armL, Joint.handL), (Joint.armR, Joint.handR)]) {
    final s = at(arm), h = at(hand);
    final skinArm = look.top == Top.vest;
    canvas.drawLine(
      s,
      h,
      _line
        ..color = skinArm ? look.skin : (look.top == Top.tshirt ? look.skin : look.topColour)
        ..strokeWidth = r * 0.36,
    );
    if (look.top == Top.tshirt) {
      canvas.drawLine(
        s,
        Offset.lerp(s, h, 0.4)!,
        _line
          ..color = look.topColour
          ..strokeWidth = r * 0.4,
      );
    }
    canvas.drawCircle(h, r * 0.2, _fill..color = look.skin);
  }
  _held(canvas, at(Joint.handR), r, held);
  // The body.
  final torso = pose[Joint.torso];
  canvas
    ..save()
    ..translate(torso.dx * r, torso.dy * r)
    ..rotate(torso.rot)
    ..scale(torso.scale);
  final body = Rect.fromCenter(center: Offset.zero, width: look.shoulder * r, height: r * 1.05);
  canvas.drawOval(body, _fill..color = look.topColour);
  if (look.top == Top.vest) {
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: r * 0.12, height: r * 0.8),
      _fill..color = _darker(look.topColour),
    );
  }
  canvas.restore();
  _head(canvas, at(Joint.head), r, look);
  canvas.restore();
}

Color _darker(Color c) => Color.lerp(c, const Color(0xFF000000), 0.3)!;

void _head(Canvas canvas, Offset c, double r, FigureLook look) {
  final hr = r * 0.46;
  if (look.hat == Hat.hood || look.hat == Hat.scarf) {
    final cloth = look.hat == Hat.hood ? _darker(look.topColour) : look.hatColour;
    canvas
      ..drawCircle(c.translate(0, r * 0.06), hr * (look.hat == Hat.hood ? 1.3 : 1.12), _fill..color = cloth)
      ..drawCircle(c.translate(0, -r * 0.08), hr * 0.8, _fill..color = look.skin);
    _face(canvas, c, hr, look);
    return;
  }
  if (look.hair == Hair.long) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(c.dx - hr * 0.8, c.dy, hr * 1.6, hr * 1.9), Radius.circular(hr * 0.5)),
      _fill..color = look.hairColour,
    );
  }
  if (look.hair == Hair.afro) canvas.drawCircle(c.translate(0, r * 0.06), hr * 1.32, _fill..color = look.hairColour);
  canvas.drawCircle(c, hr, _fill..color = look.skin);
  switch (look.hair) {
    case Hair.short || Hair.long || Hair.ponytail:
      // Hair over the back and the crown, the face showing ahead.
      canvas.drawCircle(c.translate(0, hr * 0.28), hr * 0.92, _fill..color = look.hairColour);
      if (look.hair == Hair.ponytail) {
        canvas.drawCircle(c.translate(0, hr * 1.35), hr * 0.38, _fill..color = look.hairColour);
      }
    case Hair.mohawk:
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          // From behind the forehead over the crown to the nape.
          Rect.fromLTRB(c.dx - hr * 0.2, c.dy - hr * 0.5, c.dx + hr * 0.2, c.dy + hr * 1.1),
          Radius.circular(hr * 0.2),
        ),
        _fill..color = look.hairColour,
      );
    case Hair.afro:
      canvas.drawCircle(c.translate(0, hr * 0.25), hr * 0.9, _fill..color = look.hairColour);
    case Hair.bald:
      canvas.drawCircle(c.translate(-hr * 0.3, -hr * 0.1), hr * 0.25, _fill..color = const Color(0x33FFFFFF));
    case Hair.buzz:
      canvas.drawCircle(c.translate(0, hr * 0.2), hr * 0.88, _fill..color = look.hairColour.withValues(alpha: 0.6));
    case Hair.bun:
      canvas
        ..drawCircle(c.translate(0, hr * 0.28), hr * 0.92, _fill..color = look.hairColour)
        ..drawCircle(c.translate(0, hr * 0.55), hr * 0.42, _fill..color = _darker(look.hairColour));
  }
  _face(canvas, c, hr, look);
  switch (look.hat) {
    case Hat.cap:
      canvas
        ..drawOval(
          Rect.fromCenter(center: c.translate(0, -hr * 0.95), width: hr * 1.2, height: hr * 0.7),
          _fill..color = _darker(look.hatColour),
        )
        ..drawCircle(c.translate(0, hr * 0.1), hr * 0.95, _fill..color = look.hatColour);
    case Hat.beanie:
      canvas.drawCircle(c.translate(0, hr * 0.15), hr * 1.02, _fill..color = look.hatColour);
    case Hat.hat:
      canvas
        ..drawCircle(c.translate(0, hr * 0.1), hr * 1.55, _fill..color = _darker(look.hatColour))
        ..drawCircle(c.translate(0, hr * 0.1), hr * 0.95, _fill..color = look.hatColour);
    case Hat.beret:
      canvas.drawOval(
        Rect.fromCenter(center: c.translate(hr * 0.25, hr * 0.2), width: hr * 2.1, height: hr * 1.8),
        _fill..color = look.hatColour,
      );
    case Hat.none || Hat.hood || Hat.scarf:
  }
}

/// A beard and glasses: what shows of the face at the front of the head.
void _face(Canvas canvas, Offset c, double hr, FigureLook look) {
  if (look.beard != Beard.none) {
    final beard = look.beard == Beard.stubble ? look.hairColour.withValues(alpha: 0.45) : look.hairColour;
    final (width, depth) = switch (look.beard) {
      Beard.full => (1.5, 0.5),
      Beard.short || Beard.stubble => (1.3, 0.34),
      Beard.goatee => (0.55, 0.4),
      Beard.moustache || Beard.none => (0.9, 0.18),
    };
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, -hr * 0.82), width: hr * width, height: hr * depth),
      _fill..color = beard,
    );
  }
  if (look.glasses != Glasses.none) {
    final lens = look.glasses == Glasses.sun ? const Color(0xFF15161A) : const Color(0xFF3A3A40);
    final y = c.dy - hr * 0.62;
    if (look.glasses == Glasses.round) {
      canvas
        ..drawCircle(Offset(c.dx - hr * 0.38, y), hr * 0.22, _fill..color = lens)
        ..drawCircle(Offset(c.dx + hr * 0.38, y), hr * 0.22, _fill..color = lens);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(c.dx, y),
            width: hr * 1.5,
            height: hr * (look.glasses == Glasses.sun ? 0.36 : 0.2),
          ),
          Radius.circular(hr * 0.1),
        ),
        _fill..color = lens,
      );
    }
  }
}

/// The weapon in the right hand, pointing ahead.
void _held(Canvas canvas, Offset hand, double r, Held held) {
  if (held == Held.none) return;
  final (len, wide, back, colour) = switch (held) {
    Held.pistol => (0.75, 0.22, 0.0, _metal),
    Held.smg => (1.25, 0.26, 0.2, const Color(0xFF232326)),
    Held.grenade => (0.0, 0.34, 0.0, const Color(0xFF4F6B3A)),
    Held.tube => (2.0, 0.42, 0.9, const Color(0xFF55603F)),
    Held.flamer => (1.5, 0.3, 0.3, const Color(0xFF6A4A2E)),
    Held.gun => (1.6, 0.3, 0.3, const Color(0xFF232326)),
    Held.none => (0.0, 0.0, 0.0, _metal),
  };
  if (len == 0) {
    canvas.drawCircle(hand.translate(0, -r * 0.2), r * wide, _fill..color = colour);
    return;
  }
  final rect = Rect.fromLTRB(hand.dx - r * wide / 2, hand.dy - r * len, hand.dx + r * wide / 2, hand.dy + r * back);
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(r * 0.08, r * 0.1)), Radius.circular(r * 0.08)),
      _fill..color = _shadow,
    )
    ..drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r * 0.08)), _fill..color = colour);
  if (held == Held.flamer) {
    canvas.drawCircle(Offset(hand.dx, hand.dy - r * len), r * 0.16, _fill..color = const Color(0xFFE8842C));
  }
}

/// On its back after a fall backwards: the head away from where it faced, legs towards it.
void _lying(Canvas canvas, double r, Rig rig, FigurePose pose, FigureLook look) {
  final w = look.shoulder * r * 0.85;
  canvas.rotate(math.pi);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(-w * 0.6, -r * 1.4, w * 0.6, r * 1.8).shift(Offset(r * 0.15, r * 0.2)),
      Radius.circular(r * 0.5),
    ),
    _fill..color = _shadow,
  );
  canvas
    ..drawLine(
      Offset(-r * 0.25, r * 0.5),
      Offset(-r * 0.35, r * 1.6),
      _line
        ..color = look.trousers
        ..strokeWidth = r * 0.46,
    )
    ..drawLine(
      Offset(r * 0.25, r * 0.5),
      Offset(r * 0.35, r * 1.6),
      _line
        ..color = look.trousers
        ..strokeWidth = r * 0.46,
    )
    ..drawLine(
      Offset(-w / 2, -r * 0.3),
      Offset(-w * 0.95, -r * 0.9),
      _line
        ..color = look.top == Top.jacket ? look.topColour : look.skin
        ..strokeWidth = r * 0.36,
    )
    ..drawLine(
      Offset(w / 2, -r * 0.3),
      Offset(w * 0.95, -r * 0.9),
      _line
        ..color = look.top == Top.jacket ? look.topColour : look.skin
        ..strokeWidth = r * 0.36,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: r * 1.5),
        Radius.circular(r * 0.4),
      ),
      _fill..color = look.topColour,
    );
  _head(canvas, Offset(0, -r * 1.05), r, look);
}
