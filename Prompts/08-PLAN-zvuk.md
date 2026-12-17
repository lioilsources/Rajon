# Plán: zvuk, hlasy a rádio

Zadání (Olin, 17. 12. 2026): zvuky chůze, pořvávání lidí, kvílení gum, tramvaj, vlak, střelba a ostatní zbraně, bouchnutí dveří auta, cinknutí zvonku při vstupu do budovy, občas vtipné ironické hlášky hlavní postavy. K tomu schválený doplněk: nárazy, klakson, přebíjení, kroky podle povrchu, panika lidí, kulisa čtvrti, motory podle typu vozu, oheň, rádio v autě, hudba na titulní obrazovce, hlasitosti zvlášť, titulky hlášek.

Rozhodnutí (odpovědi „1 a 2 ano 3 ano 4 ano“):

1. Zvuky a hudba se generují na SPARKu (AiStack `services/audio`): efekty MOSS-SoundEffect v2.0 (Apache-2.0), hudba ACE-Step 1.5 (MIT), řeč TTS.
2. Hlášky jsou namluvené česky i anglicky a mají titulky.
3. Rádio se smyšlenými stanicemi.
4. Kromě zadaných zvuků i doplněk výše.

Policie ve hře není, takže siréna není.

## Z0 Výroba zvuků

- `tool/audio/sounds.yaml`: seznam zvuků (id, druh sfx / music / tts, prompt, délka, počet variant, smyčka, cílová hlasitost).
- `tool/audio/gen_spark.py`: volá orchestrátor `/v1/audio/{sfx,music,tts}`, čeká na job, stáhne výstup, ořízne ticho, normalizuje hlasitost a uloží:
  - efekty jako WAV mono 22 050 Hz;
  - hudbu jako MP3 96 kb/s.
  Adresa jde z `SPARK_AUDIO_URL` (`.env.example`), v repu žádná IP.
- Každý soubor má záznam v `assets/audio/CREDITS.md` (model, licence, seed). Hlas Piper Kasandra je CC BY 4.0, autora uvádí README i obrazovka O hře.
- GPU doplňky `audio-sfx` a `audio-music` jen přes `sparkctl lease rajon …`.
- `make_sounds.py` zůstává jako záloha pro zvuk, který model nezvládne.

## Z1 Efekty

Varianty (2–4 na zvuk) se střídají, aby se neopakoval stejný zvuk.

| Skupina | Zvuky | Kdy |
|---|---|---|
| Zbraně | výstřel pro každou zbraň, přebíjení, prázdný zásobník, nábojnice | výstřel, `noAmmo`, konec zásobníku |
| Auto | bouchnutí dveří, startér, klakson, kvílení gum, náraz plech, náraz sklo | nastoupení a výstup, `|slide|` nad prahem, ztráta HP vozu |
| Motory | auto, dodávka a autobus, tank, loď (smyčky) | podle `VehicleSpec` |
| Koleje | tramvaj jede (smyčka), zvonek, vlak jede (smyčka), houkačka vlaku, závory | vzdálenost k soupravě |
| Lidé | kroky asfalt / tráva / štěrk, výkřik leknutí, řev a nadávka beze slov, bolest | chůze hráče, `flee`, zásah |
| Budovy | zvonek nad dveřmi obchodu, dveře | otevření místa |
| Kulisa | ptáci ve dne, cvrčci v noci, psi za plotem, letadlo, zvony na celou hodinu, oheň | denní doba z `Sim`, hoření |

- Klakson je intent: pad B v autě, klávesa H, tlačítko na dotykové obrazovce v autě. Simulace pošle událost s polohou. Chodci poblíž uhnou, je to deterministické.
- Auta stojící za hráčem po `Balance.hornWait` zatroubí sama.
- `SimEvent` dostane volitelnou polohu `at`, aby šly zvuky ztlumit podle vzdálenosti.
- Smyčky: obecný správce smyček (motor podle typu, déšť, vítr, kulisa, koleje, oheň, rádio) místo jednotlivých polí ve `FeedbackOut`.

## Z2 Hlášky

- Hlášky jsou v ARB (`quip…`, cs a en): 3–5 variant na spouštěč, ironické, bez vulgarit a bez skutečných osob.
- Spouštěče:
  - nástup do cizího auta a kradené auto;
  - prázdný zásobník, smrt a návrat;
  - splněná a nesplněná zakázka;
  - déšť;
  - skok do vody;
  - dobytá a ztracená čtvrť, nájezd;
  - dlouho bez akce;
  - tramvaj v cestě;
  - koupě.
- Mezi hláškami je pauza aspoň `Balance.quipCooldown` (25 s) a hláška padne jen s pravděpodobností `Balance.quipChance`. Náhoda je v herní vrstvě, ne v jádře, takže determinismus jádra se nemění.
- Titulek se ukáže dole nad HUD (`quipSubtitle`), v Nastavení jde vypnout.
- Zvuk se vyrobí z ARB: `gen_spark.py tts` přečte klíče `quip*` a uloží `assets/audio/voice/<jazyk>/<klíč>.wav`. Jazyk hlasu se řídí jazykem appky.
- Hlas postavy viz otázka na konci.

## Z3 Hudba a rádio

- Titulní obrazovka: jedna smyčka asi 90 s.
- Rádio v autě má tři smyšlené stanice, každá 3 skladby po 2 minutách a 2 znělky s moderátorem (TTS):
  - pop a funk;
  - kytarový rock;
  - lounge a jazz.
  Jména stanic jsou smyšlená a nesmí kolidovat se skutečnými stanicemi.
- Stanice se přepíná na padu křížem ← → v autě, klávesou N a tlačítkem rádia v HUD. Jedna poloha je „vypnuto“.
- Hudba běží jen ve voze, při výstupu se ztlumí. Stanice si pamatuje místo, kde skončila, jako by vysílala dál.

## Z4 Nastavení

- Hlavní vypínač zvuku zůstává. Přibudou posuvníky Efekty, Hlasy a Hudba, přepínač Titulky hlášek a výchozí stanice rádia.
- Tabulky kláves a ovladače dostanou klakson a rádio.

## Z5 Testy a dokumentace

- Jednotkové testy `FeedbackWatcher`:
  - smyk vydá kvílení;
  - náraz vydá plech;
  - prchající chodec vydá výkřik;
  - klakson vydá zvuk;
  - tramvaj blízko vydá smyčku;
  - hláška dodrží pauzu;
  - typ vozu vybere motor.
- Test jádra: klakson odežene chodce a determinismus drží.
- Widget test: rádio se přepíná klávesou N a padem.
- Test assetů: každý `Cue` a každý klíč `quip*` má soubor pro cs i en.
- `docs/zvuk.md`: zdroje, licence, jak přegenerovat, přehled zvuků.
- Velikost: hlídat přírůstek appky, cíl do 25 MB.

## Vydání

Až po odsouhlasení Olinem (jako v0.7.x): TestFlight, Firebase, desktop, olin.now.
