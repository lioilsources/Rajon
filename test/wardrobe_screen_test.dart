import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/look/cast.dart';
import 'package:rajon/core/look/recipe.dart';
import 'package:rajon/core/look/wardrobe.dart';
import 'package:rajon/l10n/app_localizations.dart';
import 'package:rajon/ui/wardrobe_screen.dart';

void main() {
  Widget app(Wardrobe w, {List<int> crew = const [], bool fresh = false}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('cs'),
    home: WardrobeScreen(wardrobe: w, crew: crew, fresh: fresh),
  );

  testWidgets('the player picks a look and the gang, and the wardrobe keeps it', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final w = Wardrobe();
    await tester.pumpWidget(app(w, fresh: true));
    await tester.pump();
    expect(find.byKey(const Key('wardrobeStart')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('look_hair_style_mohawk')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('look_hair_style_mohawk')));
    await tester.pump();
    expect(w.player(0)['hair_style'], 'mohawk');

    await tester.tap(find.byKey(const Key('wardrobeTabGang')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.enterText(find.byKey(const Key('gangName')), 'Dejvičtí');
    await tester.tap(find.byKey(const Key('gangA_4')));
    await tester.tap(find.byKey(const Key('gangEmblem_2')));
    await tester.pump();
    expect(w.gang, const GangStyle(name: 'Dejvičtí', colourA: 4, colourB: 1, emblem: 2));
    expect(find.text('Dejvičtí'), findsWidgets);
  });

  testWidgets('a crew member is dressed apart from the others', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final w = Wardrobe();
    await tester.pumpWidget(app(w, crew: [2, 5]));
    await tester.pump();
    await tester.tap(find.byKey(const Key('wardrobeTabCrew')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byKey(const Key('crewMember_5')));
    await tester.pump();
    expect(find.byKey(const Key('look_outfit_color_red')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('look_headwear_cap')).last);
    await tester.pump();
    await tester.tap(find.byKey(const Key('look_headwear_cap')).last);
    await tester.pump();
    expect(w.crewMember(5)['headwear'], 'cap');
    expect(w.crew.containsKey(2), isFalse);
    expect(w.player(0), Wardrobe.defaultPlayer);
  });

  testWidgets('picking a cast face takes its portrait and its look', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final w = Wardrobe();
    await tester.pumpWidget(app(w));
    await tester.pump();
    expect(find.byKey(const Key('wardrobeImport')), findsOneWidget);
    final mei = cast.firstWhere((m) => m.slug == 'mei');
    await tester.tap(find.byKey(const Key('face_mei')));
    await tester.pump();
    expect(w.face(0), 'mei');
    expect(w.player(0), Recipe(mei.attrs));
    await tester.tap(find.byKey(const Key('face_none')));
    await tester.pump();
    expect(w.face(0), '');
  });
}
