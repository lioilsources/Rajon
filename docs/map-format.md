# Formát mapy

Mapu staví `tool/map/build.py` ze snímku `data/osm/snapshot.json.gz` a z ručních doplňků `data/osm/overrides.yaml`. Výstup je v `assets/map/` a commituje se. Stejný vstup dá bajt po bajtu stejný výstup; hlídá to `tool/map/tests/test_build.py`.

## Postup

```
python3 -m venv .venv && .venv/bin/pip install -r tool/map/requirements.txt
curl -o run/osm/Prag.osm.pbf https://download.bbbike.org/osm/bbbike/Prag/Prag.osm.pbf
.venv/bin/python tool/map/fetch.py run/osm/Prag.osm.pbf   # jen při obnově dat
.venv/bin/python tool/map/build.py                        # dlaždice a zpráva run/map-report.md
.venv/bin/python -m pytest -q tool/map/tests
```

Data jsou z regionálního výřezu OSM (BBBike, Praha), ne z Overpass API: veřejný Overpass hromadné dotazy odmítá. Snímek je ořezaný na výřez z plánu §5.1.

Zpráva ze stavby obsahuje počty, šířky chodníků, souřadnice míst a kontrolu dosažitelnosti pěšky ze startu. Kontrola hlásí chybu, když na vchod kteréhokoli místa (zbrojnice, dispečink, …) nejde dojít pěšky ze startu.

Zdi budov se přerušují, kudy přes ně vede silnice nebo cesta (kromě `highway=corridor` a `indoor=yes`), i když v OSM chybí `tunnel=building_passage`. Jinak by se dvůr přístupný jen průjezdem uzavřel; tak se stalo vchodu zbrojnice v Technické. Obrázek `run/map-reach.png` ukazuje dosažitelnou plochu zeleně a překážky oranžově.

## Souřadnice

Místní metry kolem středu výřezu: x na východ, y na jih (na obrazovce dolů). Uloženo jako int16 v decimetrech. Všechna čísla jsou little-endian. Soubory `.bin` jsou gzip.

## `world.bin`

| Pole | Typ |
|---|---|
| magic `RJWD`, verze, rezerva | 4 B, u16, u16 |
| střed výřezu: šířka, délka | f64, f64 |
| svět: minX, minY, maxX, maxY (m) | 4 × f32 |
| velikost dlaždice (m), dlaždic x, dlaždic y, jednotek na metr, metrů na pixel přehledky | u16, u16, u16, u16, f32 |
| místa: počet; jméno (u8 délka + UTF-8), x, y | u16; … f32, f32 |
| překážky: počet; druh, rezerva, počet bodů, body | u32; u8, u8, u16, i16 × 2n |
| povrch: šířka, výška (buněk), x0, y0, velikost buňky (m); příznaky po řádcích | u16, u16, f32, f32, f32; u8 × w·h |
| stání lodí: počet; druh (0 loď, 1 přívoz), rezerva, x, y, kurz (rad) | u16; u8, u8, f32, f32, f32 |
| přívozy: počet; index stání A, index stání B | u16; u16, u16 |
| parkovací místa: počet; x, y, kurz (1/256 otáčky) | u32; i16, i16, u8 |
| uzly silniční sítě: počet; x, y, příznaky (1 semafor), rezerva | u32; i16, i16, u8, u8 |
| úseky: počet; uzel A, uzel B, třída, příznaky, šířka (dm), chodník vlevo a vpravo (dm), počet bodů, body, počet přechodů; přechod: vzdálenost od A (dm), příznaky (1 semafor), rezerva | u32; u32, u32, u8, u8, u16, u8, u8, u16, i16 × 2n, u8; u16, u8, u8 |
| názvy ulic: počet; název (u8 délka + UTF-8); pak pro každý úsek index názvu (0xFFFF bez názvu) | u16; …; u16 × počet úseků |
| místa nálezů: počet; x, y, druh (1 lavička, 2 koš, 3 křoví), rezerva | u32; i16, i16, u8, u8 |
| místa s rolí: počet; x, y, vchod x, y, role (1 dispečink, 2 benzín, 3 dílna, 4 bistro, 5 bar, 6 zbrojnice, 7 přístav, 8 základna, 9 služebna), pořadí v roli | u16; i16 ×4, u8, u8 |
| střechy se schody: počet; výška dm, pata schodů x, y, horní konec x, y; počet bodů obrysu, body | u16; u16, i16 ×4; u8, (i16, i16)… |
| kolejové uzly: počet; x, y | u16; i16, i16 |
| koleje: počet; uzel A, uzel B, druh (1 tramvaj, 2 vlak), rezerva, počet bodů, body | u16; u16, u16, u8, u8, u16, i16 × 2n |
| zastávky: počet; kolej, vzdálenost od A (dm) | u16; u16, u16 |
| železniční přejezdy: počet; kolej, vzdálenost od A (dm), úsek silnice | u16; u16, u16, u32 |
| trasy: počet; druh, rezerva, počet kroků; krok: kolej + 1, záporně proti směru A → B | u16; u8, u8, u16; i16… |
| čtvrti: počet; id (u8 délka + UTF-8), x, y semínka | u8; … f32, f32 |
| mřížka čtvrtí: šířka, výška, x0, y0, velikost buňky (m); index čtvrti + 1 po řádcích (0 žádná) | u16, u16, f32, f32, f32; u8 × w·h |

Druhy překážek: 1 budova, 2 plot, 3 zeď, 4 živý plot, 5 skalní hrana, 6 trať, 7 břeh, 8 hranice mapy. Branky, přechody silnic přes ploty a koleje, mosty a mola už jsou z překážek vyříznuté. Kolize se staví z celé mapy najednou, aby nezávisely na načtených dlaždicích.

Verze `world.bin` je 8 (dlaždice mají dál verzi 1). Povrch po 1 m má příznaky 1 silnice, 2 chůze (chodník, cesta, schody, náměstí, molo, přechod), 4 splavná voda (voda bez mol). Stání lodí hledá `tool/map/extras.py` u konců mol, marín a přístavišť přívozu: místo ve vodě, kam se vejde trup 8 × 3 m souběžně s břehem a jeho bok je do 2 m od břehu. Přívoz je cesta `route=ferry` se stáním na obou koncích. Parkovací místa leží podél obytných ulic širokých aspoň 5,5 m po 7 m, ne blíž než 14 m ke křižovatce, přechodu nebo semaforu; která z nich obsadí auto, rozhoduje semínko světa ve hře.

Parkuje se napůl na chodníku, kde chodník je; bez chodníku jen v ulicích širokých aspoň 8 m, celou šířkou auta na vozovce.

Silniční síť (`tool/map/graph.py`) obsahuje jen třídy, po kterých jezdí doprava (bez `service` a `track`). Uzel je místo, kde se cesty potkávají nebo končí; úsek vede z A do B podle geometrie cesty. Body úseku jsou v pořadí jízdy, `oneway=-1` je otočený. Třída: 1 obytná zóna, 2 obytná a neklasifikovaná, 3 až 5 tertiary až primary, 6 trunk. Příznaky úseku: 1 jednosměrka, 2 a 4 dej přednost u A a u B, 8 a 16 stop u A a u B, 32 a 64 parkování vlevo a vpravo, 128 dva pruhy v každém směru (primary, secondary a trunk s `lanes` ≥ 4, jednosměrka ≥ 2; kruhový objezd nikdy). Šířka silnice: dva pruhy po 3,5 m na směr, ostatní ulice o třetinu širší, pokud to dovolí domy (10. percentil vzdálenosti k domům podél osy, mínus obrubník). Značka nebo semafor na úseku patří ke křižovatce do 40 m. Vjezd na kruhový objezd má vždy dej přednost. Chodník vlevo a vpravo je vzhledem ke směru A → B.

Místa nálezů jsou lavičky a koše z OSM a body v parcích a lesích po zhruba 28 m (rozmístěné pevným semínkem, mimo vozovku). Které z nich jsou aktivní, rozhoduje semínko světa ve hře.

Místa s rolí (plán §8.6) se berou z OSM (`amenity=fuel`, `shop=car_repair`, `fast_food` a `restaurant`, `pub` a `bar`, `amenity=police`, kotviště lodí) a z `sites:` v `overrides.yaml` (dispečinky, zbrojnice, základny a dvě služebny). Z každé role se vybere několik co nejvíc rozprostřených. Vchod je nejbližší bod hlavní souvislé silniční sítě: do 90 m, u přístavu do 360 m. Méně než tři místa jedné role jsou chyba stavby. Pumpy se berou všechny; kde má střed čtvrti (`districts:` v `overrides.yaml`) nejbližší pumpu dál než 1,2 km, přidá stavba vymyšlenou pumpu 8 m od nejbližší hlavní silnice (tertiary a výš).

Střechy se schody (plán §8.1) jsou všechny vily na Babě a zhruba 3 % plochých střech (podle stabilního hashe id budovy), s plochou 80–3000 m² a výškou do 20 m. Schody vedou u nejdelší stěny, kde je pata venku mimo jiné budovy.

Molo zakreslené jen čarou (`man_made=pier` bez uzavření) dostane plochu podle `width`, jinak 2,5 m.

## `tiles/t_<ix>_<iy>.bin`

Dlaždice 256 × 256 m, počítáno od severozápadního rohu světa. Vrstva 0 je povrch; další vrstvy (kanalizace) dostanou vlastní číslo.

| Pole | Typ |
|---|---|
| magic `RJTL`, verze, vrstva, rezerva, ix, iy, velikost (m), jednotek na metr | 4 B, u16, u8, u8, i16, i16, u16, u16 |
| sítě: počet; druh, vrstva, vrcholů, indexů, vrcholy (vůči rohu dlaždice), indexy | u16; u8, u8, u32, u32, i16 × 2n, u16 × m |
| budovy: počet; id OSM, druh, příznaky, výška (dm), prstenců; prstence (počet, body) | u32; u32, u8, u8, u16, u16; u16, i16 × 2n |
| předměty: počet; druh, a, b, rezerva, x, y | u32; u8, u8, u8, u8, i16, i16 |

Sítě jsou trojúhelníky v pořadí kreslení. Číslování druhů ploch a budov je v `lib/core/map/tile_data.dart` a v `build.py`. Plocha 24 je obrubník: pruh 25 cm na hraně vozovky, kde je chodník, přerušený tam, kde ulici kříží jiná vozovka. Plot a zeď se kreslí 22 a 45 cm široké, aby byly ve hře vidět; hra pod ně přidá stín. Budova patří do dlaždice svého těžiště. Vnější prstenec je proti směru hodinových ručiček v číslech x-východ/y-jih, dvory po směru. Předmět „strom" má v `a` poloměr koruny v dm a v `b` výšku v m. Předmět „lampa" (druh 6) je pouliční lampa z OSM (`highway=street_lamp`); v noci kolem ní hra kreslí kruh světla.

## `overview.png`

Celá mapa po 2 m na pixel pro minimapu a velkou mapu.

Kolejový graf (`tool/map/rail.py`, M7b) staví z `railway=tram|light_rail` tramvajové a z `railway=rail|narrow_gauge` vlakové koleje, bez tunelů a bez kolejí `service=yard|siding|spur`. Zastávka (`railway=tram_stop`, `public_transport=stop_position` s `tram`/`train=yes`) leží na každé koleji svého druhu do 12 m, nádraží a zastávka vlaku (`railway=station|halt`) do 60 m; dvě zastávky na jedné koleji blíž než 30 m jsou jedna. Železniční přejezd je křížení vlakové koleje s úsekem silnice do 15 m od uzlu `railway=level_crossing`. Snímek nemá relace linek, proto trasy vedou nejkratší cestou mezi konci kolejí (většinou na okraji mapy); kratší než 400 m se zahodí.


Čtvrti (`tool/map/districts.py`, M9a) rostou ze semínek v `districts:` v `overrides.yaml` po mřížce 16 m. Buňka na hlavní ulici (secondary a výš), na koleji nebo na vodě stojí 30× víc než volná plocha, takže hranice sedají na hlavní ulice, tratě a řeku. Id čtvrti je klíč jména v ARB (`district_<id>`).
