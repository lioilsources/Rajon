import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/figure/figure_look.dart';
import 'package:rajon/game/figure/figure_moves.dart';
import 'package:rajon/game/figure/figure_painter.dart';
import 'package:rajon/ui/figure_lab_screen.dart';

/// Golden pictures of every move (plan Z2b), mid-move, for two looks. Anti-aliasing differs a
/// little between machines, so a small share of pixels may differ.
/// Update with `flutter test --update-goldens test/game/figure_golden_test.dart`.
class _Tolerant extends LocalFileComparator {
  _Tolerant(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent < 0.02) return true;
    throw FlutterError('golden $golden differs by ${(result.diffPercent * 100).toStringAsFixed(2)} %');
  }
}

/// The middle of each move, so a blow is out and a jump is high.
double _mid(FigureMove m) => switch (m) {
  FigureMove.left || FigureMove.right => strikeTime / 2,
  FigureMove.kick => kickTime / 2,
  FigureMove.recoil => 0,
  FigureMove.roll => rollTime / 2,
  FigureMove.jump => jumpTime / 2,
  FigureMove.fall => fallTime,
  _ => 0.4,
};

void main() {
  goldenFileComparator = _Tolerant(Uri.parse('test/game/figure_golden_test.dart'));

  for (final (name, look) in [('player', const FigureLook(top: Top.jacket)), ('walker', FigureLook.forId(5))]) {
    testWidgets('every move, $name', (tester) async {
      tester.view
        ..physicalSize = const Size(1600, 160)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: const Key('strip'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final m in FigureMove.values)
                    SizedBox(
                      width: 120,
                      height: 120,
                      child: CustomPaint(painter: LabPainter(m, _mid(m), look, Held.smg)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await expectLater(find.byKey(const Key('strip')), matchesGoldenFile('goldens/figure_$name.png'));
    });
  }
}
