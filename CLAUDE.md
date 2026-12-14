# Rajón

## Účel
Mobilní akční hra shora (iOS, Android, na výšku) na skutečné mapě Hanspaulky a okolí z OpenStreetMap. Plán: `Prompts/01-PLAN-flutter-hanspaulka.md`, zadání `Prompts/00-ZADANI.md`.

## Build a test
```
flutter analyze && flutter test            # gate před pushem
flutter test integration_test -d <device>   # start appky na zařízení
flutter run --profile -d macos              # lokálně vždy --profile
```

## Mapa
- `lib/core/` čistý Dart: simulace, RNG, intenty, `balance.dart`. Bez Flutteru a Flame.
- `lib/game/` Flame: `RajonGame`, vstupy → `PlayerIntent`, kreslení.
- `lib/ui/` Flutter obrazovky. `lib/l10n/` ARB (cs, en).
- `docs/prototyp/` herní soubory webového prototypu, jen jako reference.
- `tool/map/` stavba mapy z OSM (od M1), `data/osm/` snímek dat.

## Invarianty
- Jádro je deterministické: náhoda jen z `Rng`, žádné hodiny, pevný krok 60 Hz. Hlídá `test/core/purity_test.dart` a `determinism_test.dart`.
- Herní čísla jen v `lib/core/balance.dart`.
- Vykreslení stav simulace jen čte.
- Žádný text pro hráče natvrdo, vše přes ARB.
- Mapová data: v appce i README uvádět „© přispěvatelé OpenStreetMap" (ODbL).
- Veřejné repo: žádné LAN IP, domovské cesty ani ID.

## Odchylky
- Android Gradle verze srovnané s Kaceny (Gradle 9.1.0, AGP 9.0.1, Kotlin 2.3.20); šablona `flutter create` s Gradle 9.3.1 na tomto stroji nesestavila plugin Flutteru.

## Kam dál
`Prompts/` plány, `docs/release.md` ruční kroky vydání, `docs/prototyp/` reference.
