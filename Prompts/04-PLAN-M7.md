# Plán M7: postup, den a noc, tramvaje a vlaky

Navazuje na `01-PLAN-flutter-hanspaulka.md` (M0–M6 hotové, alfa v0.2.3). Olin 15. 12. 2026 vybral z §12 „Později“ tři témata:

- **a)** vylepšování party a zbraní;
- **a)** den a noc;
- **c)** tramvaje a vlaky v pohybu.

Invarianty platí dál: jádro deterministické, čísla jen v `balance.dart`, vykreslení stav jen čte, texty přes ARB.

## 1. Cíl

Hráč má důvod vydělávat i po prvních zakázkách: parta a zbraně sílí. Město žije v čase: přijde noc a jezdí tramvaje. Každá část jde vydat samostatně jako alfa.

## 2. Postup party a zbraní (M7a)

### 2.1 Parta
- Člen party má **úroveň 1–5**. Zkušenosti získává za zásahy a dokončené zakázky, kterých se účastnil (byl v bublině).
- Úroveň zvedá HP, přesnost (menší rozptyl) a rychlost střelby. Tabulka v `Balance.crewLevels`.
- V **baru** přibude ke každému členovi:
  - **výcvik**: koupí jednu úroveň, cena roste s úrovní, zkušenosti stačí jen na část;
  - **výzbroj**: dát členovi samopal místo pistole;
  - **propuštění**.
- Padlý člen přijde o úroveň a vrátí se do baru po zakázce (ne hned). Zůstává tím vylepšování smysluplné bez trvalé ztráty.
- Členové mají stálá jména z l10n (`crewNames`) a v panelu baru je vidět úroveň a zbraň.

### 2.2 Zbraně hráče
- Ve **zbrojnici** vylepšení po stupních 1–3 pro každou ruční zbraň:
  - zásobník a rychlost přebití;
  - poškození;
  - přesnost (pistole a samopal) nebo poloměr (granát, raketa).
- Stupeň zbraně se ukládá a je vidět v HUD u názvu zbraně (např. „Samopal II“).
- Ceny: jedna tabulka `Balance.weaponUpgrades`, roste geometricky; plný stupeň 3 všech zbraní odpovídá zhruba 15–20 zakázkám.

### 2.3 Postup hráče (lehký)
- **Pověst** (0–100) roste se zakázkami. Odemyká:
  - třetí stupeň zbraní;
  - čtvrtého a pátého člena party;
  - lepší zakázky na dispečinku (vyšší odměna, silnější nepřátelé).
- Žádné stromy dovedností.

### 2.4 Data a uložení
- `Actor` dostane `level`, `xp`; `PlayerState` dostane `weaponTier` (mapa zbraň → stupeň) a `reputation`.
- `Sim.saveVersion` 3 → 4. Starou hru přečíst s výchozími hodnotami, ne zahodit (migrace v `fromJson`).
- `ShopItem` přibude: `train`, `arm`, `dismiss`, `upgrade`.

## 3. Den a noc (M7a)

- **Herní čas** v jádru: `Sim.clock` v sekundách, jeden den = `Balance.dayLength` (výchozí 24 min hraní). Začátek nové hry v 18:00, ať hráč brzy vidí soumrak.
- Vykreslení čte `clock` a míchá **paletu scény** ze čtyř stavů: den, soumrak, noc, svítání. Paleta je jedna tabulka v `MapStyle` (barvy) a v `balance` (časy přechodů).
- V noci:
  - svítí okna (už jsou, jen se zesílí) a pouliční lampy na místech `highway=street_lamp` z OSM (pokud nejsou, podél silnic po 30 m);
  - auta mají světlomety (kužel před autem, jen kresba);
  - menší dohled nepřátel a party (`Balance.nightSight`), takže noc je plížení;
  - méně chodců a aut (násobek hustoty z `balance`).
- **Počasí** odkládám: déšť by potřeboval nové zvuky a fyziku smyku.
- Hodiny v HUD: malá ikona slunce nebo měsíce u peněz. Herní čas a den jdou do uložení.
- Volba v nastavení: „Den a noc“ zapnuto/vypnuto (vypnuto = věčný soumrak jako teď).

## 4. Tramvaje a vlaky (M7b)

### 4.1 Mapa
- `tool/map/build.py` dnes koleje jen kreslí a dělá z nich bariéru. Nově se z `railway=tram` a `railway=rail` postaví **kolejový graf**: uzly, hrany s polylinií a zastávky (`railway=tram_stop`, `public_transport=stop_position`, `railway=station|halt`).
- Výstup v `world.bin` jako nová sekce, `formatVersion` 6 → 7. Popis v `docs/map-format.md`, testy v `tool/map/tests`.
- Linky: vlastní relace `route=tram|train` z OSM, pokud jsou ve snímku; jinak trasy z ručního souboru `data/osm/overrides.yaml` (seznam hran od konečné ke konečné).

### 4.2 Simulace
- `lib/core/traffic/rail.dart`: vozidla jezdí po kolejovém grafu podle **jízdního řádu ze seedu** (interval z `balance`, např. tramvaj 4 min, vlak 10 min herního času; v noci řidší).
- Tramvaj: dvě až tři články za sebou (každý je `VehicleState` s délkou a kolizí), zastavuje na zastávkách 8 s, zvoní (nový zvuk `tram_bell.wav` v `tool/audio/make_sounds.py`).
- Vlak: lokomotiva a vozy, rychlost 60–80 km/h, na trati v Podbabě. Přejezdy (`railway=level_crossing`) zavřou závory a zastaví auta.
- Kolize: tramvaj a vlak jsou nezastavitelné. Auto v cestě odhodí a poškodí, chodce a hráče srazí (silné poškození). Tramvaj brzdí před překážkou, ale nezastaví včas při vysoké rychlosti, vlak nebrzdí.
- Hráč do tramvaje **nastoupí** na zastávce (tlačítko Vůz) a jede jako pasažér; vystoupí na další zastávce. Řídit ji nejde. Vlak jen projíždí.
- Střelba: tramvaj má hodně HP, nehoří, po zničení stojí jako vrak a blokuje trať, dokud ji neodtáhne (zmizí mimo záběr).
- Doprava v bublině: vozy vznikají a mizí na okraji bubliny jako auta, ale drží jízdní řád, takže tramvaj nikdy nevznikne uprostřed záběru.

### 4.3 Kreslení
- Tramvaj: dlouhý obdélník s oblými konci, okna, sběrač; barva červeno-krémová (obecná, ne logo DPP).
- Vlak: lokomotiva a vozy, šedozelené.
- Na minimapě a velké mapě tenká čára tratí a zastávky jako tečky.

## 5. Pořadí a vydání

| Krok | Obsah | Vydání |
|---|---|---|
| M7a.1 | postup party a zbraní, pověst, save v4 | v0.3.0-alpha |
| M7a.2 | den a noc, lampy, světlomety | v0.3.1-alpha |
| M7b.1 | kolejový graf v mapě, world.bin v7 | — |
| M7b.2 | tramvaje a vlaky v simulaci, nástup do tramvaje, přejezdy | v0.4.0-alpha |

Každý krok je jeden PR s gate (`flutter analyze && flutter test`, pytest mapy) a průchodem na simulátoru (integrační tour).

## 6. Testy

- Jádro: zkušenosti a úrovně party, ceny vylepšení, migrace uložení v3 → v4, determinismus s hodinami a jízdním řádem.
- Mapa: kolejový graf je souvislý pro každou linku, zastávky leží na grafu, přejezdy na křížení se silnicí.
- Simulace: tramvaj dojede z konečné na konečnou podle řádu; auto na přejezdu zastaví; tramvaj srazí auto v cestě.
- Výkon: s tramvajemi a vlakem drží simulační krok pod 4 ms na iPhonu 12 (měřit `DebugStats.peakStepMs`).
- Integrační tour: noc na Hanspaulce, jízda tramvají přes Vítězné náměstí, vlak v Podbabě.
- Screenshoty a video: přidat scény „noc“ a „tramvaj“ do `store_shots_test.dart`.

## 7. Rozhodnuto (Olin 15. 12. 2026: doporučené volby)

1. Délka herního dne (24 min).
2. Ztrácí padlý člen party úroveň, nebo umírá natrvalo (ztrácí úroveň).
3. Smí hráč tramvaj unést a řídit po kolejích (ne, jen jezdit jako pasažér).
4. Počasí (odložit za M7).
