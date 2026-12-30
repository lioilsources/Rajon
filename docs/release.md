# Vydání: ruční kroky v účtech

Pipeline je z Distribution (`.github/workflows/release-ios.yml`, `release-android.yml`, `release-macos.yml`, `ci.yml`).
Spouští ji tag `v*`; postup vydání popisuje skill `release-flutter`. První rozeslání testerům je plánované po M2. Tyhle kroky skript neudělá:

## Apple

1. Developer portal: App ID `com.ol1n.rajon` (bez App Group, bez extension).
2. Distribution provisioning profile pro `com.ol1n.rajon`; ulož ho do `Distribution/Apple/Rajon/` (jediný `*.mobileprovision` ve složce).
3. App Store Connect: nová appka, bundle `com.ol1n.rajon`, SKU `rajon`.
   - Název: „Rajón“ (ověřit volnost jména v App Storu).
   - Privacy Policy URL: `https://lioilsources.github.io/Rajon/privacy.html`
   - Support URL: `https://lioilsources.github.io/Rajon/support.html`
   - Marketing URL: `https://olin.now/rajon`
   - Kategorie Games → Action, vedlejší Adventure.
   - Věkové hodnocení: střelba a výbuchy, auta srážející chodce. Počítej se 17+ (dotazník vyplnit pravdivě).
   - App Privacy: jméno hráče ve hře po síti („Other User Content“, App Functionality, nepropojené s identitou, nesledování). S buildem, který má `TELEMETRY_KEY`, navíc Usage Data (Analytics, nepropojené, nesledování).
   - Dostupnost: všechny země kromě pevninské Číny.
4. TestFlight → Internal Testing → skupina `Alfa`, automatická distribuce zapnutá, přidat testery. Ověří `Distribution/scripts/asc-check.py`.

## Google Play

1. Firemní účet, nová appka `com.ol1n.rajon`, rovnou produkční track (release jako koncept, dokud Olin neschválí odeslání).
2. Upload keystore do `Distribution/Android/Rajon/upload-keystore.jks`.
3. Zásady ochrany soukromí: odkaz výše. Data safety: jméno hráče ve hře po síti (App functionality, dočasně, neukládá se, šifrováno při přenosu); s `TELEMETRY_KEY` navíc App interactions (Analytics). Dostupnost bez pevninské Číny.
4. App content: bez reklam; cílová skupina 18+; IARC dotazník pravdivě (realistické násilí, počítej s PEGI 16).

## Firebase App Distribution

Appka `com.ol1n.rajon` pro iOS i Android v projektu Distribution, skupina testerů `alfa`.

## GitHub secrets

```
<Dev>/Distribution/scripts/setup-gh-secrets.sh --repo lioilsources/Rajon --app Rajon
```

## Anonymní statistiky a hodnocení

1. `rajon` je v `apps.yaml` ve StoreMetrics.
2. Klíč: `store-metrics telemetry key new rajon` na serveru, výstup do secrets `TELEMETRY_KEY` a adresa do `TELEMETRY_HOST` v tomto repu. Bez nich je měření vypnuté.
3. Nejdřív formuláře obchodů (výše), pak klíč, pak vydání.
4. Po založení appky v App Store Connect doplnit `appStoreId` v `lib/game/measure.dart`, jinak „Ohodnotit hru“ na iOS nemá kam vést.

Co se posílá: `docs/telemetry.md`. Ol1n Pass: appka je v katalogu, nabízet se bude, až bude mít co placeného.

## GitHub Pages

Pages ze `main /docs` (repo je veřejné), stránky `docs/index.html`, `privacy.html`, `support.html`.

## Mapová data

Každý build obsahuje data OpenStreetMap (ODbL): uvedení „© přispěvatelé OpenStreetMap" je v appce (O hře), v README a na `docs/support.html`.

## Před vydáním alfy (M6)

1. Zátěž na obou referenčních telefonech (iPhone 12, Android střední třídy z roku 2022), půl hodiny bez pádu a s ustálenou pamětí:
   ```
   flutter drive --profile -d <telefon> --driver=test_driver/integration_test.dart --target=integration_test/soak_test.dart --dart-define=SOAK_MINUTES=30
   ```
   Každou minutu vypíše `soak {…}` s pamětí (`rssMb`), průměrným a nejhorším krokem simulace a kreslením. Projde, když nic nespadne a paměť na konci nepřeroste první minutu o víc než 60 MB. Rozpočty jsou v plánu §10.
2. Zvuk a vibrace vyzkoušet rukou: výstřel, výbuch, zranění, nákup, motor. Obojí jde vypnout v Nastavení, zvuk i v pauze.
3. Texty do storů: `docs/store.md`. Screenshoty a video: `Prompts/02-SCREENSHOTS_HANDOFF.md`, `Prompts/03-VIDEO_HANDOFF.md` (dělá MacBook).
4. Vydání spouští Olin.

## Zvuky

Efekty, hudba a hlášky jsou generované na SPARKu (MOSS-SoundEffect Apache-2.0, ACE-Step MIT, Kokoro Apache-2.0, český hlas Kasandra CC BY 4.0). Kasandra vyžaduje uvedení autora: je v O hře, nesmí z appky zmizet. Seznam souborů s modelem a licencí je v `assets/audio/CREDITS.md`, postup v `docs/zvuk.md`. Tóny rozhraní syntetizuje `tool/audio/make_sounds.py`.
