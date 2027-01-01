# Plán Z: aby to byla větší zábava

Navazuje na v0.8.0-alpha (zvuky `08-PLAN-zvuk.md`, kamera a širší silnice). Vstupy z 18. 12. 2026:

- připomínky testera k alfě 0.7 (§1, přepsané do bodů);
- Olin: přizpůsobení gangu a postavy podle repa Avatar, pořádný pohyb postavy („Zelda-like“), inspirace figurkami v repu Mutants;
- co zbylo v backlogu (`01-PLAN-flutter-hanspaulka.md` §12, `06-PLAN-M9.md` §8): kanalizace, Zoo a společníci, příběh vil, hádanky, multiplayer.

Plán je psaný pro implementaci po krocích („implementuj Z1 podle plánu“). Každý krok je jeden PR. Co je v §11 rozhodnuté, se při implementaci znovu neotvírá.

## 0. Pravidla pro implementaci

- Invarianty z `CLAUDE.md` platí: jádro `lib/core` je čistý Dart a deterministické (náhoda jen z `Rng`, krok 60 Hz), čísla jen v `balance.dart`, kresba stav jen čte, texty přes ARB (cs, en).
- Gate před pushem: `flutter analyze && flutter test`, po změně mapy i `pytest tool/map/tests`. Android se ověřuje v CI.
- Každý krok má test jádra, který na starém kódu neprojde, a průchod `integration_test/<krok>_tour_test.dart` se značkami `SHOT`.
- Změna uloženého stavu zvedá `Sim.saveVersion` a starší uložení se musí načíst.
- `dart format -l 120` jen na dotčené soubory; `traffic.dart`, `map_style.dart` a `city_test.dart` se neformátují.
- Efekty pocitu (zastavení snímku, otřes kamery, částice) patří do kresby, ne do simulace.
- Po každém kroku doplnit `docs/` (`boj.md`, nové `pohyb.md`, `policie.md`) a tabulku v §10.

## 1. Co tester napsal a kam to patří

| Připomínka | Stav dnes | Krok |
|---|---|---|
| Zvětšit silnice asi o třetinu vůči autům | hotovo ve v0.8.0 (obytná ulice 8 m místo 6, hlavní 2 pruhy na směr); tester psal k 0.7, ověřit u něj | — |
| Jasné hranice domů a zdí, textury | ploty a zdi jsou tenké čáry, dům nemá obrys | Z1 |
| Ukazatel zbraní, zbraň vidět v ruce | HUD ukazuje jen jméno vybrané zbraně; postava je kolečko | Z1 (lišta), Z2 (ruka) |
| Skok má být vidět (nohy od sebe, ruce do stran) | skok mění jen polohu | Z2 |
| Pěstní souboje, kopání, omráčení po souboji | není | Z2 |
| Policie: uplatit, oblbnout, vzdát se, utéct; drobnosti v oblíbené čtvrti projdou | policie není vůbec | Z3 |
| Pokuty za rychlost, tachometr, řazení | není | Z1 (tachometr), Z3 (pokuty); řazení jen zvukem, §11 |
| Záporná pověst čtvrti, napravit ji jde jen něčím velkým | vliv 0–100, sám se vrací k 20 | Z3 |
| Postih za zabití NPC | není | Z3 |
| Víc benzínu, víc pump | 3 pumpy, nádrž 100 | Z1 |
| Zpomalují některé povrchy auto? | ano: mimo silnici a chodník auto táhne hůř; zapsat do nápovědy | Z1 |
| Zvuky civilistů | hotovo ve v0.8.0 (křik, pokřiky, troubení) | — |
| Pokřiky gangsterů („Hej!“, „Výpal!“) | nepřátelé mlčí | Z5 |
| Rychlejší auta, poškození motoru u rachotin | motor nemá vlastní poškození | Z5 |
| Lepší zásobníky (větší, rychlejší); bez rozbíjení zbraní | zbraně mají stupně II a III, zásobníky nejsou | Z5 |
| Hra za špiona: hráč k nerozeznání od NPC, tiché zabití, schovaná zbraň | není | Z2 (tichý zásah), Z6 (režim) |
| Režimy: deathmatch, týmy, vlajka, domination, search and destroy, co-op mise, volná jízda, pevnost, policajti a zloději | jádro je na víc hráčů připravené, síť není | Z6 |
| Vlézt do budov (loupež) | budovy jsou plné | Z6, zjednodušeně §7.4 |
| Příběh: zátah na gang, útěk, výběr nové čtvrti; rozšíření mapy až po Únětice | mapa 3,8 × 4,0 km | Z7 |

## 2. Z1: čitelnost (rychlé opravy)

Jeden PR, vydání v0.8.1-alpha. Nic z toho nemění pravidla hry kromě paliva.

1. **Lišta zbraní** (`lib/ui/hud.dart`, nový `lib/ui/weapon_icon.dart`): řada slotů pro `handWeapons`, každý s kreslenou siluetou (`CustomPainter`, žádné bitmapy), počtem nábojů a tečkami stupně. Vybraný slot je zvýrazněný, prázdný šedý. Ťuknutí slot vybere; klávesy a ovladač fungují dál. Ve voze se zbraní ukáže i zbraň vozu.
2. **Zbraň v ruce**: `_drawPerson` dostane `WeaponKind? held` a nakreslí tvar zbraně před postavou (pistole krátká, samopal delší, raketomet tlustá trubka, plamenomet s nádrží). Platí pro hráče, partu i nepřátele. V Z2 to převezme figurka.
3. **Hrany**:
   - dům: tmavý obrys půdorysu u země a světlá hrana střechy;
   - zeď a plot: dvojnásobná tloušťka, stín, zeď plná, plot přerušovaný;
   - obrubník: světlá linka mezi vozovkou a chodníkem.
   Kde na to dlaždice nemají data, doplní je `tool/map` a zvedne se verze dlaždic.
4. **Tachometr** ve `StatusHud`: km/h s obloukem. Nad limitem úseku zčervená (`Balance.speedLimit` podle třídy silnice; pokuty až v Z3).
5. **Palivo**:
   - pumpy: všechny `amenity=fuel` z OSM ve výřezu plus ruční doplnění v `overrides.yaml`, aby z každé čtvrti byla pumpa do 1,2 km (test stavby mapy);
   - spotřeba všech vozů o čtvrtinu níž;
   - **kanystr**: zboží na pumpě; hráč nese nejvýš jeden a dolije 35, když nasedne do auta s méně než polovinou nádrže (bez nového tlačítka; nález na mapě se nedělá);
   - pod 15 % paliva varování a šipka k nejbližší pumpě.
6. Nápověda: sekce Tipy v Nastavení (mimo silnici auto zpomaluje, kanystr, tachometr, klávesy 1–5).

Testy: widget test lišty, test kanystru v jádře, počet a dosah pump ve stavbě mapy. Průchod `readability_tour_test.dart`.

## 3. Z2: pohyb, rvačka a figurka

Cíl: ovládání postavy má být radost samo o sobě. „Zelda-like“ tu znamená: okamžitá odezva, úskok, rána zblízka s citelným dopadem, zaměření na soupeře a postava, na které je vidět, co dělá.

### 3.1 Kde to vyvíjet

V tomhle repu, ne v samostatném projektu. Pocit z pohybu závisí na kameře, měřítku, kolizích a boji Rajónu; samostatná hříčka by se ladila proti světu, který neexistuje. Oddělení zajistí modul a zkušební obrazovka:

- `lib/game/figure/` nesmí importovat `Sim`, Flame ani mapu, jen `dart:ui` a `vector_math`. Tak půjde později vyjmout do balíčku pro další hry.
- **Dílna figurek** (`lib/ui/figure_lab_screen.dart`, v Nastavení pod laděním a přes `--dart-define=FIGURE_LAB=true`): přehraje každý pohyb a každý vzhled, zpomalí čas, přepne zbraň. Obdoba „puppet mode“ v Mutants.

### 3.2 Co převzít z Mutants

Mutants mají kloubové figurky z pevných dílů bez skinningu a pohyby jako funkce času (`app/lib/ui/figure/figure_moves.dart`: `JointPose` s rotací, posunem a měřítkem, skládání `then`, slovník pohybů podle dílů). Přebírá se **postup**, ne vykreslení:

- stejná myšlenka kloubů a skládání póz, jen ve 2D pohledu shora;
- pohyb je čistá funkce `stav, čas → póza`, takže jde testovat bez obrazovky;
- slovník pojmenovaných pohybů a zkušební obrazovka.

3D přes `flutter_scene` do světa Rajónu nepatří: Mutants změřili 2 figurky po 21 000 trojúhelnících na 60 fps, Rajón kreslí přes sto postav naráz a vychází i pro Windows a Linux, kde je potřeba podporu Flutter GPU teprve ověřit. 3D zůstává možností pro obrazovku šatny (Z4, §5.5).

### 3.3 Z2a: jádro pohybu a rvačky (PR 1)

Hotovo, popis v `docs/boj.md` (Pohyb a rvačka). Odchylky: úskok zůstal na `PlayerIntent.jump` (jedno tlačítko, jádro rozhodne), pěsti jsou slot 0 lišty `weaponSlots`, obchody dál indexují `handWeapons`.

Čísla v nové sekci `movement` v `balance.dart`, logika v `lib/core/combat/`.

- **Rozjezd a zastavení**: postava má rychlost, plné tempo za 0,12 s, stojí za 0,08 s. Sprint přidržením, 1,5× rychlost, výdrž 4 s, pak se dobíjí.
- **Úskok** (`PlayerIntent.roll`, jedno tlačítko se skokem): na zemi kotoul 4 m za 0,35 s, prvních 0,2 s postavu nic nezasáhne, pauza 0,6 s. U břehu s lodí v dosahu a přes nízkou překážku tlačítko skáče jako dosud.
- **Rána zblízka**: `WeaponKind.fists` je vždy ve slotu 0 a nepotřebuje náboje. Kombinace levá, pravá, kop (poškození 12, 12, 22; dosah 1,4 m, výseč 100°). Se střelnou zbraní v ruce útok do 1,2 m udeří pažbou.
- **Odhození a omráčení**: zásah zblízka, výbuch a náraz auta v malé rychlosti dají impuls a `stunLeft` (0,5 s, po kopu 1,2 s a pád). Platí pro hráče, nepřátele, partu i chodce. Omráčený nejedná.
- **Tichý zásah**: úder zezadu (do 60° od zad) do toho, kdo o hráči neví, ho složí hned a bez poplachu. Základ pro policii (Z3) a režim špiona (Z6).
- **Zaměření**: při útoku se postava natočí k nejbližšímu soupeři ve výseči 60°. Na ovladači držení L2 soupeře zamkne a kamera drží oba v záběru.
- **Nepřátelé** bez nábojů nebo do 2 m přejdou na pěsti. Chodce jde odstrčit.
- Kresba: zastavení figurky na 3 snímky při zásahu, otřes kamery, prach při kotoulu. Vibrace a zvuk přes `feedback.dart`.

Testy `test/core/movement_test.dart`: doba rozjezdu, nezranitelnost v kotoulu, kombinace, omráčení, tichý zásah bez poplachu, determinismus.

### 3.4 Z2b: figurka (PR 2)

- `figure_rig.dart`: klouby `root, torso, head, armL, armR, handL, handR, legL, legR`, každý s výškou pro pořadí kreslení.
- `figure_moves.dart`: `FigurePose poseFor(FigureState s, double t)`. Stavy: stání (dech), chůze a běh (fáze kroku podle ujeté dráhy, ne podle času), míření, zpětný ráz, levá, pravá, kop, kotoul, skok (jedna noha vpřed, druhá vzad, ruce od těla), omráčení, pád, ležení. Přechody 80 ms.
- `figure_painter.dart`: díly jako zaoblené tvary podle `FigureLook` (§5.1), stín, zbraň v ruce. Malá figurka na obrazovce se kreslí třemi tvary. Rozpočet: 150 figurek do 2 ms na iPhonu 12, měří `soak_test`.
- `world_renderer.dart`: `_drawPerson` nahradí figurka; `FigureState` se odvodí ze stavu simulace (jen čtení).
- Chodci a nepřátelé dostanou vzhled z generátoru podle svého id (barvy oblečení, vlasy, postava), aby dav nebyl stejný. To je předpoklad režimu špiona.

Testy: zlaté obrázky pohybů (`test/game/figure_golden_test.dart`), test, že póza je funkcí stavu a času. Průchod `movement_tour_test.dart`. Vydání v0.9.0-alpha.

## 4. Z3: policie, svědci a pověst čtvrtí

Cíl: činy mají následky, takže nejde vše vystřílet. Logika v `lib/core/law/`, čísla v sekci `law`.

- **Hledanost** 0–5. Zvedají ji: sražený nebo zabitý chodec, střelba na ulici, krádež auta s řidičem, napadení policisty, rychlá jízda před hlídkou.
- **Svědci**: čin se počítá, jen když ho viděl chodec nebo hlídka do 40 m s volným výhledem. Tichý zásah (Z2) svědky nedělá, výstřel je slyšet do 120 m.
- **Policie**: služebna z OSM (`amenity=police`, nová role místa), hlídková auta v provozu a pěší hlídky.

  | Hledanost | Reakce |
  |---|---|
  | 1 | hlídka zastaví a dá pokutu |
  | 2 | pronásledování |
  | 3 | zátarasy na výjezdech ze čtvrti |
  | 4–5 | ozbrojené jednotky |

- **Dopadení** (hráč stojí v dosahu hlídky, nebo má málo HP): panel se třemi volbami.
  - **Vzdát se**: pokuta podle hledanosti, zabavené náboje, které má u sebe, návrat před služebnu, hledanost 0. Sklad na základně zůstává.
  - **Uplatit**: cena roste s hledaností a klesá s vlivem ve čtvrti; může selhat a hledanost pak stoupne o 1.
  - **Utéct**: hra pokračuje, hledanost stoupne o 1.
- **Setřesení**: mimo dohled hledanost klesá. Dílna ji srazí hned: přestříkáním (zboží už existuje) nebo novou výměnou poznávací značky.
- **Čtvrti**:
  - ve vlastní čtvrti (vliv od 60) činy první úrovně projdou a úplatek je levnější;
  - zabitý chodec ubere vliv ve čtvrti a peníze („odškodné“);
  - vliv smí klesnout pod 20; pod 10 je hráč **nenáviděný**: dražší obchody, přísnější hlídky, vliv se sám nevrací. Napraví to jen velká zakázka pro čtvrť (nový druh na dispečinku).
- **Pokuty za rychlost**: přes limit před hlídkou. Při hledanosti 0 se strhnou samy se zprávou.
- Od hledanosti 3 visí ve čtvrti plakát „Hledá se“ s portrétem hráče (Z4).
- Megafon („Zastavte vozidlo!“) jako text v ARB a hlas podle `docs/zvuk.md`.

Uložení verze 7. Testy scénářů v `test/core/law/`: svědek ano a ne, eskalace, tři volby při dopadení, sleva ve vlastní čtvrti, náprava nenáviděné čtvrti. Průchod `police_tour_test.dart`. Vydání v0.10.0-alpha.

## 5. Z4: gang a postava (Avatar)

Cíl: hráč má vlastní postavu a gang, které poznává na ulici, v panelech i v titulcích.

### 5.1 Jeden recept, dvě podoby

Avatar popisuje vzhled atributy (`data/attributes.yaml`: postava, pleť, účes, barva vlasů, oblečení, barva oblečení, pokrývka hlavy, brýle…). Rajón použije **stejné klíče a hodnoty**:

- recept je JSON `{"v": 2, "attrs": {…}}`, stejný v obou appkách;
- z receptu vznikne **figurka shora** (`FigureLook`: postava → šířka ramen, pleť, účes do šesti siluet čitelných shora, barva vlasů, typ a barva svršku, barva kalhot, pokrývka hlavy);
- ze stejného receptu vznikne **portrét** v pipeline Avataru.

`tool/avatar/sync_attrs.py` vybere z YAML Avataru podmnožinu čitelnou shora a zapíše `assets/avatar/attributes.json` (cesta k repu Avatar přes proměnnou prostředí, výstup se commituje).

### 5.2 Šatna

Nová obrazovka `lib/ui/wardrobe_screen.dart`, při nové hře a na základně:

- postava hráče: volby z atributů, živý náhled figurky (stání, chůze, míření);
- **gang**: jméno, dvě barvy a znak z nabídky. Barvy nosí parta a stráže jako prvek oblečení;
- členové party: každý má vlastní recept, jméno a portrét; v baru jde člena převléct.

### 5.3 Kde je to vidět ve hře

- titulky hlášek a rádia s portrétem mluvčího;
- panel party v baru a na základně: karty s portrétem, jménem a úrovní;
- čtvrť hráče: tagy se znakem gangu na zdech a vlajka na základně; čtvrť soupeře má jeho znak;
- plakát „Hledá se“ (Z3);
- soupeřící gang dostane vlastní sadu vzhledů a barvu.

### 5.4 Portréty

- **Vestavěné obsazení**: 24 portrétů bez skutečné tváře, vygenerovaných z receptů, přibalených v `assets/avatar/cast/` se záznamem modelu a licence jako u zvuků. Hráč si z nich vybírá a parta je dostává.
- **Vlastní tvář** (později, až Avatar ověří celou postavu na GPU): Avatar vyexportuje „herní balíček“ (recept a portrét 512 px), Rajón ho načte ze souboru. Portrét se skutečnou tváří zůstává jen v zařízení; do sítě (Z6) jde vždy jen recept.
- Co k tomu musí dodat Avatar: tlačítko exportu balíčku a styl portrétu pro Rajón. Je to práce v repu Avatar, mimo tento plán.

### 5.5 Volitelně: 3D v šatně

Náhled postavy ve 3D přes `flutter_scene` jako v Mutants, jen na obrazovce šatny a schovaný za rozhraní, aby šel vypnout tam, kde Flutter GPU není. Dělat až po Z4, pokud 2D náhled nebude stačit.

Uložení verze 9 (recepty, gang; verzi 8 vzal Z2a). Testy: recept → vzhled, načtení balíčku, starší uložení dostane výchozí vzhled. Průchod `wardrobe_tour_test.dart`. Vydání v0.11.0-alpha.

## 6. Z5: zbraně, auta a hlasy ulice

- **Zásobníky**: každá střelná zbraň má zásobník a přebíjení (čas podle zbraně; tlačítko a samo při prázdném). Zbrojnice prodává dvě nové řady vylepšení: větší zásobník a rychlejší přebíjení. Opotřebení zbraní se nedělá.
- **Motor**: pod 40 % HP vůz ztrácí rychlost, škube a kouří. Nový druh vozu **rachotina** (levná, málo HP, občas zhasne). Dílna motor spraví.
- **Rychlá auta**: nový druh vozu **sporťák** (vyšší rychlost, horší přilnavost na mokru) a o něco rychlejší osobní auta; širší silnice to unesou. Zvuk motoru stoupá po stupních jako při řazení.
- **Pokřiky**: nepřátelé volají při spatření hráče, při střelbě a při ústupu; víc naštvaní znamená ostřejší věty. Texty v ARB (cs, en), hlasy podle `docs/zvuk.md`. Čistý český hlas je jen jeden, proto další barvy hlasu vzniknou úpravou výšky, nebo je někdo namluví.

Uložení verze 8. Vydání v0.11.x.

## 7. Z6: víc hráčů

Pořadí je dané rizikem, ne atraktivitou režimu.

### 7.1 Z6a: dva hráči na jednom zařízení

Druhý hráč se připojí ovladačem (počítač, tablet). Společná kamera oba drží v záběru, HUD je zdvojený. Ověří, že hra funguje s `players.length > 1`, bez sítě. Zakázky i nájezdy fungují beze změny: to je první co-op.

### 7.2 Z6b: síť

- **Krok 0, podmínka všeho dalšího**: test, že stejný vstup dá stejný otisk stavu na iOS, Androidu, macOS, Windows a Linuxu (CI porovná otisky po 10 minutách hry). `sin`, `cos` a `sqrt` se mohou mezi platformami lišit; pokud se otisky rozejdou, jádro dostane vlastní tabulkové funkce.
- Model: všichni simulují totéž a posílají si jen `PlayerIntent` (zpoždění vstupu 3 kroky), jednou za sekundu se porovná otisk stavu.
- Server jen přeposílá: Cloudflare Worker (původně Go na NAS, domácí linka zdržovala), místnosti na kód, 2–8 hráčů. Bez účtů, jméno hráče jen v místnosti.

### 7.3 Režimy v pořadí

1. **Volná jízda** a **co-op zakázky**: vyjdou z Z6b samy.
2. **Na špiona** (nápad testera, první soutěžní režim): zakladatel vybere čtvrť. Hráči vypadají jako náhodní chodci, bez jmenovek. Cílem je potichu vyřadit ostatní hráče. Tlačítko „splynout“ vede postavu po chodníku jako NPC a schová zbraň. Zabitý chodec hráče na 10 s prozradí obrysem a stojí body. Kola po 5 minutách. Stačí málo hráčů a malá oblast a staví na tom, co hra už má: dav, čtvrti, tichý zásah.
3. **Policajti a zloději**: dva týmy; zloději tajně vyberou cíl (banka, pošta, kasino) a mohou spustit klamné poplachy; policie je musí chytit. Volitelná fáze přípravy.
4. **Obrana základny** (pevnost): tým brání a vylepšuje základnu proti vlnám nájezdů.
5. **Domination**: čtvrti a vliv v reálném čase mezi týmy.
6. **Deathmatch, týmy, vlajka, search and destroy** (nálož ze zakázek).

### 7.4 Vnitřky budov

Loupež se nejdřív odehraje v panelu místa (časomíra, hluk, kořist), jako dnešní obchody. Skutečné místnosti jsou druhá vrstva mapy, stejná práce jako kanalizace z backlogu; dělat je společně, až bude režim 3 hratelný v panelu.

## 8. Z7: příběh a větší mapa

- **Děj** vede hráče režimy z §7, takže je každý nejdřív potká sám:
  1. Vzestup: zakázky, parta, základna, čtvrti (hotovo, M5–M9).
  2. **Zátah**: když hráč drží většinu čtvrtí, policie pozavírá gang a zabaví základnu. Hráč utíká jen s tím, co má u sebe.
  3. Volba, kde začít znovu: Střešovice s Veleslavínem, nebo Ořechovka směrem k Hradu.
  4. Mise, které učí režimy: tichá (špion), loupež (policajti a zloději), obrana (pevnost).
- **Mapa po prstencích**:
  1. Střešovice, Ořechovka, Veleslavín, Bubeneč;
  2. Lysolaje, Suchdol, Jenerálka, Nebušice;
  3. ranč v Horoměřicích, Únětice (pivovar, skládka), okraj letiště.
- Technicky: svět po oblastech načítaných podle polohy místo jednoho `world.bin`. Mapa má dnes 6,8 MB; s prstencem 2 to bude odhadem pětinásobek, proto oblasti a kontrola velikosti buildu.
- Backlog, který sem patří: kanalizace (druhá vrstva spolu s vnitřky), vily na Babě jako dějová linka, hádanky (hacker, sabotáž) jako části loupeže, Zoo a společníci.

## 9. Rizika

| Riziko | Co s tím |
|---|---|
| Figurky zpomalí kreslení davu | rozpočet 2 ms na 150 figurek, zjednodušená kresba malých figurek, měření v `soak_test` už v Z2b |
| Policie udělá hru otravnou | svědci a setřesení od začátku; ladit na průchodech: hledanost 1–2 má být napětí, ne trest |
| Jádro není mezi platformami bitově stejné | Z6b krok 0 před jakoukoli sítí |
| Avatar nemá ověřenou celou postavu na GPU | Z4 stojí na receptech a vestavěném obsazení; vlastní tvář je oddělený pozdější krok |
| Portrét se skutečnou tváří | zůstává v zařízení, do sítě jen recept; platí pravidla repa Avatar (jen dospělí, žádný explicitní obsah) |
| Hlasy: jediný licenčně čistý český hlas | v Z5c snížená výška hlasu Kasandra; vlastní nahrávky později |
| Velikost appky s větší mapou a portréty | oblasti mapy, portréty 256 px ve hře, kontrola velikosti v CI |

## 10. Pořadí a vydání

| Krok | Obsah | Vydání | Stav |
|---|---|---|---|
| Z1 | lišta zbraní, hrany domů a zdí, tachometr, palivo | v0.8.1-alpha | hotovo |
| Z3 | policie, svědci, dopadení, nenáviděná čtvrť, pokuty | v0.9.0-alpha | hotovo (`docs/policie.md`) |
| Z2a | pohyb, úskok, rvačka, omráčení, tichý zásah | — | hotovo (`docs/boj.md`, Pohyb a rvačka) |
| Z2b | figurka, dílna figurek, různí chodci | v0.10.0-alpha | hotovo (`docs/figurka.md`) |
| Z4a | recept, šatna, gang v barvách, uložení 9 | v0.11.0-alpha | hotovo (`docs/figurka.md`) |
| Z4b | portréty, import `.rajon`, tagy, soupeřův gang | v0.12.2-alpha | hotovo (`docs/figurka.md`) |
| Z5a | zásobníky a přebíjení | v0.12.0-alpha | hotovo (`docs/boj.md`) |
| Z5b | motor, rachotina, sporťák, řazení | v0.12.1-alpha | hotovo (`docs/boj.md`) |
| Z5c | pokřiky nepřátel | v0.12.1-alpha | hotovo (`docs/zvuk.md`) |
| Z6a | dva hráči na jednom zařízení | v0.12.3-alpha | hotovo (`docs/gamepad.md`) |
| Z6b | test shody platforem, síť, volná jízda a co-op | v0.13.0-alpha | hotovo (`docs/sit.md`) |
| Z6c | režimy po jednom, první „Na špiona“ | průběžně | „Na špiona“ v0.14.0-alpha (`docs/spion.md`) |
| Z6d | hra po Wi-Fi bez internetu | v0.15.0-alpha | hotovo (`docs/sit.md`) |
| Z7 | zátah, volba čtvrti, prstence mapy | směr 1.0 | |

## 11. Rozhodnuto (Olin 18. 12. 2026: „1 b 2 a 3 ano 4 ano 5 ano“)

1. Pořadí je Z1, policie (Z3), pohyb a figurka (Z2), šatna (Z4).
   - Policie přijde před tichým zásahem: do Z2 je každý útok vidět a slyšet; tichý zásah pak svědky nedělá.
   - Plakát „Hledá se“ ukáže portrét až se Z4, do té doby jen siluetu.
2. Figurka je 2D kloubová v `lib/game/figure/` tohoto repa s dílnou figurek; samostatný repozitář ani 3D ve světě se nedělá.
3. Úskok a skok sdílejí jedno tlačítko podle místa.
4. Řazení je jen ve zvuku motoru, převodovka zůstává automatická.
5. Šatna stojí na receptech Avataru a vestavěném obsazení; vlastní tvář přijde, až ji Avatar umí vyexportovat. Zadání exportu „herního balíčku“ je v repu Avatar (`Prompts/rajon-balicek.md`).
6. První síťový režim je „Na špiona“, před ním dva hráči na jednom zařízení a test shody platforem.
7. Vnitřky budov začnou panelem, místnosti až s kanalizací.
8. Opotřebení zbraní se nedělá.
