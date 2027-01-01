# Rajón

## Účel
Mobilní akční hra shora (iOS, Android, na výšku) na skutečné mapě Hanspaulky a okolí z OpenStreetMap. Plán: `Prompts/01-PLAN-flutter-hanspaulka.md`, zadání `Prompts/00-ZADANI.md`.

## Build a test
```
flutter analyze && flutter test            # gate před pushem
flutter test integration_test -d <device>   # start appky na zařízení
flutter run --profile -d macos              # lokálně vždy --profile
.venv/bin/python -m pytest -q tool/map/tests tool/avatar/tests tool/sync # mapa (docs/map-format.md), atributy
```

## Mapa
- `lib/core/` čistý Dart: simulace, RNG, intenty, `balance.dart`. Bez Flutteru a Flame.
- `lib/game/` Flame: `RajonGame`, vstupy → `PlayerIntent`, kreslení.
- `lib/ui/` Flutter obrazovky. `lib/l10n/` ARB (cs, en).
- `docs/prototyp/` herní soubory webového prototypu, jen jako reference.
- `lib/core/map/` čtení mapy a kolize; `lib/game/` dlaždice a kreslení.
- `lib/core/traffic/` doprava a chodci (`docs/doprava.md`).
- `lib/core/combat/` zbraně, poškození, nepřátelé, parta, nálezy (`docs/boj.md`).
- `lib/core/modes/` režimy hry po síti, „Na špiona“ (`docs/spion.md`).
- `lib/core/law/` hledanost, svědci, policie, dopadení (`docs/policie.md`).
- `lib/game/figure/` figurky shora, `lib/ui/figure_lab_screen.dart` dílna figurek, `lib/core/look/` recept, šatna a obsazení, `tool/avatar/` atributy a portréty z Avataru (`docs/figurka.md`).
- `tool/map/` stavba mapy z OSM (Python), `data/osm/` snímek a ruční doplňky, `assets/map/` výstup.
- `lib/game/gamepad/` herní ovladač a druhý hráč, `lib/ui/pad_navigator.dart` panely ovladačem (`docs/gamepad.md`).
- `lib/core/sync_probe.dart` test shody platforem pro hru po síti, `tool/sync/` porovnání (`docs/sit.md`).
- `lib/core/net/` lockstep, `lib/game/net/` (i relay v appce pro hru po Wi-Fi) a `lib/ui/net_screen.dart` hra po síti. Po změně jádra nebo mapy `dart run tool/net/rules.dart`.
- `server/relay/` přeposílání vstupů pro hru po síti jako Cloudflare Worker (`docs/sit.md`); testy `cd server/relay && npm ci && npm test`.
- `lib/game/measure.dart` anonymní statistiky a žádost o hodnocení (`docs/telemetry.md`).
- `tool/audio/` výroba zvuků, hudby a hlášek do `assets/audio/` (`docs/zvuk.md`); `lib/game/feedback.dart` zvuk, hlášky a vibrace ze stavu hry, `radio.dart` rádio.

## Invarianty
- Jádro je deterministické: náhoda jen z `Rng`, žádné hodiny, pevný krok 60 Hz. Hlídá `test/core/purity_test.dart` a `determinism_test.dart`.
- Herní čísla jen v `lib/core/balance.dart`.
- Vykreslení stav simulace jen čte.
- Žádný text pro hráče natvrdo, vše přes ARB.
- Mapová data: v appce i README uvádět „© přispěvatelé OpenStreetMap" (ODbL).
- Veřejné repo: žádné LAN IP, domovské cesty ani ID.

## Odchylky
- CI má navíc joby `map-tools` (pytest stavby mapy v Pythonu) a `relay` (testy v Node); iOS build, vydání pro macOS a `Sync macos` běží na vlastním runneru (`vars.IOS_RUNNER`).
- Data OSM z výřezu BBBike místo Overpass API (Overpass hromadné dotazy odmítá).

## Kam dál
`Prompts/` plány, `docs/release.md` ruční kroky vydání, `docs/prototyp/` reference.
