# Hra po síti (plán Z6b)

Plán: `Prompts/09-PLAN-zabava.md`, §7.2.

## Krok 0: shoda platforem

Síťová hra počítá stejnou simulaci na každém zařízení a posílá si jen vstupy hráčů
(`PlayerIntent`). Funguje to, jen když jádro dá na iOS, Androidu, macOS, Windows i Linuxu
bitově stejný stav. Proto test shody běží dřív než jakákoli síť.

- `lib/core/sync_probe.dart`: 10 minut hry podle skriptu na skutečné mapě (chůze, sprint,
  úskok, nastoupení a jízda, střelba, přebití, výměna zbraně). Skript sám nepočítá
  s `sin` ani `cos`, směry bere z tabulky přesných hodnot. Každou sekundu uloží otisk stavu
  (`Sim.fingerprint`).
- `test/sync/sync_probe_test.dart`: běh na počítači. Bez proměnných krátký běh dvakrát po sobě;
  s `SYNC_SECONDS=600 SYNC_OUT=soubor` zapíše otisky.
- `integration_test/sync_probe_test.dart`: stejný běh na telefonu, mapa z balíčku appky;
  otisky jdou přes `flutter drive` do `build/integration_response_data.json`.
- `.github/workflows/sync.yml`: Linux x64 a arm64, Windows, Android emulátor (x86_64),
  macOS na vlastním runneru M2 (`vars.IOS_RUNNER`, ne pro PR z forků) a volitelně
  iOS simulátor na Macu GitHubu (ten se často nedočká runneru; simulátor na M2 nesmí).
  `tool/sync/compare.py` je porovná a vypíše první sekundu, kde se liší.
  Běží u PR, které mění `lib/core`, a ručně.

```
SYNC_SECONDS=600 SYNC_OUT=run/sync/macos.txt flutter test test/sync/sync_probe_test.dart
flutter drive -d SIMULATOR --driver=test_driver/integration_test.dart --target=integration_test/sync_probe_test.dart
python3 tool/sync/compare.py run/sync
```

Testy na telefonech běží v debug režimu (JIT). Matematické funkce `dart:math` volá Dart
z knihovny libm systému v JIT i AOT stejně, takže rozdíl mezi platformami ukáže i debug běh.

První běh v CI: Linux (x64, arm64), Windows a iOS se shodovaly, Android (bionic libm) se
rozešel hned v prvním kroku, v části `vehicles`. Proto jádro bere `sin`, `cos`, `atan2`
a `exp` z `lib/core/dmath.dart` (polynomy fdlibm, jen `+ - * /`) a mocniny násobením
(`DMath.powInt`). `sqrt` zůstává z `dart:math`, IEEE 754 ho určuje přesně.
`test/core/purity_test.dart` hlídá, že se `math.sin` a spol. do jádra nevrátí,
`test/core/dmath_test.dart` drží přesnost a připnuté bity.

`Sim.fingerprintParts()` rozdělí otisk po systémech; `.detail` soubory z CI ukážou
části na začátku, otisk každého kroku první sekundy a části po ní.

## Relay (`server/relay`)

Cloudflare Worker, který jen přeposílá. Každá místnost je jeden Durable Object a drží ji jen v paměti. Hru nepočítá, nic neukládá, nemá účty a jména hráčů
nepíše do logu. Místnost má kód o 5 znacích a 2–8 hráčů. Běžící hra nikoho dalšího nepřijme.

Spojení je WebSocket: `/ws` založí místnost, `/ws?room=KÓD` do ní vstoupí. Řídicí zprávy jsou JSON, vstupy binární:

| Směr | Zpráva | Význam |
|---|---|---|
| hráč → | `hello` `{v, sim, name, info}` | první zpráva; `sim` je verze pravidel, musí být u všech stejná; `info` (vzhled) relay nečte |
| → hráč | `room` `{code, you, host, players}` | kdo je v místnosti a které místo mám já |
| hostitel → | `start` `{data}` | spustí hru; `data` (semínko, zpoždění) dostanou všichni |
| hráč → | binárně `u32 první krok, u8 počet, vstupy` | kroky musí navazovat, jinak relay hráče odpojí |
| → hráč | binárně `u8 místo` + totéž | vstupy ostatních |
| obojí | `hash` `{tick, fp}` | otisk stavu; porovnávají ho hráči |
| → hráč | `left` `{slot, tick, host}` | hráč odešel; `tick` je první krok bez jeho vstupu |
| obojí | `ping` / `pong` | měření odezvy |

Odchod čísluje relay, protože jen on ví, které kroky hráče předal dál. Všichni tak přestanou
s jeho vstupem počítat ve stejném kroku a hra se nerozejde. Kdo 10 s nic nepošle, odchází; v čekárně
má 2 minuty, aby mohl z appky odejít poslat kód, a po startu 30 s na načtení hry.
Odmítnutí přijde jako důvod v uzavření spojení: `version`, `notFound`, `full`, `running`,
`busy`, `bad`.

```
cd server/relay && npm ci
npm test                                   # testy v běhovém prostředí Workers
npm run dev                                # místně na :8098
npm run deploy                             # nasazení (přihlášení: npx wrangler login)
LIVE_RELAY=wss://rajon-net.ol1n.com/ws flutter test test/net/live_relay_test.dart   # minuta přes nasazený relay
```

Nasazeno 30. 12. 2026 na `wss://rajon-net.ol1n.com/ws`. Nové nasazení přeruší běžící hry.
Nic se neplatí: bezplatný tarif dá 100 000 požadavků denně, tedy odhadem 25 hodin hraní
jednoho hráče (20 příchozích zpráv = 1 požadavek). Po vyčerpání nejde do půlnoci UTC hrát po síti.
Z jedné adresy jde otevřít nejvýš 60 spojení za minutu.

Původní verze v Go běžela na NAS. Domácí linka při vytížení zdržovala zprávy o sekundy,
proto se server přesunul.

`node tool/latency.mjs wss://rajon-net.ol1n.com/ws` změří odezvu serveru vedle obyčejných dotazů
na okraj Cloudflare. Mají-li špičky obě řady, dělá je linka. Změřeno 30. 12. 2026:

| Odkud | medián | 99 % zpráv do | nejhůř |
|---|---|---|---|
| GitHub (USA), 3 × 40 s | 6–22 ms | 27 ms | 289 ms |
| domácí linka, Wi-Fi, 3 × 30 s | 39–42 ms | 591 ms | 769 ms |
| dřív přes NAS a tunel, vytížená linka | 2,7 s | – | 14,6 s |

## Bez internetu, po Wi-Fi

Zakladatel zvolí „Založit přes Wi-Fi bez internetu“ a přeposílání běží přímo v jeho appce
(`lib/game/net/lan_relay.dart`). Protokol i pravidla jsou stejná jako v `server/relay/src/relay.js`;
změna patří do obou. Stačí společná Wi-Fi nebo hotspot jednoho z hráčů, funguje i telefon s počítačem.

- Kód má 7 znaků místo 5 a nese adresu zakladatele a port (`lib/game/net/lan_code.dart`, porty
  47311–47316). V síti se proto nic nehledá a iOS nepotřebuje povolení pro multicast. Kód mimo
  adresy domácích sítí appka odmítne, překlep ji nepošle na cizí server.
- Je-li zařízení ve více sítích, místnost ukáže i další kódy. Mobilní data, VPN a virtuální
  sítě se vynechají.
- Hra stojí na zařízení zakladatele: když odejde nebo appku opustí, končí všem.
- Připojení na Wi-Fi si vyžádá povolení místní sítě (iOS, macOS); appka to 15 s zkouší, než hráč
  odpoví. Na Windows se zakladatele ptá firewall. Android povolení nechce, dokud appka cílí na
  SDK 36; od SDK 37 bude potřeba `ACCESS_LOCAL_NETWORK`.
- Wi-Fi v kavárnách a hotelech často zařízení odděluje. Pomůže hotspot.

## Lockstep v jádře (`lib/core/net`)

- `intent_codec.dart`: vstup hráče na bajty (klid 3 bajty). Páčky se zaokrouhlí, proto
  i odesílatel hraje dekódovaný vstup, ne původní. Cizí data ověřuje a vadná odmítne.
- `lockstep.dart`: krok se spočítá, až když jsou k dispozici vstupy všech. Vlastní vstup platí
  o `delay` kroků později. Tři kroky jdou v jednom paketu. Jednou za sekundu se porovná
  otisk stavu a rozdíl se ohlásí (`onDesync`). O spojení nic neví.
- Po síti neplatí svázání hráčů na 60 m (`Sim.leashed`), každý má svou kameru.

`test/core/net/lockstep_test.dart` hraje tři zařízení na nepravidelné lince včetně odchodu
jednoho hráče.

## Appka

- `lib/game/net/net_session.dart`: spojení s relayem, místnost a začátek hry. Zpoždění vstupů
  se počítá z odezvy dvou nejpomalejších hráčů, na všech zařízeních stejně.
- `lib/ui/net_screen.dart`: založit místnost, zadat kód, spustit. Jiný relay:
  `--dart-define=RELAY_URL=ws://127.0.0.1:8098/ws`.
- Spolu hrají jen stejná pravidla: `lib/core/net/rules.dart` je otisk `lib/core` a mapy.
  Po každé změně jádra `dart run tool/net/rules.dart`, hlídá to `test/core/net/rules_test.dart`.
- Každý má svou kameru, panely a hlášky (`RajonGame.self`, `SimEvents.of`). Pauza a panely
  hru nezastaví, jen hráč stojí. Nákup přijde s některým z dalších kroků.
- Síťová hra se neukládá a uloženou hru nemění. Vzhled se bere z uložené hry; vlastní
  portrét zařízení neopustí.
- Odpojení: ostatní hrají dál. Kdo ztratí spojení, končí; návrat do běžící hry zatím není.

Hledanost je společná (`docs/policie.md`, Víc hráčů). Zakázka taky: vzít, zrušit i splnit ji může
kdokoli, každý část, a plnou odměnu i pověst dostanou všichni.

Omezení: parta chodí za prvním hráčem.

## Režimy

Zakladatel v místnosti vybere režim. Cestuje v `start` (`spy` = čtvrť), relay ho nečte.

- **Volná jízda**: celé město, společné zakázky a policie.
- **Na špiona**: `docs/spion.md`.

Testy: `test/net/relay_game_test.dart` (dvě hry přes skutečný relay, potřebuje `npm ci` v `server/relay`, a znovu
přes ten v appce), `test/net/lan_relay_test.dart` a průchod `integration_test/net_tour_test.dart` (hra po Wi-Fi, server nepotřebuje).
