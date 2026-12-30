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
