import 'dart:math' as math;
import 'dart:ui';

import '../core/look/recipe.dart';
import '../core/look/wardrobe.dart';
import 'figure/figure_look.dart';

/// How the gang shows (plan Z4 §5.2): its colours on the crew's clothes and its emblem.
abstract final class GangLook {
  /// Colours a gang can take, [gangColourCount] of them.
  static const List<Color> colours = [
    Color(0xFFC0452F),
    Color(0xFF2F3440),
    Color(0xFFE0B040),
    Color(0xFF3F78C9),
    Color(0xFF4E9A5A),
    Color(0xFF8A5FC0),
    Color(0xFFD9779E),
    Color(0xFFE8E2D2),
    Color(0xFF2E9C9A),
    Color(0xFFE07A2E),
  ];

  static Color colour(int i) => colours[i % colours.length];

  /// A crew member in the gang's colours: the top in the first; the trousers and any hat in the second.
  static FigureLook crew(Recipe recipe, GangStyle gang) => FigureLook.fromAttrs(recipe.full).copyWith(
    topColour: colour(gang.colourA),
    trousers: Color.lerp(colour(gang.colourB), const Color(0xFF000000), 0.2),
    hatColour: colour(gang.colourB),
  );

  /// The rival gang's jackets, "Fialová ruka" (M9c): purple, or red when the player's gang
  /// already wears purple, so the sides never look alike.
  static Color rivalColour(GangStyle player) =>
      player.colourA == rivalClash ? const Color(0xFFC8372D) : const Color(0xFF6C5BD6);

  /// The player's colour that clashes with the rival's purple.
  static const int rivalClash = 5;

  /// A rival gang member: a look of their own in the rival's jacket, dark trousers and
  /// for some a scarf in the gang's colour.
  static FigureLook rival(int id, GangStyle player) {
    final c = rivalColour(player);
    return FigureLook.forId(id).copyWith(
      top: Top.jacket,
      topColour: c,
      trousers: const Color(0xFF1C1B22),
      hat: id % 3 == 0 ? Hat.scarf : null,
      hatColour: c,
    );
  }

  /// The rival's emblem, an open hand, filling a circle of radius [r] round [c].
  static void paintHand(Canvas canvas, Offset c, double r, Color colour) {
    final paint = Paint()
      ..color = colour
      ..isAntiAlias = true;
    RRect bar(double x0, double y0, double x1, double y1) => RRect.fromRectAndRadius(
      Rect.fromLTRB(c.dx + x0 * r, c.dy + y0 * r, c.dx + x1 * r, c.dy + y1 * r),
      Radius.circular(0.11 * r),
    );
    canvas.drawRRect(bar(-0.5, -0.1, 0.42, 0.85), paint);
    for (final (x, top) in const [(-0.5, -0.7), (-0.25, -0.92), (0.0, -0.95), (0.23, -0.8)]) {
      canvas.drawRRect(bar(x, top, x + 0.19, 0.1), paint);
    }
    canvas
      ..save()
      ..translate(c.dx + 0.42 * r, c.dy + 0.35 * r)
      ..rotate(-0.7)
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(-0.1 * r, -0.55 * r, 0.1 * r, 0.05 * r), Radius.circular(0.1 * r)),
        paint,
      )
      ..restore();
  }

  /// Draws emblem [index] filling a circle of radius [r] round [c].
  static void paintEmblem(Canvas canvas, Offset c, double r, int index, Color colour) {
    final paint = Paint()
      ..color = colour
      ..isAntiAlias = true;
    Path poly(List<(double, double)> pts) {
      final p = Path()..moveTo(c.dx + pts[0].$1 * r, c.dy + pts[0].$2 * r);
      for (final (x, y) in pts.skip(1)) {
        p.lineTo(c.dx + x * r, c.dy + y * r);
      }
      return p..close();
    }

    switch (index % gangEmblemCount) {
      case 0: // star
        canvas.drawPath(
          poly([
            for (var k = 0; k < 10; k++)
              (
                math.sin(k * math.pi / 5) * (k.isEven ? 0.95 : 0.4),
                -math.cos(k * math.pi / 5) * (k.isEven ? 0.95 : 0.4),
              ),
          ]),
          paint,
        );
      case 1: // crown
        canvas.drawPath(
          poly([(-0.85, 0.55), (-0.85, -0.45), (-0.42, 0.0), (0.0, -0.7), (0.42, 0.0), (0.85, -0.45), (0.85, 0.55)]),
          paint,
        );
      case 2: // lightning bolt
        canvas.drawPath(
          poly([(0.2, -0.95), (-0.55, 0.12), (-0.05, 0.12), (-0.25, 0.95), (0.55, -0.15), (0.05, -0.15)]),
          paint,
        );
      case 3: // diamond
        canvas.drawPath(poly([(0.0, -0.95), (0.7, 0.0), (0.0, 0.95), (-0.7, 0.0)]), paint);
      case 4: // ring with a dot
        canvas
          ..drawCircle(
            c,
            r * 0.72,
            Paint()
              ..color = colour
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.28,
          )
          ..drawCircle(c, r * 0.2, paint);
      case 5: // cross
        canvas
          ..drawRect(Rect.fromCenter(center: c, width: r * 0.5, height: r * 1.8), paint)
          ..drawRect(Rect.fromCenter(center: c, width: r * 1.8, height: r * 0.5), paint);
      case 6: // arrow up
        canvas.drawPath(
          poly([(0.0, -0.95), (0.8, -0.1), (0.28, -0.1), (0.28, 0.9), (-0.28, 0.9), (-0.28, -0.1), (-0.8, -0.1)]),
          paint,
        );
      default: // three waves
        final stroke = Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.24;
        for (final dy in const [-0.55, 0.0, 0.55]) {
          final p = Path()..moveTo(c.dx - 0.8 * r, c.dy + dy * r);
          for (var k = 0; k < 4; k++) {
            final x0 = -0.8 + k * 0.4;
            p.quadraticBezierTo(
              c.dx + (x0 + 0.2) * r,
              c.dy + (dy + (k.isEven ? -0.25 : 0.25)) * r,
              c.dx + (x0 + 0.4) * r,
              c.dy + dy * r,
            );
          }
          canvas.drawPath(p, stroke);
        }
    }
  }
}
