# Herní ovladač

Podpora ovladačů: Backbone, Xbox, PlayStation, MFi na iOS a Androidu. Plán a rozhodnutí: `Prompts/07-PLAN-gamepad.md`.

## Mapování

| Prvek | Pěšky | V autě | Na lodi |
|---|---|---|---|
| Levá páčka | chůze | řízení, ↓ ruční brzda | řízení / chůze po palubě |
| Pravá páčka | míření | rozhlédnutí | míření / rozhlédnutí |
| R2 | Pal | plyn | plyn / Pal |
| L2 | zamknout soupeře (kamera drží oba) | brzda, couvání | brzda, couvání |
| L3 | sprint | – | – |
| R3 | záběr kamery (3 stupně dokola) | záběr kamery | záběr kamery |
| A | Čin (místo, zakázka) | Čin | Čin |
| B | Úskok (kotoul; u plotu a lodi skok) | klakson | paluba ↔ kormidlo |
| Y | Vůz | vystoupit | vystoupit na břeh |
| X | mina | mina za vůz | – |
| R1 | další zbraň | kulomet | další zbraň |
| L1 | parta | vysadit partu | vysadit partu |
| Kříž ↑ / ⋯ | velká mapa | velká mapa | velká mapa |
| Kříž ↓ | jména míst | jména míst | jména míst |
| Kříž ← → | předchozí / další zbraň | stanice rádia | – |
| ≡ | pauza | pauza | pauza |

Míření se samo přichytí k nepříteli. Plyn chybí, auto dojede a stojí.

**Panely a obrazovky:** kříž nebo levá páčka posouvá fokus, A potvrdí, B nebo ≡ jde zpět. Panely nemají záložky, takže L1/R1 tam nic nedělají. Na velké mapě: levá páčka posouvá, L2/R2 zoomují, B zavře.

## Chování

- Telefon a iPad s připojeným ovladačem přejdou na šířku, bez ovladače na výšku. Vypnout jde v Nastavení → Ovladač. macOS se nemění.
- Na šířku zůstává výška výřezu v metrech jako na výšku, takže je víc vidět do stran.
- Dotykové ovládání se při hře ovladačem schová. Vrátí se po dotyku obrazovky.
- Po odpojení se hra zastaví na pauze, až když ovladač nepřijde zpátky do 1 s (`Balance.padDropGrace`).
- Tlačítko držené při otevření panelu se v panelu nepočítá. A, které otevřelo obchod, tedy nic nekoupí.

## Pasti

- Klíče balíčku `gamepads` se liší podle platformy. Apple používá názvy SF Symbols (`a.circle`, `l.joystick - xAxis`, `buttonMenu`), Android `KEYCODE_*` a `AXIS_*`, kde osy y míří dolů. Převod řeší `lib/game/gamepad/pad_keys.dart`.
- `buttonMenu` a `buttonOptions` iOS bez `.alwaysReceive` sebere systému (`ios/Runner/AppDelegate.swift`).
- Android potřebuje `GamepadsCompatibleActivity` v `MainActivity.kt`, jinak události nechodí.
- `Info.plist` má `GCSupportsControllerUserInteraction` a profil `ExtendedGamepad`.
- Neznámé tlačítko ukáže živý stav ovladače v Nastavení → Ovladač (funguje i ve verzi z TestFlightu).

## Testy

- `test/game/pad_test.dart`, `pad_controls_test.dart`: převod klíčů a mapování.
- `test/landscape_test.dart`: rozložení na šířku bez přetečení.
- `test/pad_navigation_test.dart`: titulní obrazovka, místo, pauza a mapa jen ovladačem.
- `integration_test/pad_tour_test.dart`: průchod na simulátoru, jen falešným ovladačem.

## Klávesnice a myš (desktop)

WASD nebo šipky chůze a jízda, myš míří, levé tlačítko pálí, kolečko nebo Q / C mění zbraň, Ctrl + kolečko, Page Up / Page Down nebo + / − mění záběr kamery, mezerník je úskok (u plotu a lodi skok) a v autě ruční brzda, Ctrl sprint, 1–6 sloty zbraní (1 pěsti). E vůz, F čin a vstup do místa u dveří, R paluba, G mina, X parta, v autě H klakson a N další stanice rádia, Shift + směr rozhlédnutí. M nebo Tab mapa, I jména míst, Esc nebo P pauza (Esc v panelu jde zpět), F11 nebo Alt+Enter celá obrazovka. Na desktopu se dotyková tlačítka nezobrazují. Hra startuje na celou obrazovku; vypnout to jde v Nastavení. Tabulka je v Nastavení → Klávesnice a myš, test v `test/keyboard_test.dart`.

## Záběr kamery

Hráč si za hry mění, kolik města vidí: Ctrl (Cmd) + kolečko, Page Up / Page Down, + / − (v hlavní řadě podle polohy kláves vpravo od 0), roztažení dvou prstů na displeji či touchpadu a R3 na ovladači. Stejné nastavení je v Nastavení → Záběr kamery a pamatuje se (`Settings.zoom`). Násobí běžnou šířku záběru `Balance.zoomMin` až `zoomMax` krát, nejvýš na `viewWidthZoomMax` metrů na kratší straně, aby nebylo vidět, jak se objevují chodci. Počítač začíná na 140 %, telefon na 100 %. Jen kresba, po síti má každý svůj.

## Dva hráči na jednom zařízení (plán Z6a)

- **Ovládání**: hráč 1 hraje jako dosud (dotyk, klávesnice a myš, první ovladač). Hráč 2 hraje jen na ovladači.
- **Připojení**: druhý připojený ovladač se přidá tlačítkem ≡, nebo v pauze „Přidat hráče 2“. Když je připojený jen jeden ovladač, přejde od hráče 1 k hráči 2 a hráči 1 zůstane dotyk nebo klávesnice. „Odpojit hráče 2“ ovladač vrátí. Když se ovladač hráče 2 odpojí, hráč 2 odejde.
- **Čtení**: dva `PadReader` (`Pad.reader`, `Pad.second`) nad jedním zdrojem; každý bere jen ovladač, který nedrží `partner`.
- **Kamera** míří mezi hráče a rozšíří záběr, aby byli oba vidět (okraj `Balance.coopFrameMargin`, nejvýš `Balance.coopZoomMax` krát).
- **Jádro**: `Sim.join()` a `Sim.leave()`. Kdo nastoupí k druhému hráči za volantem, jede jako spolujezdec a může střílet; vystoupí, aniž auto zastaví. Je-li hráč 2 dál než `Balance.coopLeash` déle než `Balance.coopLeashTime`, objeví se zpátky u hráče 1.
- **Rozhraní**: hráč 2 má pod minimapou vlastní panel (portrét, zdraví, vesta, zbraň, peníze) a ve světě kroužek své barvy. Panely míst, rádio a hodiny patří hráči 1. Hledanost a zakázky jsou společné; když policie chytí hráče 2, panel se otevře a odpověď i pokuta jsou jeho. Uložení drží jen hráče 1.

