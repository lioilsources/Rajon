# Zvuk, hlášky a rádio

Plán a rozhodnutí: `Prompts/08-PLAN-zvuk.md`.

## Odkud zvuky jsou

- **Efekty, smyčky a hudba** se generují na vlastním GPU (SPARK, AiStack `services/audio`):
  - efekty: MOSS-SoundEffect v2.0, Apache-2.0;
  - hudba: ACE-Step 1.5, MIT.
- **Řeč** dělá TTS:
  - česky Piper Kasandra (CC BY 4.0, autor je uvedený v O hře). Je to prozatímní hlas: 37 hlášek hrdiny později namluví Olin a nahrávky nahradí soubory v `assets/audio/voice/cs/` (rozhodnutí 17. 12. 2026);
  - anglicky Kokoro (Apache-2.0).
- **Tóny rozhraní** (sebrání, peníze, odmítnutí, splněno, nesplněno, pípnutí) a policejní siréna (dvoutónová smyčka, plán Z3) dál syntetizuje `tool/audio/make_sounds.py`.
- Každý vygenerovaný soubor má řádek v `assets/audio/CREDITS.md`: model, licence a seed.

## Jak přegenerovat

```
sparkctl lease rajon audio-sfx,audio-music 90 15 "Rajón: zvuky"   # GPU doplňky jen přes broker
.venv/bin/python tool/audio/gen_spark.py sfx [id …]                # efekty podle tool/audio/sounds.yaml
.venv/bin/python tool/audio/gen_spark.py music [id …]              # titulní hudba a rádio
.venv/bin/python tool/audio/gen_spark.py voice [klíč …]            # hlášky a znělky z ARB (CPU, bez lease)
.venv/bin/python tool/audio/gen_spark.py process                   # run/audio/raw → assets/audio
.venv/bin/python tool/audio/gen_spark.py preview                   # run/audio/preview.mp3 k poslechu
```

- Adresa orchestrátoru je v `.env` jako `SPARK_AUDIO_URL` (vzor v `.env.example`).
- Syrové výstupy zůstávají v `run/audio/raw`, takže `process` jde opakovat bez GPU.
- `voice` přegeneruje jen řádky, jejichž text v ARB se změnil.

Pasti:

- MOSS ignoruje `seed` i `variations`: stejný prompt dá stejný zvuk. Varianty se proto liší přípiskem v promptu (`TAKES` v `gen_spark.py`).
- MOSS ořízne ticho, takže krátký požadavek (1 s) dá zlomek sekundy. Generátor žádá aspoň 3 s.

## Co kdy zní (`lib/game/feedback.dart`)

| Skupina | Zvuky |
|---|---|
| Zbraně | výstřel podle zbraně, nábojnice, cvaknutí naprázdno, přebití při změně zbraně, zásah, výbuch |
| Auto | dveře při nástupu a výstupu, startér, motor podle typu (auto, těžké, tank, loď), kvílení gum ve smyku, náraz, rozbité sklo, klakson |
| Ulice | troubení aut, která stojí za překážkou, nadávka řidiče, výkřik prchajících chodců, kroky (dlažba / tráva) |
| Koleje | tramvaj a vlak jako smyčka podle vzdálenosti, zvonek tramvaje, houkačka vlaku, zvonek přejezdu |
| Čtvrť | ptáci ve dne, cvrčci v noci (v zimě ne), psi, letadlo, zvony v 7, 12 a 18 h, déšť, vítr, hrom, oheň |
| Místa | zvonek nade dveřmi při vstupu |

- Hlasitost klesá se vzdáleností (`Balance.hearingRange` a dosahy smyček).
- Herní čísla jsou v `Balance`: kroky, smyk, náraz, ambience, hlášky, rádio.

## Hlášky

- Texty jsou v ARB pod klíči `quip<Spouštěč><n>` a zvuky v `assets/audio/voice/<cs|en>/`.
- Spouštěče jsou v `QuipKind`:
  - ukradené auto, prázdný zásobník, smrt;
  - splněná a nesplněná zakázka;
  - déšť, skok do vody;
  - dobytá a ztracená čtvrť, nájezd;
  - náraz, nákup, tramvaj;
  - dlouhá nečinnost.
- Mezi hláškami je pauza aspoň `quipCooldown`, hláška padne jen s pravděpodobností `quipChance`. Smrt a nečinnost mají hlášku vždy.
- České texty jsou rodově neutrální.
- Titulek se ukáže nad ovládáním; v Nastavení jde vypnout.

## Pokřiky nepřátel (plán Z5c)

- Nepřítel zavolá, když hráče spatří, občas při střelbě a když s méně než 30 % HP na chvíli uteče (`Shout` v `lib/core/combat/combat.dart`). Po dvou zásazích od hráče je naštvaný a volá ostřejší věty.
- Jeden nepřítel volá nejvýš jednou za 4 s, zvuk hraje nejvýš jeden pokřik za 2,5 s a jen do 40 m; hlasitost klesá se vzdáleností. Pokřik má vlastní přehrávač, takže hlášku hrdiny nepřeruší. Titulek se ukáže jako u hlášek.
- Texty jsou v ARB pod klíči `shout<Druh><1–3>` (druhy spot, spotAngry, fire, fireAngry, flee).
- Hlas: česky jediný čistý hlas Kasandra snížený na 72 % výšky, anglicky Kokoro `am_fenrir` na 90 %; tempo zůstává (`THUG_PITCH` v `tool/audio/gen_spark.py`). Další barvy hlasů může později někdo namluvit.

## Rádio

- Ve voze hrají tři smyšlené stanice: Hanspaulka FM (funk a pop), Podbaba Rock a Baba Lounge (jazz). Každá má 3 skladby a 2 znělky.
- Stanice „vysílá“ dál, i když ji nikdo neposlouchá: po naladění zazní znělka a pak skladba od místa, kde zrovna je (`CarRadio.trackAt`).
- Přepínání: tlačítko Rádio na displeji, N na klávesnici, kříž ← → na ovladači. Poslední poloha je „vypnuto“.

## Nastavení

Hlavní vypínač zvuku a posuvníky Efekty, Hlasy, Hudba a rádio. Titulky hlášek jdou vypnout.

## Testy

- `test/feedback_test.dart`:
  - každý zvuk, smyčka, hláška a skladba má soubor;
  - smyk, náraz, motor podle vozu, klakson, kroky, výkřik;
  - pauza mezi hláškami;
  - rádio.
- `test/keyboard_test.dart`: klávesy H a N.
- `test/game/pad_controls_test.dart`: B a kříž ← → v autě.
