# Plán M8: počasí a roční období

Navazuje na M7 (`04-PLAN-M7.md`: postup, den a noc, tramvaje a vlaky). Olin 16. 12. 2026: „pokračuj počasím a ročními obdobími“.

Invarianty platí dál: jádro deterministické (náhoda jen z `Rng`), čísla jen v `balance.dart`, vykreslení stav jen čte, texty přes ARB.

## 1. Cíl

Město se mění nejen během dne, ale i během roku a podle počasí. Déšť a sníh mění řízení (smyk) a dohled. Podzim vypadá jinak než léto. Každý krok jde vydat samostatně.

## 2. Kalendář a roční období (M8.1)

- **Datum** plyne z `Sim.clock`: den hry = `Balance.dayLength`, roční období trvá `Balance.seasonDays` herních dní (výchozí 6, tedy 2,4 h hraní). Rok má 4 období.
- Nová hra začíná **1. dnem podzimu** (Hanspaulka v listí, brzy přijde zima).
- Období mění:
  - **délku dne**: v zimě svítá v 7:30 a stmívá se v 16:30, v létě svítá ve 4:30 a stmívá se ve 21:00; tabulka `Balance.darknessByHour` se posune podle období;
  - **paletu**: tráva a koruny stromů (jaro svěže zelené s květy, léto tmavě zelené, podzim okrové a rezavé, zima holé větve);
  - **pravděpodobnosti počasí**.
- V HUD u hodin malá ikona období; v pauze datum („3. den zimy“).

## 3. Počasí (M8.1 jádro, M8.2 kresba)

- Stavy: **jasno, oblačno, déšť, bouřka, mlha, sníh**. `Sim.weather` je stav a `weatherAmount` 0..1 (náběh a doznění přes ~30 s).
- Změna počasí: Markovův řetězec každých `Balance.weatherStep` s hraní (výchozí 90 s), přechody podle období z tabulky v `balance`. Náhoda z vlastního `Rng` počasí, takže je deterministická a neruší ostatní.
- Sníh jen v zimě, bouřka jen v létě a na jaře; mlha hlavně ráno na podzim.

### Vliv na hru
- **Řízení**: přilnavost `VehiclePhysics` krát `Balance.gripRain` (0,75), `gripSnow` (0,5). Na sněhu auta kloužou, brzdná dráha delší. Doprava jezdí pomaleji (`trafficSpeed` krát 0,8 v dešti, 0,6 ve sněhu).
- **Dohled**: mlha a sníh zkracují dohled nepřátel a party stejně jako noc (`sightScale` bere minimum).
- **Lidé**: v dešti a sněhu méně chodců (`walkerScale` krát 0,5).
- Bouřka: blesky (záblesk celé scény a hrom po 1–3 s). Blesk neničí.

### Kresba (M8.2)
- Déšť: šikmé čárky v obrazovce, mokrá silnice tmavší, lampy a světlomety se v ní odrážejí (protáhlé skvrny).
- Sníh: padající vločky, postupně bílá vrstva na zemi a střechách (`snowCover` 0..1 v jádru roste při sněžení a taje mimo něj).
- Mlha: šedá vrstva, hustší dál od středu obrazovky.
- Oblačno: scéna o kus tmavší.
- Zvuky: smyčka deště, vítr ve sněhu, hrom (`tool/audio/make_sounds.py`).

## 4. Nastavení a uložení

- Nastavení „Počasí“ zapnuto/vypnuto (vypnuto = jasno, období dál plynou).
- Uložení: `weather`, `weatherAmount`, `snowCover` a stav `Rng` počasí. Starší uložení začne jasnem.

## 5. Pořadí a vydání

| Krok | Obsah | Vydání |
|---|---|---|
| M8.1 | kalendář, období, délka dne, stav počasí v jádru, vliv na řízení, dohled a hustotu, HUD, uložení | — |
| M8.2 | kresba počasí a období (déšť, sníh, mlha, blesky, barvy stromů a trávy, sněhová pokrývka), zvuky | v0.5.0-alpha |

Každý krok jeden PR s gate a průchodem na simulátoru (`integration_test/weather_tour_test.dart`: čtyři období, déšť v noci, sníh, mlha).

## 6. Rozhodnuto (doporučené výchozí volby, Olin je může změnit)

1. Roční období trvá 6 herních dní (2,4 h hraní); nová hra začíná na podzim.
2. Počasí se přehodnocuje každých 90 s hraní (Markovův řetězec), přechod trvá 30 s.
3. Sníh zůstává ležet a taje postupně.
4. Blesky jsou jen efekt, nic nezapálí.
