# Handoff: video do storů a promo (M6)

Pro: MacBook (simulátor, `simctl io recordVideo` + ffmpeg). Nic se nepublikuje bez schválení v promo botovi.

## Co natočit
| Klip | Délka | Obsah | Tour |
|---|---|---|---|
| App Preview (App Store) | 15–30 s | start pěšky → nástup do auta → jízda → granát a hořící auto → střecha | `tour_test`, `combat_tour_test`, `roofs_tour_test` |
| Play promo (YouTube) | 30–60 s | totéž a navíc zakázka z dispečinku a přívoz | + `jobs_tour_test` |
| Shorts / gameplay | 10–20 s, každý zvlášť | jeden moment: výbuch, jízda ulicí, střecha | libovolná tour |

## Jak
```
xcrun simctl status_bar <simulátor> override --time 9:41 --batteryLevel 100 --cellularBars 4
xcrun simctl io <simulátor> recordVideo --codec h264 run/store-video/raw-NN.mp4 &
flutter test integration_test/<tour>.dart -d <simulátor> --dart-define=STORE_SHOTS=true --dart-define=TOUR_HOLD=3
kill -INT %1
```
Zvuk: `recordVideo` zvuk nenahrává. Zvukové efekty jsou v `assets/audio/` (vlastní syntéza, `tool/audio/make_sounds.py`), lze je podložit ve ffmpeg, nebo nahrát obrazovku Macu i se zvukem (QuickTime).

## Formáty
- App Preview: 886 × 1920 (pro 6,9″ vstup 1320 × 2868 zmenšit), H.264, 30 fps, 15–30 s, bez okrajů a bez prstů.
```
ffmpeg -i raw.mp4 -vf "scale=886:1920,fps=30" -c:v libx264 -pix_fmt yuv420p -an preview.mp4
```
- Play promo: YouTube odkaz, na výšku je v pořádku.
- Shorts: 1080 × 1920, 30 fps.

## Kam uložit
`run/store-video/` (gitignorováno), Olinovi a promo botovi poslat hotové `.mp4`.
