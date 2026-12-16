# Handoff: screenshoty do storů (M6)

Pro: MacBook (simulátor). Na M2 se screenshoty nedělají.
Výsledek předej Olinovi, do storů je nahrává on.

## Příprava
```
git pull && flutter pub get
xcrun simctl boot "iPhone 17 Pro Max"   # 6,9″, 1320 × 2868
```
Tour běží v debug buildu. `STORE_SHOTS=true` skryje ladicí panel, `TOUR_HOLD=6` drží každou scénu 6 s na vyfocení:
```
flutter test integration_test/<tour>.dart -d <simulátor> --dart-define=STORE_SHOTS=true --dart-define=TOUR_HOLD=6
xcrun simctl io <simulátor> screenshot shots/ios69/NN-nazev.png
```
Fotit během držení scény. Ve stavovém řádku nastav čas 9:41 a plnou baterii:
```
xcrun simctl status_bar <simulátor> override --time 9:41 --batteryLevel 100 --cellularBars 4
```

## Co vyfotit (pořadí v obchodě)
| # | Tour | Scéna | Co má být vidět |
|---|---|---|---|
| 1 | `tour_test` | 4 | jízda autem ulicí, širší pohled, budovy ve výšce |
| 2 | `combat_tour_test` | výbuch granátu | střelba a hořící auto |
| 3 | `jobs_tour_test` | nabídky | panel dispečinku se třemi zakázkami |
| 4 | `jobs_tour_test` | cíl | šipka k cíli a text úkolu nahoře |
| 5 | `places_tour_test` | dílna | panel místa s nákupy |
| 6 | `roofs_tour_test` | scéna 2 | hráč na střeše, ulice pod ním |
| 7 | `tour_test` | 5 | přívoz na Vltavě |
| 8 | mapa | — | velká mapa s legendou (ťuknout na minimapu) |

Jazyk: čeština (nastavení simulátoru cs) i angličtina, stejná sada.

## Skript
Celou sadu (12 snímků) nafotí jeden příkaz na spuštěném simulátoru iPhone 6,9″:
```
bin/store-shots.sh <udid> cs 4 && bin/store-shots.sh <udid> en 4
```
Skript nastaví jazyk a stavový řádek (9:41), spustí `integration_test/store_shots_test.dart` a vyfotí každou scénu (`SHOT <název>` v logu). Scény: titul, jízda, boj, granát, dispečink, zakázka, dílna, střecha, přívoz, tramvaj, noc, mapa (tramvaj a noc od M7). App Store bere nejvýš 10 snímků: do obchodu jde vše kromě `00-title` a `08-privoz`. Ladicí panel je skrytý přes `--dart-define=STORE_SHOTS=true`. Běh trvá asi 4 minuty; přes `nohup`, simulátor občas spadne.

## Rozměry
- iPhone 6,9″: 1320 × 2868 (povinné). 6,5″ App Store dopočítá.
- iPad: hra je jen pro telefon na výšku, iPad screenshoty nejsou potřeba, pokud se v ASC nepovolí iPad.
- Google Play: telefon 1080 × 1920 až 1080 × 2400 (Pixel emulátor nebo zmenšený iOS snímek bez stavového řádku). Feature graphic 1024 × 500: ikona a název na tmavém pozadí `#13110E`.

## Kam uložit
`run/store-shots/{ios69,play}/{cs,en}/NN-nazev.png` (gitignorováno). Olinovi poslat složku nebo kontaktní arch:
```
ffmpeg -pattern_type glob -i 'run/store-shots/ios69/cs/*.png' -vf "scale=330:-1,tile=4x2" -frames:v 1 run/store-shots/sheet-cs.png
```

## Pozor
- Žádné skutečné osoby, značky ani SPZ. Místa mají smyšlená jména, mapa je OSM.
- Popisky ve screenshotech nedávat; texty jsou v `docs/store.md`.
