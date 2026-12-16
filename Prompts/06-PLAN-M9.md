# Plán M9: základna, čtvrti a gangy

Navazuje na M8 (`05-PLAN-M8.md`, počasí a roční období). Olin 16. 12. 2026 chtěl návrh dalšího obsahu. Témata jsou ze zadání (`00-ZADANI.md`) a z backlogu (`01-PLAN-flutter-hanspaulka.md` §12): „gang, úrovně, vylepšování“ a „velitelské centrum, obrana základny“. Na M7a (parta a pověst) navazují přímo.

Invarianty platí dál: jádro je deterministické, čísla jsou jen v `balance.dart`, kresba stav jen čte a texty jdou přes ARB.

## 1. Cíl

Hráč si postaví **základnu**, rozšiřuje **vliv po čtvrtích** Hanspaulky a okolí a brání je proti **soupeřícímu gangu**. Zakázky a peníze tak dostanou dlouhodobý cíl. Až dosud se jen hromadily.

## 2. Čtvrti (M9a)

- Mapa se rozdělí na **8–10 čtvrtí** podle OSM: `place=neighbourhood`/`quarter`, nebo podle hlavních ulic, kde OSM hranice nemá. Příklady: Hanspaulka, Baba, Dejvice-sever, Podbaba, Šárka, Bubeneč, Vítězné náměstí, Ořechovka.
- `tool/map` zapíše polygony čtvrtí do `world.bin` (v8): jméno pro l10n, polygon a těžiště.
- Každá čtvrť má **vliv** dvou stran: hráč proti gangu, od 0 do 100.
  - Zakázka splněná ve čtvrti a poražení nepřátelé zvedají vliv hráče.
  - Vliv bez péče pomalu klesá k výchozímu stavu.
- Čtvrť s vlivem hráče nad 60 je **hráčova**:
  - pumpa, dílna a bistro v ní dávají slevu;
  - chodí v ní méně nepřátel;
  - čtvrť platí **denní výběr** (malý příjem každý herní den).
- Velká mapa ukazuje čtvrti barvou vlivu (vrstva přes OSM, přepínač v legendě).

## 3. Základna (M9b)

- Základnu jde koupit v jedné z **3–4 vybraných budov**, které skript stavby mapy označí: stálé ID budovy a značka v `world.bin`. Cena odpovídá zhruba 10 zakázkám.
- Základna je nové místo (`SiteRole.base`) s panelem:
  - **sklad**: uložené zbraně a náboje, při smrti se neztratí;
  - **garáž**: 2–3 stání; auto zaparkované na stání se uloží i s úpravami (pancíř, barva) a zůstane mezi hrami;
  - **vylepšení** po stupních: hradba a brána, kulometné hnízdo na střeše (obsadí člen party), lékárna (rychlejší léčení).
- Člen party může zůstat na základně jako **stráž**.

## 4. Gang a nájezdy (M9c)

- Soupeřící gang má **sídlo** v nejvzdálenější čtvrti a vlastní vliv. Jméno je smyšlené a je v ARB.
- **Nájezd**: když vliv hráče někde roste, gang občas (podle `Balance`, nejvýš jednou za herní den) pošle 2–3 auta s nepřáteli:
  - na základnu: obrana s hlášením „Nájezd na základnu!“ a šipkou;
  - nebo do hráčovy čtvrti: ta při prohře ztratí vliv.
- Na nájezd je **varování 60 s předem**, aby hráč stihl dojet. Když hráč není poblíž, nájezd se vyhodnotí podle síly stráží a vylepšení, bez simulace mimo bublinu.
- **Útok na sídlo gangu**: závěrečná zakázka M9. Gang se tím z mapy nevytratí, jen přijde o vliv a začne znovu (nová hra+).
- Na dispečinku přibude zakázka **„Vyhnat gang“**: vyčistit roh ve čtvrti gangu.

## 5. Uložení

- `Sim.saveVersion` 4 → 5. Ukládá se vliv čtvrtí, základna (vlastník, vylepšení, sklad, garáž), stráže a časovač nájezdu.
- Starší uložení se přečte: čtvrti začnou ve výchozím stavu, základna nebude.

## 6. Pořadí a vydání

| Krok | Obsah | Vydání |
|---|---|---|
| M8 | počasí a roční období (hotovo) | v0.5.0-alpha (vydáno 16. 12.) |
| M9a | čtvrti z OSM, vliv, mapa vlivu, výhody hráčovy čtvrti (hotovo, `docs/boj.md`) | — |
| M9b | základna: koupě, sklad, garáž, vylepšení, stráž (hotovo, `docs/boj.md`; hradba a brána přijdou s nájezdy v M9c) | — |
| M9c | gang, nájezdy, obrana, útok na sídlo (hotovo, `docs/boj.md`; nájezdníci zatím pěšky, zakázka „Vyhnat gang“ chybí) | v0.6.0-alpha |

Každý krok má jeden PR s gate a průchod na simulátoru: `integration_test/district_tour_test.dart` (mapa vlivu, koupě základny, nájezd a obrana).

## 7. Rozhodnuto (Olin 16. 12.: „a a a a“)

Ve všech čtyřech bodech platí volba a):

1. Čtvrti z OSM, hranice po hlavních ulicích.
2. Základna: výběr ze 3–4 budov.
3. Nájezd, když hráč není poblíž: vyhodnotí se podle stráží a vylepšení.
4. Jméno a barvu gangu vymyslím (smyšlené, bez skutečných skupin).

## 8. Dál (M10 a později)

Kanalizace jako druhá úroveň, Zoo se společníky, příběh vil na Babě, gamepad, hádanky (hacker, sabotáž). Multiplayer zůstává vizí; jádro na něj zůstává připravené.
