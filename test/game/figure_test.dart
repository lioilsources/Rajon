import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/figure/figure_look.dart';
import 'package:rajon/game/figure/figure_moves.dart';
import 'package:rajon/game/figure/figure_rig.dart';

/// The figure (plan Z2b): a pose is a function of state and time only.
void main() {
  test('a pose depends only on its state and time', () {
    for (final m in FigureMove.values) {
      final s = FigureState(m, stride: 3.3);
      expect(poseFor(s, 0.12), poseFor(s, 0.12), reason: m.name);
    }
  });

  test('the gait follows the ground covered, not the clock', () {
    const s = FigureState(FigureMove.walk, stride: 2);
    expect(poseFor(s, 0.5), poseFor(s, 3.5));
    expect(poseFor(const FigureState(FigureMove.walk, stride: 2.5), 0.5), isNot(poseFor(s, 0.5)));
  });

  test('a blow reaches out and comes back', () {
    const s = FigureState(FigureMove.left);
    expect(poseFor(s, strikeTime / 2)[Joint.handL].dy, lessThan(-1));
    expect(poseFor(s, strikeTime)[Joint.handL].dy.abs(), lessThan(0.01));
  });

  test('a new move fades in from the old one over 80 ms', () {
    const s = FigureState(FigureMove.kick, prev: FigureMove.left, prevSince: 0.1);
    expect(poseFor(s, 0), poseFor(const FigureState(FigureMove.left), 0.1));
    expect(poseFor(s, blendTime), poseFor(const FigureState(FigureMove.kick), blendTime));
  });

  test('a jump spreads the legs and lifts, a fall ends lying', () {
    final top = poseFor(const FigureState(FigureMove.jump), jumpTime / 2);
    expect(top[Joint.legL].dy, lessThan(-0.5));
    expect(top[Joint.legR].dy, greaterThan(0.5));
    expect(top.lift, greaterThan(0.5));
    expect(poseFor(const FigureState(FigureMove.fall), 1).lying, 1);
  });

  test('a crowd does not look the same, and an id always looks alike', () {
    final looks = [for (var i = 0; i < 40; i++) FigureLook.forId(i)];
    final kinds = {for (final l in looks) (l.hair, l.top, l.topColour, l.skin)};
    expect(kinds.length, greaterThan(30));
    expect(FigureLook.forId(17).topColour, FigureLook.forId(17).topColour);
    expect({for (var i = 0; i < 120; i++) FigureLook.forId(i).hair}.length, Hair.values.length);
  });

  test('the figure module needs nothing of the game', () {
    for (final f in Directory('lib/game/figure').listSync().whereType<File>()) {
      for (final line in f.readAsLinesSync().where((l) => l.startsWith('import '))) {
        expect(
          line.contains("'dart:math'") ||
              line.contains("'dart:ui'") ||
              RegExp(r"^import '[a-z_]+\.dart';").hasMatch(line),
          isTrue,
          reason: '${f.path}: $line',
        );
      }
    }
  });

  test('colours are opaque', () {
    for (final c in [...FigureLook.skins, ...FigureLook.clothes]) {
      expect(c.a, 1.0);
    }
    expect(const Color(0xFF000000).a, 1.0);
  });
}
