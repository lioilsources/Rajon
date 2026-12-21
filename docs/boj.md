# Boj (M4)

Jádro je v `lib/core/combat/`, čísla v `lib/core/balance.dart`, kreslení v `lib/game/combat_painter.dart`.

## Zbraně a poškození
- Ruční zbraně: pistole, samopal, granáty, raketomet, plamenomet (přepíná Zbraň / Q). Ve voze kulomet, v tanku kanón, náboje neomezené.
- Druhy poškození: kulka, výbuch, oheň, náraz. Kulky pancéřovanému autu ani tanku neublíží. Výbuch je ubírá zčásti. Oheň pancéřované auto pálí po 2 s souvislého plamene, tank po 4 s.
- Výbuch slábne ke kraji poloměru na 40 %. Vesta pohltí polovinu zásahu, dokud vydrží.
- Vůz má šest zón: čtyři rohy a dva boky. První zásah rohu zhasne jeho světlo. Opotřebení nad 8 % HP zónu promáčkne, nad 20 % ji rozbije. Dva rozbité přední rohy snižují nejvyšší rychlost.
- Pod 20 % HP vůz hoří a ztrácí 2 % HP za sekundu. Po vyhoření do 3 s vybuchne s poloměrem 8 m a zůstane z něj vrak. Hráč ve voze dostane hlášku, a když stojí venku poblíž, vidí kruh bezpečné vzdálenosti.
- Nárazy nad 4 m/s poškodí oba vozy. Vůz řízený hráčem srazí lidi.
- Miny: nejvýš 5 najednou, kladou se za vůz, odjistí se po 1,2 s.

## Zásobníky (plán Z5a)

- Pistole, samopal, raketomet a plamenomet mají zásobník (`WeaponSpec.magazine`) a čas přebití (`reload`); granát se hází ze zásoby. `PlayerState.ammo` je zásoba mimo zásobník, `loaded` náboje v zásobníku.
- Výstřel bere ze zásobníku. Prázdný zásobník se přebije sám, dřív hráč přebije tlačítkem: R, na ovladači X (pěšky), dotykem klepnutím na zbraň v ruce v liště. Při přebíjení se nestřílí; jiná zbraň přebíjení zruší.
- Zbraň, která ještě nebyla nabitá (nová hra, starší uložení), se nabije ze zásoby hned.
- Zbrojnice prodává dvě řady vylepšení na zbraň: větší zásobník (+25 % za stupeň) a rychlejší přebíjení (−20 % za stupeň), ceny `Balance.priceMagazine` a `priceReload`, poslední stupeň chce pověst jako ostatní vylepšení.
- Lišta ukazuje součet nábojů a pruh přebíjení, řádek zbraně „v zásobníku / v zásobě“. Parta a nepřátelé zásobníky nemají.
- Uložení nese `mag`, `mt`, `rt` a probíhající přebíjení `rl`; verze se nemění, chybějící pole mají výchozí hodnoty.

## Motory a auta (plán Z5b)

- Pod 40 % HP má auto opotřebovaný motor (`VehicleState.engineWeak`): nejvyšší rychlost klesá až na 60 % při nule HP, plyn každých 1,4 s na chvíli vypadne a z kapoty se kouří. Lodě, vlaky a tanky to nemají. Oprava v dílně motor spraví.
- **Rachotina** (`VehicleKind.rattler`): levná, 200 HP, pomalá; pod plynem jí občas chcípne motor (asi jednou za 17 s na 1,4 s, náhoda z `Rng`, událost `stall`).
- **Sporťák** (`VehicleKind.sports`): nejrychlejší auto (48 m/s), na mokru ztrácí přilnavost 1,7× víc než ostatní (`VehicleSpec.wetSlip`).
- Malé a osobní auto jsou o něco rychlejší (40 a 34 m/s). Obě nové auta jezdí v dopravě, parkují u chodníku a stojí v ukázce u startu.
- Zvuk motoru stoupá po stupních (`FeedbackWatcher.gearRate`): pět stupňů, u těžkých vozů čtyři; převodovka zůstává automatická.

## Pohyb a rvačka (plán Z2a)
Logika v `lib/core/sim.dart` (pohyb), `lib/core/combat/melee.dart` (rány) a `lib/core/knock.dart` (odhození, omráčení); čísla v sekci `movement` v `balance.dart`.

- **Rozjezd:** plné tempo za 0,12 s, zastavení za 0,08 s. Proti zdi rychlost zmizí, nenahromadí se.
- **Sprint:** držet Ctrl, L3, nebo stick až na okraj (nad 95 %). 1,5× tempo, výdrž 4 s, dobíjí se 0,5 s za s; po vyčerpání jde znovu až s 1 s v zásobě.
- **Úskok** (tlačítko Úskok, dřív Skok): kotoul 4 m za 0,35 s, prvních 0,2 s hráče nic nezasáhne (kulky proletí, výbuch neublíží), pak pauza 0,6 s. U lodi v dosahu nebo když je do 3 m před hráčem plot, živý plot nebo břeh, tlačítko skočí jako dřív.
- **Pěsti:** vždy ve slotu 0 (klávesa 1), bez nábojů. Kombinace levá, pravá, kop za 12, 12, 22; dosah 1,4 m, výseč 100°. Další rána do 0,7 s pokračuje v kombinaci. Rána natočí hráče k nejbližšímu soupeři do 3,5 m ve výseči 60°.
- **Pažba:** se střelnou zbraní a soupeřem do 1,2 m před sebou hráč udeří pažbou (14) místo výstřelu, bez nábojů.
- **Odhození a omráčení:** rána, výbuch a pomalé auto (1–3 m/s) hodí člověka dozadu a omráčí ho na 0,5 s, kop na 1,2 s a srazí ho na zem. Platí pro hráče, nepřátele, partu, policii i chodce. Omráčený nejedná; chodec pak utíká.
- **Tichý zásah:** rána zezadu (do 60° od zad) do toho, kdo o hráči neví, ho složí hned. Nedělá hluk; zločin se počítá, jen když to někdo viděl. Neví o hráči: nepřítel bez poplachu, policista, když hráč není hledaný, chodec, který neutíká.
- **Pozornost nepřátel:** bez poplachu vidí jen dopředu (±70°). Poplach na 6 s: když hráče uvidí, když je zasáhne rána nebo když slyší střelbu do 25 m; pak vidí dokola.
- **Nepřátelé zblízka:** do 2 m přejdou na pěsti (10 za ránu, každých 0,8 s).
- **Chodci:** kdo do nich vrazí, ten je odstrčí.
- **Ovladač:** L2 drží zámek na nejbližším soupeři do 20 m, kamera drží oba v záběru.
- **Obraz a zvuk:** zásah zastaví hru na 3 snímky a krátce otřese kamerou. Kotoul zvedá prach, omráčenému krouží nad hlavou hvězdičky, sražený leží. Zvuky `punch.wav` a `whoosh.wav` z `tool/audio/make_sounds.py`, vibrace při zásahu.
- Uložená hra má verzi 8: sloty zbraní se posunuly o pěsti, starší uložení posune slot o jeden.
- Testy `test/core/movement_test.dart`, průchod se snímky `integration_test/melee_tour_test.dart`.

## Míření (plán §7)
- Bez cíle se střílí po směru postavy s domířením na nejbližšího nepřítele v kuželu.
- Ťuknutí do světa zamkne cíl nebo bod. Ťuknutí na zámek ho zruší.
- Dvojí ťuknutí vystřelí nebo hodí granát na místo.
- Ve schématu B střílí pravá páčka nad 45 %. Na macOS myš míří a levé tlačítko střílí.

## Nepřátelé a parta
- Hlídky: 26 míst podle semínka světa, skupiny po 2–3. Objeví se, když je hráč 50–150 m daleko. Zmizí za 230 m, po vybití se obnoví za 2 min.
- Parta jde po stopě hráče, střílí na nepřátele a nastupuje s ním. Tlačítko Vysadit (X) ji vysadí.

## Nálezy
- Místa jsou lavičky a koše z OSM a body v parcích a lesích (`world.bin` v4). Aktivních je 5 % podle semínka světa.
- Nález obsahuje náboje do jedné zbraně nebo vestu. Sebraný se vrátí po 10 minutách.

## Ladění
Panel v ladicím buildu má tlačítka Pancíř, Oprava a + parťák. Do M5 zastupují dílnu a bar.

## Místa a obchody (M5)
- U vchodu místa (barevná plocha na silnici) se objeví tlačítko. Otevře panel místa a hra se zatím zastaví.
- Bistro prodává jídlo, zbrojnice vestu a náboje, benzín tankování a kanystr. Dílna nabízí opravu, pancíř, mytí a lak. V baru se najímá parťák.
- **Palivo (Z1):** vozy berou o čtvrtinu méně, než mají ve specifikaci (`Balance.fuelUseFactor`). Pod 15 jednotkami hra jednou varuje a šipka ukazuje k nejbližší pumpě. Kanystr (30 Kč) nese hráč jen jeden; dolije 35, když nasedne do auta s méně než polovinou nádrže. Ukládá se (uložení verze 6).
- **HUD (Z1):** lišta zbraní se siluetou, náboji a tečkami stupně; ťuknutí nebo klávesy 1–5 vyberou zbraň (`PlayerIntent.weaponSlot`). Postava drží vybranou zbraň v ruce, parta a nepřátelé také. Ve voze ukazuje tachometr km/h a ryskou limit ulice (`Balance.speedLimit` podle třídy silnice); nad limitem zčervená.
- Nákup jde do jádra jako `ShopOrder` v `PlayerIntent`, takže je deterministický.
- Ceny jsou v `Balance` (podle prototypu): jídlo 20, vesta 45, náboje 35, mytí 12, lak 25, nábor 80 a pancíř 320 Kč. Palivo stojí 0,85 Kč za jednotku, oprava 0,9 Kč za chybějící HP.
- Jízda mimo silnici auto zašpiní.
- Po smrti se hráč probere u vchodu nejbližšího bistra. Zaplatí pokutu 10 % peněz, nejméně 50 Kč.
- Místa mají stav s vlastníkem. Zatím je bez vlastníka, ale ukládá se.

## Zakázky (M5)
- Každý dispečink nabízí tři zakázky podle semínka světa. Po vzaté zakázce nabídne další trojici.
- Start a cíl jsou body hlavní silniční sítě 200–900 m od dispečinku. Odměna roste s délkou cesty.
- Druhy zakázek:
  - **Taxi**: zastav u hosta, nastoupí do libovolného vozu s volným místem. Odvez ho na značku.
  - **Zásilka**: zastav u značky, balík je ve voze. Pak zastav u druhé značky.
  - **Zásah**: označený nepřítel má 150 HP. Zakázka je hotová, jakmile padne.
  - **Ochrana**: dojdi ke klientovi a 28 s ho drž naživu. Každých 6 s přijde nepřítel.
  - **Nálož**: pěšky u značky drž Čin 1,6 s. Po 8 s bouchne. Zaplatí se, jen když jsi dál než 15 m.
- Cíl je ve hře jako pulzující kruh a mimo záběr jako šipka na okraji. Je vidět i na minimapě.
- Zakázku jde zrušit v panelu dispečinku. Uložení si pamatuje nabídky, rozjetá zakázka se neukládá.

### Ruční seznam pro zásah, ochranu a nálož (plán M5)
1. Vezmi Zásah, dojeď ke značce, zastřel cíl: přijde hláška s odměnou.
2. Vezmi Ochranu, dojdi ke klientovi (bílá postava): běží odpočet, chodí nepřátelé. Když klient přežije, přijde odměna. Když padne, zakázka padne.
3. Vezmi Nálož, u značky pěšky drž Čin, utíkej: po výbuchu dál než 15 m přijde odměna, blíž ne.

## Střechy (M5, plán §8.1)
- Ve hře je 23 střech se schody: vily na Babě a asi 3 % plochých střech.
- Pohyb:
  - Čin u paty schodů vyvede nahoru, Čin u horního konce zpátky dolů.
  - Na střeše se chodí jen v obrysu budovy.
  - Skok přes okraj shodí hráče dolů a ubere 25 zdraví. Skok uvnitř obrysu zůstane na střeše.
- Ze střechy letí střely přes zdi. Granát dopadne na ulici pod střechou.

## Postup (M7a, plán `Prompts/04-PLAN-M7.md` §2)
Čísla jsou v `Balance` v sekci progression.
- **Parta:**
  - Členové mají úroveň 1–5. Zkušenosti získávají za nepřítele, kterého sami složili, a za každou splněnou zakázku.
  - Vyšší úroveň dává víc HP, kratší pauzu mezi výstřely a přesnější mušku.
- **Bar:**
  - Najmout parťáka.
  - Výcvik na další úroveň: cena je úroveň × 120 Kč.
  - Samopal místo pistole.
  - Propustit.
  - Vzít zpět padlého člena.
- **Padlí:** padlý člen přijde o úroveň. Po další zakázce, splněné i nesplněné, čeká v baru a za 30 Kč se vrátí.
- **Zbrojnice:** každá ruční zbraň má dva stupně vylepšení (II a III). Stupeň zvyšuje poškození, rychlost střelby, přesnost a poloměr výbuchu. Stupeň vidíš v HUD u názvu zbraně.
- **Pověst 0–100:**
  - Splněná zakázka přidá 8, nesplněná nebo zrušená ubere 4.
  - Při 40 se odemkne stupeň III.
  - Při 25 a 50 se odemkne čtvrtý a pátý člen party.
  - Odměny za zakázky a odolnost cílů rostou s pověstí, při 100 o polovinu, resp. o 40 %.
  - Co je zamčené pověstí, ukazuje panel místo ceny („Pověst 40“).
- **Uložení:** verze 4. Uložená hra verze 3 se načte s nulovou pověstí a bez vylepšení.

## Čtvrti a vliv (M9a)

Mapa je rozdělená na 10 čtvrtí (`tool/map/districts.py`, hranice po hlavních ulicích, tratích a řece). V každé má hráč **vliv** 0–100; zbytek patří soupeřícímu gangu (M9c). Nová hra začíná všude na 20. Logika je v `lib/core/places/districts.dart`, čísla v sekci „districts and influence“ v `balance.dart`.

- Splněná zakázka přidá 14 ve čtvrti, kde skončila; nesplněná 5 ubere. Sestřelený nepřítel přidá 1,5 tam, kde padl.
- Vliv se sám vrací k 20, o 6 bodů za herní den (nahoru i dolů).
- Od 60 je čtvrť **hráčova** (zpráva „… je tvoje čtvrť“, při ztrátě „Čtvrť … ti vyklouzla“):
  - pumpa, dílna a bistro v ní účtují o 25 % méně (jídlo, palivo, oprava, pancíř, mytí, barva);
  - hlídky nepřátel v ní chodí po jednom;
  - každý nový herní den zaplatí 120 Kč (výběr ze všech hráčových čtvrtí naráz).
- Velká mapa barví čtvrti od barvy gangu (fialová) po barvu hráče (oranžová) a ukazuje jméno a procento; přepínač „Čtvrti“ v legendě vrstvu skryje. Pauza ukazuje čtvrť, kde hráč stojí, a vliv v ní.
- Uložení verze 5 nese vliv podle id čtvrti; starší uložení začne všude na 20.

## Základna (M9b)

Na mapě jsou 4 budovy, které jde koupit jako základnu (`sites:` s rolí `base` v `overrides.yaml`). Základna je jen jedna a stojí 2000 Kč (asi deset zakázek). Logika je v `lib/core/places/base.dart`, čísla v sekci „base“ v `balance.dart`.

- **Sklad**: uloží všechny nesené náboje a vydá je zpět až do limitu zbraní. Při smrti teď hráč přijde o polovinu nesených nábojů; sklad o nic nepřijde.
- **Probuzení**: kdo má základnu, probudí se po smrti u ní, ne u bistra.
- **Garáž** má 2 stání. Auto se zaparkuje s barvou, pancířem a stavem; vyjede s plnou nádrží. Lodě a vozidla na kolejích se nevejdou.
- **Vylepšení** (každé jednou):
  - kulometné hnízdo (900 Kč) střílí na nepřátele do 24 m od dveří;
  - lékárna (600 Kč) léčí hráče i partu do 14 m od dveří o 6 HP/s;
  - třetí stání v garáži (700 Kč).
- **Stráž**: člen party může zůstat u základny, nejvýš 3. Stojí u dveří a střílí. Za hráčem nechodí, nenastupuje a po hráčově smrti se k němu nepřidá. Dál se počítá do party; „zpět do party“ ho vrátí.
- Ukládá se v klíči `base` (verze uložení zůstává 5); starší uložení základnu nemá.

## Gang a nájezdy (M9c)

Soupeřící gang **Fialová ruka** (smyšlený, fialová barva) sídlí u silnice nejblíž středu čtvrti, která je nejdál od startu. Na velké mapě je sídlo označené. Logika je v `lib/core/places/gang.dart`, čísla v sekci „the rival gang“ v `balance.dart`.

- **Nájezd**: nejvýš jeden za herní den, od druhého dne. Přijde jen na hráče, který má základnu nebo aspoň jednu čtvrť.
  - Cíl je základna (s pravděpodobností 50 %, když má hráč i čtvrti) nebo náhodná hráčova čtvrť.
  - Začne v náhodnou hodinu mezi 9 a 22. Minutu předem přijde varování a minimapa i scéna ukážou cíl.
- **Když je hráč do 220 m od cíle**, přijde 4–8 nájezdníků (každé 2 dny o jednoho víc). Jdou k cíli a drží ho.
  - Většina přijede **auty gangu** (dodávka a sedan, nejvýš 3 v autě). Auto vyjede z pruhu 80–160 m od cíle, který hráč vidí, a jede po silniční síti nejkratší trasou (`Traffic.routeTo`). Trasa smí být nejvýš 2,2× delší než vzdušná čára.
  - Nájezdníci vystoupí do 22 m od cíle, po 45 s jízdy, když auto 4 s stojí, nebo když je auto rozstřílené (pak s polovičním zdravím).
  - Kdo se do aut nevejde (žádná vhodná trasa), přijde pěšky ze vzdálenosti 45 m.
  - Když padnou všichni, nájezd je odražený: 300 Kč a +10 vlivu.
  - Když za 150 s nepadnou, gang vyhrál: čtvrť ztratí 25 vlivu, základna polovinu skladu.
- **Když hráč není poblíž**, rozhodne obrana:
  - u základny body za stráž (2), kulometné hnízdo (3), hradbu (3) a lékárnu (1);
  - ve čtvrti bod za každých 8 vlivu nad 60;
  - šance na odražení je obrana / (obrana + počet nájezdníků).
- **Hradba a brána** (800 Kč) je čtvrté vylepšení základny a počítá se jen do obrany při nájezdu.
- **Sídlo**: do 140 m od sídla se objeví 8 obránců s 80 HP; nad 320 m zase zmizí.
  - Když padnou všichni, gang přišel o sídlo: 1500 Kč a čtvrť sídla je hráčova (vliv 100).
  - Pak gang 3 herní dny nic nepodnikne a sídlo se znovu obsadí.
- Ukládá se v klíči `gang`: stav náhody, den dalšího nájezdu, klid po porážce a počet porážek. Rozběhnutý nájezd se neukládá (jako zakázka).
- **Vyhnat gang**: dispečink nabízí jako čtvrtou zakázku (mimo tři dané semínkem) vyčištění rohu ve čtvrti gangu.
  - Na silnici v té čtvrti, dál než 140 m od sídla, čeká 5 nepřátel.
  - Když padnou, zakázka zaplatí 450 Kč (s pověstí víc) a +20 vlivu v té čtvrti.
  - Zakázka se nenabízí, dokud gang leží v klidu po ztrátě sídla.
