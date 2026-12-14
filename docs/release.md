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
   - App Privacy: „Data Not Collected“.
4. TestFlight → Internal Testing → skupina `Alfa`, automatická distribuce zapnutá, přidat testery. Ověří `Distribution/scripts/asc-check.py`.

## Google Play

1. Firemní účet, nová appka `com.ol1n.rajon`, rovnou produkční track (release jako koncept, dokud Olin neschválí odeslání).
2. Upload keystore do `Distribution/Android/Rajon/upload-keystore.jks`.
3. Zásady ochrany soukromí: odkaz výše. Data safety: nic se nesbírá ani nesdílí.
4. App content: bez reklam; cílová skupina 18+; IARC dotazník pravdivě (realistické násilí, počítej s PEGI 16).

## Firebase App Distribution

Appka `com.ol1n.rajon` pro iOS i Android v projektu Distribution, skupina testerů `alfa`.

## GitHub secrets

```
<Dev>/Distribution/scripts/setup-gh-secrets.sh --repo lioilsources/Rajon --app Rajon
```

## GitHub Pages

Pages ze `main /docs` (repo je veřejné), stránky `docs/index.html`, `privacy.html`, `support.html`.

## Mapová data

Každý build obsahuje data OpenStreetMap (ODbL): uvedení „© přispěvatelé OpenStreetMap" je v appce (O hře), v README a na `docs/support.html`.
