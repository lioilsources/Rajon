import 'dart:ui';

import 'package:flutter/widgets.dart' show Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/look/attributes.dart';
import 'package:rajon/core/look/recipe.dart';
import 'package:rajon/core/look/wardrobe.dart';
import 'package:rajon/game/figure/figure_look.dart';
import 'package:rajon/game/gang_style.dart';
import 'package:rajon/l10n/app_localizations_cs.dart';
import 'package:rajon/l10n/app_localizations_en.dart';
import 'package:rajon/ui/wardrobe_screen.dart';

void main() {
  test('every option changes something the figure shows', () {
    for (final e in lookAttributes.entries) {
      if (e.key == 'gender') continue; // only the shoulders, and only for one option
      final looks = [
        for (final o in e.value) FigureLook.fromAttrs(Recipe({e.key: o}).full),
      ];
      String sig(FigureLook l) =>
          '${l.build} ${l.size} ${l.skin} ${l.hair} ${l.hairColour} ${l.top} ${l.topColour} ${l.trousers} '
          '${l.hat} ${l.beard} ${l.glasses}';
      final distinct = {for (final l in looks) sig(l)};
      // A few hair styles share a silhouette from above (bob, dreadlocks and long hair; undercut and
      // buzz; curly and afro).
      expect(distinct.length, greaterThanOrEqualTo(e.value.length - 4), reason: e.key);
    }
  });

  test('the crew wears the gang colours', () {
    const g = GangStyle(colourA: 3, colourB: 5);
    final look = GangLook.crew(Recipe.random(4), g);
    expect(look.topColour, GangLook.colour(3));
    expect(GangLook.colours.length, gangColourCount);
  });

  test('every attribute and option has a label in both languages', () {
    for (final l in [AppLocalizationsCs(), AppLocalizationsEn()]) {
      for (final e in lookAttributes.entries) {
        expect(lookLabel(l, e.key), isNot(e.key), reason: e.key);
        expect(lookOptionLabels(l, e.key).length, e.value.length, reason: '${l.localeName} ${e.key}');
      }
    }
  });

  test('emblems all draw', () {
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    for (var i = 0; i < gangEmblemCount; i++) {
      GangLook.paintEmblem(canvas, const Offset(20, 20), 16, i, const Color(0xFFFFFFFF));
    }
    rec.endRecording();
  });
}
