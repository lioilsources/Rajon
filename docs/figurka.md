# Figurka (plán Z2b)

Postavy shora jsou kloubové figurky z pevných dílů, bez skinningu. Postup převzatý z Mutants: póza je čistá funkce `stav, čas → póza`.

## Modul `lib/game/figure/`
Importuje jen `dart:ui`, `dart:math` a sám sebe (hlídá `test/game/figure_test.dart`), takže půjde vyjmout do balíčku.

- `figure_rig.dart`: klouby `root, legL, legR, armL, armR, handL, handR, torso, head` v pořadí kreslení; `JointPose` (posun, otočení, měřítko vůči klidové poloze v poloměrech těla), `FigurePose` (klouby, `lying` 0–1, `lift` výška skoku).
- `figure_moves.dart`: `poseFor(FigureState, t)`. Pohyby: stání (dech), chůze a běh (fáze podle ušlé dráhy, krok 1,4 m), míření, zpětný ráz, levá, pravá, kop, kotoul, skok (noha vpřed, druhá vzad, ruce od těla), omráčení, pád, ležení. Přechod mezi pohyby 80 ms.
- `figure_look.dart`: `FigureLook` (postava → šířka ramen, pleť, šest účesů čitelných shora, barva vlasů, svršek a jeho barva, kalhoty, pokrývka hlavy). `FigureLook.forId` dá chodcům a nepřátelům vzhled podle id, aby dav nebyl stejný.
- `figure_painter.dart`: díly jako zaoblené tvary, stín, zbraň v ruce (`Held`). Pod 5 px poloměru těla jen tři tvary.

## Ve světě
- `lib/game/figure_animator.dart` odvodí `FigureState` ze simulace (jen čte): kotoul, skok, omráčení a pád z `Knock`, rána ze `strike`, míření a zpětný ráz z chladnutí zbraně, jinak stání, chůze nebo běh podle rychlosti. Pamatuje si jen ušlou dráhu a začátek pohybu, kvůli kreslení.
- Čas figurek je čas simulace: při zastavení po zásahu (Z2a) figurky stojí.
- Barvy stran: nepřátelé červená bunda, policie modrá bunda a čepice, parta modrá, hráč bunda v barvě hry (do šatny Z4).

## Dílna figurek
`lib/ui/figure_lab_screen.dart`: všechny pohyby vedle sebe ve smyčce, zpomalení, jiný vzhled a jiná zbraň. V Nastavení (ne v release buildu), nebo hned po startu s `--dart-define=FIGURE_LAB=true`.

## Výkon
Rozpočet 150 figurek do 2 ms. Nahrání 150 figurek trvá v testu na Macu asi 1,3 ms za snímek. `soak_test` hlásí počet kreslených figurek (`figures`) vedle `drawMs`.

## Testy
`test/game/figure_test.dart` (póza je funkcí stavu a času, chůze podle dráhy, přechody, vzhledy), zlaté obrázky `test/game/figure_golden_test.dart` (obnovit `flutter test --update-goldens test/game/figure_golden_test.dart`; povolený rozdíl 2 % pixelů kvůli vyhlazování na jiných strojích), průchod `integration_test/movement_tour_test.dart`.
