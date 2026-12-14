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

Zpráva ze stavby obsahuje počty, šířky chodníků, souřadnice míst a kontrolu dosažitelnosti pěšky ze startu. Obrázek `run/map-reach.png` ukazuje dosažitelnou plochu zeleně a překážky oranžově.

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

Druhy překážek: 1 budova, 2 plot, 3 zeď, 4 živý plot, 5 skalní hrana, 6 trať, 7 břeh, 8 hranice mapy. Branky, přechody silnic přes ploty a koleje, mosty a mola už jsou z překážek vyříznuté. Kolize se staví z celé mapy najednou, aby nezávisely na načtených dlaždicích.

## `tiles/t_<ix>_<iy>.bin`

Dlaždice 256 × 256 m, počítáno od severozápadního rohu světa. Vrstva 0 je povrch; další vrstvy (kanalizace) dostanou vlastní číslo.

| Pole | Typ |
|---|---|
| magic `RJTL`, verze, vrstva, rezerva, ix, iy, velikost (m), jednotek na metr | 4 B, u16, u8, u8, i16, i16, u16, u16 |
| sítě: počet; druh, vrstva, vrcholů, indexů, vrcholy (vůči rohu dlaždice), indexy | u16; u8, u8, u32, u32, i16 × 2n, u16 × m |
| budovy: počet; id OSM, druh, příznaky, výška (dm), prstenců; prstence (počet, body) | u32; u32, u8, u8, u16, u16; u16, i16 × 2n |
| předměty: počet; druh, a, b, rezerva, x, y | u32; u8, u8, u8, u8, i16, i16 |

Sítě jsou trojúhelníky v pořadí kreslení. Číslování druhů ploch a budov je v `lib/core/map/tile_data.dart` a v `build.py`. Budova patří do dlaždice svého těžiště. Vnější prstenec je proti směru hodinových ručiček v číslech x-východ/y-jih, dvory po směru. Předmět „strom" má v `a` poloměr koruny v dm a v `b` výšku v m.

## `overview.png`

Celá mapa po 2 m na pixel pro minimapu a velkou mapu.
