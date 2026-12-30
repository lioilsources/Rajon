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
- `.github/workflows/sync.yml`: Linux x64 a arm64, Windows, macOS, Android emulátor (x86_64)
  a iOS simulátor; `tool/sync/compare.py` je porovná a vypíše první sekundu, kde se liší.
  Běží u PR, které mění `lib/core`, a ručně.

```
SYNC_SECONDS=600 SYNC_OUT=run/sync/macos.txt flutter test test/sync/sync_probe_test.dart
flutter drive -d SIMULATOR --driver=test_driver/integration_test.dart --target=integration_test/sync_probe_test.dart
python3 tool/sync/compare.py run/sync
```

Testy na telefonech běží v debug režimu (JIT). Matematické funkce (`sin`, `cos`, `atan2`,
`sqrt`) volá Dart z knihovny libm systému v JIT i AOT stejně, takže rozdíl mezi platformami
ukáže i debug běh. Kdyby se otisky rozešly, jádro dostane vlastní funkce místo `dart:math`.
