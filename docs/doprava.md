# Doprava a chodci (M3)

Kód je v `lib/core/traffic/`, čísla v `lib/core/balance.dart`, plán v `Prompts/01-PLAN-flutter-hanspaulka.md` §8.4 a §8.5.

## Síť

`RoadNet` vzniká při startu z grafu v `world.bin` (`docs/map-format.md`):

- **Pruh** je jeden směr úseku, odsazený vpravo a zkrácený o křižovatku. Kde se parkuje, jede auto blíž ke středu.
- **Dva pruhy na směr** (příznak 128, Evropská a další hlavní ulice): vlevo se odbočuje vlevo a otáčí, vpravo se odbočuje vpravo, rovně se jede ve svém pruhu. Když z pruhu nevede žádná povolená cesta, smí kamkoli. Hustota aut se počítá na silnici, ne na pruh. Předjíždět do protisměru jde jen z levého pruhu.
- **Fronta**: na křižovatku smí jen první čekající auto v pruhu, ostatní za ním čekají.
- **Spojka** vede křižovatkou z konce pruhu na začátek jiného (Bézierova křivka). Spojky, které se kříží nebo míří do stejného pruhu, jsou ve střetu. Otočka je jen ve slepé ulici.
- **Semafor** má dvě fáze podle směru příjezdu: zelená 12 s, žlutá 2 s, všude červená 1 s. Posun cyklu je podle čísla uzlu.
- **Chodník** je strana úseku. Na rohu navazuje na sousední chodník, pokud oba existují. Přechody spojují protější chodníky.

## Auta

Každé auto jede po pruhu a spojce, rychlost řídí model inteligentního řidiče. Odstup drží od auta před sebou, od stop čáry, od obsazeného přechodu a od stojícího vozu, který do pruhu zasahuje aspoň o půl metru.

Do křižovatky smí auto, jen když:

1. nemá červenou (na žlutou jen tehdy, když už nezastaví);
2. žádná spojka ve střetu není obsazená;
3. výjezd má místo a přechod za křižovatkou je volný;
4. nemá dát přednost nikomu, kdo se blíží.

Pořadí předností: semafor, značka (dej přednost, stop), vyšší třída silnice, levé odbočení dává přednost protijedoucím, pravidlo pravé ruky. Když na sebe čekají všichni dokola, pojede ten, kdo stojí nejdéle.

Za stojící překážkou auto po 3 s troubí. Po 7 s předjede, je-li protisměr volný, jinak čeká dál. Auto, které stojí 30 s a hráč je dál než 60 m, zmizí.

Auta vznikají v bublině 180 m kolem hráče, nová aspoň 75 m od něj, a mizí za jejím okrajem.

## Chodci

Chodí po chodnících ve třech stopách a vyhýbají se si. Na rohu jdou dál, na přechodu občas přejdou. Na semaforu čekají na červenou pro auta, jinak počkají, až auto zastaví.

Při střelbě (`Sim.alarm`) utíkají a pak se vrátí na nejbližší chodník. Řidiči: polovina ujede, polovina vystoupí a uteče. Kdo hráči ukradne auto, uteče také.

## Testy

- `test/core/traffic/traffic_scenarios_test.dart`: scénáře (1) až (6) z M3 na umělých křižovatkách.
- `test/core/traffic/city_test.dart`: počty u Vítězného náměstí, deset minut bez zácpy (scénář 7) na třech místech, chodci mimo vozovku, determinismus, krádež auta, střelba.

## Den a noc (M7a.2)

Herní den trvá `Balance.dayLength` (24 min hraní), nová hra začíná v 18:00. Tma (`Sim.darkness`) jde podle tabulky `Balance.darknessByHour`: den 0, soumrak a svítání 0,5, hluboká noc 1. V noci ubývá aut (`nightTraffic`) a chodců (`nightWalkers`) a nepřátelé i parta vidí méně daleko (`nightSight`). Barvy scény míchá `lib/game/scene_light.dart`; soumrak je původní paleta. Svítí lampy z OSM a světlomety aut, která někdo řídí. V nastavení jde den a noc vypnout: pak zůstane věčný soumrak.


## Tramvaje a vlaky (M7b)

`lib/core/traffic/rail.dart`. Z tras v mapě (`world.bin`, kolejový graf) vybere hra `Balance.tramLines` tramvajových a `trainLines` vlakových linek; každá jezdí oběma směry. Odjezdy jdou podle jízdního řádu z času hry (tramvaj po 4 min, vlak po 10 min, v noci každý druhý vynechán), první odjezd linky určuje semínko světa. Souprava vznikne jen v bublině kolem hráče a ne blíž než `railSpawnMin`, pokud zrovna nevjíždí na začátek linky, a zmizí za bublinou nebo na konci trati.

- Tramvaj má tři články, staví na každé zastávce 8 s a zazvoní. Brzdí před vším, co stojí na koleji (zaparkované auto, auto hráče, lidé), ale z plné rychlosti nezastaví na méně než asi 35 m.
- Vlak (lokomotiva a čtyři vagony) projíždí bez zastavení a nebrzdí.
- Co tramvaj nebo vlak zachytí, odhodí stranou a poškodí; lidi srazí. Tramvaj a vlak nehoří, při nule zdraví stojí jako vrak a celá souprava stojí, dokud ji hra neodklidí mimo záběr.
- Auta dopravy čekají jen na stojící soupravu a souprava na auta dopravy nečeká, takže se nikdy nezablokují navzájem.
- Železniční přejezd: závory se zavřou, když je vlak 220 m před ním, a otevřou se, když přejede; auta před zavřeným přejezdem zastaví.
- Hráč nastoupí tlačítkem Vůz do stojící tramvaje a jede jako pasažér; vystoupit jde jen ve stání (na zastávce). Řídit ji nejde. Do vlaku se nenastupuje. Uložená hra tramvaje nedrží: hráč se načte pěšky.

## Počasí a roční období (M8)
Jádro v `lib/core/weather.dart`, čísla v `Balance` (oddíl seasons and weather), plán `Prompts/05-PLAN-M8.md`.
- Kalendář: roční období trvá `seasonDays` herních dní, nová hra začíná 1. dnem podzimu. V zimě svítá později a stmívá se dřív (posun tabulky `darknessByHour` podle `winterness`), v létě naopak.
- Počasí: jasno, zataženo, déšť, bouřka, mlha a sníh. Každých `weatherStep` s se losuje další stav podle vah ročního období (sníh jen v zimě, bouřky na jaře a v létě). Starý stav do 30 s odezní a nový nastoupí. Náhoda jde z vlastního `Rng` počasí.
- Vliv na hru:
  - na mokru a na sněhu menší přilnavost (`VehiclePhysics.grip`), takže delší brzdění a smyk (`VehicleState.slide`);
  - doprava jezdí pomaleji (`TrafficHost.trafficSpeed`);
  - mlha, sněžení a déšť zkracují dohled;
  - v dešti a ve sněžení je venku méně chodců.
- Sníh zůstává ležet (`Weather.snow`) a postupně taje. Při bouřce blýská a za 1–3 s zahřmí (událost `thunder`).
- Nastavení Počasí vypnuto: pořád jasno, ale stav počasí běží dál beze vlivu. Uložená hra nese stav počasí včetně jeho `Rng`.
- Kresba (M8.2, `lib/game/weather_painter.dart`):
  - `SeasonLook` barví trávu a koruny stromů podle ročního období a přidává sníh na zem i střechy; při změně se dlaždice překreslí;
  - `WeatherPainter` kreslí déšť, vločky, mlhu a záblesk blesku;
  - zatažená obloha scénu ztmaví a mokrá silnice je tmavší.
- Na mokré silnici se lampy odrážejí jako protáhlé pruhy světla a světlomety svítí víc.
- Zvuky: hrom, smyčka deště a vítr ve sněžení nebo v bouřce (`tool/audio/make_sounds.py`). Ve videích do obchodů se smyčky deště a větru podkládají z logu (`LOOP` v `bin/video-sound.py`). Průchod na simulátoru: `integration_test/weather_tour_test.dart`.

## Auta s trasou (M9c)

`TrafficCar.route` je fronta konektorů, kterými auto projede; `_pickNext` je bere popořadě a při odbočení z trasy ji zahodí a jede náhodně dál. `Traffic.routeTo(pruh, cíl, dosah)` najde nejkratší cestu po pruzích (bez otoček, do 3 km) k pruhu, který vede do `dosah` metrů od cíle. Auto s `kept` doprava neodklízí, ani když je daleko od hráčů; uvolní ho ten, kdo ho poslal (gang po nájezdu). Takto jezdí auta gangu k nájezdu (`docs/boj.md`).
