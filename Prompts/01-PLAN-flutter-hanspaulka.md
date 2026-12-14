# Rajón: mobilní hra na mapě Hanspaulky (plán implementace)

Plán ze 14. 12. 2026. Požadavky: `Prompts/00-ZADANI.md`. Rozhodnutí v §2 potvrdil Olin téhož dne (§14).

## 0. Jak plán číst

- Implementuje se po milnících M0–M6 (§9). Milník je jedna větev a jeden PR; o merge rozhoduje Olin. Další milník větvi z předchozího, dokud není mergnutý.
- Čísla v plánu (rychlosti, HP, šířky, výška kamery) jsou výchozí hodnoty k ladění. Závazná jsou pravidla psaná větou a akceptační kritéria milníků.
- Co plán neurčuje, rozhodni sám tak, aby to šlo levně změnit, a napiš to do PR. Na Olina čekej jen s nevratnými kroky a s rozhodnutími vlastníka.
- §12 je vize na později. Neimplementuj ji; jen kvůli ní nezabetonuj věci, které tam jsou vyjmenované.

## 1. Kontext a cíl

`Prototyp/Rajon-workspace/` je hratelný webový prototyp: TypeScript, canvas, izometrický pohled, mapa zhruba 200 × 150 m, osm vozidel, pět zbraní, pět druhů zakázek, parta tří lidí. Vznikl v generátoru appek; jeho šablona (auth, PWA, skripty, `AGENTS.md`) k věci nepatří. Hra je v šesti souborech:

| Soubor (`src/…`) | Co v něm je |
|---|---|
| `game/sim.ts` | celá simulace: jízda, střelba, výbuchy, AI party a nepřátel, zakázky, obchody, uložení |
| `game/data.ts` | tabulky vozidel a zbraní, ceny, natvrdo psaná mapa |
| `game/draw.ts` | vykreslení: izometrie, hranoly budov, auta, postavy, minimapa |
| `game/math.ts` | projekce, kolize kruhu s obdélníkem |
| `game/audio.ts` | syntetické zvuky |
| `components/rajon-game.tsx` | HUD, panely, dotykové ovládání (dvě páčky a tlačítka) |

Spuštění pro porovnání: `cd Prototyp/Rajon-workspace && npm install && npm run dev`, port 8080.

Zadání chce z prototypu živé město: pohled shora s falešným 3D, domy ve skutečném poměru k postavám, chodníky, dopravu podle pravidel, propracované poškození aut, víc zbraní a nábojů. K tomu skutečnou mapu: Hanspaulka, osada Baba, Podbaba, Vltava s přívozem, Zoo a Císařský ostrov.

Cíl plánu: singleplayerová hra ve Flutteru pro iOS a Android, která tohle umí na skutečné mapě a dá se rozeslat testerům. Po M2 si testeři na telefonu vyzkouší ovládání, protože to je největší nejistota. Celek je povedený, když čtvrť působí živě a hra drží 60 fps.

## 2. Rozhodnutí

| # | Téma | Rozhodnutí | Stav |
|---|---|---|---|
| R1 | Platforma | iOS a Android, **na výšku**. macOS build slouží vývoji a jako „PC" verze s klávesnicí a myší; okno má výchozí poměr telefonu na výšku. | rozhodnuto |
| R2 | Engine | Flutter a Flame jako v repech Kaceny a puff. Fyzika a kolize vlastní. | dané konvencí |
| R3 | Ovládání | Výchozí schéma A (jedna páčka, tlačítka, míření ťuknutím), schéma B (dvě páčky) jako volba. Obě za jedním rozhraním. | rozhodnuto, ověří se na testerech po M2 |
| R4 | Multiplayer | V tomto plánu není. Jádro je deterministické a řízené intenty, aby šel přidat. | rozhodnuto |
| R5 | Mapa | OpenStreetMap, celý výřez z §5.1 od začátku. | rozhodnuto |
| R6 | Pohled | Shora se středovým promítáním (§6). | ze zadání |
| R7 | Grafika | Procedurální vektor v duchu prototypu. Žádné stažené ani generované sprity. | výchozí |
| R8 | Identita | Název Rajón, bundle `com.ol1n.rajon`. | výchozí |
| R9 | Repo | `lioilsources/Rajon`, veřejné. Platí pravidla pro veřejná repa. | rozhodnuto |
| R10 | Prototyp v repu | Šablona generátoru se necommituje (`Prototyp/` je v `.gitignore`). Šest herních souborů jde jako reference do `docs/prototyp/`. | rozhodnuto |

## 3. Co se z prototypu přebírá

Přebírá se herní obsah a chování, ne kód:

- jízda: plyn a zatáčení, zpomalení mimo silnici, palivo, špína;
- tanky, které drtí menší auta; mina položená za vůz;
- loď s palubou: pustíš kormidlo, chodíš po palubě a střílíš;
- parta, která tě následuje, nastupuje k tobě a střílí; nepřátelé na hlídce;
- pět zakázek: taxi, zásilka, zásah, ochrana, nálož;
- obchody: jídlo, vesta, náboje, tankování, oprava, mytí, lak, nábor;
- smrt s pokutou a probuzením v bistru;
- česká jména vozidel a tón hlášek („Čtvrť si to pamatuje.").

Nepřebírá se izometrie, natvrdo psaná mapa a souřadnice, `Math.random()` a čas prohlížeče v simulaci, kolize přes obdélníky ani HUD v Reactu.

Převod jednotek: prototyp počítá v pixelech a 10 px je zhruba 1 m (Dálka má 44 px). Rozměry a rychlosti vozidel a střel vyděl deseti. Chůzi nepřeváděj, vyšlo by 15 m/s; na skutečné mapě začni na 6 m/s.

## 4. Architektura

Tři vrstvy, závislosti vedou jen dolů:

```
lib/ui/      Flutter widgety: HUD, panely, velká mapa, nastavení, nápověda
lib/game/    Flame: RajonGame, kamera, renderery, převod vstupů na intenty, zvuk
lib/core/    čistý Dart: simulace, svět, AI, balance; bez importu Flutteru a Flame
```

Pravidla jádra (`lib/core/`):

- Pevný krok 60 Hz, nejvýš tři kroky na snímek. Vykreslení stav čte a nikdy ho nemění.
- Jádro je deterministické. Náhoda jde jen z vlastního generátoru se seedem, žádné hodiny, seznamy se procházejí ve stálém pořadí. Stejný seed a stejné vstupy dají stejný otisk stavu; hlídá to test.
- Vstup je `PlayerIntent` na každý krok: pohyb (vektor), míření (bod ve světě, směr, nebo nic), střelba, čin, vůz, skok, další zbraň, mina, paluba, parta ven. Simulace neví, jestli intent přišel z páčky, klávesnice nebo z testu.
- Všechny laditelné konstanty jsou v `lib/core/balance.dart`. Herní číslo jinde je chyba.
- Stav jde uložit a otisknout (uložení hry, test determinismu).

Další adresáře: `tool/map/` (stavba mapy, Python), `data/osm/` (snímek OSM a ruční doplňky), `assets/map/` (vygenerované dlaždice, commitují se), `lib/l10n/` (ARB, čeština a angličtina; žádný natvrdo psaný text pro hráče), `test/core/` (testy jádra bez Flutteru), `run/` (běhová data, v `.gitignore`).

Závislosti drž na verzích, které už běží v repech Kaceny a puff (`flame`, `flame_audio`, `shared_preferences`, `vector_math`). `flame_forge2d` nepoužívej: fyzika je arkádová a musí zůstat deterministická pod naší kontrolou. Nejde o dětskou appku, `cute_kid_fonts` se nepoužije.

## 5. Mapa

### 5.1 Výřez

WGS84: jih 50.0945, sever 50.1285, západ 14.3620, východ 14.4180. Zhruba 3,8 × 4,0 km. Body ověřené v OpenStreetMap 14. 12. 2026:

| Místo | Šířka, délka | Role ve hře |
|---|---|---|
| Vítězné náměstí (kruhový objezd) | 50.1006, 14.3948 | start, dispečink |
| nádraží Praha-Dejvice a trať na Veleslavín | 50.0969, 14.3995 | jižní hranice, „nádraží" ze zadání |
| kampus ČVUT, budova A (15 podlaží) | 50.1046, 14.3891 | výškové budovy |
| Hotel International | 50.1093, 14.3932 | výšková dominanta |
| stadion Juliska | 50.1120, 14.3874 | zvláštní budova |
| kostel sv. Matěje | 50.1132, 14.3775 | zvláštní budova |
| osada Baba (Na Babě, Průhledová, Na Ostrohu, Nad Paťankou) | 50.113–50.118, 14.382–14.389 | funkcionalistické vily s plochými střechami |
| zřícenina a vyhlídka Baba | 50.1188, 14.3907 | orientační bod nad řekou |
| zastávka Praha-Podbaba, trať na Kralupy | 50.1123, 14.3956 | trať vede středem mapy, kříží se jen podjezdy a přejezdy |
| čerpací stanice v Podbabě | 50.1123, 14.3947 | Benzín |
| plavební komora Podbaba a dvě maríny | 50.1173, 14.3936; 50.1199, 14.3943; 50.1111, 14.4165 | lodě u břehu |
| přívoz P2 V Podbabě ⇔ Podhoří | 50.1226, 14.3966 | přívoz k Zoo |
| kruhový objezd Kamýcká | 50.1266, 14.3988 | severní hranice, „kruháč k Suchdolu" |
| Císařský ostrov, Ústřední čistírna odpadních vod | 50.1155, 14.4039 | „ostrov s čističkou" |
| Stará čistírna (muzeum) | 50.1101, 14.4022 | „muzeum" ze zadání |
| Zoo, Trojský zámek | 50.1180, 14.4053; 50.1164, 14.4129 | oplocený druhý břeh |
| radnice Prahy 6, městská policie | 50.1018, 14.4016; 50.1040, 14.4032 | „radnice" ze zadání, policie |

„Pevnost" ze zadání na mapě není. Navrhuju budovu generálního štábu na Vítězném náměstí; ověř ji v datech, jinak ji označ ručně.

V o něco větším výřezu je v OSM 8 600 budov (58 % má počet podlaží, výšku skoro žádná), 2 900 úseků silnic, 1 350 samostatně zmapovaných chodníků, 1 150 přechodů, 112 semaforů, 1 600 laviček, 500 košů a kontejnerů, 3 650 stromů, 2 100 plotů a zdí, 58 parků, 24 skalních hran.

### 5.2 Zdroj a licence

- Data jsou z OpenStreetMap přes Overpass API, licence ODbL. V appce (obrazovka O hře) i v README musí být „© Přispěvatelé OpenStreetMap". Repo nese snímek dat i skript, kterým z nich mapa vzniká.
- `tool/map/fetch.py` stáhne výřez a uloží ho jako `data/osm/snapshot.json.gz`. Snímek se commituje, aby stavba mapy nezávisela na síti. Veřejný Overpass bývá přetížený (při ověřování vrátil 502 hned napoprvé): opakuj s prodlužující se prodlevou a nevolej ho z CI ani z appky.
- Názvy skutečných podniků a značek se do hry nepřebírají. Ulice, náměstí a veřejné stavby ano.

### 5.3 Stavba mapy (`tool/map/build.py`)

Python se `shapely` ve `.venv`: obalování čar, sjednocení a rozdíly ploch jsou v Dartu drahé na napsání a křehké. Appka jen čte hotové dlaždice.

Vstup: snímek OSM a `data/osm/overrides.yaml` (herní role míst, opravy výšek, budovy se schody na střechu, hranice herní oblasti, ručně označené mosty). Výstup: `assets/map/` a `run/map-report.md` s počty a varováními.

Kroky:

1. Převod do místních metrů kolem středu výřezu. Sever je na obrazovce nahoře.
2. Plochy: voda (Vltava a plavební kanál jsou multipolygonové relace, skládají se z vnějších a vnitřních okruhů), parky, lesy, zahrady, hřiště, kolejiště.
3. Silnice: z osy a třídy silnice vznikne pás vozovky, šířka podle `lanes` a `width`, jinak podle třídy. Jízdní pruhy pro pravostranný provoz, jednosměrky podle `oneway`.
4. Chodníky: pás podél vozovky. Šířka podle třídy ulice s obměnou podle seedu a názvu ulice: běžně 3 m (tři lidé vedle sebe), někde 2 m, zřídka jen po jedné straně. Kde OSM říká `sidewalk=no|left|right`, platí OSM. Samostatně zmapované chodníky rozhodují jen o tom, na které straně chodník je; kreslí se vždy pás od vozovky, aby plochy navazovaly. Ostatní pěšiny a schody jsou vlastní cesty.
5. Budovy: půdorys včetně dvorů, výška je počet podlaží × 3 m. Chybí-li podlaží, výška se bere podle typu (garáž 3 m, rodinný dům a vila 7 m, bytový dům 16 m). Druh pro vzhled: vila, řadový dům, činžovní blok, výšková, průmysl, zvláštní (kostel, nádraží, radnice, muzeum, hotel, stadion, univerzita). Budovy osady Baba dostanou vlastní značku a stálé identifikátory.
6. Překážky: ploty, zdi a živé ploty jako úsečky s druhem, skalní hrany, koleje. Branky a vjezdy jsou průchody.
7. Drobnosti: stromy, lavičky, koše a kontejnery, křoví v parcích (z dat, kde chybí, rozmístěné seedem), semafory, přechody, značky dej přednost a stop, zastávky.
8. Herní místa (§8.6): z tagů a z `overrides.yaml`.
9. Lodě: stání u mol, v marínách a u přívozu, vždy na vodě do 3 m od břehu nebo mola.
10. Grafy: jízdní (pruhy, křižovatky s odbočovacími spojkami, přednosti, semafory) a pěší (chodníky, přechody, pěšiny, schody).
11. Triangulace ploch, rozřezání na dlaždice 256 × 256 m, zápis.

Pravidla:

- Stavba je deterministická: stejný vstup dá bajt po bajtu stejný výstup. Hlídá to test na malém vzorku v `tool/map/fixtures/`.
- Svět je plochý. Silnice nebo pěšina s `bridge` či `tunnel` ruší pod sebou bariéru vody a kolejí a je průchozí. Převýšení se neřeší, skalní hrany jsou zeď.
- Mimo herní oblast (mnohoúhelník v `overrides.yaml`, výchozí je celý výřez) se nejezdí: silnice končí zátarasem a hráče to vrátí s hláškou.
- Formát dlaždic navrhni sám. Požadavky: verze v hlavičce, číslo vrstvy (0 je povrch), čtení bez geometrických výpočtů za běhu, načtení dlaždice mimo hlavní vlákno, celá mapa do 15 MB.

## 6. Pohled a vykreslení

Zadání: pohled shora; stěnu domu vidíš z té strany, ze které k němu jdeš, na rohu obě. To je středové promítání z kamery nad hráčem.

- Kamera je ve výšce `H` nad úrovní `z_h`, na které hráč stojí, a míří kolmo dolů. Bod světa `(p, z)` se kreslí na `střed + (p − c) · měřítko · H / (H + z_h − z)`, kde `c` je bod pod kamerou. Úroveň hráče se kreslí beze změny, střechy se rozjíždějí od středu obrazovky.
- Stěna je vidět, když její vnější normála míří ke kameře: `n · (c − střed hrany) > 0`. Kreslí se jako čtyřúhelník mezi hranou u země a toutéž hranou na střeše.
- Výška budovy pro kreslení se omezí na `0,6 · H`, aby se vysoké domy nerozjely přes obrazovku. Vyšší dům odliš stínem a kresbou střechy.
- Výchozí hodnoty pro obrazovku na výšku: pěšky je vidět 20 m na šířku (na telefonu 19,5 : 9 tedy asi 43 m na výšku) a `H` je 28 m; ve voze kamera stoupá s rychlostí až na 34 m šířky. Postavy a auta se kreslí o 40 % větší, než jsou jejich kolizní rozměry, aby byly na telefonu čitelné.
- Sever je nahoře a kamera se neotáčí. Do stran je na výšku vidět málo, proto se kamera ve voze předsouvá po směru jízdy až o 30 % záběru v dané ose. Renderer a převod dotyku na svět přesto počítej s obecným otočením kamery (zatím nula): kdyby výhled do stran při jízdě nestačil, zkusí se po M2 kamera otočená po směru jízdy.
- Pořadí kreslení: zem a plochy → značení, stíny a předměty na zemi → postavy, vozidla a střely na zemi → budovy a koruny stromů od nejvzdálenějších od středu k nejbližším → postavy na střechách → efekty → HUD.
- Co stojí za domem, zakryje jeho střecha. Je to záměr: dá se krýt a za roh je vidět až po rozhlédnutí kamerou (§7).
- Hráč na střeše má kameru `H` nad střechou, takže vidí dál.
- Výkon: plochy jako předem triangulované sítě přes `drawVertices`, zem každé dlaždice uložená do obrázku, postavy a auta z atlasu přes `drawAtlas`. Za snímek se počítají jen budovy v záběru.

Vzhled: tmavé město s teplými okny a oranžovou jako barvou hráče a akcí, jako v prototypu. Auta musí vypadat jako auta: karoserie, skla, kola, čtyři světla, podle typu kapota nebo korba. Zvláštní budovy mají vlastní kresbu střechy (kostel věž, nádraží nástupiště, stadion ovál, čistírna kruhové nádrže), řadovky a vily sedlové střechy, Baba bílé ploché.

## 7. Ovládání

V zadání zní obojí: dvě páčky jako dnešní zvyk, výhrada, že se u nich lepí prsty na sklo, a nápad mířit ťuknutím a střílet dvojím ťuknutím. Schémata jsou proto za jedním rozhraním (`InputScheme` → `PlayerIntent`). Výchozí je A a hraní na telefonu po M2 ho potvrdí, nebo vyvrátí.

**Schéma A, „palec a ťuk" (výchozí)**

- Spodní třetina obrazovky patří ovládání, horní dvě třetiny světu.
- Vlevo dole: plovoucí páčka, objeví se pod palcem. Pěšky určuje směr a rychlost. Ve voze určuje, kam chceš jet: auto se k tomu směru samo stáčí a přidává podle vychýlení; páčka proti směru jízdy brzdí a potom couvá.
- Vpravo dole, v oblouku pod pravým palcem: velké tlačítko Pal (držení střílí), menší Vůz, Čin, Skok, Zbraň (ťuknutí další, podržení výběr) a podle situace Mina, Paluba, Parta ven.
- Míření: bez cíle se střílí po směru postavy s mírným domířením na nejbližšího nepřítele v kuželu. Ťuknutí do světa zamkne cíl nebo bod a zaměřovač tam zůstane, dokud cíl žije nebo dokud neťukneš jinam. Dvojí ťuknutí na místo tam hned vystřelí nebo hodí granát. Nic se netáhne, prst se zvedá.
- Rozhlédnutí: tah prstem po světě posune kameru až o výšku záběru, po puštění se vrátí. Postava přitom stojí. Tah se od ťuknutí pozná podle dráhy prstu (práh v `balance`).

**Schéma B, dvě páčky (volba v nastavení)**

- Obě páčky ve spodní třetině. Levá pohyb, pravá míření; vychýlení pravé přes 45 % střílí. Ve voze levá řídí jako v A. Tlačítka jsou nad pravou páčkou.

**Klávesnice a myš (macOS)**

- WASD pohyb, myš míří, levé tlačítko střílí, mezerník skok, E vůz, F čin, Q zbraň, G mina, R paluba, X parta ven, M mapa. Ve voze W a S plyn a brzda, A a D zatáčení (A doleva).
- Shift se směrem posouvá kameru a postava stojí.

**HUD na výšku**: nahoře vlevo zdraví, vesta a peníze, nahoře vpravo minimapa, nad pásem ovládání zbraň s náboji a údaje vozu. Hlášky jdou pod horní okraj, aby nezakrývaly střed.

**Mapa**: ťuknutí na minimapu otevře mapu přes celou obrazovku a hru pozastaví. Posun prstem, zvětšení dvěma prsty. Ikony míst s legendou, poloha hráče, cíl zakázky.

**Nápověda**: přepínač Info v pauze zapne popisky tlačítek, názvy míst nad budovami a krátké rady u první situace (první nástup, první zakázka, hořící auto).

Dotykové cíle mají aspoň 48 dp a vyhýbají se výřezům displeje.

## 8. Herní systémy

### 8.1 Postava

- Běh 6 m/s, kolizní poloměr 0,45 m.
- Skok: 0,45 s, 3 m, pauza 0,8 s. Ve skoku tě nesrazí auto, přeskočíš plot, živý plot a zídku do 1,5 m a mezeru do 3 m mezi břehem a lodí nebo molem.
- Střechy: budovy se značkou `roofAccess` mají u jedné stěny schody. Stavba mapy ji dá zhruba 3 % budov s plochou střechou a všem z `overrides.yaml` (vybrané vily na Babě). Na střeše se chodí v půdorysu, dá se z ní střílet a házet dolů; skok přes okraj zraní za 25.

### 8.2 Vozidla a poškození

| Typ | Jméno | HP | Odolnost |
|---|---|---|---|
| malé auto | Klíč | 300 | běžná |
| sedan | Dálka | 450 | běžná |
| taxi | Štafeta | 420 | běžná |
| dodávka (nová) | Bedna | 700 | běžná |
| autobus | Koráb | 1 000 | běžná |
| nákladní | Valník | 1 200 | běžná |
| kamion (nový) | Tahoun | 1 600 | běžná |
| malý tank | Mravenec | 3 000 | tank |
| velký tank | Ocel | 6 000 | tank |
| loď | Prám | 600 | běžná |

Druhy poškození a násobiče podle odolnosti:

| Poškození | běžná | pancéřovaná | tank |
|---|---|---|---|
| střela (pistole, samopal, kulomet) | 1 | 0 | 0 |
| výbuch (granát, mina, raketa, kanón) | 1 | 0,6 | 0,35 |
| oheň (plamenomet) | 1 | 0,3 až po 2 s souvislého působení | 0,1 až po 4 s |
| náraz | 1 | 0,5 | 0,1 |

- Pancéřování je úprava koupená v Dílně pro jedno konkrétní auto (ne pro tank). Zpomalí zrychlení o 15 %.
- Zóny: čtyři rohy a dva boky. Každý zásah ubere HP a opotřebí zónu, do které dopadl. Zóna má tři stavy: celá, pomačkaná, rozbitá; mění se s nimi kresba. Rozbitý roh zhasne své světlo. Oba rozbité přední rohy uberou 20 % nejvyšší rychlosti.
- Oheň: auto začne hořet pod 20 % HP nebo po dlouhém ožehnutí plamenometem. Hoření ubírá 2 % HP za sekundu. Na nule běží 3 s a pak auto vybuchne (8 m, 120).
- Varování: od začátku hoření pulzuje okraj obrazovky červeně, sílí s úbytkem HP, přidá se hláška a vibrace. Po výstupu ukazuje kruh na zemi bezpečnou vzdálenost.
- Ukazatel HP vozu je v HUD pod jeho jménem, hned po nástupu.
- Oprava v Dílně vrátí HP i zóny, cena podle škody. Vrak zůstane minutu jako překážka a zmizí mimo záběr.
- Auta jdou brát zaparkovaná i řidičům; vyhozený řidič uteče.

### 8.3 Zbraně a nálezy

| Zbraň | Druh | Poškození | Kadence za s | Náboje start / strop |
|---|---|---|---|---|
| Pistole | střela | 18 | 4 | 150 / 400 |
| Samopal | střela | 9 | 12 | 400 / 1 200 |
| Granát | výbuch 7 m | 90 | 0,85 | 12 / 30 |
| Raketomet | výbuch 8,5 m | 160 | 0,55 | 8 / 20 |
| Plamenomet | oheň | 8 | 16 | 400 / 1 000 |
| Mina z vozu | výbuch 7 m | 120 | – | 5 položených naráz |
| Kulomet vozu | střela | 9 | 12 | bez omezení |
| Kanón tanku | výbuch 5 m | 60 | 1 | bez omezení |

Nálezy: zbraně a náboje leží u košů a kontejnerů, na lavičkách a v křoví v parcích. Místa bere hra z mapy. V jednu chvíli je aktivních asi 5 % míst, výběr řídí `worldSeed` uložený ve hře, sebrané místo se obnoví po deseti minutách hry. Nález je vidět jako odlesk.

### 8.4 Doprava

- Simuluje se jen v bublině 180 m kolem hráče. Auta vznikají na pruzích na jejím okraji mimo záběr a mizí, když ji opustí. Hustota podle třídy silnice; u hlavních tříd aspoň 25 jedoucích aut v bublině. Zaparkovaná auta v obytných ulicích určuje `worldSeed`.
- Jízda: auto drží odstup od vozu před sebou a brzdí před překážkou v dráze (auto, chodec, hráč, vrak). Rychlost podle třídy silnice.
- Přednosti v tomto pořadí: semafor → značky z OSM (dej přednost, stop) → vyšší třída silnice → přednost zprava. Kdo odbočuje vlevo, dává přednost protijedoucím. Chodec na přechodu má přednost. Do křižovatky se vjíždí, jen když je volný výjezd.
- Semafory jsou jen tam, kde je má OSM. Pevný cyklus se dvěma fázemi: zelená 12 s, žlutá 2 s, všude červená 1 s. Chodci jdou souběžně.
- Zdržení: stojí-li auto za překážkou, která se nehýbe, po 3 s troubí. Po 7 s předjede, je-li protisměr volný na potřebnou délku, a vrátí se do pruhu. Jinak čeká a troubí dál. Auto, které se 30 s nepohne a není v záběru, zmizí.
- Reakce na střelbu: polovina řidičů ujede, polovina zastaví a uteče pěšky.
- Tramvaje a vlaky se v tomto plánu nehýbou; koleje se kreslí a trať je bariéra.

### 8.5 Chodci

- Chodí po pěším grafu, 40 až 60 v bublině, víc u Vítězného náměstí a kampusu, míň ve vilových ulicích.
- Chodník má tři stopy; každý chodec drží svou a vyhýbá se ostatním.
- Přecházejí na přechodech, na semaforu čekají na zelenou. Do vozovky jinak vstupují jen při útěku.
- V parcích chodí po pěšinách. Při střelbě utíkají od ní.

### 8.6 Místa

| Role | Z čeho v mapě | Vzhled | Barva na mapě |
|---|---|---|---|
| Dispečink (zakázky) | ručně: Vítězné náměstí a dvě další | anténa, vývěska | oranžová |
| Benzín | `amenity=fuel` | přístřešek se stojany | žlutá |
| Dílna (oprava, lak, mytí, pancíř) | `shop=car_repair`, ručně | vrata, zvedák | modrá |
| Bistro (jídlo, probuzení po smrti) | výběr z `fast_food`, `restaurant` | markýza | zelená |
| Bar Posádka (nábor party) | výběr z `pub`, `bar` | neon | fialová |
| Zbrojnice (náboje, vesta) | ručně | mříže, výloha | červená |
| Přístav a přívoz | mola, maríny, přívoz | molo | světle modrá |

Každá role je na mapě aspoň třikrát, rozprostřená, dosažitelná po silnici. Jména jsou smyšlená a jdou z l10n. Místo má stav a vlastníka, i když ho zatím nikdo nevlastní.

### 8.7 Zakázky, parta, nepřátelé

- Pět zakázek z prototypu, ale místa se vybírají z mapy: v pásmu vzdálenosti od dispečinku a dosažitelná po grafu. Každý dispečink nabízí tři zakázky určené seedem. Odměna roste se vzdáleností. Cíl je na minimapě a na okraji obrazovky jako šipka.
- Parta je seznam členů s vlastnostmi (jméno, HP, zbraň), ne tři pevná jména. Následuje hráče po pěším grafu, protože přímá čára končí o plot.
- Nepřátelé hlídkují v oblastech určených seedem, vznikají mimo záběr, chovají se jako v prototypu.

### 8.8 Uložení a zvuk

- Uložení: JSON s verzí; ukládá se při pauze, při odchodu appky na pozadí a každých 30 s. Obsahuje `worldSeed`, hráče, peníze, náboje, partu, vozidla v okolí a jejich stav, stav míst.
- Zvuk: krátké syntetické zvuky vygenerované předem do souborů (vzor `tool/gen_sfx.dart` v repu Kaceny): motor, výstřely, výbuch, klakson, oheň, varování, peníze.

## 9. Milníky

### M0: kostra

- `git init`, skill `bootstrap-repo` (stack flutter), `flutter create --org com.ol1n --project-name rajon .` v kořeni repa pro iOS, Android a macOS.
- `.gitignore`: `Prototyp/`, `run/`, `.venv/`. Šest herních souborů prototypu do `docs/prototyp/` (R10).
- Kostra: titulní obrazovka, prázdná hra s pevným krokem, zámek na výšku, l10n (cs, en), `balance.dart`, ladicí překryv (fps, doba kroku a kreslení).
- Skill `setup-flutter-app`: vydávací pipeline, ikona (nejdřív jeden pilot), stránky v `docs/`, PR na olin.now. Ruční kroky v účtech sepiš do `docs/release.md`. Repo `lioilsources/Rajon` založ jako veřejné (R9).
- Hotovo, když: `flutter analyze` a `flutter test` projdou, appka naběhne na titulní obrazovku na iOS simulátoru, Android emulátoru a macOS, existuje test determinismu prázdné simulace.

### M1: mapa a procházka

- `tool/map`: stažení, stavba, snímek v repu, dlaždice v `assets/map/`, zpráva.
- Načítání dlaždic kolem hráče mimo hlavní vlákno, vykreslení podle §6, chůze s kolizemi (budovy, překážky, voda, skály, hranice mapy), kamera, minimapa a velká mapa.
- Vstup: páčka ze schématu A a klávesnice.
- Hotovo, když:
  - dojdeš pěšky z Vítězného náměstí ke zřícenině Baba a k přívozu v Podbabě, aniž se zasekneš o geometrii nebo projdeš zdí;
  - stěny domů se ukazují podle §6 a na rohu jsou vidět dvě;
  - na chodník běžné ulice se vejdou tři postavy vedle sebe;
  - hra drží 60 fps v `--profile` na referenčních telefonech při chůzi i při ladicím průletu kamerou 30 m/s, bez záseků při načítání dlaždic;
  - stavba mapy je deterministická (test), zpráva nemá chyby, mapa má do 15 MB;
  - appka uvádí OpenStreetMap.

### M2: vozidla, lodě, ovládání

- Fyzika vozidel z prototypu v metrech, všechny typy z §8.2, nástup a výstup, zaparkovaná auta, HUD (zdraví, vesta, peníze, zbraň a náboje, jméno vozu, jeho HP a palivo).
- Lodě na stáních z mapy, paluba, skok. Přívoz jezdí sám mezi oběma břehy a dá se na něj nastoupit.
- Schémata A (bez míření ťuknutím, to přijde v M4) a B, přepínač v nastavení, rozhlédnutí.
- Hotovo, když:
  - u každého mola, maríny a přívozu stojí loď, na kterou se dá nastoupit krokem nebo skokem (test: každé stání je do 3 m od schůdné plochy);
  - dojedeš autem z Vítězného náměstí na kruhový objezd Kamýcká po silnici a A zatáčí doleva;
  - přejedeš přívozem do Podhoří a druhý břeh je za plotem Zoo;
  - obě schémata jdou přepnout a rozhlédnutí funguje dotykem i Shiftem;
  - build je připravený k rozeslání skupině `alfa`. Rozeslání spouští Olin (skill `release-flutter`). Zpětnou vazbu k ovládání a k výhledu při jízdě do stran zapiš do PR; výchozí zůstává schéma A, dokud Olin neřekne jinak.

### M3: živé město

- Chodci, doprava, semafory, troubení a předjíždění, bublina, reakce na střelbu, krádež auta řidiči.
- Hotovo, když:
  - projdou scénáře v `test/core`: (1) křižovatka bez značek, přednost zprava; (2) vedlejší dává přednost hlavní; (3) na červenou se stojí; (4) kolona za stojícím autem troubí po 3 s a po 7 s předjede jen při volném protisměru; (5) odbočení vlevo dává přednost protijedoucím; (6) auto zastaví chodci na přechodu; (7) deset minut simulace na vzorku křižovatek bez trvalého zablokování;
  - u Vítězného náměstí jede aspoň 25 aut a jde aspoň 40 chodců při 60 fps;
  - chodci mimo útěk nevstupují do vozovky jinde než na přechodu.

### M4: boj, poškození, nálezy

- Zbraně podle §8.3, míření ťuknutím a dvojí ťuknutí, domíření, nepřátelé a parta, matice poškození, zóny s kresbou, oheň, varování a výbuch, nálezy. Pancéřování a oprava zatím přes ladicí nabídku, obchod přijde v M5.
- Hotovo, když:
  - projdou testy: samopal neubere tanku ani pancéřovanému autu; raketa, mina a granát uberou; plamenomet ubere tanku až po 4 s; náraz do rohu zhasne jeho světlo; auto pod 20 % HP hoří, po dohoření vybuchne a zraní do 8 m; oprava vrátí zóny;
  - při hoření běží varování a po výstupu je vidět bezpečná vzdálenost;
  - počet aktivních nálezů odpovídá §8.3 (test se seedem) a nález jde sebrat.

### M5: místa, zakázky, ekonomika, střechy

- Místa s vlastním vzhledem, ikonami a legendou; panely (obchody, Dílna s pancířem, Benzín, Bar, Dispečink, pauza); zakázky nad mapou; uložení; Info; schody na střechy.
- Hotovo, když:
  - taxi a zásilka projdou v testu se skriptovanými intenty na vzorku mapy; zásah, ochrana a nálož podle ručního seznamu v PR;
  - po smrti se hráč probudí v nejbližším Bistru s pokutou;
  - uložená hra přežije restart appky a nese verzi;
  - každá role je na mapě aspoň třikrát a ikony odpovídají legendě;
  - ze střechy se schody jde hodit granát dolů.

### M6: alfa

- Zvuk, vibrace, průchod výkonem, texty do storů (cs, en), poctivá stránka o soukromí (hra nic neodesílá), podklady pro screenshoty a video jako handoff v `Prompts/`.
- Věkové hodnocení: násilí, počítej s 17+ a PEGI 16.
- Hotovo, když: půl hodiny hraní na obou referenčních telefonech bez pádu a s ustálenou pamětí. Vydání spouští Olin.

## 10. Testy a výkon

- Gate před každým pushem: `flutter analyze`, `flutter test`. Testy stavby mapy přes `pytest` ve `.venv`; v CI vlastní job označený jako odchylka od vzoru.
- Jádro se testuje bez Flutteru. Test determinismu: 60 s skriptovaných vstupů, dva běhy, stejný otisk.
- Při práci ve vlnách agentů nejdřív ustav společný kontrakt (model mapy, `PlayerIntent`, čtecí rozhraní stavu, `balance`), teprve pak rozděl práci. Agenti testy píšou a nespouštějí; běží jednou po vlně.
- Rozpočty na referenčních telefonech (měřítko, dokud Olin neurčí jinak: iPhone 12 a Android střední třídy z roku 2022), měřeno v `--profile`:

| Co | Rozpočet |
|---|---|
| snímek | 16,6 ms, z toho krok simulace do 3 ms a kreslení do 8 ms |
| paměť | do 400 MB |
| velikost appky | do 80 MB |
| studený start do hry | do 5 s |

## 11. Rizika

| Riziko | Co s ním |
|---|---|
| Data OSM: chybějící podlaží, rozbité relace, překryvy | zpráva ze stavby, `overrides.yaml`, vzorky v testech |
| Řazení budov u velkých a členitých půdorysů (kampus, bloky s dvory) | řaď podle nejbližšího bodu půdorysu ke středu; vyzkoušej na kampusu ČVUT a blocích u Vítězného náměstí; když to nestačí, děl půdorysy při stavbě |
| Zablokovaná doprava | vjezd jen s volným výjezdem, pojistka s odstraněním mimo záběr, zátěžový scénář (7) |
| Ovládání se netrefí | schémata za rozhraním, rozeslání hned po M2 |
| Na výšku je při jízdě do stran málo výhledu | předsunutí kamery a oddálení s rychlostí (§6); záloha je kamera otočená po směru jízdy |
| Výkon plátna | předpočítané sítě, atlasy, obrázky dlaždic; plochy se nekreslí přes `Path` každý snímek |
| Ploty zahrad dělí Hanspaulku na ulice a nepřístupné vnitrobloky | skok přes nízké ploty; zpráva ze stavby ověří souvislost pěšího grafu |
| Mosty a podjezdy po zploštění nesedí | ruční seznam v `overrides.yaml` |
| Skutečná místa | žádné skutečné osoby ani značky; vily na Babě jsou obydlené domy, příběh pracuje s architekturou a smyšlenými postavami |
| Rozsah | co není v §9, patří do §12 |
| Originalita | hry zmíněné v zadání jsou žánrová přirovnání; nepřebírej z nich názvy, postavy, mise, grafiku ani zvuky |

## 12. Později (mimo tento plán)

| Téma ze zadání | Na co myslet už teď |
|---|---|
| Gang, úrovně, vylepšování | parta je seznam členů s vlastnostmi; ceny mají jeden zdroj |
| Velitelské centrum, obrana základny | místo má stav a vlastníka |
| Hádanky (hacker, sabotáž) | nic |
| Kanalizace jako druhá úroveň | dlaždice a entity nesou číslo vrstvy |
| Zoo a budoucí společníci | druh aktéra je rozšiřitelný; Zoo je oplocená zóna s bránou u přívozu |
| Vily na Babě jako součást příběhu | budovy osady mají stálé identifikátory a značku |
| Multiplayer | determinismus, intenty, v jádře žádné globální singletony, hráči jsou seznam délky jedna |
| Tramvaje a vlaky v pohybu | koleje jsou v grafu jako vlastní druh hran |
| Den, noc, počasí | barvy scény z jedné palety v `balance` |
| Gamepad | další `InputScheme` |
| Proměnlivé město | `worldSeed` řídí zaparkovaná auta, nálezy a nabídky zakázek |

## 13. Trasování zadání

Nejasná místa v zadání čtu takto: „noc je budou řídit" znamená NPC; „Stánky budou mít obrovské" znamená tanky a HP; „na minimálně označení" a „rozkliknout minimálně na věříš" znamená minimapu; „ať je tma. mnohem více nábojů" znamená „ať je tam mnohem víc nábojů", ne požadavek na tmu; „činu křoví" znamená „či u křoví".

| # | Požadavek | Kde |
|---|---|---|
| 1 | míření dotykem nestřílí, střelba dvojím ťuknutím | §7 schéma A, M4 |
| 2 | pohled shora, stěna z nejbližší strany, na rohu obě | §6, M1 |
| 3 | domy větší v poměru k postavám | skutečné měřítko, §5 a §6, M1 |
| 4 | schody na střechu | §8.1, M5 |
| 5 | lodě u břehu | §5.3 krok 9, M2 |
| 6 | větší a členitější mapa, zvláštní budovy, řadovky, výškové domy | skutečná mapa, §5, M1 |
| 7 | mapa ne pořád stejná | půdorys města je daný; mění se obsah podle `worldSeed`, §8.3, §8.4, §8.7 |
| 8 | NPC po chodníku, chodník pro tři, různé šířky, někde jen po jedné straně | §5.3 krok 4, §8.5, M1 a M3 |
| 9 | parky | §5.3 krok 2, M1 |
| 10 | víc aut s řidiči, pravostranný provoz, semafory, přednosti, kolony, troubení, předjíždění | §8.4, M3 |
| 11 | auta vypadají jako auta | §6, M2 |
| 12 | deformační zóny, zhasnuté světlo, oprava | §8.2, M4 a M5 |
| 13 | víc HP podle typu, tanky nejvíc | §8.2, M4 |
| 14 | střelné zbraně neublíží tanku ani pancéřovanému autu; plamenomet až po dlouhém držení | matice v §8.2, M4 |
| 15 | hoření, výbuch, varování na obrazovce | §8.2, M4 |
| 16 | ukazatel HP vozu | §8.2, M2 |
| 17 | pancíř ke koupi | §8.2, §8.6, M5 |
| 18 | místa pro úkoly a nákup s vlastním vzhledem a barvou na mapě | §8.6, M5 |
| 19 | info a nápověda na zapnutí | §7, M5 |
| 20 | minimapa na celou obrazovku s posunem | §7, M1 |
| 21 | Shift se směrem jako rozhlédnutí | §7, M2 |
| 22 | zbraně k nalezení u košů, laviček a křoví | §8.3, M4 |
| 23 | mnohem víc nábojů | §8.3, M4 |
| 24 | každá zbraň jiné poškození | §8.3, M4 |
| 25 | ujasnit platformu a ovládání | §2, §7 |
| 26 | skákání na loď a před autem | §8.1, M2 |
| 27 | Hanspaulka, Baba, řeka, přívoz, Zoo, ostrov s čističkou, Kulaťák, trať jako hranice | §5.1, M1 |
| 28 | gang, velitelské centrum, obrana základny, hádanky, kanalizace, společníci, příběh vil, multiplayer | §12 |

## 14. Odpovědi Olina (14. 12. 2026)

| Otázka | Odpověď |
|---|---|
| Výchozí ovládání na mobilu | jedna páčka, tlačítka a míření ťuknutím; dvě páčky jako volba |
| Orientace | na výšku |
| Multiplayer | teď ne, jádro je na něj připravené |
| Repo `lioilsources/Rajon` | veřejné |
| Prototyp v repu | jen šest herních souborů jako reference |
| Rozsah mapy | celý výřez od začátku |
