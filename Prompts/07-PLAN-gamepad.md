# Rajón – ovladač a hra na šířku (M10)

**Stav:** schváleno 2026-12-17 s úpravami (kap. 6). Vydání na TestFlight až s hotovou podporou ovladače (po G4).
**Vzor:** GTT `Prompts/08-METROPOLE_GAMEPAD_PLAN.md`, `09-…GAMEPAD2_PLAN.md`, `plans/M12_GAMEPAD.md`; Babylon Wars `docs/gamepad.md`.
**Cíl:** Backbone k iPhonu (a Xbox, DualSense na macOS a Androidu). Telefon v Backbone leží na šířku, takže hra s ovladačem musí běžet na šířku.

---

## 1. Co hra s ovladačem umí

1. **Na šířku jen s ovladačem.** Po připojení se aplikace sama otočí na šířku, po odpojení zpět na výšku. Bez ovladače se nemění nic. Platí pro iPhone i iPad stejně; macOS orientaci nemění.
2. **Celá hra ovladačem:** chůze, míření a střelba (twin-stick jako schéma B), jízda s plynem a brzdou na spouštích (jako GTA a GTT plán 09), ruční brzda a smyk (jako GTT), všechny akce z dotykových tlačítek.
3. **Přichycení míření bez tlačítka:** když pravá páčka míří do kužele kolem nepřítele (dosah zbraně, úhel `Balance.aimAssistCone`), míření se k němu přichytí. Bez nepřítele v kuželi míří přesně podle páčky. Platí jen pro ovladač.
3b. **Ruční brzda a smyk** (jako GTT `specs/drive.md` krok 3): levá páčka dolů = ruční brzda. Auto zpomaluje, zadní přilnavost klesne, nad prahem rychlosti řízení přidá stočení a auto jde do smyku (využije dnešní `slide` z počasí). Po puštění se srovná. Na klávesnici mezerník v autě, na dotyku tlačítko v autě.
4. **Pohled na šířku:** kamera drží dnešní počet metrů na kratší straně (výšce), takže do stran je vidět víc. HUD se přeskládá do rohů a dotykové ovládání zmizí, dokud hráč nesáhne na displej.
5. **Panely ovladačem:** místo (obchod, dispečink, základna), pauza, velká mapa, nastavení a úvodní obrazovka. Kříž nebo levá páčka posouvá fokus, A potvrdí, B zavře. Je vidět rámeček fokusu.
6. **Písmena na tlačítkách HUD:** dotyková tlačítka, která zůstanou vidět, mají malý popisek tlačítka ovladače. Výzva u vchodu ukazuje „Ⓐ Vstoupit: …“.
7. **Toasty:** po připojení „Ovladač připojen · ≡ pauza · ⋯ mapa“, po odpojení pauza a otočení na výšku (po krátké toleranci výpadku Bluetooth).
8. **Nastavení → Ovladač:** tabulka ovládání, „S ovladačem otočit na šířku“ (zapnuto), „Obrátit osu Y míření“ (vypnuto) a citlivost míření.
9. **Ladicí řádek** v debug panelu: surové klíče ovladače, osy, spouště a aktivní zařízení. Neznámé jméno tlačítka Backbone jde doplnit bez dalšího buildu.
10. **Obchody:** `Info.plist` (`GCSupportedGameControllers` ExtendedGamepad, `GCSupportsControllerUserInteraction`) kvůli odznaku podpory ovladače, zmínka v popisu aplikace.

## 2. Mapování (návrh)

Tlačítka podle polohy: A dole, B vpravo, X vlevo, Y nahoře (Backbone, Xbox; na DualSense ✕ ○ □ △).

| Prvek | Pěšky | V autě | Na lodi |
|---|---|---|---|
| Levá páčka | chůze (plynule) | řízení ←→, **↓ ruční brzda** (práh s hysterezí) | řízení ←→ / chůze po palubě |
| Pravá páčka | míření (twin-stick) | rozhlédnutí (posun výřezu, sám se vrátí) | míření (na palubě) / rozhlédnutí |
| R2 | **Pal** (držet) | **plyn** plynule | plyn / Pal na palubě |
| L2 | – (volné) | **brzda**, ze stání couvání | brzda, couvání |
| A | **Čin** (vstoupit do místa, zvednout, zakázka) | Čin (zastav u místa, např. pumpa) | Čin |
| B | **Skok** | – | Paluba ↔ kormidlo |
| Y | **Vůz** (nastoupit, ukrást) | vystoupit | vystoupit na břeh |
| X | Mina | Mina za vůz | – |
| R1 | další zbraň | **Pal** (kulomet dopředu) | další zbraň |
| L1 | Vysadit / povolat partu | Vysadit partu | Vysadit partu |
| Kříž ↑ | velká mapa | velká mapa | velká mapa |
| Kříž ↓ | Info (jména míst) zap/vyp | Info | Info |
| Kříž ← → | předchozí / další zbraň | – | – |
| R3 | – | – | – |
| L3 | – | – | – |
| Menu (≡) | pauza | pauza | pauza |
| Options (⋯) | velká mapa | velká mapa | velká mapa |

V panelech (místo, pauza, mapa, nastavení): kříž a levá páčka = fokus, A = potvrdit, B = zpět, ≡ = zavřít; seznam se posouvá s fokusem. Na velké mapě: levá páčka posun, L2/R2 zoom, B zavře, přepínač čtvrtí přes fokus. (Panely záložky nemají, L1/R1 v nich nic nedělají.)

**Proč takhle:**
- Míření a střelba pravou rukou (pravá páčka + R2) jako ve střílečkách shora i v Babylon Wars; přichycení míření samo, bez tlačítka (K3 b).
- Ruční brzda na levé páčce dolů jako GTT plán 09 (P3): otočka jedním palcem, plyn a brzda zůstanou na spouštích.
- Plyn a brzda na spouštích jako v GTT plánu 09 (potvrzené tam „jako GTA“). V autě proto Pal přechází na R1.
- A = Čin a B = Skok stejně jako GTT (A kontext, B skok), Y = Vůz jako v GTA.
- Bez plynu auto s ovladačem dojíždí a samo se nerozjede (jako GTT K3). Dotyk jede dál jako dnes.

## 3. Technika (podle zkušenosti z GTT)

- **Čtení:** balíček `gamepads` (^0.1.15, iOS, macOS, Android). Surové `Gamepads.events` a vlastní převod klíčů (SF Symbol jména `a.circle`, `lt.rectangle.roundedtop`, pevné `buttonMenu`/`buttonOptions`); normalizace balíčku zahazuje analogová tlačítka. Ovladač připojený před startem nepošle událost: `Gamepads.list()` před `runApp` a po návratu z pozadí.
- **iOS:** ~20 řádků v `AppDelegate`: `buttonMenu` a `buttonOptions` na `.alwaysReceive`, jinak je může sebrat systém. Home a Capture patří systému a aplikaci Backbone.
- **Orientace:** `SystemChrome.setPreferredOrientations` za běhu (iOS 16+ otočí bez fyzického otočení); na šířku `immersiveSticky`, na výšku `edgeToEdge`. Start s ovladačem nastaví orientaci před prvním snímkem.
- **Android:** `MainActivity` implementuje `GamepadsCompatibleActivity`; klávesy s `deviceType ≠ keyboard` se v klávesnici ignorují (kříž nesmí chodit jako WASD).
- **Jádro se nemění:** ovladač je třetí zdroj `PlayerIntent` vedle dotyku a klávesnice. Plyn a brzda jdou do existujících `throttle`/`steer`, míření do `aimDir`, přichycení do `aimPoint`, ruční brzda nový `handbrake` v `PlayerIntent` (jádro: zpomalení, nižší přilnavost, stočení; čísla v `Balance`). Převod stavu ovladače na intent je čistý a testovaný (`lib/game/gamepad_input.dart`), čísla v `Balance` (mrtvá zóna 0,15 kruhová, práh spouště 0,35 s hysterezí, opakování fokusu 400/120 ms, tolerance odpojení 1 s).
- **Skládání:** pohyb = větší výchylka, tlačítka = logický součet; „aktivní zařízení“ (poslední vstup) řídí jen kreslení dotykových prvků a popisků.
- **Pojistka:** tlačítko držené při zavření panelu se nepočítá, dokud ho hráč nepustí (A, které zavřelo obchod, nesmí hned vystřelit ani vstoupit znovu).

## 4. Fáze

| Fáze | Obsah | Akceptace |
|---|---|---|
| **G0 Čtení** | `gamepads`, adaptér klíčů, ladicí řádek, `AppDelegate`, Android activity | testy adaptéru s falešnými událostmi |
| **G1 Hra ovladačem** | intent z ovladače, přichycení míření, plyn a brzda, ruční brzda a smyk (jádro + klávesnice + dotyk), skládání, pojistka, toasty, Nastavení → Ovladač | testy převodu; integrační průchod: dojít k místu, nakoupit, nastoupit, ujet 200 m, vystřelit, jen falešným ovladačem |
| **G2 Na šířku** | orientace, kamera podle kratší strany, HUD na šířku, skrytí dotykových prvků | widgetové testy bez přetečení na 852×393, 932×430, 667×375 se skutečnými okraji iPhonu; snímky ze simulátoru |
| **G3 Panely** | fokus, A/B, záložky ve všech panelech a na velké mapě | každý panel jde otevřít, projít a zavřít jen ovladačem (test na panel) |
| **G4 Obchody** | `Info.plist`, popis v obchodě, `docs/gamepad.md` s tabulkou a pastmi | build na TestFlight až na pokyn; Ol1n zkusí s Backbone (brána K1) |

Každá fáze jeden PR. Na zařízení s ovladačem zkouší jen Ol1n; co nejde ověřit bez něj, ukáže ladicí řádek.

## 5. Mimo rozsah

Přemapování hráčem, vibrace (Backbone je nemá), gyroskop, na šířku bez ovladače, druhý hráč na jednom zařízení, psaní textu ovladačem.

## 6. Otázky pro Ol1na

Odpovědi Ol1na 2026-12-17:

| # | Otázka | Rozhodnutí |
|---|---|---|
| K1 | Sedí tabulka v kap. 2? | ano, navíc ruční brzda a smyk jako v GTT |
| K2 | Auto s ovladačem bez plynu stojí (jako GTT)? | ano |
| K3 | Zámek cíle na L2, nebo přichycení bez tlačítka? | přichycení bez tlačítka (b) |
| K4 | Na šířku vidět víc do stran (stejná výška jako dnes)? | ano |
| K5 | Odpojení ovladače = pauza a zpět na výšku? | ano |
| K6 | iPad a macOS? | iPad jako iPhone: s ovladačem na šířku, jinak na výšku; macOS beze změny |
| K7 | Vydat v0.6.1-alpha s opravou vchodu? | ne, vydání až s podporou ovladače |
| K8 | Značky vchodů na mapách a šipka k vchodu? | ano, navíc interaktivní minimapa (kde jsem + ostatní postavy); samostatný PR mimo fáze G |
