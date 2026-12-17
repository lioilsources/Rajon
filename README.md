# Rajón

Akční hra shora pro iOS a Android, hraná na výšku (s herním ovladačem na šířku), a pro desktop: macOS, Windows a Linux (AppImage) na celou obrazovku s klávesnicí a myší. Odehrává se na skutečné mapě pražské Hanspaulky, osady Baba, Podbaby a okolí řeky. Ve vývoji.

## Spuštění

```
flutter pub get
flutter run --profile -d macos
```

Testy: `flutter analyze && flutter test`.

## Stav

M2, vozidla a lodě: zaparkovaná auta všech typů, nástup a jízda, lodě u mol, přívoz Podbaba – Podhoří, skok přes ploty, HUD, schémata ovládání A a B v nastavení, rozhlédnutí tahem prstu nebo Shiftem. Před tím M1: mapa Hanspaulky z OpenStreetMap, chůze s kolizemi, pohled shora se stěnami domů, minimapa a velká mapa. Plán dalších milníků je v `Prompts/01-PLAN-flutter-hanspaulka.md`.

## Ovládání

Klávesnice a myš: tabulka v Nastavení appky. Herní ovladač: `docs/gamepad.md`.

## Zvuk

Efekty, hudbu rádia a hlášky postavy popisuje `docs/zvuk.md`. Český hlas Kasandra © Ondřej Šimek, CC BY 4.0 ([rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices)).

## Mapa

Stavbu mapy z dat OSM popisuje `docs/map-format.md`.

## Mapová data

Mapa vychází z dat © přispěvatelé [OpenStreetMap](https://www.openstreetmap.org/copyright), dostupných pod licencí Open Database License (ODbL).
